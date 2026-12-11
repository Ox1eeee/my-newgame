-- RoundService: Runs the round loop for team modes: Setup, BuyPhase, Live and RoundEnd, until a team has
-- ROUNDS_TO_WIN wins or MAX_ROUNDS were played. Decides round winners (with the tiebreak) and sends spectate targets.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local TestBots = require(script.Parent:WaitForChild("TestBots"))

local RoundService = {}

local TEAMS = ArenaService.TEAMS
local TICK = 0.25 -- seconds between win-condition checks
local SCORE_INTERVAL = 1 -- seconds between ScoreUpdates

local random = Random.new()
local currentPhase = nil -- "Setup" | "BuyPhase" | "Live" | "RoundEnd" while a team match runs, else nil

-- The current round phase (BuyService only sells during "BuyPhase").
function RoundService.getPhase()
	return currentPhase
end

local function otherTeam(team)
	return if team == "Blue" then "Orange" else "Blue"
end

-- Per team: members (players + bots), alive count, total health of the living, damage dealt this round.
local function teamStats(match, team)
	local stats = { members = 0, alive = 0, health = 0, damage = 0 }
	for _, player in match.players do
		local state = PlayerState.get(player)
		if state and state.team == team then
			stats.members += 1
			stats.damage += state.damageDealtThisRound
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if state.alive and humanoid and humanoid.Health > 0 then
				stats.alive += 1
				stats.health += humanoid.Health
			end
		end
	end
	for _, bot in match.bots do
		if bot.team == team then
			stats.members += 1
			if bot.alive then
				stats.alive += 1
				stats.health += bot.health
			end
		end
	end
	return stats
end

-- A team with no members left loses the match: returns the other team, or nil.
local function forfeitWinner(match)
	for _, team in TEAMS do
		if teamStats(match, team).members == 0 then
			return otherTeam(team)
		end
	end
	return nil
end

-- Round winner when time runs out or both teams are wiped together: more alive, more total health, more damage
-- dealt this round, then random.
local function tiebreak(match)
	local blue, orange = teamStats(match, "Blue"), teamStats(match, "Orange")
	for _, key in { "alive", "health", "damage" } do
		if blue[key] ~= orange[key] then
			return if blue[key] > orange[key] then "Blue" else "Orange", key
		end
	end
	return TEAMS[random:NextInteger(1, 2)], "random"
end

-- Dead players spectate living teammates. Sends SpectateTarget { targets = { { name, model } } } on change,
-- and nil once the player is alive again.
local function updateSpectate(match)
	for _, player in match.players do
		local state = PlayerState.get(player)
		if state and player.Parent == Players then
			local data, key = nil, nil
			if not state.alive then
				data, key = { targets = {} }, ""
				for _, mate in match.players do
					local mateState = PlayerState.get(mate)
					if mate ~= player and mateState and mateState.alive and mateState.team == state.team and mate.Character then
						table.insert(data.targets, { name = mate.Name, model = mate.Character })
						key ..= mate.Name .. ";"
					end
				end
				for _, bot in match.bots do
					if bot.alive and bot.team == state.team then
						table.insert(data.targets, { name = bot.name, model = bot.model })
						key ..= bot.name .. ";"
					end
				end
			end
			if match.spectateKeys[player] ~= key then
				match.spectateKeys[player] = key
				Remotes.get("SpectateTarget"):FireClient(player, data)
			end
		end
	end
end

-- Waits up to `duration` seconds; returns early when stop() returns true.
local function waitPhase(match, api, duration, stop)
	local deadline = os.clock() + duration
	local nextScore = 0
	while os.clock() < deadline do
		updateSpectate(match)
		if stop and stop() then
			return
		end
		if os.clock() >= nextScore then
			api.sendScore()
			nextScore = os.clock() + SCORE_INTERVAL
		end
		task.wait(math.min(TICK, math.max(0, deadline - os.clock()))) -- end on time, so damage stops at 0:00
	end
end

-- Setup: everyone back at their team spawn with full health. The dead lose their weapons and armor (Pistol + Knife);
-- survivors keep both. Ammo is refilled for the weapons each player now has.
local function setup(match, api, roundNumber)
	ArenaService.setBarriers(false)
	DamageService.setPlayerDamageEnabled(false)
	for _, player in table.clone(match.players) do
		local state = PlayerState.get(player)
		if state and player.Parent == Players then
			local alive = state.alive
			if not alive then
				state.loadout = table.clone(Config.MATCH_LOADOUT)
				PlayerState.setArmor(player, 0)
			end
			for _, weaponId in state.loadout do
				PlayerState.fillAmmo(player, weaponId)
			end
			state.damageDealtThisRound = 0
			-- Round 1 starts straight after the intro, where everyone was just spawned.
			if roundNumber > 1 or not alive then
				api.spawnPlayer(player)
			end
		end
	end
	for _, bot in match.bots do
		TestBots.reset(bot)
	end
	updateSpectate(match)
