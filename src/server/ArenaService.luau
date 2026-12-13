-- ArenaService: Builds the Foundry arena from code (floor, walls, lanes, cover, spawn rooms and barriers).
-- Also exposes the arena's spawn points and barrier controls to the other services.
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))

local ArenaService = {}

ArenaService.TEAMS = { "Blue", "Orange" }
ArenaService.BARRIER_GROUP = "Barrier"

local arena = nil

-- open = true lets players walk out of both spawn rooms; open = false blocks the exits.
function ArenaService.setBarriers(open)
	for _, barrier in arena.barriers do
		barrier.CanCollide = not open
	end
end

-- Spawn point CFrame for a team ("Blue" | "Orange") and index (1-5), or nil.
function ArenaService.getTeamSpawn(team, index)
	local list = arena.teamSpawns[team]
	return list and list[index]
end

function ArenaService.getTeamSpawnCount(team)
	local list = arena.teamSpawns[team]
	return if list then #list else 0
end

-- True if position is inside the team's spawn room (where buying is allowed).
function ArenaService.isInSpawnRoom(team, position)
	local room = arena.spawnRooms[team]
	if not room then
		return false
	end
	local offset = room.cframe:PointToObjectSpace(position)
	local half = room.size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

-- Every spawn-room barrier part: both exits of both rooms (excluded from bullet raycasts).
function ArenaService.getBarriers()
	return arena.barriers
end

-- The 5 spawn point CFrames of a team ("Blue" | "Orange"), facing the map center.
function ArenaService.getTeamSpawns(team)
	return arena.teamSpawns[team] or {}
end

-- Every deathmatch spawn point CFrame.
function ArenaService.getDMSpawns()
	return arena.dmSpawns
end

-- Where the TESTING_MODE lobby <-> arena key drops you (inside the Furnace; the exact center is a pillar).
function ArenaService.getCenter()
	return arena.center
end

local LIGHTING = {
	Brightness = 2.5,
	ClockTime = 15,
	GeographicLatitude = 35,
	Ambient = Color3.fromRGB(110, 115, 125),
	OutdoorAmbient = Color3.fromRGB(140, 145, 155),
	EnvironmentDiffuseScale = 0.4,
	EnvironmentSpecularScale = 0.3,
	ShadowSoftness = 0.2,
}
local LIGHTING_EFFECTS = {
	{ "Atmosphere", { Density = 0.25, Offset = 0.1, Color = Color3.fromRGB(200, 210, 225), Haze = 0.5 } },
	{ "BloomEffect", { Intensity = 0.25, Size = 14, Threshold = 1 } },
	{ "ColorCorrectionEffect", { Saturation = 0.1, Contrast = 0.08 } },
	{ "SunRaysEffect", { Intensity = 0.04 } },
}

-- Applies the Foundry lighting (docs/MAP_FOUNDRY.md). Safe to call again: it replaces its own effects.
-- StreamingEnabled cannot be changed by a script, so it is set to false in default.project.json.
function ArenaService.applyLighting()
	for property, value in LIGHTING do
		Lighting[property] = value
	end
	for _, effect in LIGHTING_EFFECTS do
		local existing = Lighting:FindFirstChildOfClass(effect[1])
		if existing then
			existing:Destroy()
		end
		local instance = Instance.new(effect[1])
		for property, value in effect[2] do
			instance[property] = value
		end
		instance.Parent = Lighting
	end
end

function ArenaService.Start()
	if not PhysicsService:IsCollisionGroupRegistered(ArenaService.BARRIER_GROUP) then
		PhysicsService:RegisterCollisionGroup(ArenaService.BARRIER_GROUP)
	end
	arena = ArenaBuilder.build({ showSpawnMarkers = Config.TESTING_MODE })
	ArenaService.setBarriers(true)
	local ok, err = pcall(ArenaService.applyLighting)
	if not ok then
		warn("[ArenaService] lighting failed: " .. tostring(err))
	end
end

return ArenaService
