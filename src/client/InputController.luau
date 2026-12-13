-- InputController: the ONLY client module that reads raw input. It turns keys, mouse and touch (look drag and
-- the touch buttons MobileControls builds) into game signals that the other client modules connect to.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Utils = require(Shared:WaitForChild("Utils"))

local InputController = {}

-- Signals. Arguments are listed next to each one.
InputController.LookDelta = Utils.createSignal() -- (delta: Vector2 in pixels, source: "mouse" | "touch")
InputController.FireBegan = Utils.createSignal()
InputController.FireEnded = Utils.createSignal()
InputController.AdsBegan = Utils.createSignal()
InputController.AdsEnded = Utils.createSignal()
InputController.ReloadPressed = Utils.createSignal()
InputController.JumpPressed = Utils.createSignal()
InputController.CrouchChanged = Utils.createSignal() -- (crouching: boolean)
InputController.EquipSlot = Utils.createSignal() -- (slot: 1 | 2 | 3)
InputController.EquipCycle = Utils.createSignal() -- mobile swap button: next weapon slot
InputController.SwapLast = Utils.createSignal()
InputController.BuyToggle = Utils.createSignal()
InputController.ScoreboardHold = Utils.createSignal() -- (held: boolean)
InputController.SettingsToggle = Utils.createSignal()
InputController.InventoryToggle = Utils.createSignal() -- skins inventory (lobby)
InputController.LeaveQueuePressed = Utils.createSignal() -- PC: the mouse is locked, so Leave queue has a key
InputController.SpectateCycle = Utils.createSignal() -- (direction: -1 | 1) Left / Right arrows while spectating
InputController.TouchModeChanged = Utils.createSignal() -- (touchMode: boolean) after the touch buttons are bound / unbound
InputController.DebugCycleWeapons = Utils.createSignal() -- TESTING_MODE only
InputController.DebugGunGallery = Utils.createSignal() -- TESTING_MODE only

-- PC bindings (docs/DESIGN.md section 6).
local CROUCH_KEYS = { [Enum.KeyCode.C] = true, [Enum.KeyCode.LeftControl] = true }
local EQUIP_KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }
local KEY_RELOAD = Enum.KeyCode.R
local KEY_JUMP = Enum.KeyCode.Space
local KEY_SWAP_LAST = Enum.KeyCode.Q
local KEY_BUY = Enum.KeyCode.B
local KEY_SCOREBOARD = Enum.KeyCode.Tab
local KEY_SETTINGS = Enum.KeyCode.M
local KEY_INVENTORY = Enum.KeyCode.I
local KEY_LEAVE_QUEUE = Enum.KeyCode.L
local SPECTATE_KEYS = { [Enum.KeyCode.Left] = -1, [Enum.KeyCode.Right] = 1 }

-- Touch buttons. MobileControls builds and positions them; InputController reads their touches
-- (see attachTouchButton).
InputController.TOUCH_BUTTONS = { "Fire", "Ads", "Reload", "Crouch", "Swap", "Buy", "Scoreboard" }

-- Input types that switch the touch buttons off on hybrid devices (laptop with a touch screen).
local NON_TOUCH_INPUTS = {
	[Enum.UserInputType.Keyboard] = true,
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true,
}

local crouchKeysDown = {} -- [KeyCode | "touch"] = true
local crouching = false
local fireSources = {} -- ["mouse" | "touch" | "auto"] = true; fire is held while any source holds it
local adsHeld = false
local adsFromTouch = false -- the current aim came from the touch AIM button
local adsToggle = Config.MOBILE_ADS_TOGGLE_DEFAULT
local touchMode = false
local lookTouch = nil -- the InputObject of the finger dragging to look
local lookTouchLast = nil
local scoreboardShown = false -- the touch Scoreboard button toggles instead of being held
local buttonTouches = {} -- [touch InputObject] = button name, while a finger holds a touch button
local touchHandlers = nil -- [button name] = function(state), set up below

local function updateCrouch()
	local now = next(crouchKeysDown) ~= nil
	if now ~= crouching then
		crouching = now
		InputController.CrouchChanged:Fire(crouching)
	end
end

-- Every new press from any source fires FireBegan (so a tap still fires a semi-auto weapon while auto-fire
-- holds); FireEnded fires only when the last source lets go.
local function setFireHeld(source, held)
	local wasSourceHeld = fireSources[source] == true
	fireSources[source] = if held then true else nil
	if held and not wasSourceHeld then
		InputController.FireBegan:Fire()
	elseif not held and wasSourceHeld and next(fireSources) == nil then
		InputController.FireEnded:Fire()
	end
