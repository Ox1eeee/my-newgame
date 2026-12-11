-- RoundService: Runs the round loop for team modes: Setup, BuyPhase, Live, RoundEnd and MatchEnd.
-- Decides round winners (including the tiebreak) and pays round income. For now (TESTING_MODE only) it plays fake
-- rounds that drive RoundUpdate and ScoreUpdate so the HUD and scoreboard can be checked before rounds exist.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))

local RoundService = {}

local TEAMS = { "Blue", "Orange" }
local TICK = 1 -- seconds between ScoreUpdates

local random = Random.new()

-- Fake bots that fill the scoreboard: { name, team, kills, deaths, assists, credits }.
local function makeBots(count, teamFor)
	local bots = {}
	for index = 1, count do
		table.insert(bots, {
			name = "TestBot" .. index,
			team = teamFor(index),
			kills = 0,
			deaths = 0,
			assists = 0,
			credits = Config.STARTING_CREDITS,
		})
	end
	return bots
end

-- Real players get a display team (alternating) for the scoreboard only; PlayerState.team is not touched.
local function realEntries(teamMode)
	local entries = {}
	for index, player in Players:GetPlayers() do
		local state = PlayerState.get(player)
		if state then
			table.insert(entries, {
				player = player,
				name = player.Name,
				team = if teamMode then TEAMS[(index - 1) % 2 + 1] else nil,
				kills = state.kills,
				deaths = state.deaths,
				assists = state.assists,
				credits = state.credits,
			})
		end
	end
	return entries
end

-- Sends each player the scoreboard. Credits are only included for the viewer's teammates (and themself).
local function sendScore(data, bots)
	local entries = realEntries(data.mode == "team")
	for _, bot in bots do
		table.insert(entries, bot)
	end
	for _, viewer in entries do
		if viewer.player and viewer.player.Parent == Players then
			local rows = {}
			for _, entry in entries do
				local teammate = data.mode == "team" and entry.team == viewer.team
				table.insert(rows, {
					name = entry.name,
					team = entry.team,
					kills = entry.kills,
					deaths = entry.deaths,
					assists = entry.assists,
					credits = if teammate or entry == viewer then entry.credits else nil,
					isYou = entry == viewer,
				})
			end
			Remotes.get("ScoreUpdate"):FireClient(viewer.player, {
				mode = data.mode,
				blue = data.blue,
				orange = data.orange,
				blueAlive = data.alive.Blue,
				orangeAlive = data.alive.Orange,
				teamSize = Config.TEST_HUD_TEAM_SIZE,
				killTarget = Config.DM_KILL_TARGET,
				you = viewer.team,
				players = rows,
			})
		end
	end
end

local function sendRound(data, phase, duration, winner)
	Remotes.get("RoundUpdate"):FireAllClients({
		mode = data.mode,
		phase = phase,
		round = data.round,
		maxRounds = Config.MAX_ROUNDS,
		endsAt = workspace:GetServerTimeNow() + duration,
		winner = winner,
	})
end

-- Waits `duration` seconds, sending ScoreUpdate every tick and calling onTick(elapsed) first. Stops early when
-- onTick returns true.
local function runPhase(data, bots, duration, onTick)
	local elapsed = 0
	while elapsed < duration do
		if onTick and onTick(elapsed) then
			return
		end
		sendScore(data, bots)
		task.wait(TICK)
		elapsed += TICK
	end
end

local function fakeKill(bots, killerTeam, victimTeam)
	local killers, victims = {}, {}
	for _, bot in bots do
		if bot.team == killerTeam then
			table.insert(killers, bot)
		elseif bot.team == victimTeam then
			table.insert(victims, bot)
		end
	end
	if #killers > 0 then
		killers[random:NextInteger(1, #killers)].kills += 1
	end
	if #victims > 0 then
		victims[random:NextInteger(1, #victims)].deaths += 1
	end
end

local function runTestTeamMatch()
	local bots = makeBots(Config.TEST_HUD_TEAM_SIZE * 2 - 1, function(index)
		return TEAMS[index % 2 + 1] -- the first real player is Blue, so bots start with Orange
	end)
	local data = { mode = "team", round = 1, blue = 0, orange = 0, alive = {} }
	while true do
		data.alive.Blue, data.alive.Orange = Config.TEST_HUD_TEAM_SIZE, Config.TEST_HUD_TEAM_SIZE
		sendRound(data, "BuyPhase", Config.BUY_PHASE)
		runPhase(data, bots, Config.BUY_PHASE)

		sendRound(data, "Live", Config.ROUND_LIVE)
		runPhase(data, bots, Config.ROUND_LIVE, function(elapsed)
			if elapsed > 0 and elapsed % Config.TEST_HUD_ELIMINATION_INTERVAL == 0 then
				local victimTeam = TEAMS[random:NextInteger(1, 2)]
				data.alive[victimTeam] -= 1
				fakeKill(bots, if victimTeam == "Blue" then "Orange" else "Blue", victimTeam)
			end
			return data.alive.Blue == 0 or data.alive.Orange == 0
		end)

		local winner = if data.alive.Blue > data.alive.Orange
			then "Blue"
			elseif data.alive.Orange > data.alive.Blue then "Orange"
			else TEAMS[random:NextInteger(1, 2)]
		if winner == "Blue" then
			data.blue += 1
		else
			data.orange += 1
		end
		sendRound(data, "RoundEnd", Config.ROUND_END, winner)
		runPhase(data, bots, Config.ROUND_END)

		data.round += 1
		if data.round > Config.MAX_ROUNDS or data.blue >= Config.ROUNDS_TO_WIN or data.orange >= Config.ROUNDS_TO_WIN then
			data.round, data.blue, data.orange = 1, 0, 0
			for _, bot in bots do
				bot.kills, bot.deaths, bot.assists = 0, 0, 0
			end
		end
	end
end

local function runTestDeathmatch()
	local bots = makeBots(Config.TEST_HUD_TEAM_SIZE * 2 - 1, function()
		return nil
	end)
	local data = { mode = "dm", round = 1, blue = 0, orange = 0, alive = {} }
	while true do
		sendRound(data, "Live", Config.DM_TIME_LIMIT)
		runPhase(data, bots, Config.DM_TIME_LIMIT, function(elapsed)
			if elapsed > 0 and elapsed % Config.TEST_HUD_ELIMINATION_INTERVAL == 0 then
				local killer = bots[random:NextInteger(1, #bots)]
				killer.kills += 1
				bots[random:NextInteger(1, #bots)].deaths += 1
				return killer.kills >= Config.DM_KILL_TARGET
			end
			return false
		end)
		for _, bot in bots do
			bot.kills, bot.deaths = 0, 0
		end
	end
end

function RoundService.Start()
	if not Config.TESTING_MODE then
		return
	end
	task.spawn(if Config.TEST_HUD_MODE == "dm" then runTestDeathmatch else runTestTeamMatch)
end

return RoundService
