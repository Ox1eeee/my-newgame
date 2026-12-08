-- InputController: the ONLY client module that reads raw input. It turns keys, mouse and touch into
-- game signals (look, fire, aim, reload, crouch, equip, ...) that the other client modules connect to.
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
InputController.SwapLast = Utils.createSignal()
InputController.BuyToggle = Utils.createSignal()
InputController.ScoreboardHold = Utils.createSignal() -- (held: boolean)
InputController.DebugCycleWeapons = Utils.createSignal() -- TESTING_MODE only

-- PC bindings (docs/DESIGN.md section 6).
local CROUCH_KEYS = { [Enum.KeyCode.C] = true, [Enum.KeyCode.LeftControl] = true }
local EQUIP_KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }
local KEY_RELOAD = Enum.KeyCode.R
local KEY_JUMP = Enum.KeyCode.Space
local KEY_SWAP_LAST = Enum.KeyCode.Q
local KEY_BUY = Enum.KeyCode.B
local KEY_SCOREBOARD = Enum.KeyCode.Tab

local crouchKeysDown = {}
local crouching = false
local adsHeld = false

local function updateCrouch()
	local now = next(crouchKeysDown) ~= nil
	if now ~= crouching then
		crouching = now
		InputController.CrouchChanged:Fire(crouching)
	end
end

function InputController.isCrouching()
	return crouching
end

function InputController.isAdsHeld()
	return adsHeld
end

local function onInputBegan(input, gameProcessed)
	-- Debug keys ignore gameProcessed: Roblox's Developer Console also uses F9 and consumes the key.
	if Config.TESTING_MODE then
		if input.KeyCode == Config.DEBUG_KEY_TOGGLE_LOBBY_ARENA then
			Remotes.get("DebugTeleport"):FireServer()
		elseif input.KeyCode == Config.DEBUG_KEY_CYCLE_WEAPONS then
			InputController.DebugCycleWeapons:Fire()
		end
	end
	if gameProcessed then
		return
	end

	local inputType, key = input.UserInputType, input.KeyCode
	if inputType == Enum.UserInputType.MouseButton1 then
		InputController.FireBegan:Fire()
	elseif inputType == Enum.UserInputType.MouseButton2 then
		adsHeld = true
		InputController.AdsBegan:Fire()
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
		InputController.ScoreboardHold:Fire(true)
	end
end

-- Releases always fire (even if gameProcessed) so nothing gets stuck held down.
local function onInputEnded(input)
	local inputType, key = input.UserInputType, input.KeyCode
	if inputType == Enum.UserInputType.MouseButton1 then
		InputController.FireEnded:Fire()
	elseif inputType == Enum.UserInputType.MouseButton2 then
		adsHeld = false
		InputController.AdsEnded:Fire()
	elseif CROUCH_KEYS[key] then
		crouchKeysDown[key] = nil
		updateCrouch()
	elseif key == KEY_SCOREBOARD then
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

-- Touch bindings (look drag on the right half, on-screen buttons) are added in phase 6.
local function bindMobile() end

function InputController.Start()
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	UserInputService.InputChanged:Connect(onInputChanged)
	-- Losing window focus would otherwise leave keys "held".
	UserInputService.WindowFocusReleased:Connect(function()
		table.clear(crouchKeysDown)
		updateCrouch()
		InputController.FireEnded:Fire()
		adsHeld = false
		InputController.AdsEnded:Fire()
		InputController.ScoreboardHold:Fire(false)
	end)
	bindMobile()
end

return InputController
