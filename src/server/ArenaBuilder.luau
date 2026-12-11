-- ArenaBuilder: builds the "Foundry" map (docs/DESIGN.md section 8) as a Model named "Arena" in Workspace.
-- Only the Blue (negative Z) half is described below; every entry is mirrored (x -> -x, z -> -z) for Orange.
local ArenaBuilder = {}

local MIRROR = CFrame.Angles(0, math.pi, 0) -- 180 degrees around the vertical axis through the map center

local FLOOR_COLOR = Color3.fromRGB(205, 205, 210)
local BLUE_FLOOR_COLOR = Color3.fromRGB(196, 214, 236) -- light grey tinted light blue
local ORANGE_FLOOR_COLOR = Color3.fromRGB(240, 216, 194) -- light grey tinted light orange
local WALL_COLOR = Color3.fromRGB(80, 82, 90)
local COVER_COLOR = Color3.fromRGB(150, 152, 160)
local PLATFORM_COLOR = Color3.fromRGB(120, 124, 135)
local BLUE_COLOR = Color3.fromRGB(60, 130, 255)
local ORANGE_COLOR = Color3.fromRGB(255, 140, 40)
local DM_MARKER_COLOR = Color3.fromRGB(255, 255, 120)

local MARKER_SIZE = Vector3.new(3, 0.2, 3)

local RAMP_RISE = 4
local RAMP_RUN = 12
local RAMP_THICKNESS = 1
local RAMP_ANGLE = math.atan2(RAMP_RISE, RAMP_RUN)
local RAMP_LENGTH = math.sqrt(RAMP_RISE ^ 2 + RAMP_RUN ^ 2)

-- Ramp from the Blue platform's center-facing edge (z = -47, y = 4) down to the floor (z = -35, y = 0).
local function rampCFrame(x)
	return CFrame.new(x, RAMP_RISE / 2, -47 + RAMP_RUN / 2)
		* CFrame.Angles(RAMP_ANGLE, 0, 0)
		* CFrame.new(0, -RAMP_THICKNESS / 2, 0)
end

-- The Blue half of the map. team = "Blue" marks pieces whose mirror is Orange's (used for colors).
-- selfMirrored = true marks pieces that sit on the center point and must not be copied.
local HALF_MAP = {
	-- Floor (top at y = 0, 2 thick): X -70..70, Z -100..0
	{ name = "Floor", size = Vector3.new(140, 2, 100), cframe = CFrame.new(0, -1, -50), color = BLUE_FLOOR_COLOR, mirrorColor = ORANGE_FLOOR_COLOR },

	-- Outer walls: 28 high, 4 thick, just outside the X -70..70 / Z -100..100 bounds.
	{ name = "OuterWall", size = Vector3.new(4, 28, 104), cframe = CFrame.new(-72, 14, -52), color = WALL_COLOR },
	{ name = "OuterWall", size = Vector3.new(4, 28, 104), cframe = CFrame.new(72, 14, -52), color = WALL_COLOR },
	{ name = "OuterWall", size = Vector3.new(148, 28, 4), cframe = CFrame.new(0, 14, -102), color = WALL_COLOR },

	-- Blue spawn room: X -25..25, Z -100..-82, 20-wide exit (X -10..10) in the front wall at Z = -82.
	{ name = "SpawnRoomWall", size = Vector3.new(2, 28, 18), cframe = CFrame.new(-25, 14, -91), color = WALL_COLOR },
	{ name = "SpawnRoomWall", size = Vector3.new(2, 28, 18), cframe = CFrame.new(25, 14, -91), color = WALL_COLOR },
	{ name = "SpawnRoomWall", size = Vector3.new(15, 28, 2), cframe = CFrame.new(-17.5, 14, -82), color = WALL_COLOR },
	{ name = "SpawnRoomWall", size = Vector3.new(15, 28, 2), cframe = CFrame.new(17.5, 14, -82), color = WALL_COLOR },

	-- Lane dividers at X = +-23.5 from |Z| 10 to 60 (3 thick, 14 high).
	{ name = "DividerWall", size = Vector3.new(3, 14, 50), cframe = CFrame.new(-23.5, 7, -35), color = WALL_COLOR },
	{ name = "DividerWall", size = Vector3.new(3, 14, 50), cframe = CFrame.new(23.5, 7, -35), color = WALL_COLOR },

	-- Middle lane crates 6x6x6. (10,3,0) mirrors to (-10,3,0).
	{ name = "Crate", size = Vector3.new(6, 6, 6), cframe = CFrame.new(0, 3, -30), color = COVER_COLOR },
	{ name = "Crate", size = Vector3.new(6, 6, 6), cframe = CFrame.new(10, 3, 0), color = COVER_COLOR },

	-- Side lane walls 10x6x2. (-55,3,0) mirrors to (55,3,0).
	{ name = "LaneWall", size = Vector3.new(10, 6, 2), cframe = CFrame.new(-50, 3, -25), color = COVER_COLOR },
	{ name = "LaneWall", size = Vector3.new(10, 6, 2), cframe = CFrame.new(50, 3, -25), color = COVER_COLOR },
	{ name = "LaneWall", size = Vector3.new(10, 6, 2), cframe = CFrame.new(-55, 3, 0), color = COVER_COLOR },

	-- Raised platforms 20x4x16 with a 12-wide ramp running toward the map center.
	{ name = "Platform", size = Vector3.new(20, 4, 16), cframe = CFrame.new(-55, 2, -55), color = PLATFORM_COLOR },
	{ name = "Platform", size = Vector3.new(20, 4, 16), cframe = CFrame.new(55, 2, -55), color = PLATFORM_COLOR },
	{ name = "Ramp", size = Vector3.new(12, RAMP_THICKNESS, RAMP_LENGTH), cframe = rampCFrame(-55), color = PLATFORM_COLOR },
	{ name = "Ramp", size = Vector3.new(12, RAMP_THICKNESS, RAMP_LENGTH), cframe = rampCFrame(55), color = PLATFORM_COLOR },
}

