-- FoundryMap: the "Foundry" map from docs/MAP_FOUNDRY.md as data. ArenaBuilder builds the arena from it.
-- Floor top is Y = 0, bounds X -70..70, Z -100..100, Blue at -Z. Only the Blue half is listed in BlueHalf;
-- ArenaBuilder creates the Orange twin of every BlueHalf entry by a 180 degree turn about the world origin.
-- Outer and Center are already symmetric and have no twins.
local FoundryMap = {}

local rgb = Color3.fromRGB

FoundryMap.ORANGE_TINT = rgb(240, 140, 50) -- teamTint parts on the Orange half
FoundryMap.HAZARD_COLORS = { rgb(255, 200, 40), rgb(30, 30, 30) }

-- The brief asks for CorrugatedMetal containers; Roblox may not have that material, so fall back to Metal
-- instead of erroring at startup.
local function materialOr(name, fallback)
	local ok, material = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	return if ok and material then material else fallback
end
local CONTAINER_MATERIAL = materialOr("CorrugatedMetal", Enum.Material.Metal)

-- style = { material, color }. decor = no collision, no queries.
local STYLES = {
	Floor = { Enum.Material.Concrete, rgb(138, 140, 146) },
	Wall = { Enum.Material.Concrete, rgb(92, 98, 110) },
	OuterWall = { Enum.Material.Concrete, rgb(74, 78, 88) },
	Crate = { Enum.Material.WoodPlanks, rgb(176, 128, 78) },
	LowWall = { Enum.Material.Concrete, rgb(120, 124, 134) },
	Pipe = { Enum.Material.Metal, rgb(186, 110, 60) },
	Platform = { Enum.Material.DiamondPlate, rgb(110, 116, 126) },
	Silo = { Enum.Material.Metal, rgb(160, 166, 176) },
	FurnaceWall = { Enum.Material.Brick, rgb(150, 76, 58) },
	DarkMetal = { Enum.Material.Metal, rgb(60, 62, 70) }, -- furnace roof, spawn room roofs
	Barrel = { Enum.Material.Metal, rgb(190, 60, 50) },
	ContainerRed = { CONTAINER_MATERIAL, rgb(196, 84, 66) },
	ContainerTeal = { CONTAINER_MATERIAL, rgb(74, 140, 150) },
	FurnaceFloor = { Enum.Material.Slate, rgb(66, 56, 52) },
	Glow = { Enum.Material.Neon, rgb(255, 140, 40) },
	TeamFloor = { Enum.Material.SmoothPlastic, nil }, -- teamTint
	TeamTrim = { Enum.Material.Neon, nil }, -- teamTint
	Invisible = { Enum.Material.SmoothPlastic, rgb(92, 98, 110) },
}
FoundryMap.Styles = STYLES

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

-- Block: name, size, position, style. flags: decor, teamTint, invisible, barrier, sign, light.
local function block(name, size, position, style, flags)
	local entry = flags or {}
	entry.kind, entry.name, entry.size, entry.position, entry.style = "block", name, size, position, style
	return entry
end

-- Cylinder: axis "Y" (standing) or "Z" (along Z).
local function cyl(name, axis, diameter, length, position, style, flags)
	local entry = flags or {}
	entry.kind, entry.name, entry.axis, entry.diameter, entry.length = "cyl", name, axis, diameter, length
	entry.position, entry.style = position, style
	return entry
end

-- Ramp: its top surface runs from bottom to top.
local function ramp(name, bottom, top, width, style)
	return { kind = "ramp", name = name, bottom = bottom, top = top, width = width, style = style }
end

local function crate(name, position)
	return block(name, v(6, 6, 6), position, "Crate")
end

local function barrel(name, position)
	return cyl(name, "Y", 2.4, 3.6, position, "Barrel")
end

local DECOR = { decor = true }

FoundryMap.Outer = {
	block("Floor", v(140, 2, 200), v(0, -1, 0), "Floor"),
	block("OuterWall_N", v(148, 30, 4), v(0, 15, -102), "OuterWall"),
	block("OuterWall_S", v(148, 30, 4), v(0, 15, 102), "OuterWall"),
	block("OuterWall_W", v(4, 30, 204), v(-72, 15, 0), "OuterWall"),
	block("OuterWall_E", v(4, 30, 204), v(72, 15, 0), "OuterWall"),
	block("Ceiling", v(148, 1, 204), v(0, 40, 0), "Invisible", { invisible = true }),
}

