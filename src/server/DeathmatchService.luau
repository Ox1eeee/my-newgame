-- DeathmatchService: Runs the free-for-all Deathmatch mode: respawns at safe spawns, loadout choice, kill target and
-- time limit. Decides the Deathmatch winner. MatchService runs the intro and the result screen around it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))
local SpawnService = require(script.Parent:WaitForChild("SpawnService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local TestBots = require(script.Parent:WaitForChild("TestBots"))

local DeathmatchService = {}

local TICK = 0.25
local SCORE_INTERVAL = 1

local random = Random.new()

-- Positions of every living match member except `self` (a Player or a bot).
local function enemyPositions(match, self)
	local positions = {}
	for _, player in match.players do
		local state = PlayerState.get(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if player ~= self and state and state.alive and root then
			table.insert(positions, root.Position)
		end
	end
	for _, bot in match.bots do
		if bot ~= self and bot.alive then
			table.insert(positions, bot.model:GetPivot().Position)
		end
	end
	return positions
end

-- Index of the safest DM spawn: the best DM_SAFE_SPAWN_CHOICES by distance to the nearest living enemy, then random.
function DeathmatchService.pickSpawn(match, self)
	local spawns = ArenaService.getDMSpawns()
	local enemies = enemyPositions(match, self)
	if #enemies == 0 then
		return random:NextInteger(1, #spawns)
	end
	local scored = {}
	for index, cframe in spawns do
		local nearest = math.huge
		for _, position in enemies do
			nearest = math.min(nearest, (position - cframe.Position).Magnitude)
		end
		table.insert(scored, { index = index, distance = nearest })
	end
	table.sort(scored, function(a, b)
		return a.distance > b.distance
	end)
	return scored[random:NextInteger(1, math.min(Config.DM_SAFE_SPAWN_CHOICES, #scored))].index
end

-- The player's chosen primary + sidearm (plus the knife) with full ammo and no armor.
function DeathmatchService.applyLoadout(player)
	local state = PlayerState.get(player)
	if not state then
		return
	end
	state.loadout = { primary = state.dmChoice.primary, sidearm = state.dmChoice.sidearm, knife = Weapons.DEFAULT_KNIFE }
	for _, weaponId in state.loadout do
		PlayerState.fillAmmo(player, weaponId)
	end
	PlayerState.setArmor(player, 0)
end

-- Called DM_RESPAWN seconds after a death (SpawnService delay): new loadout, safest spawn, spawn protection.
function DeathmatchService.respawn(match, player)
	DeathmatchService.applyLoadout(player)
	if SpawnService.spawnAtDMSpawn(player, DeathmatchService.pickSpawn(match, player)) then
		DamageService.protect(player, Config.DM_SPAWN_PROTECTION)
	end
end

-- Everyone ranked: whoever reached DM_KILL_TARGET first, then kills, then damage dealt (the time-limit tiebreak).
-- { name, kills, damage, reachedAt }.
function DeathmatchService.ranking(match)
	local rows = {}
	for _, player in match.players do
		local state = PlayerState.get(player)
		if state then
			table.insert(rows, {
				name = player.Name,
				kills = state.kills,
				damage = state.damageDealtThisRound,
				reachedAt = state.reachedTargetAt or math.huge,
			})
		end
	end
	for _, bot in match.bots do
		table.insert(rows, { name = bot.name, kills = bot.kills, damage = 0, reachedAt = math.huge })
	end
	table.sort(rows, function(a, b)
		if a.reachedAt ~= b.reachedAt then
			return a.reachedAt < b.reachedAt
		end
		if a.kills ~= b.kills then
			return a.kills > b.kills
		end
		if a.damage ~= b.damage then
			return a.damage > b.damage
		end
		return a.name < b.name
	end)
	return rows
end

-- TESTING_MODE bots come back DM_RESPAWN seconds after dying, at a safe spawn.
local function respawnBots(match)
	local now = os.clock()
	for _, bot in match.bots do
		if bot.alive then
			bot.respawnAt = nil
		elseif not bot.respawnAt then
			bot.respawnAt = now + Config.DM_RESPAWN
		elseif now >= bot.respawnAt then
			bot.respawnAt = nil
			TestBots.reset(bot, ArenaService.getDMSpawns()[DeathmatchService.pickSpawn(match, bot)])
		end
	end
end

-- The Live part of a Deathmatch: runs until someone reaches DM_KILL_TARGET, DM_TIME_LIMIT ends, or
-- api.shouldEnd() (too few players). api = { sendRound, sendScore, shouldEnd }. Returns the winner's name or nil.
function DeathmatchService.run(match, api)
	ArenaService.setBarriers(true)
	DamageService.setPlayerDamageEnabled(true)
	api.sendRound("Live", Config.DM_TIME_LIMIT)
	local deadline = os.clock() + Config.DM_TIME_LIMIT
	local nextScore = 0
	while os.clock() < deadline and not api.shouldEnd() do
		respawnBots(match)
		if os.clock() >= nextScore then
			api.sendScore()
			nextScore = os.clock() + SCORE_INTERVAL
		end
		local leader = DeathmatchService.ranking(match)[1]
		if leader and leader.kills >= Config.DM_KILL_TARGET then
			break
		end
		task.wait(math.min(TICK, math.max(0, deadline - os.clock())))
	end
	DamageService.setPlayerDamageEnabled(false)
	if #match.players == 0 then
		return nil
	end
	local leader = DeathmatchService.ranking(match)[1]
	print(string.format("[Deathmatch] winner %s (%d kills, %d damage)", leader.name, leader.kills, leader.damage))
	return leader.name
end

return DeathmatchService