end

-- Round income at RoundEnd: ROUND_WIN_REWARD for the winners; ROUND_LOSS_REWARD plus the loss streak bonus for the
-- losers (LOSS_STREAK_BONUS for each consecutive loss after the first, capped at LOSS_STREAK_BONUS_CAP).
-- PlayerState caps credits at MAX_CREDITS.
local function payIncome(match, winner)
	for _, team in TEAMS do
		local won = team == winner
		match.lossStreak[team] = if won then 0 else match.lossStreak[team] + 1
		local bonus = if won then 0 else math.min(Config.LOSS_STREAK_BONUS * (match.lossStreak[team] - 1), Config.LOSS_STREAK_BONUS_CAP)
		local amount = if won then Config.ROUND_WIN_REWARD else Config.ROUND_LOSS_REWARD + bonus
		for _, player in match.players do
			local state = PlayerState.get(player)
			if state and state.team == team then
				PlayerState.set(player, "credits", state.credits + amount)
				print(string.format("[Round] income: %s (%s) +%d -> %d", player.Name, team, amount, state.credits))
			end
		end
	end
end

-- Plays the rounds of a team match. api = { sendRound(phase, duration, extra), sendScore(), spawnPlayer(player) }.
-- Returns the winning team, or nil if no real players are left.
function RoundService.run(match, api)
	match.score = match.score or { Blue = 0, Orange = 0 }
	match.lossStreak = { Blue = 0, Orange = 0 }
	match.spectateKeys = {}
	local function over()
		return #match.players == 0 or forfeitWinner(match) ~= nil
	end

	for roundNumber = 1, Config.MAX_ROUNDS do
		match.round = roundNumber
		currentPhase = "Setup"
		setup(match, api, roundNumber)
		if over() then
			break
		end

		-- BuyPhase: barriers closed, no shooting or damage; BuyService sells in spawn rooms.
		currentPhase = "BuyPhase"
		api.sendRound("BuyPhase", Config.BUY_PHASE)
		waitPhase(match, api, Config.BUY_PHASE, over)
		if over() then
			break
		end

		-- Live: barriers open, damage on, one life.
		currentPhase = "Live"
		ArenaService.setBarriers(true)
		DamageService.setPlayerDamageEnabled(true)
		api.sendRound("Live", Config.ROUND_LIVE)
		waitPhase(match, api, Config.ROUND_LIVE, function()
			return over() or teamStats(match, "Blue").alive == 0 or teamStats(match, "Orange").alive == 0
		end)
		DamageService.setPlayerDamageEnabled(false)
		if over() then
			break
		end

		local blueAlive, orangeAlive = teamStats(match, "Blue").alive, teamStats(match, "Orange").alive
		local winner, reason
		if blueAlive == 0 and orangeAlive > 0 then
			winner, reason = "Orange", "elimination"
		elseif orangeAlive == 0 and blueAlive > 0 then
			winner, reason = "Blue", "elimination"
		else
			winner, reason = tiebreak(match)
		end
		match.score[winner] += 1
		print(string.format("[Round] round %d won by %s (%s), score %d:%d", roundNumber, winner, reason, match.score.Blue, match.score.Orange))

		-- RoundEnd: banner with the winner and the score.
		currentPhase = "RoundEnd"
		api.sendRound("RoundEnd", Config.ROUND_END, { winner = winner, blue = match.score.Blue, orange = match.score.Orange })
		payIncome(match, winner)
		waitPhase(match, api, Config.ROUND_END, over)
		if match.score[winner] >= Config.ROUNDS_TO_WIN or over() then
			break
		end
	end

	currentPhase = nil
	if #match.players == 0 then
		return nil
	end
	for _, team in TEAMS do
		if match.score[team] >= Config.ROUNDS_TO_WIN then
			return team -- already clinched; a later forfeit doesn't take it away
		end
	end
	local forfeit = forfeitWinner(match)
	if forfeit then
		return forfeit
	end
	if match.score.Blue == match.score.Orange then
		return nil -- only possible if MAX_ROUNDS is even
	end
	return if match.score.Blue > match.score.Orange then "Blue" else "Orange"
end

return RoundService
