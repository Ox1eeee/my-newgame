-- SpawnService: Loads characters by hand (CharacterAutoLoads is off) and places them at lobby, team or deathmatch spawns.
-- Outside a match, a player who dies respawns in the lobby after LOBBY_RESPAWN_DELAY.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))

local SpawnService = {}

SpawnService.PLAYER_GROUP = "Players"

local lastDebugTeleport = {}
local matchRespawn = nil -- set by MatchService: matchRespawn(player) puts a match player back at their spawn

local function setCollisionGroup(instance)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = SpawnService.PLAYER_GROUP
	end
end

local function onCharacterAdded(player, character)
	for _, descendant in character:GetDescendants() do
		setCollisionGroup(descendant)
	end
	character.DescendantAdded:Connect(setCollisionGroup)

	local humanoid = character:WaitForChild("Humanoid")
	local state = PlayerState.get(player)
	-- In a match Roblox's name tags are off; teammates get a nameplate from the client (HudController).
	humanoid.DisplayDistanceType = if state and state.inMatch
		then Enum.HumanoidDisplayDistanceType.None
		else Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.WalkSpeed = Config.WALK_SPEED
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Config.JUMP_HEIGHT
	humanoid.HealthChanged:Connect(function()
		PlayerState.sendState(player)
	end)
	PlayerState.sendState(player)
	humanoid.Died:Connect(function()
		local diedState = PlayerState.get(player)
		local inMatch = diedState ~= nil and diedState.inMatch and matchRespawn ~= nil
		task.delay(if inMatch then Config.DM_RESPAWN else Config.LOBBY_RESPAWN_DELAY, function()
			if player.Parent ~= Players or player.Character ~= character then
				return
			end
			local nowState = PlayerState.get(player)
			if nowState and nowState.inMatch and matchRespawn then
				matchRespawn(player)
			else
				SpawnService.spawnInLobby(player)
			end
		end)
	end)
end

-- Loads a fresh character for the player and places it at cframe.
local function loadAt(player, cframe)
	player:LoadCharacter()
	local character = player.Character
	if character then
		character:PivotTo(cframe)
	end
end

-- Loads a fresh character at any CFrame (e.g. on a queue pad for "Queue again").
function SpawnService.spawnAt(player, cframe)
	loadAt(player, cframe)
end

function SpawnService.spawnInLobby(player)
	loadAt(player, LobbyService.getRandomSpawn())
end

-- team is "Blue" or "Orange"; index is 1-5. Returns false if that spawn point does not exist.
function SpawnService.spawnAtTeamSpawn(player, team, index)
	local cframe = ArenaService.getTeamSpawn(team, index)
	if not cframe then
		return false
	end
	loadAt(player, cframe)
	return true
end

-- index into ArenaService.getDMSpawns(). Returns false if that spawn point does not exist.
function SpawnService.spawnAtDMSpawn(player, index)
	local cframe = ArenaService.getDMSpawns()[index]
	if not cframe then
		return false
	end
	loadAt(player, cframe)
	return true
end

-- MatchService registers how dead match players respawn (Deathmatch only; team modes wait for the next round).
function SpawnService.setMatchRespawnHandler(handler)
	matchRespawn = handler
end

-- TESTING_MODE only: move the current character between the lobby and the arena center.
local function onDebugTeleport(player)
	if not Config.TESTING_MODE then
		return
	end
	local now = os.clock()
	if lastDebugTeleport[player] and now - lastDebugTeleport[player] < 1 / Config.MAX_OTHER_REQUESTS_PER_SECOND then
		return
	end
	lastDebugTeleport[player] = now
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	if LobbyService.isInLobby(root.Position) then
		character:PivotTo(ArenaService.getCenter())
	else
		character:PivotTo(LobbyService.getRandomSpawn())
	end
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	SpawnService.spawnInLobby(player)
end

function SpawnService.Start()
	if not PhysicsService:IsCollisionGroupRegistered(SpawnService.PLAYER_GROUP) then
		PhysicsService:RegisterCollisionGroup(SpawnService.PLAYER_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(SpawnService.PLAYER_GROUP, SpawnService.PLAYER_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(ArenaService.BARRIER_GROUP, SpawnService.PLAYER_GROUP, true)

	Remotes.get("DebugTeleport").OnServerEvent:Connect(onDebugTeleport)
	Players.PlayerRemoving:Connect(function(player)
		lastDebugTeleport[player] = nil
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return SpawnService
