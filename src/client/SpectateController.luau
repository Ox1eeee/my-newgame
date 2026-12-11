-- SpectateController: Moves the camera to a living teammate after the local player dies in a round.
-- Shows the spectate bar and lets the player switch targets (Left / Right arrows, or the on-screen arrows).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local Crosshair = require(script.Parent:WaitForChild("Crosshair"))

local SpectateController = {}

local FONT = Enum.Font.GothamBold
local TEXT = Color3.new(1, 1, 1)
local PANEL = Color3.fromRGB(15, 17, 22)
local BUTTON = Color3.fromRGB(45, 48, 58)
local MIN_TEXT = 10

local player = Players.LocalPlayer
local bar, nameLabel, prevButton, nextButton = nil, nil, nil, nil
local targets = nil -- { { name, model } } from SpectateTarget, or nil when not spectating
local currentName = nil

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius, 0)
	c.Parent = parent
end

local function arrowButton(text, x, direction)
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(x, 0.5)
	button.Size = UDim2.fromScale(0.16, 0.8)
	button.BackgroundColor3 = BUTTON
	button.Font = FONT
	button.Text = text
	button.TextColor3 = TEXT
	button.TextScaled = true
	corner(button, 0.25)
	button.Parent = bar
	button.Activated:Connect(function()
		SpectateController.cycle(direction)
	end)
	return button
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Spectate"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false

	-- Bottom-center, above the ammo panel and clear of the touch buttons.
	bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 0.83)
	bar.Size = UDim2.fromScale(0.36, 0.12)
	bar.BackgroundColor3 = PANEL
	bar.BackgroundTransparency = 0.25
	bar.Visible = false
	corner(bar, 0.2)
	bar.Parent = gui

	nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	nameLabel.Position = UDim2.fromScale(0.5, 0.5)
	nameLabel.Size = UDim2.fromScale(0.6, 0.6)
	nameLabel.Font = FONT
	nameLabel.TextColor3 = TEXT
	nameLabel.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = MIN_TEXT
	limit.Parent = nameLabel
	nameLabel.Parent = bar

	prevButton = arrowButton("<", 0.1, -1)
	nextButton = arrowButton(">", 0.9, 1)

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function indexOf(name)
	for index, target in targets do
		if target.name == name then
			return index
		end
	end
	return nil
end

local function show()
	local spectating = targets ~= nil
	bar.Visible = spectating
	Crosshair.setVisible(not spectating)
	if not spectating then
		currentName = nil
		CameraController.setSpectateTarget(nil)
		return
	end
	local index = currentName and indexOf(currentName)
	if not index and #targets > 0 then
		index = 1
	end
	local target = index and targets[index]
	currentName = target and target.name
	CameraController.setSpectateTarget(target and target.model)
	nameLabel.Text = if target then "Spectating: " .. target.name else "No teammates alive"
	prevButton.Visible = #targets > 1
	nextButton.Visible = #targets > 1
end

-- Switches to the previous (-1) or next (1) living teammate.
function SpectateController.cycle(direction)
	if not targets or #targets == 0 then
		return
	end
	local index = (currentName and indexOf(currentName)) or 1
	currentName = targets[(index - 1 + direction) % #targets + 1].name
	show()
end

function SpectateController.isSpectating()
	return targets ~= nil
end

local function onSpectateTarget(data)
	targets = if data then data.targets else nil
	show()
end

function SpectateController.Start()
	build()
	Remotes.get("SpectateTarget").OnClientEvent:Connect(onSpectateTarget)
	InputController.SpectateCycle:Connect(SpectateController.cycle)
	player.CharacterAdded:Connect(function()
		onSpectateTarget(nil) -- alive again
	end)
end

return SpectateController
