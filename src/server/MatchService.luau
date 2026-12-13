-- MatchService: Runs one match at a time: assigns teams, starts the mode's rules, and returns everyone to the lobby.
-- Owns the overall match state (Lobby -> MatchIntro -> Playing -> MatchEnd -> Lobby) that the other services check.
-- Team modes play their rounds through RoundService during Playing; Deathmatch plays through DeathmatchService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Utils = require(Shared:WaitForChild("Utils"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))
local SpawnService = require(script.Parent:WaitForChild("SpawnService"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local TestBots = require(script.Parent:WaitForChild("TestBots"))
local RoundService = require(script.Parent:WaitForChild("RoundService"))
local DeathmatchService = require(script.Parent:WaitForChild("DeathmatchService"))

local MatchService = {}

MatchService.StateChanged = Utils.createSignal() -- (state)

local TEAMS = ArenaService.TEAMS
local TEAM_ATTRIBUTE = "Team" -- read by clients for nameplates, HUD colors and auto-fire
local IN_MATCH_ATTRIBUTE = "InMatch" -- read by clients (auto-fire targets in Deathmatch, where there are no teams)
local TICK = 0.25 -- seconds between end-condition checks
local SCORE_INTERVAL = 1 -- seconds between ScoreUpdates

local random = Random.new()
local state = "Lobby"
local match = nil -- { mode, players = { Player }, bots = { bot }, spawnIndex = { [Player] = n } }

function MatchService.getState()
	return state
end

function MatchService.isRunning()
	return state ~= "Lobby"
end

function MatchService.isInMatch(player)
	return match ~= nil and table.find(match.players, player) ~= nil
end

local function setState(newState)
	state = newState
	MatchService.StateChanged:Fire(newState)
end

local function shuffle(list)
	for i = #list, 2, -1 do
		local j = random:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

-- Sends each player in `entries` the scoreboard over `remoteName` (default ScoreUpdate).
-- entries: { player?, name, team, kills, deaths, assists, credits }. Credits only go to the viewer's teammates.
function MatchService.sendScoreboard(header, entries, remoteName)
	for _, viewer in entries do
		if viewer.player and viewer.player.Parent == Players then
			local rows = {}
			for _, entry in entries do
				local teammate = header.mode == "team" and entry.team ~= nil and entry.team == viewer.team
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
			local data = table.clone(header)
			data.you = viewer.team
			data.players = rows
			Remotes.get(remoteName or "ScoreUpdate"):FireClient(viewer.player, data)
		end
	end
end

local function modeKind(mode)
	return if mode.freeForAll then "dm" else "team"
end

local function members(team)
	local count, alive = 0, 0
	for _, player in match.players do
		local playerState = PlayerState.get(player)
		if playerState and playerState.team == team then
			count += 1
			alive += if playerState.alive then 1 else 0
		end
	end
	for _, bot in match.bots do
		if bot.team == team then
			count += 1
			alive += if bot.alive then 1 else 0
		end
	end
	return count, alive
end

local function scoreEntries()
	local entries = {}
	for _, player in match.players do
		local playerState = PlayerState.get(player)
		if playerState then
			table.insert(entries, {
				player = player,
				name = player.Name,
				team = playerState.team,
				kills = playerState.kills,
				deaths = playerState.deaths,
				assists = playerState.assists,
				credits = playerState.credits,
			})
		end
	end
	for _, bot in match.bots do
		table.insert(entries, bot)
	end
	if match.mode.freeForAll then
		-- Deathmatch lists are sent in ranking order so the scoreboard, HUD and podium agree.
		local rank = {}
		for place, row in DeathmatchService.ranking(match) do
			rank[row.name] = place
		end
		table.sort(entries, function(a, b)
			return (rank[a.name] or math.huge) < (rank[b.name] or math.huge)
		end)
	end
	return entries
end

local function scoreHeader()
	local _, blueAlive = members("Blue")
	local _, orangeAlive = members("Orange")
	return {
		mode = modeKind(match.mode),
		blue = match.score.Blue,
		orange = match.score.Orange,
		blueAlive = blueAlive,
		orangeAlive = orangeAlive,
		teamSize = match.mode.teamSize or 0,
		killTarget = Config.DM_KILL_TARGET,
	}
end

local function sendScore()
	MatchService.sendScoreboard(scoreHeader(), scoreEntries())
end

-- Team-match MVP: most kills, then fewest deaths, then name. { name, kills, deaths, assists } or nil.
local function teamMvp(entries)
	local best = nil
	for _, entry in entries do
		if
			not best
			or entry.kills > best.kills
			or (entry.kills == best.kills and entry.deaths < best.deaths)
			or (entry.kills == best.kills and entry.deaths == best.deaths and entry.name < best.name)
		then
			best = entry
		end
	end
	return best and { name = best.name, kills = best.kills, deaths = best.deaths, assists = best.assists }
end

-- MatchResult: the final scoreboard plus the winner ("Blue" / "Orange", the DM winner's name, or nil), how long it
-- shows (duration, endsAt) and the mode for "Queue again". Team modes add mvp; Deathmatch adds the top 3 as
-- podium = { { name, kills } }.
local function sendResult(winner)
	local header = scoreHeader()
	local entries = scoreEntries()
	header.winner = winner
	header.modeName = match.mode.displayName
	header.endsAt = workspace:GetServerTimeNow() + Config.MATCH_END
	if not match.mode.freeForAll then
		header.mvp = teamMvp(entries)
	end
	if match.mode.freeForAll then
		header.podium = {}
		for place, entry in DeathmatchService.ranking(match) do
			if place > 3 then
				break
			end
			table.insert(header.podium, { name = entry.name, kills = entry.kills })
		end
	end
	header.duration = Config.MATCH_END
	MatchService.sendScoreboard(header, entries, "MatchResult")
end

local function matchTitle(mode)
	if mode.freeForAll then
		return string.format("Deathmatch: first to %d kills", Config.DM_KILL_TARGET)
	end
	return string.format("%s: first to %d rounds", mode.displayName, Config.ROUNDS_TO_WIN)
end

-- RoundUpdate to every match player. extra (optional) adds fields such as winner / blue / orange.
local function sendRound(phase, duration, extra)
	local endsAt = workspace:GetServerTimeNow() + duration
	for _, player in match.players do
		local playerState = PlayerState.get(player)
		if player.Parent == Players and playerState then
			local data = {
				mode = modeKind(match.mode),
				phase = phase,
				round = match.round,
				maxRounds = Config.MAX_ROUNDS,
				endsAt = endsAt,
				title = matchTitle(match.mode),
				subtitle = if playerState.team then "You are on " .. string.upper(playerState.team) else "Free for all",
			}
			for key, value in extra or {} do
				data[key] = value
			end
			Remotes.get("RoundUpdate"):FireClient(player, data)
		end
	end
end

local function spawnPlayer(player)
	local playerState = PlayerState.get(player)
	local index = match.spawnIndex[player]
	if not playerState or not index then
		return
	end
	if playerState.team then
		SpawnService.spawnAtTeamSpawn(player, playerState.team, index)
	else
		SpawnService.spawnAtDMSpawn(player, index)
	end
end

-- The match is over early when nobody real is left, a team has no members, or DM has fewer than 2.
local function shouldEnd()
	if #match.players == 0 then
		return true
	end
	if match.mode.freeForAll then
		return #match.players + #match.bots < 2
	end
	return members("Blue") == 0 or members("Orange") == 0
end

-- Waits up to `duration` seconds, sending ScoreUpdates. Returns early if stop() is true.
local function waitPhase(duration, stop)
	local deadline = os.clock() + duration
	local nextScore = 0
	while os.clock() < deadline do
		if stop and stop() then
			return
		end
		if os.clock() >= nextScore then
			sendScore()
			nextScore = os.clock() + SCORE_INTERVAL
		end
		task.wait(TICK)
	end
end

local function prepare(player, team, index)
	PlayerState.resetMatchState(player)
	local playerState = PlayerState.get(player)
	playerState.inMatch = true
	playerState.team = team
	if team then
		playerState.loadout = table.clone(Config.MATCH_LOADOUT)
		for _, weaponId in playerState.loadout do
			PlayerState.fillAmmo(player, weaponId)
		end
		PlayerState.setArmor(player, 0)
	else
		DeathmatchService.applyLoadout(player) -- the last Deathmatch choice, or the default
	end
	player:SetAttribute(TEAM_ATTRIBUTE, team)
	player:SetAttribute(IN_MATCH_ATTRIBUTE, true)
	match.spawnIndex[player] = index
end

-- "Queue again" puts the player on the pad of the mode they just played; standing there queues them as usual.
local function padSpawn(modeId)
	local pad = LobbyService.getPads()[modeId]
	if not pad then
		return nil
	end
	return pad.part.CFrame + Vector3.new(0, pad.part.Size.Y / 2 + Config.SPAWN_ROOT_HEIGHT, 0)
end

local function returnToLobby(player)
	PlayerState.resetMatchState(player)
	player:SetAttribute(TEAM_ATTRIBUTE, nil)
	player:SetAttribute(IN_MATCH_ATTRIBUTE, nil)
	if player.Parent == Players then
		-- WeaponService restores the lobby loadout on spawn.
		local requeueAt = match.requeue[player] and padSpawn(match.mode.id)
		if requeueAt then
			SpawnService.spawnAt(player, requeueAt)
		else
			SpawnService.spawnInLobby(player)
		end
	end
end

-- QueueRequest("again") from the result screen: only during MatchEnd, only for players of this match who have not
-- been sent back to the lobby yet (returnToLobby clears inMatch before choosing the spawn).
function MatchService.requestRequeue(player)
	local playerState = PlayerState.get(player)
	if state == "MatchEnd" and match and table.find(match.players, player) and playerState and playerState.inMatch then
		match.requeue[player] = true
	end
end

local function finish()
	DamageService.setPlayerDamageEnabled(false)
	ArenaService.setBarriers(true)
	for _, player in table.clone(match.players) do -- spawning yields; players may leave meanwhile
		if player.Parent == Players then
			Remotes.get("SpectateTarget"):FireClient(player, nil)
		end
		returnToLobby(player)
	end
	TestBots.clear()
	match = nil
	Remotes.get("RoundUpdate"):FireAllClients({ phase = "Lobby" })
	setState("Lobby")
end

local function run()
	-- MatchIntro: everyone in their spawn room, barriers closed, no damage.
	setState("MatchIntro")
	DamageService.setPlayerDamageEnabled(false)
	ArenaService.setBarriers(false)
	for _, player in table.clone(match.players) do
		if player.Parent == Players then
			spawnPlayer(player)
		end
	end
	sendRound("MatchIntro", Config.MATCH_INTRO)
	waitPhase(Config.MATCH_INTRO, shouldEnd)

	local winner = nil
	if not shouldEnd() then
		setState("Playing")
		if match.mode.freeForAll then
			winner = DeathmatchService.run(match, {
				sendRound = sendRound,
				sendScore = sendScore,
				shouldEnd = shouldEnd,
			})
		else
			winner = RoundService.run(match, {
				sendRound = sendRound,
				sendScore = sendScore,
				spawnPlayer = spawnPlayer,
			})
		end
	elseif not match.mode.freeForAll and #match.players > 0 then
		-- A team emptied during the intro: the other team wins.
		winner = if members("Blue") == 0 then "Orange" else "Blue"
	end

	-- MatchEnd: result screen, then back to the lobby.
	if #match.players > 0 then
		setState("MatchEnd")
		DamageService.setPlayerDamageEnabled(false)
		sendRound("MatchEnd", Config.MATCH_END, { winner = winner, blue = match.score.Blue, orange = match.score.Orange })
		sendResult(winner)
		waitPhase(Config.MATCH_END)
	end
	finish()
end

-- Starts a match for a mode with the queued players. TESTING_MODE fills missing slots with test bots.
-- Returns false if a match is already running or nobody is left.
function MatchService.startMatch(mode, queued)
	if state ~= "Lobby" then
		return false
	end
	local players = {}
	for _, player in queued do
		if player.Parent == Players and PlayerState.get(player) then
			table.insert(players, player)
		end
	end
	if #players == 0 then
		return false
	end
	local slotCount = if mode.freeForAll then math.max(#players, Config.TESTING_MODE and mode.minPlayers or 0) else mode.players
	local botCount = if Config.TESTING_MODE then math.max(0, slotCount - #players) else 0

	-- Shuffle everyone (players and bot placeholders) and deal teams alternately, so teams are random and even.
	local slots = {}
	for _, player in players do
		table.insert(slots, player)
	end
	for index = 1, botCount do
		table.insert(slots, "TestBot" .. index)
	end
	shuffle(slots)

	match = {
		mode = mode,
		players = players,
		bots = {},
		spawnIndex = {},
		round = 1,
		score = { Blue = 0, Orange = 0 },
		requeue = {}, -- [Player] = true: "Queue again" pressed on the result screen
	}
	local nextIndex = { Blue = 0, Orange = 0, DM = 0 }
	local dmSpawns = shuffle(table.clone(ArenaService.getDMSpawns()))
	for slot, member in slots do
		local team = if mode.freeForAll then nil else TEAMS[(slot - 1) % 2 + 1]
		local key = team or "DM"
		nextIndex[key] += 1
		local index = nextIndex[key]
		if type(member) == "string" then
			local spawnCFrame = if team then ArenaService.getTeamSpawn(team, index) else dmSpawns[index]
			table.insert(match.bots, TestBots.spawn(member, team, spawnCFrame))
		else
			prepare(member, team, index)
		end
	end
	-- DM players use the shuffled spawn order too.
	if mode.freeForAll then
		for player, index in match.spawnIndex do
			match.spawnIndex[player] = table.find(ArenaService.getDMSpawns(), dmSpawns[index])
		end
	end

	task.spawn(run)
	return true
end

local function onPlayerRemoving(player)
	if not match then
		return
	end
	local index = table.find(match.players, player)
	if index then
		table.remove(match.players, index)
		match.spawnIndex[player] = nil
		match.requeue[player] = nil
	end
end

function MatchService.Start()
	SpawnService.setMatchRespawnHandler(function(player)
		if match and table.find(match.players, player) then
			-- Team modes: one life per round; RoundService respawns everyone at the next Setup.
			if match.mode.freeForAll and state ~= "MatchEnd" then
				DeathmatchService.respawn(match, player)
			end
		else
			SpawnService.spawnInLobby(player)
		end
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

return MatchService
