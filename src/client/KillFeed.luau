-- KillFeed: Shows the last few kills in the top-right corner ("Killer [weapon] Victim") and fades them out.
-- Entries come from the server's KillFeed remote; names are colored by team, headshots get a small red marker.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Weapons = require(Shared:WaitForChild("Weapons"))

local KillFeed = {}

local FONT = Enum.Font.GothamBold
local NEUTRAL = Color3.new(1, 1, 1)
local WEAPON_COLOR = Color3.fromRGB(200, 200, 210)
local HEADSHOT_COLOR = Color3.fromRGB(255, 60, 60)
local BACKGROUND = Color3.fromRGB(15, 17, 22)
local BACKGROUND_TRANSPARENCY = 0.45
local OWN_BACKGROUND = Color3.fromRGB(60, 64, 80) -- entries that involve you
local ENTRY_HEIGHT = 0.045 -- of the screen height
local TEXT_SCALE = 0.62 -- text height / entry height
local MIN_TEXT = 9
local FADE_TIME = 0.5

local player = Players.LocalPlayer
local container = nil
local entries = {} -- oldest first
local order = 0

local function addLabel(parent, text, color, size, layoutOrder)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.LayoutOrder = layoutOrder
	label.Parent = parent
	return label
end

local function remove(entry)
	local index = table.find(entries, entry)
	if index then
		table.remove(entries, index)
	end
	entry:Destroy()
end

local function fadeOut(entry)
	if not entry.Parent then
		return
	end
	local info = TweenInfo.new(FADE_TIME)
	TweenService:Create(entry, info, { BackgroundTransparency = 1 }):Play()
	for _, child in entry:GetDescendants() do
		if child:IsA("TextLabel") then
			TweenService:Create(child, info, { TextTransparency = 1 }):Play()
		elseif child:IsA("Frame") then
			TweenService:Create(child, info, { BackgroundTransparency = 1 }):Play()
		end
	end
	task.delay(FADE_TIME, function()
		if entry.Parent then
			remove(entry)
		end
	end)
end

local function onKill(data)
	local height = workspace.CurrentCamera.ViewportSize.Y * ENTRY_HEIGHT
	local textSize = math.max(MIN_TEXT, math.floor(height * TEXT_SCALE))
	local involvesYou = data.killer == player.Name or data.victim == player.Name

	order += 1
	local entry = Instance.new("Frame")
	entry.Name = "Entry"
	entry.BorderSizePixel = 0
	entry.BackgroundColor3 = if involvesYou then OWN_BACKGROUND else BACKGROUND
	entry.BackgroundTransparency = BACKGROUND_TRANSPARENCY
	entry.AutomaticSize = Enum.AutomaticSize.X
	entry.Size = UDim2.new(0, 0, ENTRY_HEIGHT / 0.3, 0) -- container is 0.3 of the screen height
	entry.LayoutOrder = order
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = entry
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, textSize // 2)
	padding.PaddingRight = UDim.new(0, textSize // 2)
	padding.Parent = entry
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, textSize // 3)
	list.Parent = entry

	local weapon = Weapons.get(data.weaponId)
	addLabel(entry, data.killer, Config.TEAM_COLORS[data.killerTeam] or NEUTRAL, textSize, 1)
	addLabel(entry, "[" .. (if weapon then weapon.displayName else "?") .. "]", WEAPON_COLOR, textSize, 2)
	if data.headshot then
		local marker = Instance.new("Frame")
		marker.Name = "Headshot"
		marker.BorderSizePixel = 0
		marker.BackgroundColor3 = HEADSHOT_COLOR
		marker.Size = UDim2.fromOffset(textSize * 0.6, textSize * 0.6)
		marker.LayoutOrder = 3
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = marker
		marker.Parent = entry
	end
	addLabel(entry, data.victim, Config.TEAM_COLORS[data.victimTeam] or NEUTRAL, textSize, 4)
	entry.Parent = container

	table.insert(entries, entry)
	while #entries > Config.KILL_FEED_MAX do
		remove(entries[1])
	end
	task.delay(Config.KILL_FEED_DURATION, fadeOut, entry)
end

local inMatch = false -- RoundUpdate phases other than "Lobby" are only sent to match players

-- A new match, or returning from one, starts with an empty feed; lobby players keep their range kills.
local function onRound(data)
	local wasInMatch = inMatch
	inMatch = data.phase ~= "Lobby"
	if data.phase == "MatchIntro" or (data.phase == "Lobby" and wasInMatch) then
		while #entries > 0 do
			remove(entries[1])
		end
	end
end

function KillFeed.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "KillFeed"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	container = Instance.new("Frame")
	container.Name = "Entries"
	container.BackgroundTransparency = 1
	container.AnchorPoint = Vector2.new(1, 0)
	container.Position = UDim2.fromScale(0.985, 0.02)
	container.Size = UDim2.fromScale(0.25, 0.3)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.Padding = UDim.new(0.015, 0)
	list.Parent = container
	container.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	Remotes.get("KillFeed").OnClientEvent:Connect(onKill)
	Remotes.get("RoundUpdate").OnClientEvent:Connect(onRound)
end

return KillFeed
