-- QueueService: Tracks which player stands on which queue pad and runs the queue countdown for each mode.
-- Starts a match through MatchService once a queue has enough players.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Utils = require(Shared:WaitForChild("Utils"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))

local QueueService = {}

local queues = {} -- [modeId] = { Player } in join order
local queueOf = {} -- [Player] = modeId
local leftByButton = {} -- [Player] = modeId of the pad they left with the button; cleared once they step off it
local countdownEnds = {} -- [modeId] = os.clock() when the countdown finishes
local lastSent = {} -- [Player] = last QueueUpdate key, so updates are only sent on change
local requestLimiter = Utils.createRateLimiter(Config.MAX_OTHER_REQUESTS_PER_SECOND)

local function capacity(mode)
	return if mode.freeForAll then mode.maxPlayers else mode.players
end

local function needed(mode)
	return if mode.freeForAll then mode.minPlayers else mode.players
end

local function requirementMet(mode, count)
	if count == 0 then
		return false
	end
	if Config.TESTING_MODE then
		return true -- missing players become test bots
	end
	return count >= needed(mode) -- team queues are capped at mode.players, so this is "exactly full"
end

local function leave(player)
	local modeId = queueOf[player]
	if modeId then
		local list = queues[modeId]
		table.remove(list, table.find(list, player))
		queueOf[player] = nil
		if not Config.getMode(modeId).freeForAll then
			countdownEnds[modeId] = nil -- someone left a team queue: the countdown restarts once it refills
		end
	end
end

local function join(player, modeId)
	leave(player)
	table.insert(queues[modeId], player)
	queueOf[player] = modeId
end

-- Mode id of the pad the player's character stands on, or nil.
local function padUnder(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	for modeId, pad in LobbyService.getPads() do
		local part = pad.part
		local offset = part.CFrame:PointToObjectSpace(root.Position)
		local height = offset.Y - part.Size.Y / 2
		if
			math.abs(offset.X) <= part.Size.X / 2
			and math.abs(offset.Z) <= part.Size.Z / 2
			and height >= 0
			and height <= Config.QUEUE_PAD_HEIGHT
		then
			return modeId
		end
	end
	return nil
end

local function updatePlayers()
	for _, player in Players:GetPlayers() do
		local state = PlayerState.get(player)
		local pad = if state and not state.inMatch then padUnder(player) else nil
		if leftByButton[player] and leftByButton[player] ~= pad then
			leftByButton[player] = nil
		end
		if pad ~= queueOf[player] then
			leave(player)
			local mode = pad and Config.getMode(pad)
			if mode and leftByButton[player] ~= pad and #queues[pad] < capacity(mode) then
				join(player, pad)
			end
		end
	end
end

local function updateCountdowns()
	local now = os.clock()
	for _, mode in Config.Modes do
		local list = queues[mode.id]
		if MatchService.isRunning() or not requirementMet(mode, #list) then
			countdownEnds[mode.id] = nil -- cancelled, or waiting for the running match
		elseif not countdownEnds[mode.id] then
			countdownEnds[mode.id] = now + Config.QUEUE_COUNTDOWN
		elseif now >= countdownEnds[mode.id] then
			local players = table.clone(list)
			for _, player in players do
				leave(player)
			end
			countdownEnds[mode.id] = nil
			MatchService.startMatch(mode, players)
			return -- one match at a time
		end
	end
end

local function secondsLeft(modeId)
	local ends = countdownEnds[modeId]
	return if ends then math.max(0, math.ceil(ends - os.clock())) else nil
end

local function updatePads()
	local running = MatchService.isRunning()
	for modeId, pad in LobbyService.getPads() do
		local mode = Config.getMode(modeId)
		local text = string.format("%s  %d/%d", mode.displayName, #queues[modeId], needed(mode))
		local countdown = secondsLeft(modeId)
		if running then
			text ..= "\nMatch in progress"
		elseif countdown then
			text ..= string.format("\nStarting in %d", countdown)
		end
		if pad.label.Text ~= text then
			pad.label.Text = text
		end
	end
end

-- QueueUpdate: { modeId, displayName, count, needed, countdown?, inProgress } or nil when not queued.
local function sendUpdates()
	local running = MatchService.isRunning()
	for _, player in Players:GetPlayers() do
		local modeId = queueOf[player]
		local data = nil
		local key = "none"
		if modeId then
			local mode = Config.getMode(modeId)
			data = {
				modeId = modeId,
				displayName = mode.displayName,
				count = #queues[modeId],
				needed = needed(mode),
				countdown = secondsLeft(modeId),
				inProgress = running,
			}
			key = string.format("%s:%d:%s:%s", modeId, data.count, tostring(data.countdown), tostring(running))
		end
		if lastSent[player] ~= key then
			lastSent[player] = key
			Remotes.get("QueueUpdate"):FireClient(player, data)
		end
	end
end

-- QueueRequest(nil) is the Leave queue button; QueueRequest("again") is "Queue again" on the result screen
-- (MatchService puts the player back on that mode's pad). Otherwise joining only happens by standing on a pad.
local function onQueueRequest(player, modeId)
	if not requestLimiter:allow(player) then
		return
	end
	if modeId == "again" then
		MatchService.requestRequeue(player)
		return
	end
	if modeId ~= nil then
		return
	end
	if queueOf[player] then
		leftByButton[player] = queueOf[player]
		leave(player)
	end
end

local function step()
	updatePlayers()
	updateCountdowns()
	updatePads()
	sendUpdates()
end

function QueueService.Start()
	for _, mode in Config.Modes do
		queues[mode.id] = {}
	end
	Remotes.get("QueueRequest").OnServerEvent:Connect(onQueueRequest)
	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		leftByButton[player] = nil
		lastSent[player] = nil
		requestLimiter:clear(player)
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(step)
			if not ok then
				warn("[QueueService] " .. tostring(err))
			end
			task.wait(Config.QUEUE_CHECK_INTERVAL)
		end
	end)
end

return QueueService