end

local function setAdsHeld(held, fromTouch)
	if held == adsHeld then
		return
	end
	adsHeld = held
	adsFromTouch = held and fromTouch == true
	if held then
		InputController.AdsBegan:Fire()
	else
		InputController.AdsEnded:Fire()
	end
end

local function releaseAll()
	table.clear(crouchKeysDown)
	updateCrouch()
	for source in fireSources do
		setFireHeld(source, false)
	end
	setAdsHeld(false)
	scoreboardShown = false
	InputController.ScoreboardHold:Fire(false)
	lookTouch = nil
	table.clear(buttonTouches)
end

function InputController.isCrouching()
	return crouching
end

function InputController.isAdsHeld()
	return adsHeld
end

function InputController.isTouchMode()
	return touchMode
end

-- Mobile ADS button: true = tap to toggle, false = hold.
function InputController.setAdsToggle(toggle)
	if toggle ~= adsToggle and adsFromTouch then
		setAdsHeld(false) -- a toggled aim would otherwise stay on in hold mode
	end
	adsToggle = toggle
end

function InputController.isAdsToggle()
	return adsToggle
end

-- Used by MobileControls' auto-fire (crosshair on an enemy).
function InputController.setAutoFire(held)
	setFireHeld("auto", held)
end

function InputController.isFireHeld(source)
	return fireSources[source] == true
end

local function onInputBegan(input, gameProcessed)
	-- Debug keys ignore gameProcessed: Roblox's Developer Console also uses F9 and consumes the key.
	if Config.TESTING_MODE then
		if input.KeyCode == Config.DEBUG_KEY_TOGGLE_LOBBY_ARENA then
			Remotes.get("DebugTeleport"):FireServer()
		elseif input.KeyCode == Config.DEBUG_KEY_CYCLE_WEAPONS then
			InputController.DebugCycleWeapons:Fire()
		elseif input.KeyCode == Config.DEBUG_KEY_GUN_GALLERY then
			InputController.DebugGunGallery:Fire()
		end
	end
	if gameProcessed then
		return
	end

	local inputType, key = input.UserInputType, input.KeyCode
	if inputType == Enum.UserInputType.MouseButton1 then
		setFireHeld("mouse", true)
	elseif inputType == Enum.UserInputType.MouseButton2 then
		setAdsHeld(true)
	elseif CROUCH_KEYS[key] then
		crouchKeysDown[key] = true
		updateCrouch()
	elseif EQUIP_KEYS[key] then
		InputController.EquipSlot:Fire(EQUIP_KEYS[key])
	elseif key == KEY_RELOAD then
		InputController.ReloadPressed:Fire()
	elseif key == KEY_JUMP then
		InputController.JumpPressed:Fire()
	elseif key == KEY_SWAP_LAST then
		InputController.SwapLast:Fire()
	elseif key == KEY_BUY then
		InputController.BuyToggle:Fire()
	elseif key == KEY_SCOREBOARD then
		scoreboardShown = true
		InputController.ScoreboardHold:Fire(true)
	elseif key == KEY_SETTINGS then
		InputController.SettingsToggle:Fire()
	elseif key == KEY_INVENTORY then
		InputController.InventoryToggle:Fire()
	elseif key == KEY_LEAVE_QUEUE then
		InputController.LeaveQueuePressed:Fire()
	elseif SPECTATE_KEYS[key] then
		InputController.SpectateCycle:Fire(SPECTATE_KEYS[key])
	end
end

-- Releases always fire (even if gameProcessed) so nothing gets stuck held down.
local function onInputEnded(input)
	local inputType, key = input.UserInputType, input.KeyCode
	if inputType == Enum.UserInputType.MouseButton1 then
		setFireHeld("mouse", false)
	elseif inputType == Enum.UserInputType.MouseButton2 then
		setAdsHeld(false)
	elseif CROUCH_KEYS[key] then
		crouchKeysDown[key] = nil
		updateCrouch()
	elseif key == KEY_SCOREBOARD then
		scoreboardShown = false
		InputController.ScoreboardHold:Fire(false)
	end
end

