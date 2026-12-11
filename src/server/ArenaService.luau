-- ArenaService: Builds the Foundry arena from code (floor, walls, lanes, cover, spawn rooms and barriers).
-- Also exposes the arena's spawn points and barrier controls to the other services.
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

-- Both spawn-room barrier parts (excluded from bullet raycasts).
function ArenaService.getBarriers()
	return { arena.barriers.Blue, arena.barriers.Orange }
end

-- Every deathmatch spawn point CFrame.
function ArenaService.getDMSpawns()
	return arena.dmSpawns
end

function ArenaService.getCenter()
	return arena.center
end

function ArenaService.Start()
	if not PhysicsService:IsCollisionGroupRegistered(ArenaService.BARRIER_GROUP) then
		PhysicsService:RegisterCollisionGroup(ArenaService.BARRIER_GROUP)
	end
	arena = ArenaBuilder.build({ showSpawnMarkers = Config.TESTING_MODE })
	ArenaService.setBarriers(true)
end

return ArenaService
