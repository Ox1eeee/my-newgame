-- ButtonIcons: Draws the touch-button icons from plain Frames (no image assets): a bullet for Fire, a scope for
-- Ads, a circular arrow for Reload, a crouching figure for Crouch, swap arrows, "$" for Buy and a list for Scoreboard.
local ButtonIcons = {}

local WHITE = Color3.new(1, 1, 1)
local RED_DOT = Color3.fromRGB(255, 80, 70)
local BULLET_TIP = Color3.fromRGB(205, 125, 70)
local BULLET_CASE = Color3.fromRGB(240, 200, 90)
local BULLET_RIM = Color3.fromRGB(190, 150, 60)
local LINE = 0.09 -- default line thickness (fraction of the icon size)

local function round(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(radius, 0)
	corner.Parent = instance
end

local function box(parent, center, size, color, radius)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(center.X, center.Y)
	f.Size = UDim2.fromScale(size.X, size.Y)
	if radius then
		round(f, radius)
	end
	f.Parent = parent
	return f
end

-- A rounded line from a to b (icon coordinates 0..1, y down).
local function bar(parent, a, b, thickness, color)
	local delta = b - a
	local f = box(parent, (a + b) / 2, Vector2.new(delta.Magnitude + thickness, thickness), color or WHITE, 0.5)
	f.Rotation = math.deg(math.atan2(delta.Y, delta.X))
	return f
end

local function dot(parent, center, radius, color)
	return box(parent, center, Vector2.new(radius * 2, radius * 2), color or WHITE, 0.5)
end

local function pointAt(center, radius, degrees)
	local r = math.rad(degrees)
	return center + Vector2.new(math.cos(r), math.sin(r)) * radius
end

-- An arc of short bars from startDeg to endDeg (0 = right, 90 = down).
local function arc(parent, center, radius, startDeg, endDeg, thickness, segments)
	local step = (endDeg - startDeg) / segments
	for i = 0, segments - 1 do
		bar(parent, pointAt(center, radius, startDeg + step * i), pointAt(center, radius, startDeg + step * (i + 1)), thickness)
	end
end

local DRAW = {}

function DRAW.Fire(canvas)
	-- Upright bullet (round tip, brass case, rim), tilted like it is flying up-right.
	local holder = box(canvas, Vector2.new(0.5, 0.5), Vector2.new(1, 1), WHITE)
	holder.BackgroundTransparency = 1
	holder.Rotation = 35
	dot(holder, Vector2.new(0.5, 0.3), 0.15, BULLET_TIP)
	box(holder, Vector2.new(0.5, 0.37), Vector2.new(0.3, 0.14), BULLET_TIP)
	box(holder, Vector2.new(0.5, 0.62), Vector2.new(0.34, 0.38), BULLET_CASE, 0.1)
	box(holder, Vector2.new(0.5, 0.84), Vector2.new(0.4, 0.07), BULLET_RIM, 0.3)
end

function DRAW.Ads(canvas)
	local c = Vector2.new(0.5, 0.5)
	arc(canvas, c, 0.3, 0, 360, 0.07, 20)
	bar(canvas, Vector2.new(0.5, 0.06), Vector2.new(0.5, 0.34), 0.07)
	bar(canvas, Vector2.new(0.5, 0.66), Vector2.new(0.5, 0.94), 0.07)
	bar(canvas, Vector2.new(0.06, 0.5), Vector2.new(0.34, 0.5), 0.07)
	bar(canvas, Vector2.new(0.66, 0.5), Vector2.new(0.94, 0.5), 0.07)
	dot(canvas, c, 0.06, RED_DOT)
end

function DRAW.Reload(canvas)
	local c, r = Vector2.new(0.5, 0.52), 0.3
	local startDeg, endDeg = -50, 230
	arc(canvas, c, r, startDeg, endDeg, LINE, 14)
	-- Arrow head at the start, pointing along the arc's direction of travel (counter-clockwise on screen).
	local tip = pointAt(c, r, startDeg)
	local rad = math.rad(startDeg)
	local back = Vector2.new(-math.sin(rad), math.cos(rad)) -- direction toward the arc
	local out = Vector2.new(math.cos(rad), math.sin(rad))
	bar(canvas, tip, tip + back * 0.2 + out * 0.08, LINE)
	bar(canvas, tip, tip + back * 0.04 - out * 0.2, LINE)
end

function DRAW.Crouch(canvas)
	-- Side view of a crouching figure facing right.
	dot(canvas, Vector2.new(0.56, 0.2), 0.11)
	bar(canvas, Vector2.new(0.5, 0.36), Vector2.new(0.38, 0.6), 0.12) -- back
	bar(canvas, Vector2.new(0.48, 0.42), Vector2.new(0.72, 0.5), LINE) -- arm
	bar(canvas, Vector2.new(0.38, 0.6), Vector2.new(0.66, 0.64), 0.11) -- thigh
	bar(canvas, Vector2.new(0.66, 0.64), Vector2.new(0.6, 0.88), 0.1) -- shin
	bar(canvas, Vector2.new(0.38, 0.6), Vector2.new(0.3, 0.88), 0.1) -- back leg
	bar(canvas, Vector2.new(0.14, 0.94), Vector2.new(0.86, 0.94), 0.05) -- floor
end

function DRAW.Swap(canvas)
	bar(canvas, Vector2.new(0.18, 0.34), Vector2.new(0.82, 0.34), LINE)
	bar(canvas, Vector2.new(0.82, 0.34), Vector2.new(0.66, 0.2), LINE)
	bar(canvas, Vector2.new(0.82, 0.34), Vector2.new(0.66, 0.48), LINE)
	bar(canvas, Vector2.new(0.82, 0.66), Vector2.new(0.18, 0.66), LINE)
	bar(canvas, Vector2.new(0.18, 0.66), Vector2.new(0.34, 0.52), LINE)
	bar(canvas, Vector2.new(0.18, 0.66), Vector2.new(0.34, 0.8), LINE)
end

function DRAW.Buy(canvas)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.Text = "$"
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(120, 230, 120)
	label.Parent = canvas
end

function DRAW.Scoreboard(canvas)
	for _, y in { 0.25, 0.5, 0.75 } do
		dot(canvas, Vector2.new(0.18, y), 0.07)
		bar(canvas, Vector2.new(0.38, y), Vector2.new(0.84, y), LINE)
	end
end

-- Draws the icon for a button name into `parent`, filling `scale` of it. Returns the canvas frame.
function ButtonIcons.draw(name, parent, scale)
	local canvas = Instance.new("Frame")
	canvas.Name = "Icon"
	canvas.BackgroundTransparency = 1
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.Size = UDim2.fromScale(scale, scale)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = canvas
	canvas.Parent = parent
	DRAW[name](canvas)
	return canvas
end

return ButtonIcons
