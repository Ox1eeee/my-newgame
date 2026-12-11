-- SettingsMenu: Client-only settings, kept in memory (not saved yet): look sensitivity for mouse and touch, FOV,
-- crosshair color, and on mobile the ADS button mode and auto-fire. Opens with M on PC or the gear button on mobile.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Utils = require(Shared:WaitForChild("Utils"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local MobileControls = require(script.Parent:WaitForChild("MobileControls"))
local Crosshair = require(script.Parent:WaitForChild("Crosshair"))

local SettingsMenu = {}

local PANEL_COLOR = Color3.fromRGB(22, 25, 32)
local ROW_COLOR = Color3.fromRGB(38, 42, 54)
local TRACK_COLOR = Color3.fromRGB(70, 76, 92)
local ACCENT = Color3.fromRGB(70, 160, 255)
local TEXT = Color3.new(1, 1, 1)
local FONT = Enum.Font.GothamBold
local ROW_HEIGHT = 0.1 -- of the panel

local gui = nil
local backdrop = nil
local gearButton = nil
local mobileRows = {}
local open = false

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(0.2, 0)
	c.Parent = parent
end

local function label(parent, text, size, position, alignment)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = TEXT
	l.TextXAlignment = alignment or Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent, text, size, position, color)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color or TRACK_COLOR
	b.Size = size
	b.Position = position
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = TEXT
	b.Text = text
	corner(b)
	b.Parent = parent
	return b
end

local function row(parent, order)
	local r = Instance.new("Frame")
	r.BackgroundColor3 = ROW_COLOR
	r.Size = UDim2.fromScale(1, ROW_HEIGHT)
	r.LayoutOrder = order
	corner(r, UDim.new(0.15, 0))
	r.Parent = parent
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.03, 0)
	padding.PaddingRight = UDim.new(0.03, 0)
	padding.PaddingTop = UDim.new(0.15, 0)
	padding.PaddingBottom = UDim.new(0.15, 0)
	padding.Parent = r
	return r
end

-- Slider with -/+ buttons. Dragging uses the track's own GUI input events.
local function slider(parent, order, title, min, max, step, initial, decimals, onChanged)
	local r = row(parent, order)
	label(r, title, UDim2.fromScale(0.4, 1), UDim2.fromScale(0, 0))
	local minus = button(r, "-", UDim2.fromScale(0.07, 1), UDim2.fromScale(0.41, 0))
	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = TRACK_COLOR
	track.Size = UDim2.fromScale(0.3, 0.5)
	track.Position = UDim2.fromScale(0.495, 0.25)
	corner(track, UDim.new(0.5, 0))
	track.Parent = r
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = ACCENT
	fill.BorderSizePixel = 0
	corner(fill, UDim.new(0.5, 0))
	fill.Parent = track
	local plus = button(r, "+", UDim2.fromScale(0.07, 1), UDim2.fromScale(0.805, 0))
	local valueText = label(r, "", UDim2.fromScale(0.11, 1), UDim2.fromScale(0.89, 0), Enum.TextXAlignment.Right)

	local value = initial
	local function set(newValue)
		value = Utils.clamp(math.floor(newValue / step + 0.5) * step, min, max)
		fill.Size = UDim2.fromScale((value - min) / (max - min), 1)
		valueText.Text = string.format("%." .. decimals .. "f", value)
		onChanged(value)
	end
	local function setFromX(x)
		local t = Utils.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		set(min + (max - min) * t)
	end

	local dragging = nil
	track.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = input
			setFromX(input.Position.X)
		end
	end)
	track.InputChanged:Connect(function(input)
		local kind = input.UserInputType
		if dragging and (kind == Enum.UserInputType.MouseMovement or input == dragging) then
			setFromX(input.Position.X)
		end
	end)
	track.InputEnded:Connect(function(input)
		if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = nil
		end
	end)
	minus.Activated:Connect(function()
		set(value - step)
	end)
	plus.Activated:Connect(function()
		set(value + step)
	end)
	set(initial)
	return r
end

local function colorRow(parent, order)
	local r = row(parent, order)
	label(r, "Crosshair color", UDim2.fromScale(0.4, 1), UDim2.fromScale(0, 0))
	local swatches = {}
	local function select(color)
		Crosshair.setColor(color)
		for swatch, swatchColor in swatches do
			swatch.UIStroke.Enabled = swatchColor == color
		end
	end
	for index, color in Config.CROSSHAIR_COLORS do
		local swatch = button(r, "", UDim2.fromScale(0.075, 1), UDim2.fromScale(0.41 + (index - 1) * 0.098, 0), color)
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.Parent = swatch
		local stroke = Instance.new("UIStroke")
		stroke.Color = TEXT
		stroke.Thickness = 2
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = swatch
		swatches[swatch] = color
		swatch.Activated:Connect(function()
			select(color)
		end)
	end
	select(Crosshair.getColor())
	return r