-- Inside of the Blue spawn room (between its walls), where buying is allowed. Orange's is the mirror.
local HALF_SPAWN_ROOM = { cframe = CFrame.new(0, 14, -91), size = Vector3.new(48, 28, 18) }

-- Invisible barrier in the Blue spawn-room exit (20 x 28 x 1).
local HALF_BARRIER = { size = Vector3.new(20, 28, 1), cframe = CFrame.new(0, 14, -82) }

-- Blue team spawn points (Z = -91), facing the map center. Orange's are the mirrors.
local HALF_TEAM_SPAWNS = { -16, -8, 0, 8, 16 }
local TEAM_SPAWN_Z = -91

-- Deathmatch spawn points on the Blue half plus the center point (which is its own mirror).
local HALF_DM_SPAWNS = {
	{ position = Vector3.new(-55, 3, -70) },
	{ position = Vector3.new(0, 3, -62) },
	{ position = Vector3.new(55, 3, -70) },
	{ position = Vector3.new(-45, 3, -35) },
	{ position = Vector3.new(45, 3, -35) },
	{ position = Vector3.new(0, 3, 0), selfMirrored = true },
}

local function makePart(name, size, cframe, color, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.Parent = parent
	return part
end

local function makeMarker(name, position, color, parent)
	local marker = makePart(name, MARKER_SIZE, CFrame.new(position.X, MARKER_SIZE.Y / 2, position.Z), color, parent)
	marker.Material = Enum.Material.Neon
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	return marker
end

-- Builds the arena and returns:
-- { model, barriers = { Blue = Part, Orange = Part }, teamSpawns = { Blue = {CFrame}, Orange = {CFrame} },
--   spawnRooms = { Blue = { cframe, size }, Orange = { cframe, size } }, dmSpawns = {CFrame}, center = CFrame }
-- options.showSpawnMarkers adds small neon pads on every spawn point (TESTING_MODE).
function ArenaBuilder.build(options)
	local model = Instance.new("Model")
	model.Name = "Arena"

	for _, piece in HALF_MAP do
		makePart(piece.name, piece.size, piece.cframe, piece.color, model)
		if not piece.selfMirrored then
			makePart(piece.name, piece.size, MIRROR * piece.cframe, piece.mirrorColor or piece.color, model)
		end
	end

	local barriers = {}
	for team, cframe in { Blue = HALF_BARRIER.cframe, Orange = MIRROR * HALF_BARRIER.cframe } do
		local barrier = makePart("Barrier" .. team, HALF_BARRIER.size, cframe, WALL_COLOR, model)
		barrier.Transparency = 1
		barrier.CanQuery = false
		barrier.CanTouch = false
		barrier.CollisionGroup = "Barrier"
		barriers[team] = barrier
	end

	local teamSpawns = { Blue = {}, Orange = {} }
	for _, x in HALF_TEAM_SPAWNS do
		local position = Vector3.new(x, 3, TEAM_SPAWN_Z)
		local blue = CFrame.lookAt(position, Vector3.new(x, 3, 0))
		table.insert(teamSpawns.Blue, blue)
		table.insert(teamSpawns.Orange, MIRROR * blue)
	end

	local dmSpawns = {}
	for _, spawn in HALF_DM_SPAWNS do
		local cframe = CFrame.lookAt(spawn.position, Vector3.new(0, spawn.position.Y, 0.001))
		table.insert(dmSpawns, cframe)
		if not spawn.selfMirrored then
			table.insert(dmSpawns, MIRROR * cframe)
		end
	end

	if options and options.showSpawnMarkers then
		local markers = Instance.new("Folder")
		markers.Name = "SpawnMarkers"
		for team, list in teamSpawns do
			for index, cframe in list do
				makeMarker(team .. "Spawn" .. index, cframe.Position, if team == "Blue" then BLUE_COLOR else ORANGE_COLOR, markers)
			end
		end
		for index, cframe in dmSpawns do
			makeMarker("DMSpawn" .. index, cframe.Position, DM_MARKER_COLOR, markers)
		end
		markers.Parent = model
	end

	model.Parent = workspace
	return {
		model = model,
		barriers = barriers,
		teamSpawns = teamSpawns,
		spawnRooms = {
			Blue = HALF_SPAWN_ROOM,
			Orange = { cframe = MIRROR * HALF_SPAWN_ROOM.cframe, size = HALF_SPAWN_ROOM.size },
		},
		dmSpawns = dmSpawns,
		center = CFrame.new(0, 3, 0),
	}
end

return ArenaBuilder