FoundryMap.BlueHalf = {
	-- Spawn room (inside X -26..26, Z -100..-80). Exits are X -22..-10 and X 10..22.
	block("BlueSpawn_WallW", v(2, 14, 20), v(-26, 7, -90), "Wall"),
	block("BlueSpawn_WallE", v(2, 14, 20), v(26, 7, -90), "Wall"),
	block("BlueSpawn_FrontFarW", v(4, 14, 2), v(-24, 7, -80), "Wall"),
	block("BlueSpawn_FrontMid", v(20, 14, 2), v(0, 7, -80), "Wall", { sign = { face = Enum.NormalId.Back, team = true } }),
	block("BlueSpawn_FrontFarE", v(4, 14, 2), v(24, 7, -80), "Wall"),
	block("BlueSpawn_Roof", v(52, 1, 20), v(0, 14.5, -90), "DarkMetal"),
	block("Barrier_Blue_W", v(12, 14, 2), v(-16, 7, -80), "Invisible", { invisible = true, barrier = true }),
	block("Barrier_Blue_E", v(12, 14, 2), v(16, 7, -80), "Invisible", { invisible = true, barrier = true }),
	block("BlueSpawn_FloorTint", v(48, 0.2, 20), v(0, 0.1, -90), "TeamFloor", { decor = true, teamTint = true }),
	block("BlueSpawn_Trim", v(48, 0.6, 0.6), v(0, 11, -99.7), "TeamTrim", { decor = true, teamTint = true }),

	-- Courtyard (Z -80..-56)
	crate("Crate_C1", v(-32, 3, -70)),
	crate("Crate_C1b", v(-32, 9, -70)),
	crate("Crate_C2", v(32, 3, -70)),
	block("LowWall_Mid", v(14, 3.2, 2), v(0, 1.6, -66), "LowWall"),
	block("LowWall_W", v(2, 3.2, 12), v(-54, 1.6, -66), "LowWall"),
	block("LowWall_E", v(2, 3.2, 12), v(54, 1.6, -66), "LowWall"),
	block("Container_W", v(16, 7, 7), v(-60, 3.5, -76), "ContainerRed"),
	block("Container_E", v(16, 7, 7), v(60, 3.5, -76), "ContainerTeal"),
	barrel("Barrel_1", v(-8, 1.8, -72)),
	barrel("Barrel_2", v(10, 1.8, -74)),

	-- Mid Plaza (X -38..38, Z -56..-22)
	block("TallStack_M1", v(6, 12, 6), v(-14, 6, -44), "Crate"),
	block("TallStack_M2", v(6, 12, 6), v(24, 6, -42), "Crate"),
	block("LowWall_M1", v(10, 3.2, 2), v(6, 1.6, -50), "LowWall"),
	block("LowWall_M2", v(2, 3.2, 10), v(-24, 1.6, -52), "LowWall"),
	crate("Crate_M3", v(0, 3, -34)),
	crate("Crate_M4", v(-26, 3, -30)),
	barrel("Barrel_3", v(-30, 1.8, -40)),
	barrel("Barrel_4", v(22, 1.8, -24)),

	-- PIPES lane (west, X -70..-40, Z -56..-22). Gate opening at Z -44..-36.
	block("WestWall_A", v(2, 14, 12), v(-40, 7, -50), "Wall"),
	block("WestWall_B", v(2, 14, 14), v(-40, 7, -29), "Wall"),
	crate("Crate_WL1", v(-58, 3, -34)),
	crate("Crate_WL2", v(-48, 3, -50)),
	block("LowWall_WL", v(8, 3.2, 2), v(-52, 1.6, -26), "LowWall"),
	barrel("Barrel_5", v(-64, 1.8, -44)),
	cyl("Pipe_W1", "Z", 3, 34, v(-67.5, 9, -39), "Pipe", table.clone(DECOR)),
	cyl("Pipe_W2", "Z", 2, 34, v(-64, 12, -39), "Pipe", table.clone(DECOR)),

	-- DOCKS lane (east, X 40..70, Z -56..-22). Gate opening at Z -38..-30.
	block("EastWall_A", v(2, 14, 18), v(40, 7, -47), "Wall"),
	block("EastWall_B", v(2, 14, 8), v(40, 7, -26), "Wall"),
	block("Platform_E", v(16, 4, 16), v(58, 2, -46), "Platform"),
	ramp("Ramp_E", v(58, 0, -28), v(58, 4, -38), 8, "Platform"),
	block("PlatformCover_1", v(10, 3.2, 2), v(58, 5.6, -52), "LowWall"),
	block("PlatformCover_2", v(2, 3.2, 12), v(51, 5.6, -46), "LowWall"),
	crate("Crate_EL2", v(47, 3, -28)),
	crate("Crate_EL3", v(66, 3, -22)),
	barrel("Barrel_6", v(64, 1.8, -34)),
	cyl("Pipe_E1", "Z", 3, 34, v(67.5, 9, -39), "Pipe", table.clone(DECOR)),

	-- Courts (Z -22..-3)
	crate("Crate_SC1", v(-56, 3, -12)),
	crate("Crate_SC2", v(-62, 3, -6)),
	cyl("Silo_W", "Y", 10, 16, v(-32, 8, -17), "Silo"),
	block("LowWall_CW", v(2, 3.2, 12), v(-44, 1.6, -8), "LowWall"),
	block("Container_CC", v(16, 7, 7), v(50, 3.5, -9), "ContainerTeal"),
	crate("Crate_CC2", v(36, 3, -14)),
	block("LowWall_CE", v(2, 3.2, 12), v(30, 1.6, -6), "LowWall"),
}

