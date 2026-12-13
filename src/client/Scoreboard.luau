-- Scoreboard: Shows the scoreboard (name, kills, deaths, assists, teammates' credits) while Tab or its button is held.
-- Team modes use two columns (Blue left, Orange right); Deathmatch uses one ranked list. Data comes from ScoreUpdate.
-- At MatchEnd the MatchResult board (winner, final score, K/D/A, team MVP or DM podium) stays on screen for
-- MATCH_END seconds, larger and with bigger rows so it reads on phones, plus a "Queue again" button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))

local Scoreboard = {}

local FONT = Enum.Font.GothamBold
local TEXT = Color3.new(1, 1, 1)
local DIM_TEXT = Color3.fromRGB(170, 172, 182)
local PANEL = Color3.fromRGB(15, 17, 22)
local ROW = Color3.fromRGB(35, 38, 48)
local OWN_ROW = Color3.fromRGB(70, 74, 92)
local MIN_TEXT = 9
local PODIUM_COLORS = { Color3.fromRGB(255, 210, 70), Color3.fromRGB(215, 220, 230), Color3.fromRGB(215, 140, 80) }
local MAX_ROWS = 10 -- DM_MAX_PLAYERS fits in one list
local MIN_ROW_SLOTS = 5 -- small matches still get readable, not giant, rows
local QUEUE_COLOR = Color3.fromRGB(40, 150, 90)
local QUEUED_COLOR = Color3.fromRGB(70, 74, 92)

-- Column layout inside a row: { title, field, x, width, alignment }.
local TEAM_COLUMNS = {
	{ "NAME", "name", 0.03, 0.47, Enum.TextXAlignment.Left },
	{ "K", "kills", 0.5, 0.1 },
	{ "D", "deaths", 0.6, 0.1 },
	{ "A", "assists", 0.7, 0.1 },
	{ "$", "credits", 0.8, 0.18 },
}
local DM_COLUMNS = {
	{ "#", "rank", 0.02, 0.08 },
	{ "NAME", "name", 0.12, 0.5, Enum.TextXAlignment.Left },
	{ "K", "kills", 0.62, 0.12 },
	{ "D", "deaths", 0.74, 0.12 },
	{ "A", "assists", 0.86, 0.12 },
}

local player = Players.LocalPlayer
local gui = nil
local root = nil
local data = nil
local shown = false
local result = nil -- the MatchResult board, forced on screen for its duration
local resultToken = 0
local requeued = false -- "Queue again" pressed for the current result
local lobbyLabel = nil -- "Lobby in N" on the result board

