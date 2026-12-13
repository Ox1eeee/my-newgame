-- LobbyService: Builds the lobby area (spawn zone, queue pads, shooting range lane) and applies the lobby rules.
-- In the lobby PvP is off and everyone has a free rifle, pistol and knife with infinite ammo (WeaponService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LobbyBuilder = require(script.Parent:WaitForChild("LobbyBuilder"))

local LobbyService = {}

local lobby = nil
local random = Random.new()

-- A random spawn CFrame inside the 20x20 spawn zone, at character root height, facing the queue pads.
function LobbyService.getRandomSpawn()
	local half = lobby.spawnZone.size / 2
	local center = lobby.spawnZone.center
	local position = center
		+ Vector3.new(random:NextNumber(-half, half), Config.SPAWN_ROOT_HEIGHT, random:NextNumber(-half, half))
	return CFrame.lookAt(position, position - Vector3.xAxis)
end

-- True if a world position is over the lobby floor.
function LobbyService.isInLobby(position)
	local floor = lobby.model:FindFirstChild("Floor")
	local offset = floor.CFrame:PointToObjectSpace(position)
	return math.abs(offset.X) <= floor.Size.X / 2 and math.abs(offset.Z) <= floor.Size.Z / 2
end

-- { [modeId] = { part, label } } for the queue pads (used by QueueService later).
function LobbyService.getPads()
	return lobby.pads
end

-- Where the range dummies go (used by DummyService later).
function LobbyService.getDummyPositions()
	return lobby.dummyPositions
end

function LobbyService.Start()
	lobby = LobbyBuilder.build(Config.Modes)
end

return LobbyService
