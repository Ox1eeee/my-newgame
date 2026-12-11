-- MobileControls: Builds and positions the touch buttons (Fire, ADS, Reload, Crouch, weapon swap, Buy, Scoreboard)
-- with drawn icons, hands their touches to InputController, and runs the optional auto-fire.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local WeaponController = require(script.Parent:WaitForChild("WeaponController"))
local ButtonIcons = require(script.Parent:WaitForChild("ButtonIcons"))

local MobileControls = {}

local BUTTON_COLOR = Color3.fromRGB(25, 28, 36)
local FIRE_COLOR = Color3.fromRGB(205, 55, 45)
local ACTIVE_COLOR = Color3.fromRGB(50, 140, 255)
local OUTLINE_COLOR = Color3.new(1, 1, 1)
local BUTTON_TRANSPARENCY = 0.25
local PRESSED_SCALE = 0.9
local ICON_SCALE = 0.62
local FALLBACK_JUMP = { center = Vector2.new(-0.25, -0.22), size = 0.18 } -- screen heights from the bottom-right corner
local TOGGLES = { Ads = InputController.isAdsHeld, Crouch = InputController.isCrouching }

local player = Players.LocalPlayer
local autoFireEnabled = Config.MOBILE_AUTO_FIRE_DEFAULT
local gui = nil
local buttons = {} -- [name] = { button, scale, outline }
local layoutKey = nil

-- Converts a GuiObject's position to real screen pixels (some ScreenGuis start below the top bar).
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

local function buildButton(name)
	local button = Instance.new("TextButton")
	button.Name = name .. "Button"
	button.Text = ""
	button.AutoButtonColor = false
	button.Active = true -- touches on it are gameProcessed, so they don't also move the camera
	button.BorderSizePixel = 0
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.BackgroundColor3 = if name == "Fire" then FIRE_COLOR else BUTTON_COLOR
	button.BackgroundTransparency = BUTTON_TRANSPARENCY
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local outline = Instance.new("UIStroke")
	outline.Color = OUTLINE_COLOR
	outline.Transparency = 0.4
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Parent = button
	local scale = Instance.new("UIScale")
	scale.Parent = button
	ButtonIcons.draw(name, button, ICON_SCALE)
	button.Parent = gui
	InputController.attachTouchButton(name, button)
	buttons[name] = { button = button, scale = scale, outline = outline }
end

-- Places a button by its center in screen pixels, kept fully on screen.
local function place(name, center, size, viewport)
	local entry = buttons[name]
	local margin = Config.MOBILE_EDGE_MARGIN * viewport.Y + size / 2
	local x = math.clamp(center.X, margin, viewport.X - margin)
	local y = math.clamp(center.Y, margin, viewport.Y - margin)
	entry.button.Size = UDim2.fromOffset(size, size)
	entry.button.Position = UDim2.fromOffset(x, y)
	entry.outline.Thickness = math.max(1, size * 0.03)
end

local function layout(viewport, jumpCenter, jumpSize)
	local height = viewport.Y
	local fireSize = Config.MOBILE_FIRE_SIZE * height
	local fireCenter = jumpCenter
		- Vector2.new(jumpSize / 2 + Config.MOBILE_FIRE_GAP * height + fireSize / 2, Config.MOBILE_FIRE_RAISE * height)
	place("Fire", fireCenter, fireSize, viewport)
	local size = Config.MOBILE_BUTTON_SIZE * height
	for name, offset in Config.MOBILE_BUTTON_OFFSETS do
		place(name, fireCenter + offset * height, size, viewport)
	end
	for name, offset in Config.MOBILE_JUMP_OFFSETS do
		place(name, jumpCenter + offset * height, size, viewport)
	end
	for name, position in Config.MOBILE_TOP_BUTTONS do
		if buttons[name] then
			place(name, Vector2.new(position.X * viewport.X, position.Y * height), Config.MOBILE_SMALL_BUTTON_SIZE * height, viewport)
		end
	end
end

-- Pressed buttons shrink slightly; toggled-on Ads and Crouch turn blue.
local function feedback()
	for name, entry in buttons do
		entry.scale.Scale = if InputController.isTouchButtonHeld(name) then PRESSED_SCALE else 1
		local toggle = TOGGLES[name]
		if toggle then
			entry.button.BackgroundColor3 = if toggle() then ACTIVE_COLOR else BUTTON_COLOR
		end
	end
end

local function isEnemyModel(model)
	if model.Parent and model.Parent.Name == "RangeDummies" then
		return true
	end
	if model.Parent and model.Parent.Name == "TestBots" then
		local mine = player:GetAttribute("Team")
		return (model:GetAttribute("Health") or 0) > 0 and (mine == nil or mine ~= model:GetAttribute("Team"))
	end
	local other = Players:GetPlayerFromCharacter(model)
	if not other or other == player then
		return false
	end
	-- Only players in the match are targets (never in the lobby): any of them in Deathmatch (no teams),
	-- otherwise only the other team.
	if not player:GetAttribute("InMatch") or not other:GetAttribute("InMatch") then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false -- a body waiting to respawn
	end
	local mine, theirs = player:GetAttribute("Team"), other:GetAttribute("Team")
	return mine == nil or mine ~= theirs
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
	local touchMode = InputController.isTouchMode()
	gui.Enabled = touchMode
	if not touchMode then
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
	-- Re-layout when the screen or the Jump button moves (rotation, resize, respawn).
	local key = string.format("%d,%d,%d,%d,%d", viewport.X, viewport.Y, jumpCenter.X, jumpCenter.Y, jumpSize)
	if key ~= layoutKey then
		layout(viewport, jumpCenter, jumpSize)
		layoutKey = key
	end
	feedback()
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
	gui = Instance.new("ScreenGui")
	gui.Name = "MobileControls"
	gui.IgnoreGuiInset = true -- positions are real screen pixels
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Enabled = false
	for _, name in InputController.TOUCH_BUTTONS do
		buildButton(name)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	RunService.RenderStepped:Connect(update)
end

return MobileControls