-- The Furnace: footprint X -20..20, Z -16..16. Doorways at X -14..-8 and X 8..14 (north and south faces)
-- and Z -4..4 (east and west faces).
FoundryMap.Center = {
	block("F_Front_W", v(6, 14, 2), v(-17, 7, -16), "FurnaceWall"),
	block("F_Front_M", v(16, 14, 2), v(0, 7, -16), "FurnaceWall", { sign = { face = Enum.NormalId.Front, text = "FURNACE" } }),
	block("F_Front_E", v(6, 14, 2), v(17, 7, -16), "FurnaceWall"),
	block("F_Back_W", v(6, 14, 2), v(-17, 7, 16), "FurnaceWall"),
	block("F_Back_M", v(16, 14, 2), v(0, 7, 16), "FurnaceWall", { sign = { face = Enum.NormalId.Back, text = "FURNACE" } }),
	block("F_Back_E", v(6, 14, 2), v(17, 7, 16), "FurnaceWall"),
	block("F_Side_W1", v(2, 14, 12), v(-20, 7, -10), "FurnaceWall"),
	block("F_Side_W2", v(2, 14, 12), v(-20, 7, 10), "FurnaceWall"),
	block("F_Side_E1", v(2, 14, 12), v(20, 7, -10), "FurnaceWall"),
	block("F_Side_E2", v(2, 14, 12), v(20, 7, 10), "FurnaceWall"),
	block("F_Roof", v(42, 1, 34), v(0, 14.5, 0), "DarkMetal"),
	block("F_Pillar", v(6, 14, 6), v(0, 7, 0), "FurnaceWall"),
	block("F_Cover1", v(10, 3.2, 2), v(-9, 1.6, -7), "LowWall"),
	block("F_Cover2", v(10, 3.2, 2), v(9, 1.6, 7), "LowWall"),
	block("F_Floor", v(36, 0.2, 28), v(0, 0.1, 0), "FurnaceFloor", table.clone(DECOR)),
	block("F_Glow1", v(36, 0.4, 0.4), v(0, 13.5, -8), "Glow", { decor = true, light = true }),
	block("F_Glow2", v(36, 0.4, 0.4), v(0, 13.5, 8), "Glow", { decor = true, light = true }),
}
FoundryMap.GLOW_LIGHT = { color = rgb(255, 150, 60), range = 30, brightness = 2 }

-- Hazard stripes across each Blue exit: HAZARD_COUNT blocks per exit starting at these X centers, 2 apart.
FoundryMap.Hazards = { size = v(2, 0.1, 2), y = 0.05, z = -77, count = 6, exits = { W = -21, E = 11 } }

-- Floor labels (Blue half; twinned). A SurfaceGui on the top face of a thin transparent part.
FoundryMap.LABEL_SIZE = v(12, 0.1, 6)
FoundryMap.Labels = {
	{ text = "PIPES", position = v(-55, 0.15, -40) },
	{ text = "DOCKS", position = v(55, 0.15, -58) },
	{ text = "MID", position = v(0, 0.15, -40) },
	{ text = "SILO COURT", position = v(-50, 0.15, -16) },
	{ text = "CONTAINER COURT", position = v(45, 0.15, -17) },
	{ text = "DOCK PLATFORM", position = v(58, 4.15, -46) },
}

-- Spawn points (Blue half; twinned). Team spawns face +Z, toward the map center.
FoundryMap.SPAWN_PAD_SIZE = v(4, 0.2, 4)
FoundryMap.TeamSpawns = { v(-16, 3.2, -91), v(-8, 3.2, -91), v(0, 3.2, -91), v(8, 3.2, -91), v(16, 3.2, -91) }
FoundryMap.DMSpawns = {
	v(-58, 3.2, -62),
	v(56, 3.2, -62),
	v(-20, 3.2, -52),
	v(22, 3.2, -46),
	v(-52, 3.2, -42),
	v(-46, 3.2, -17),
}

-- Inside of the Blue spawn room, where buying is allowed (the Orange one is the twin).
FoundryMap.BlueSpawnRoom = { cframe = CFrame.new(0, 7, -90), size = v(50, 14, 20) }

-- Where the TESTING_MODE lobby <-> arena key drops you: inside the Furnace, next to the center pillar.
FoundryMap.DebugDrop = CFrame.new(0, 3.2, -11)

return FoundryMap