local function text(parent, value, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = TEXT
	l.TextScaled = true
	l.Text = value
	for key, v in props do
		l[key] = v
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = MIN_TEXT
	limit.Parent = l
	l.Parent = parent
	return l
end

-- Row height (fraction of a column) for a column with this many rows: header + column titles + rows.
local render -- defined below; the Queue again button re-renders

local function rowHeightFor(count)
	return 1 / (math.clamp(count, MIN_ROW_SLOTS, MAX_ROWS) + 2)
end

local function row(parent, index, columns, values, color, background, rowHeight)
	local r = Instance.new("Frame")
	r.BorderSizePixel = 0
	r.BackgroundColor3 = background or ROW
	r.BackgroundTransparency = if background then 0.2 else 1
	r.Size = UDim2.fromScale(1, rowHeight * 0.9)
	r.Position = UDim2.fromScale(0, rowHeight * index)
	r.Parent = parent
	for _, column in columns do
		local value = values[column[2]]
		text(r, if value == nil then "" else tostring(value), {
			TextColor3 = color or TEXT,
			Size = UDim2.fromScale(column[4], 0.8),
			Position = UDim2.fromScale(column[3], 0.1),
			TextXAlignment = column[5] or Enum.TextXAlignment.Center,
		})
	end
end

local function sortRows(rows)
	table.sort(rows, function(a, b)
		if a.kills ~= b.kills then
			return a.kills > b.kills
		end
		if a.deaths ~= b.deaths then
			return a.deaths < b.deaths
		end
		return a.name < b.name
	end)
	return rows
end

local function column(parent, x, width, title, color, columns, rows, top, bottom, rowCount)
	top = top or 0.12
	bottom = bottom or 0.98
	local rowHeight = if result then rowHeightFor(rowCount or #rows) else rowHeightFor(MAX_ROWS)
	local c = Instance.new("Frame")
	c.BackgroundTransparency = 1
	c.Position = UDim2.fromScale(x, top)
	c.Size = UDim2.fromScale(width, bottom - top)
	c.Parent = parent
	text(c, title, { TextColor3 = color, Size = UDim2.fromScale(1, rowHeight * 0.9) })
	local titles = {}
	for _, col in columns do
		titles[col[2]] = col[1]
	end
	row(c, 1, columns, titles, DIM_TEXT, nil, rowHeight)
	for index, values in rows do
		if index > MAX_ROWS then
			break
		end
		row(c, index + 1, columns, values, nil, if values.isYou then OWN_ROW else ROW, rowHeight)
	end
end

local function updateLobbyLabel()
	if lobbyLabel and result and result.endsAt then
		local left = math.max(0, math.ceil(result.endsAt - workspace:GetServerTimeNow()))
		lobbyLabel.Text = string.format("Lobby in %d", left)
	end
end

-- Result footer: "Queue again" (re-queues you for the same mode back in the lobby) and the lobby countdown.
local function resultFooter()
	local button = Instance.new("TextButton")
	button.Name = "QueueAgain"
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = UDim2.fromScale(0.42, 0.86)
	button.Size = UDim2.fromScale(0.42, 0.11)
	button.BackgroundColor3 = if requeued then QUEUED_COLOR else QUEUE_COLOR
	button.AutoButtonColor = not requeued
	button.Font = FONT
	button.TextColor3 = TEXT
	button.TextScaled = true
	button.Text = if requeued then "QUEUED: " .. string.upper(result.modeName or "")
		else "QUEUE AGAIN: " .. string.upper(result.modeName or "")
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0.2, 0), UDim.new(0.2, 0)
	padding.Parent = button
	button.Parent = root
	button.Activated:Connect(function()
		if not requeued then
			requeued = true
			Remotes.get("QueueRequest"):FireServer("again")
			render()
		end
	end)
	lobbyLabel = text(root, "", {
		TextColor3 = DIM_TEXT,
		Size = UDim2.fromScale(0.2, 0.07),
		Position = UDim2.fromScale(0.68, 0.88),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	updateLobbyLabel()
end

function render()
	if root then
		root:Destroy()
		root = nil
	end
	if not shown and not result then
		return
	end
	local board = result or data
	root = Instance.new("Frame")
	root.Name = "Board"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = if result then UDim2.fromScale(0.9, 0.9) else UDim2.fromScale(0.72, 0.74)
	root.BackgroundColor3 = PANEL
	root.BackgroundTransparency = 0.15
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.03, 0)
	corner.Parent = root
	root.Parent = gui

	if not board then
		text(root, "SCOREBOARD", { Size = UDim2.fromScale(1, 0.1), Position = UDim2.fromScale(0, 0.02) })
		text(root, "No match is running.", { TextColor3 = DIM_TEXT, Size = UDim2.fromScale(1, 0.07), Position = UDim2.fromScale(0, 0.45) })
		return
	end

	if board.mode == "dm" then
		local rows = table.clone(board.players) -- already in the server's ranking order
		for index, values in rows do
			values.rank = index
		end
		if not result then
			text(root, string.format("DEATHMATCH - first to %d", board.killTarget), { Size = UDim2.fromScale(1, 0.09), Position = UDim2.fromScale(0, 0.02) })
			column(root, 0.15, 0.7, "", TEXT, DM_COLUMNS, rows)
			return
		end
		-- Result: winner title, the top 3 podium (server ranking order), then everyone with K/D/A.
		local title = if result.winner == nil then "MATCH OVER"
			elseif result.winner == player.Name then "VICTORY"
			else string.upper(result.winner) .. " WINS"
		text(root, title, { TextColor3 = PODIUM_COLORS[1], Size = UDim2.fromScale(1, 0.1), Position = UDim2.fromScale(0, 0.02) })
		for place, entry in result.podium or {} do
			text(root, string.format("%d.  %s   %d kills", place, entry.name, entry.kills), {
				TextColor3 = PODIUM_COLORS[place],
				Size = UDim2.fromScale(0.7, 0.06),
				Position = UDim2.fromScale(0.15, 0.06 + place * 0.065),
			})
		end
		column(root, 0.12, 0.76, "", TEXT, DM_COLUMNS, rows, 0.32, 0.85)
		resultFooter()
		return
	end

	local title = string.format("BLUE %d : %d ORANGE", board.blue, board.orange)
	local titleColor = TEXT
	if result then
		local outcome = if result.winner == nil then "MATCH OVER"
			elseif result.you == result.winner then "VICTORY"
			elseif result.you == nil then string.upper(result.winner) .. " WINS"
			else "DEFEAT"
		title = outcome .. "   " .. title
		titleColor = Config.TEAM_COLORS[result.winner] or TEXT
	end
	text(root, title, { TextColor3 = titleColor, Size = UDim2.fromScale(1, if result then 0.1 else 0.09), Position = UDim2.fromScale(0, 0.02) })
	local teams = { Blue = {}, Orange = {} }
	for _, values in board.players do
		if teams[values.team] then
			table.insert(teams[values.team], values)
		end
	end
	if not result then
		column(root, 0.02, 0.47, "BLUE", Config.TEAM_COLORS.Blue, TEAM_COLUMNS, sortRows(teams.Blue))
		column(root, 0.51, 0.47, "ORANGE", Config.TEAM_COLORS.Orange, TEAM_COLUMNS, sortRows(teams.Orange))
		return
	end
	-- Result: MVP line, both teams with K/D/A (rows sized to the bigger team), then the footer.
	local mvp = result.mvp
	if mvp then
		text(root, string.format("MVP  %s   %d / %d / %d", mvp.name, mvp.kills, mvp.deaths, mvp.assists), {
			TextColor3 = PODIUM_COLORS[1],
			Size = UDim2.fromScale(0.8, 0.065),
			Position = UDim2.fromScale(0.1, 0.13),
		})
	end
	local rowCount = math.max(#teams.Blue, #teams.Orange)
	column(root, 0.02, 0.47, "BLUE", Config.TEAM_COLORS.Blue, TEAM_COLUMNS, sortRows(teams.Blue), 0.21, 0.85, rowCount)
	column(root, 0.51, 0.47, "ORANGE", Config.TEAM_COLORS.Orange, TEAM_COLUMNS, sortRows(teams.Orange), 0.21, 0.85, rowCount)
	resultFooter()
end

-- The result board needs a free mouse on PC so "Queue again" can be clicked.
local function setResult(newResult)
	result = newResult
	lobbyLabel = nil
	CameraController.setCursorFree(newResult ~= nil, "result")
	render()
end

function Scoreboard.Start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Scoreboard"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	InputController.ScoreboardHold:Connect(function(held)
		shown = held
		render()
	end)
	Remotes.get("RoundUpdate").OnClientEvent:Connect(function(round)
		if round.phase == "Lobby" then
			data = nil -- back in the lobby: the last match's board is gone
			resultToken += 1
			setResult(nil)
		end
	end)
	Remotes.get("MatchResult").OnClientEvent:Connect(function(newResult)
		resultToken += 1
		local token = resultToken
		requeued = false
		setResult(newResult)
		task.spawn(function()
			local ends = os.clock() + (newResult.duration or Config.MATCH_END)
			while token == resultToken and os.clock() < ends do
				updateLobbyLabel()
				task.wait(0.25)
			end
			if token == resultToken then
				setResult(nil)
			end
		end)
	end)
	Remotes.get("ScoreUpdate").OnClientEvent:Connect(function(newData)
		data = newData
		if shown and not result then
			render()
		end
	end)
end

return Scoreboard
