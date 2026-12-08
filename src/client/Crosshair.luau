-- Crosshair: Draws the center crosshair (4 lines and optional dot) whose gap grows with the current spread.
-- Also shows hit markers and damage direction arcs (later phases). So far: a static white crosshair.
local Players = game:GetService("Players")

local Crosshair = {}

-- Sizes are fractions of a square area that is CONTAINER_SCALE of the screen height, so the
-- crosshair looks the same on phones and monitors. Thickness stays a fixed 2 pixels to stay crisp.
local CONTAINER_SCALE = 0.08
local LINE_LENGTH = 0.18
local GAP = 0.08 -- from the center to the start of each line
local THICKNESS_PIXELS = 2
local COLOR = Color3.new(1, 1, 1)
local OUTLINE_COLOR = Color3.new(0, 0, 0)

local function makeLine(name, size, position, parent)
	local line = Instance.new("Frame")
	line.Name = name
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Size = size
	line.Position = position
	line.BackgroundColor3 = COLOR
	line.BorderSizePixel = 0
	local stroke = Instance.new("UIStroke")
	stroke.Color = OUTLINE_COLOR
	stroke.Transparency = 0.5
	stroke.Thickness = 1
	stroke.Parent = line
	line.Parent = parent
end

function Crosshair.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Crosshair"
	gui.IgnoreGuiInset = true -- center on the real screen center, where the camera looks
	gui.ResetOnSpawn = false

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Position = UDim2.fromScale(0.5, 0.5)
	container.Size = UDim2.fromScale(CONTAINER_SCALE, CONTAINER_SCALE)
	container.BackgroundTransparency = 1
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = container
	container.Parent = gui

	local offset = 0.5 - GAP - LINE_LENGTH / 2
	local vertical = UDim2.new(0, THICKNESS_PIXELS, LINE_LENGTH, 0)
	local horizontal = UDim2.new(LINE_LENGTH, 0, 0, THICKNESS_PIXELS)
	makeLine("Top", vertical, UDim2.fromScale(0.5, offset), container)
	makeLine("Bottom", vertical, UDim2.fromScale(0.5, 1 - offset), container)
	makeLine("Left", horizontal, UDim2.fromScale(offset, 0.5), container)
	makeLine("Right", horizontal, UDim2.fromScale(1 - offset, 0.5), container)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Crosshair
