-- Crosshair: Draws the center crosshair (4 lines) whose gap follows the predicted spread, the sniper scope overlay,
-- hit markers (HitConfirm) and damage direction arcs (DamageTaken).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local WeaponController = require(script.Parent:WaitForChild("WeaponController"))
local ViewModel = require(script.Parent:WaitForChild("ViewModel"))

local Crosshair = {}

-- Sizes are fractions of the screen height so the crosshair looks the same on phones and monitors.
-- Line thickness stays a fixed number of pixels to stay crisp.
local LINE_LENGTH = 0.0144
local THICKNESS_PIXELS = 2
local COLOR = Color3.new(1, 1, 1)
local OUTLINE_COLOR = Color3.new(0, 0, 0)

local SCOPE_DIAMETER = 0.92 -- of the screen height
local SCOPE_ADS_THRESHOLD = 0.9 -- ADS progress at which the scope replaces the view model

local HIT_MARKER_OFFSET = 0.012 -- distance of each X arm from the center
local HIT_MARKER_LENGTH = 0.012
local HIT_COLOR = Color3.new(1, 1, 1)
local HEAD_HIT_COLOR = Color3.fromRGB(255, 60, 60)

local ARC_RADIUS = 0.09
local ARC_WIDTH = 0.07
local ARC_THICKNESS_PIXELS = 5
local ARC_COLOR = Color3.fromRGB(255, 50, 50)

local player = Players.LocalPlayer
local gui = nil
local lines = {}
local scope = nil
local scopeStroke = nil
local hitMarker = nil
local hitMarkerLines = {}
local hitMarkerTween = nil

local lineColor = Config.CROSSHAIR_COLORS[1]

local function makeFrame(name, parent, color)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = color or COLOR
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function addOutline(frame)
	local stroke = Instance.new("UIStroke")
	stroke.Color = OUTLINE_COLOR
	stroke.Transparency = 0.5
	stroke.Thickness = 1
	stroke.Parent = frame
end

local function buildLines()
	for _, name in { "Top", "Bottom", "Left", "Right" } do
		local line = makeFrame(name, gui, lineColor)
		addOutline(line)
		lines[name] = line
	end
end

-- Black screen with a clear circle (a huge UIStroke around a round, transparent frame) and thin cross lines.
local function buildScope()
	scope = Instance.new("Frame")
	scope.Name = "Scope"
	scope.AnchorPoint = Vector2.new(0.5, 0.5)
	scope.Position = UDim2.fromScale(0.5, 0.5)
	scope.Size = UDim2.fromScale(SCOPE_DIAMETER, SCOPE_DIAMETER)
	scope.BackgroundTransparency = 1
	scope.Visible = false
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = scope
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = scope
	scopeStroke = Instance.new("UIStroke")
	scopeStroke.Color = OUTLINE_COLOR
	scopeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	scopeStroke.Parent = scope

	local horizontal = makeFrame("Horizontal", scope, OUTLINE_COLOR)
	horizontal.Position = UDim2.fromScale(0.5, 0.5)
	horizontal.Size = UDim2.new(1, 0, 0, 1)
	local vertical = makeFrame("Vertical", scope, OUTLINE_COLOR)
	vertical.Position = UDim2.fromScale(0.5, 0.5)
	vertical.Size = UDim2.new(0, 1, 1, 0)
	scope.Parent = gui
end

local function buildHitMarker()
	hitMarker = Instance.new("CanvasGroup")
	hitMarker.Name = "HitMarker"
	hitMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	hitMarker.Position = UDim2.fromScale(0.5, 0.5)
	hitMarker.Size = UDim2.fromScale(0.1, 0.1)
	hitMarker.BackgroundTransparency = 1
	hitMarker.GroupTransparency = 1
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = hitMarker
	local scale = Instance.new("UIScale")
	scale.Parent = hitMarker
	-- Four short diagonal lines around the center form the X. Positions are fractions of the 0.1-height group.
	local reach = HIT_MARKER_OFFSET / 0.1
	for _, corner in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		local line = makeFrame("Line", hitMarker, HIT_COLOR)
		line.Size = UDim2.new(HIT_MARKER_LENGTH / 0.1, 0, 0, THICKNESS_PIXELS)
		line.Position = UDim2.fromScale(0.5 + corner.X * reach, 0.5 + corner.Y * reach)
		line.Rotation = if corner.X == corner.Y then 45 else -45
		table.insert(hitMarkerLines, line)
	end
	hitMarker.Parent = gui
end

