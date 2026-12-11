-- MobileControls: Styles and positions the ContextActionService touch buttons that InputController binds
-- (Fire, ADS, Reload, Crouch, weapon swap, Buy, Scoreboard) and runs the optional auto-fire.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local WeaponController = require(script.Parent:WaitForChild("WeaponController"))

local MobileControls = {}

local TITLES = {
	Fire = "FIRE",
	Ads = "AIM",
	Reload = "R",
	Crouch = "CROUCH",
	Swap = "SWAP",
	Buy = "BUY",
	Scoreboard = "TAB",
}
local BUTTON_COLOR = Color3.fromRGB(25, 28, 36)
local FIRE_COLOR = Color3.fromRGB(200, 60, 50)
local ACTIVE_COLOR = Color3.fromRGB(70, 160, 255)
local TEXT_COLOR = Color3.new(1, 1, 1)
local BUTTON_TRANSPARENCY = 0.35
local FALLBACK_JUMP = { center = Vector2.new(-0.25, -0.22), size = 0.18 } -- screen heights from the bottom-right corner

local player = Players.LocalPlayer
local autoFireEnabled = Config.MOBILE_AUTO_FIRE_DEFAULT
local layoutKey = nil
local styled = {} -- [button] = true

-- Converts between a ScreenGui's coordinates and real screen pixels (some ScreenGuis start below the top bar).
local function guiOffset(instance)
	local screenGui = instance:FindFirstAncestorOfClass("ScreenGui")
	if screenGui and not screenGui.IgnoreGuiInset then
		return GuiService:GetGuiInset()
	end
	return Vector2.zero
end

local function getJumpButton()
	local touchGui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	return frame and frame:FindFirstChild("JumpButton")
end

local function style(button, name)
	if styled[button] then
		return
	end
	styled[button] = true
	button.ImageTransparency = 1
	button.BackgroundColor3 = if name == "Fire" then FIRE_COLOR else BUTTON_COLOR
	button.BackgroundTransparency = BUTTON_TRANSPARENCY
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local title = button:FindFirstChild("ActionTitle")
	if title then
		title.TextScaled = true
		title.TextColor3 = TEXT_COLOR
		title.Font = Enum.Font.GothamBold
		title.Size = UDim2.fromScale(0.7, 0.4)
		title.Position = UDim2.fromScale(0.15, 0.3)
	end
end

-- Places a button by its center in screen pixels, with its size in pixels.
local function place(button, center, size)
	local parent = button.Parent
	if not parent or not parent:IsA("GuiObject") then
		return
	end
	local local_ = center - guiOffset(button) - parent.AbsolutePosition
	button.Size = UDim2.fromOffset(size, size)
	button.Position = UDim2.fromOffset(local_.X, local_.Y)
end

local function getButtons()
	local buttons = {}
	for name, actionName in InputController.TouchActions do
		local button = ContextActionService:GetButton(actionName)
		if button then
			buttons[name] = button
		end
	end
	return buttons
end

local function layout(viewport, jumpCenter, jumpSize)
	local height = viewport.Y
	local buttons = getButtons()
	for name, button in buttons do
		ContextActionService:SetTitle(InputController.TouchActions[name], TITLES[name])
		style(button, name)
	end

	local fireSize = Config.MOBILE_FIRE_SIZE * height
	local fireCenter = jumpCenter
		- Vector2.new(jumpSize / 2 + Config.MOBILE_FIRE_GAP * height + fireSize / 2, Config.MOBILE_FIRE_RAISE * height)
	if buttons.Fire then
		place(buttons.Fire, fireCenter, fireSize)
	end
	for name, offset in Config.MOBILE_BUTTON_OFFSETS do
		if buttons[name] then
			place(buttons[name], fireCenter + offset * height, Config.MOBILE_BUTTON_SIZE * height)
		end
	end
	for name, position in Config.MOBILE_TOP_BUTTONS do
		if buttons[name] then
			place(buttons[name], Vector2.new(position.X * viewport.X, position.Y * height), Config.MOBILE_SMALL_BUTTON_SIZE * height)
		end
	end
	return buttons
end

local function highlight(buttons)
	if buttons.Ads then
		buttons.Ads.BackgroundColor3 = if InputController.isAdsHeld() then ACTIVE_COLOR else BUTTON_COLOR
	end
	if buttons.Crouch then
		buttons.Crouch.BackgroundColor3 = if InputController.isCrouching() then ACTIVE_COLOR else BUTTON_COLOR
	end
end

local function isEnemyModel(model)
	if model.Parent and model.Parent.Name == "RangeDummies" then
		return true
	end
	local other = Players:GetPlayerFromCharacter(model)
	if not other or other == player then
		return false
	end
	-- Team ids come from the match phases; without them (lobby) players are never auto-fire targets.
	local mine, theirs = player:GetAttribute("Team"), other:GetAttribute("Team")
	return mine ~= nil and theirs ~= nil and mine ~= theirs
end

local function updateAutoFire()
	local weapon = WeaponController.getEquippedWeapon()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not autoFireEnabled
		or CameraController.isCursorFree() -- settings menu open
		or not InputController.isTouchMode()
		or not weapon
		or not humanoid
		or humanoid.Health <= 0
	then
		InputController.setAutoFire(false)
		return
	end
	local camera = workspace.CurrentCamera
	local range = weapon.meleeRange or weapon.maxRange
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, camera }
	local result = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * range, params)
	local model = result and result.Instance:FindFirstAncestorOfClass("Model")
	InputController.setAutoFire(model ~= nil and isEnemyModel(model))
end

local function update()
	if not InputController.isTouchMode() then
		layoutKey = nil
		InputController.setAutoFire(false)
		return
	end
	local viewport = workspace.CurrentCamera.ViewportSize
	local jump = getJumpButton()
	local jumpCenter, jumpSize
	if jump and jump.Visible then
		jumpSize = math.max(jump.AbsoluteSize.X, jump.AbsoluteSize.Y)
		jumpCenter = jump.AbsolutePosition + guiOffset(jump) + jump.AbsoluteSize / 2
	else
		jumpSize = FALLBACK_JUMP.size * viewport.Y
		jumpCenter = viewport + FALLBACK_JUMP.center * viewport.Y
	end
	-- Re-layout when the screen or the Jump button moves (rotation, resize, respawn), or when Roblox
	-- has created (or re-created) a button since the last layout.
	local key = string.format("%d,%d,%d,%d,%d", viewport.X, viewport.Y, jumpCenter.X, jumpCenter.Y, jumpSize)
	local buttons = getButtons()
	local complete = true
	for name in InputController.TouchActions do
		if not buttons[name] or not styled[buttons[name]] then
			complete = false
		end
	end
	if key ~= layoutKey or not complete then
		buttons = layout(viewport, jumpCenter, jumpSize)
		layoutKey = key
	end
	highlight(buttons)
	updateAutoFire()
end

-- "Auto-fire when crosshair is on an enemy" (settings menu, mobile only). The server still validates every shot.
function MobileControls.setAutoFire(enabled)
	autoFireEnabled = enabled
end

function MobileControls.isAutoFire()
	return autoFireEnabled
end

function MobileControls.Start()
	InputController.TouchModeChanged:Connect(function()
		layoutKey = nil
		table.clear(styled)
	end)
	RunService.RenderStepped:Connect(update)
end

return MobileControls
