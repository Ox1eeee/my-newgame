-- LobbyBuilder: builds the lobby (docs/DESIGN.md section 8) at (0, 0, 400): floor, low invisible walls,
-- spawn zone, the 6 queue pads with billboards, and the shooting range lane (dummies come later).
local LobbyBuilder = {}

local ORIGIN = Vector3.new(0, 0, 400)
local FLOOR_SIZE = Vector3.new(100, 2, 220) -- top at y = 0
local WALL_HEIGHT = 6 -- "low" invisible walls
local WALL_THICKNESS = 2
local SPAWN_ZONE_SIZE = 20
local PAD_SIZE = Vector3.new(10, 0.5, 10)
local PAD_SPACING = 14
local PAD_EDGE_INSET = 7 -- pad centers sit this far in from the -X edge of the floor
local RANGE_WIDTH = 30
local RANGE_LENGTH = 160
local RANGE_X = 30 -- lane center, along the +X side of the lobby
local RANGE_BACKSTOP_HEIGHT = 14
local DUMMY_DISTANCES = { 15, 30, 50, 80, 120, 150 } -- studs from the firing line
local DUMMY_LANE_OFFSETS = { -10, -6, -2, 2, 6, 10 } -- sideways, so near dummies don't hide far ones
local BILLBOARD_SIZE = UDim2.fromScale(8, 2) -- studs
local BILLBOARD_OFFSET = Vector3.new(0, 4, 0)
local BILLBOARD_MAX_DISTANCE = 120

local FLOOR_COLOR = Color3.fromRGB(225, 228, 235)
local SPAWN_ZONE_COLOR = Color3.fromRGB(170, 220, 255)
local RANGE_COLOR = Color3.fromRGB(200, 205, 215)
local FIRING_LINE_COLOR = Color3.fromRGB(255, 200, 60)
local BACKSTOP_COLOR = Color3.fromRGB(80, 82, 90)
local PAD_COLORS = {
	Color3.fromRGB(70, 140, 255),
	Color3.fromRGB(60, 200, 160),
	Color3.fromRGB(150, 210, 70),
	Color3.fromRGB(255, 190, 60),
	Color3.fromRGB(255, 120, 50),
	Color3.fromRGB(220, 80, 200),
}

local function makePart(name, size, position, color, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.Parent = parent
	return part
end

local function makeDecal(name, size, position, color, parent)
	local part = makePart(name, size, position, color, parent)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

local function makeBillboard(pad, text)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Billboard"
	billboard.Size = BILLBOARD_SIZE
	billboard.StudsOffset = BILLBOARD_OFFSET
	billboard.MaxDistance = BILLBOARD_MAX_DISTANCE
	billboard.Adornee = pad
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	label.BackgroundTransparency = 0.3
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.Parent = billboard
	billboard.Parent = pad
	return label
end

-- Builds the lobby. modes is Config.Modes. Returns:
-- { model, pads = { [modeId] = { part, label } }, spawnZone = { center: Vector3, size: number },
--   firingLine: Vector3, dummyPositions = {Vector3} }
function LobbyBuilder.build(modes)
	local model = Instance.new("Model")
	model.Name = "Lobby"

	makePart("Floor", FLOOR_SIZE, ORIGIN - Vector3.new(0, FLOOR_SIZE.Y / 2, 0), FLOOR_COLOR, model)

	local halfX, halfZ = FLOOR_SIZE.X / 2, FLOOR_SIZE.Z / 2
	local wallY = WALL_HEIGHT / 2
	local walls = {
		{ Vector3.new(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE.Z), Vector3.new(-halfX - WALL_THICKNESS / 2, wallY, 0) },
		{ Vector3.new(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE.Z), Vector3.new(halfX + WALL_THICKNESS / 2, wallY, 0) },
		{ Vector3.new(FLOOR_SIZE.X + 2 * WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS), Vector3.new(0, wallY, -halfZ - WALL_THICKNESS / 2) },
		{ Vector3.new(FLOOR_SIZE.X + 2 * WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS), Vector3.new(0, wallY, halfZ + WALL_THICKNESS / 2) },
	}
	for _, wall in walls do
		local part = makePart("InvisibleWall", wall[1], ORIGIN + wall[2], FLOOR_COLOR, model)
		part.Transparency = 1
	end

	makeDecal("SpawnZone", Vector3.new(SPAWN_ZONE_SIZE, 0.1, SPAWN_ZONE_SIZE), ORIGIN + Vector3.new(0, 0.05, 0), SPAWN_ZONE_COLOR, model)

	-- Queue pads in a row along the -X edge, centered on the lobby's Z.
	local pads = {}
	local padFolder = Instance.new("Folder")
	padFolder.Name = "QueuePads"
	padFolder.Parent = model
	local firstZ = -(#modes - 1) * PAD_SPACING / 2
	for index, mode in modes do
		local offset = Vector3.new(-halfX + PAD_EDGE_INSET, PAD_SIZE.Y / 2, firstZ + (index - 1) * PAD_SPACING)
		local pad = makePart(mode.id, PAD_SIZE, ORIGIN + offset, PAD_COLORS[(index - 1) % #PAD_COLORS + 1], padFolder)
		pad.Material = Enum.Material.Neon
		local needed = mode.players or mode.minPlayers
		local label = makeBillboard(pad, string.format("%s  0/%d", mode.displayName, needed))
		pads[mode.id] = { part = pad, label = label }
	end

	-- Shooting range lane: 30 wide, 160 long, running along +Z with the firing line at its -Z end.
	local laneCenter = ORIGIN + Vector3.new(RANGE_X, 0.03, 0)
	makeDecal("RangeLane", Vector3.new(RANGE_WIDTH, 0.05, RANGE_LENGTH), laneCenter, RANGE_COLOR, model)
	local firingLine = Vector3.new(laneCenter.X, 0, laneCenter.Z - RANGE_LENGTH / 2)
	makeDecal("FiringLine", Vector3.new(RANGE_WIDTH, 0.1, 1), firingLine + Vector3.new(0, 0.06, 0), FIRING_LINE_COLOR, model)
	makePart(
		"Backstop",
		Vector3.new(RANGE_WIDTH, RANGE_BACKSTOP_HEIGHT, WALL_THICKNESS),
		Vector3.new(laneCenter.X, RANGE_BACKSTOP_HEIGHT / 2, laneCenter.Z + RANGE_LENGTH / 2 + WALL_THICKNESS / 2),
		BACKSTOP_COLOR,
		model
	)

	local dummyPositions = {}
	for index, distance in DUMMY_DISTANCES do
		table.insert(dummyPositions, firingLine + Vector3.new(DUMMY_LANE_OFFSETS[index], 0, distance))
	end

	model.Parent = workspace
	return {
		model = model,
		pads = pads,
		spawnZone = { center = ORIGIN, size = SPAWN_ZONE_SIZE },
		firingLine = firingLine,
		dummyPositions = dummyPositions,
	}
end

return LobbyBuilder