local function onHitConfirm(zone, killed)
	local color = if zone == "head" then HEAD_HIT_COLOR else HIT_COLOR
	for _, line in hitMarkerLines do
		line.BackgroundColor3 = color
	end
	hitMarker.UIScale.Scale = if killed then Config.HIT_MARKER_KILL_SCALE else 1
	hitMarker.GroupTransparency = 0
	if hitMarkerTween then
		hitMarkerTween:Cancel()
	end
	local duration = if killed then Config.HIT_MARKER_KILL_DURATION else Config.HIT_MARKER_DURATION
	hitMarkerTween = TweenService:Create(hitMarker, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 })
	hitMarkerTween:Play()
end

local MAX_ARCS = 6 -- a shotgun blast sends one DamageTaken per pellet; older arcs are dropped past this
local arcs = {} -- oldest first

-- A red arc on the ring around the crosshair, pointing toward where the damage came from, fading out.
local function onDamageTaken(sourcePosition)
	if typeof(sourcePosition) ~= "Vector3" then
		return
	end
	local camera = workspace.CurrentCamera
	local relative = camera.CFrame:PointToObjectSpace(sourcePosition)
	local angle = math.deg(math.atan2(relative.X, -relative.Z)) -- 0 = straight ahead (top of the ring)

	local ring = Instance.new("CanvasGroup")
	ring.Name = "DamageArc"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(ARC_RADIUS * 2, ARC_RADIUS * 2)
	ring.BackgroundTransparency = 1
	ring.Rotation = angle
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = ring
	local arc = makeFrame("Arc", ring, ARC_COLOR)
	arc.Position = UDim2.new(0.5, 0, 0, ARC_THICKNESS_PIXELS)
	arc.Size = UDim2.new(ARC_WIDTH / (ARC_RADIUS * 2), 0, 0, ARC_THICKNESS_PIXELS)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = arc
	ring.Parent = gui
	table.insert(arcs, ring)
	while #arcs > MAX_ARCS do
		table.remove(arcs, 1):Destroy()
	end

	local fade = TweenService:Create(ring, TweenInfo.new(Config.DAMAGE_ARC_FADE), { GroupTransparency = 1 })
	fade.Completed:Connect(function()
		local index = table.find(arcs, ring)
		if index then
			table.remove(arcs, index)
		end
		ring:Destroy()
	end)
	fade:Play()
end

local function update()
	local camera = workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local height = viewport.Y
	local weapon = WeaponController.getEquippedWeapon()

	local scoped = weapon ~= nil
		and weapon.scopeOverlay == true
		and WeaponController.isAiming()
		and ViewModel.getAdsAlpha() >= SCOPE_ADS_THRESHOLD
	scope.Visible = scoped
	scopeStroke.Thickness = viewport.Magnitude
	ViewModel.setScopeHidden(scoped)

	-- Gap = where the edge of the spread cone lands on screen, plus a minimum.
	local spread = WeaponController.getPredictedSpread() or 0
	local halfFov = math.rad(camera.FieldOfView / 2)
	local gap = (height / 2) * math.tan(math.rad(spread)) / math.tan(halfFov) + Config.CROSSHAIR_MIN_GAP * height
	local length = LINE_LENGTH * height
	local offset = gap + length / 2
	local vertical = UDim2.fromOffset(THICKNESS_PIXELS, length)
	local horizontal = UDim2.fromOffset(length, THICKNESS_PIXELS)
	local center = viewport / 2
	lines.Top.Size, lines.Top.Position = vertical, UDim2.fromOffset(center.X, center.Y - offset)
	lines.Bottom.Size, lines.Bottom.Position = vertical, UDim2.fromOffset(center.X, center.Y + offset)
	lines.Left.Size, lines.Left.Position = horizontal, UDim2.fromOffset(center.X - offset, center.Y)
	lines.Right.Size, lines.Right.Position = horizontal, UDim2.fromOffset(center.X + offset, center.Y)
	for _, line in lines do
		line.Visible = not scoped
	end
end

-- Crosshair line color (settings menu).
function Crosshair.setColor(color)
	lineColor = color
	for _, line in lines do
		line.BackgroundColor3 = color
	end
end

function Crosshair.getColor()
	return lineColor
end

-- Hidden while spectating.
function Crosshair.setVisible(visible)
	if gui then
		gui.Enabled = visible
	end
end

function Crosshair.Start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Crosshair"
	gui.IgnoreGuiInset = true -- center on the real screen center, where the camera looks
	gui.ResetOnSpawn = false
	buildScope()
	buildLines()
	buildHitMarker()
	gui.Parent = player:WaitForChild("PlayerGui")

	Remotes.get("HitConfirm").OnClientEvent:Connect(onHitConfirm)
	Remotes.get("DamageTaken").OnClientEvent:Connect(onDamageTaken)
	RunService.RenderStepped:Connect(update)
end

return Crosshair