local function onInputChanged(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local delta = input.Delta
		if delta.X ~= 0 or delta.Y ~= 0 then
			InputController.LookDelta:Fire(Vector2.new(delta.X, delta.Y), "mouse")
		end
	end
end

-- Touch look: one finger that starts on the right half of the screen, not on a button (gameProcessed),
-- drags the camera. Other fingers keep working, so Fire can be held while looking.
local function onTouchStarted(touch, gameProcessed)
	if gameProcessed or lookTouch then
		return
	end
	local viewport = workspace.CurrentCamera.ViewportSize
	if touch.Position.X >= viewport.X / 2 then
		lookTouch = touch
		lookTouchLast = Vector2.new(touch.Position.X, touch.Position.Y)
	end
end

local function onTouchMoved(touch)
	if touch ~= lookTouch then
		return
	end
	local position = Vector2.new(touch.Position.X, touch.Position.Y)
	local delta = position - lookTouchLast
	lookTouchLast = position
	if delta.Magnitude > 0 then
		InputController.LookDelta:Fire(delta, "touch")
	end
end

local function onTouchEnded(touch)
	if touch == lookTouch then
		lookTouch = nil
	end
	local name = buttonTouches[touch]
	if name then
		buttonTouches[touch] = nil
		touchHandlers[name](Enum.UserInputState.End)
	end
end

-- Touch button handlers. Each gets Begin when a finger lands on the button and End when that finger lifts
-- (even if it slid off the button), so Fire can be held while the other thumb looks around.
do
	local began = Enum.UserInputState.Begin
	local ended = Enum.UserInputState.End
	touchHandlers = {
		Fire = function(state)
			setFireHeld("touch", state == began)
		end,
		Ads = function(state)
			if adsToggle then
				if state == began then
					setAdsHeld(not adsHeld, true)
				end
			elseif state == began or state == ended then
				setAdsHeld(state == began, true)
			end
		end,
		Reload = function(state)
			if state == began then
				InputController.ReloadPressed:Fire()
			end
		end,
		Crouch = function(state)
			if state == began then
				crouchKeysDown.touch = if crouchKeysDown.touch then nil else true
				updateCrouch()
			end
		end,
		Swap = function(state)
			if state == began then
				InputController.EquipCycle:Fire()
			end
		end,
		Buy = function(state)
			if state == began then
				InputController.BuyToggle:Fire()
			end
		end,
		Scoreboard = function(state)
			if state == began then
				scoreboardShown = not scoreboardShown
				InputController.ScoreboardHold:Fire(scoreboardShown)
			end
		end,
	}
end

-- Routes a touch button's presses to its handler. The button must be Active so the touch counts as
-- gameProcessed and does not also start a look drag.
function InputController.attachTouchButton(name, button)
	assert(touchHandlers[name], "Unknown touch button " .. tostring(name))
	button.InputBegan:Connect(function(input)
		if touchMode and input.UserInputType == Enum.UserInputType.Touch and not buttonTouches[input] then
			buttonTouches[input] = name
			touchHandlers[name](Enum.UserInputState.Begin)
		end
	end)
end

-- True while a finger is holding the named touch button (for pressed feedback).
function InputController.isTouchButtonHeld(name)
	for _, held in buttonTouches do
		if held == name then
			return true
		end
	end
	return false
end

local function releaseTouchButtons()
	table.clear(buttonTouches)
	setFireHeld("touch", false)
	setFireHeld("auto", false)
	if adsFromTouch then
		setAdsHeld(false)
	end
	crouchKeysDown.touch = nil
	updateCrouch()
end

local function setTouchMode(enabled)
	if enabled == touchMode then
		return
	end
	touchMode = enabled
	if not enabled then
		releaseTouchButtons()
		lookTouch = nil
	end
	InputController.TouchModeChanged:Fire(enabled)
end

local function bindMobile()
	UserInputService.TouchStarted:Connect(onTouchStarted)
	UserInputService.TouchMoved:Connect(onTouchMoved)
	UserInputService.TouchEnded:Connect(onTouchEnded)
	-- Buttons show on touch-only devices, and on hybrid devices only while touch is the last used input.
	UserInputService.LastInputTypeChanged:Connect(function(lastType)
		if lastType == Enum.UserInputType.Touch then
			setTouchMode(true)
		elseif NON_TOUCH_INPUTS[lastType] then
			setTouchMode(false)
		end
	end)
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	setTouchMode(touchOnly or UserInputService:GetLastInputType() == Enum.UserInputType.Touch)
end

function InputController.Start()
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	UserInputService.InputChanged:Connect(onInputChanged)
	-- Losing window focus would otherwise leave keys "held".
	UserInputService.WindowFocusReleased:Connect(releaseAll)
	-- Toggles (mobile ADS and crouch) and held buttons reset on respawn.
	Players.LocalPlayer.CharacterAdded:Connect(function()
		crouchKeysDown.touch = nil
		updateCrouch()
		setAdsHeld(false)
	end)
	bindMobile()
end

return InputController