end

local function toggleRow(parent, order, title, initial, onText, offText, onChanged)
	local r = row(parent, order)
	label(r, title, UDim2.fromScale(0.7, 1), UDim2.fromScale(0, 0))
	local value = initial
	local toggle = button(r, "", UDim2.fromScale(0.25, 1), UDim2.fromScale(0.75, 0))
	local function refresh()
		toggle.Text = if value then onText else offText
		toggle.BackgroundColor3 = if value then ACCENT else TRACK_COLOR
	end
	toggle.Activated:Connect(function()
		value = not value
		refresh()
		onChanged(value)
	end)
	refresh()
	onChanged(value)
	return r
end

local function setOpen(value)
	open = value
	backdrop.Visible = value
	CameraController.setCursorFree(value)
end

local function updateTouchMode(touchMode)
	gearButton.Visible = touchMode
	for _, r in mobileRows do
		r.Visible = touchMode
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "SettingsMenu"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10

	local gearPosition = Config.MOBILE_TOP_BUTTONS.Settings
	gearButton = button(
		gui,
		"⚙",
		UDim2.fromScale(Config.MOBILE_SMALL_BUTTON_SIZE, Config.MOBILE_SMALL_BUTTON_SIZE),
		UDim2.fromScale(gearPosition.X, gearPosition.Y),
		PANEL_COLOR
	)
	gearButton.Name = "SettingsButton"
	gearButton.AnchorPoint = Vector2.new(0.5, 0.5)
	gearButton.BackgroundTransparency = 0.35
	local gearAspect = Instance.new("UIAspectRatioConstraint")
	gearAspect.DominantAxis = Enum.DominantAxis.Height
	gearAspect.Parent = gearButton
	corner(gearButton, UDim.new(0.5, 0))
	local gearOutline = Instance.new("UIStroke")
	gearOutline.Color = Color3.new(1, 1, 1)
	gearOutline.Transparency = 0.4
	gearOutline.Thickness = 2
	gearOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	gearOutline.Parent = gearButton
	gearButton.Activated:Connect(function()
		setOpen(not open)
	end)

	-- Active backdrop: clicks and touches on it don't reach the game (no firing while the menu is open).
	backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.5
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Visible = false
	backdrop.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.6, 0.85)
	panel.BackgroundColor3 = PANEL_COLOR
	corner(panel, UDim.new(0.04, 0))
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(720, 600)
	constraint.Parent = panel
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.PaddingTop = UDim.new(0.03, 0)
	padding.PaddingBottom = UDim.new(0.03, 0)
	padding.Parent = panel
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0.015, 0)
	list.Parent = panel
	panel.Parent = backdrop

	label(panel, "SETTINGS", UDim2.fromScale(1, 0.09), UDim2.new(), Enum.TextXAlignment.Center).LayoutOrder = 0
	slider(panel, 1, "Look sensitivity (mouse)", Config.SENS_MIN, Config.SENS_MAX, Config.SENS_STEP, CameraController.getSensitivity("mouse"), 1, function(value)
		CameraController.setSensitivity(value, "mouse")
	end)
	slider(panel, 2, "Look sensitivity (touch)", Config.SENS_MIN, Config.SENS_MAX, Config.SENS_STEP, CameraController.getSensitivity("touch"), 1, function(value)
		CameraController.setSensitivity(value, "touch")
	end)
	slider(panel, 3, "Field of view", Config.FOV_MIN, Config.FOV_MAX, Config.FOV_STEP, CameraController.getBaseFov(), 0, function(value)
		CameraController.setBaseFov(value)
	end)
	colorRow(panel, 4)
	table.insert(mobileRows, toggleRow(panel, 5, "Aim button", InputController.isAdsToggle(), "TOGGLE", "HOLD", function(value)
		InputController.setAdsToggle(value)
	end))
	table.insert(mobileRows, toggleRow(panel, 6, "Auto-fire when crosshair is on an enemy", MobileControls.isAutoFire(), "ON", "OFF", function(value)
		MobileControls.setAutoFire(value)
	end))
	local closeRow = Instance.new("Frame")
	closeRow.BackgroundTransparency = 1
	closeRow.Size = UDim2.fromScale(1, ROW_HEIGHT)
	closeRow.LayoutOrder = 7
	closeRow.Parent = panel
	button(closeRow, "CLOSE", UDim2.fromScale(0.3, 1), UDim2.fromScale(0.35, 0), ACCENT).Activated:Connect(function()
		setOpen(false)
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function SettingsMenu.isOpen()
	return open
end

function SettingsMenu.Start()
	build()
	updateTouchMode(InputController.isTouchMode())
	InputController.TouchModeChanged:Connect(updateTouchMode)
	InputController.SettingsToggle:Connect(function()
		setOpen(not open)
	end)
end

return SettingsMenu
