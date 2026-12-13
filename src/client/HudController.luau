-- HudController: Draws the main HUD: health, armor, ammo, weapon name, score, round, timer, credits and banners.
-- Only displays values the server sends (StateUpdate, AmmoUpdate, CreditsUpdate, RoundUpdate, ScoreUpdate).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local InputController = require(script.Parent:WaitForChild("InputController"))

local HudController = {}

local HIDDEN_CORE_GUIS = {
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.Health,
	Enum.CoreGuiType.PlayerList,
}
local CORE_GUI_RETRIES = 10
local CORE_GUI_RETRY_DELAY = 0.5

local FONT = Enum.Font.GothamBold
local TEXT = Color3.new(1, 1, 1)
local SHADOW = Color3.new(0, 0, 0)
local PANEL = Color3.fromRGB(15, 17, 22)
local PANEL_TRANSPARENCY = 0.45
local HEALTH_COLOR = Color3.fromRGB(90, 220, 110)
local LOW_HEALTH_COLOR = Color3.fromRGB(240, 70, 60)
local LOW_HEALTH = 30
local ARMOR_COLOR = Color3.fromRGB(110, 170, 255)
local BAR_BACK = Color3.fromRGB(45, 48, 58)
local DEAD_PIP = Color3.fromRGB(60, 62, 70)
local CREDITS_COLOR = Color3.fromRGB(120, 230, 120)
local MIN_TEXT = 9 -- pixels; keeps text readable on small phones
local NAMEPLATE_SIZE = Vector2.new(6, 1.2) -- studs
local NAMEPLATE_OFFSET = Vector3.new(0, 1.8, 0)
local NAMEPLATE_INTERVAL = 0.5 -- seconds between nameplate refreshes

local player = Players.LocalPlayer
local gui = nil
local ui = {} -- named elements
local round = nil -- last RoundUpdate
local score = nil -- last ScoreUpdate
local lastPhaseKey = nil
local bannerToken = 0

local function hideCoreGuis()
	for _ = 1, CORE_GUI_RETRIES do
		local ok = pcall(function()
			for _, coreGui in HIDDEN_CORE_GUIS do
				StarterGui:SetCoreGuiEnabled(coreGui, false)
			end
		end)
		if ok then
			return
		end
		task.wait(CORE_GUI_RETRY_DELAY)
	end
end

local function frame(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		f[key] = value
	end
	f.Parent = parent
	return f
end

local function text(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = TEXT
	l.TextStrokeColor3 = SHADOW
	l.TextStrokeTransparency = 0.6
	l.TextScaled = true
	for key, value in props do
		l[key] = value
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = MIN_TEXT
	limit.Parent = l
	l.Parent = parent
	return l
end

local function panel(parent, props)
	local f = frame(parent, props)
	f.BackgroundColor3 = PANEL
	f.BackgroundTransparency = PANEL_TRANSPARENCY
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.15, 0)
	corner.Parent = f
	return f
end

-- A labelled bar row: "HP [=====   ] 100".
local function barRow(parent, y, tag, color)
	text(parent, { Text = tag, Size = UDim2.fromScale(0.16, 0.4), Position = UDim2.fromScale(0.04, y), TextXAlignment = Enum.TextXAlignment.Left })
	local back = frame(parent, { BackgroundTransparency = 0, BackgroundColor3 = BAR_BACK, Size = UDim2.fromScale(0.52, 0.22), Position = UDim2.fromScale(0.2, y + 0.09) })
	local fill = frame(back, { BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromScale(1, 1) })
	local number = text(parent, { Text = "0", Size = UDim2.fromScale(0.22, 0.4), Position = UDim2.fromScale(0.75, y), TextXAlignment = Enum.TextXAlignment.Right })
	return fill, number
end

local function buildPips(parent, alignment)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = alignment
	list.Padding = UDim.new(0.03, 0)
	list.Parent = parent
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false

	-- Bottom-left: health and armor.
	local vitals = panel(gui, { Name = "Vitals", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.015, 0.975), Size = UDim2.fromScale(0.22, 0.12) })
	ui.healthFill, ui.healthText = barRow(vitals, 0.06, "HP", HEALTH_COLOR)
	ui.armorFill, ui.armorText = barRow(vitals, 0.54, "AR", ARMOR_COLOR)

	-- Bottom-right on PC; bottom-center on touch (the touch buttons own the bottom-right).
	ui.ammo = panel(gui, { Name = "Ammo", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.985, 0.975), Size = UDim2.fromScale(0.2, 0.12) })
	ui.weaponName = text(ui.ammo, { Text = "", Size = UDim2.fromScale(0.9, 0.34), Position = UDim2.fromScale(0.05, 0.06) })
	ui.ammoText = text(ui.ammo, { Text = "", Size = UDim2.fromScale(0.9, 0.52), Position = UDim2.fromScale(0.05, 0.42) })

	-- Team tag above the vitals ("BLUE TEAM"), only in a team match.
	ui.teamTag = text(gui, {
		Name = "TeamTag",
		Text = "",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0.015, 0.845),
		Size = UDim2.fromScale(0.14, 0.04),
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
	})

	-- Near the top-left, below Roblox's top bar: credits (buy phase only).
	ui.credits = text(gui, {
		Name = "Credits",
		Text = "",
		TextColor3 = CREDITS_COLOR,
		Size = UDim2.fromScale(0.16, 0.055),
		Position = UDim2.fromScale(0.015, 0.17),
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
	})

	-- Top center: "BLUE 2 : 1 ORANGE", "Round 3/5  0:45", alive pips.
	ui.top = panel(gui, { Name = "RoundInfo", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.01), Size = UDim2.fromScale(0.22, 0.15), Visible = false })
	ui.blueScore = text(ui.top, { Text = "", TextColor3 = Config.TEAM_COLORS.Blue, Size = UDim2.fromScale(0.42, 0.36), Position = UDim2.fromScale(0.03, 0.04), TextXAlignment = Enum.TextXAlignment.Right })
	ui.scoreColon = text(ui.top, { Text = ":", Size = UDim2.fromScale(0.1, 0.36), Position = UDim2.fromScale(0.45, 0.04) })
	ui.orangeScore = text(ui.top, { Text = "", TextColor3 = Config.TEAM_COLORS.Orange, Size = UDim2.fromScale(0.42, 0.36), Position = UDim2.fromScale(0.55, 0.04), TextXAlignment = Enum.TextXAlignment.Left })
	ui.roundText = text(ui.top, { Text = "", Size = UDim2.fromScale(0.94, 0.28), Position = UDim2.fromScale(0.03, 0.42) })
	ui.bluePips = frame(ui.top, { Size = UDim2.fromScale(0.44, 0.16), Position = UDim2.fromScale(0.03, 0.76) })
	buildPips(ui.bluePips, Enum.HorizontalAlignment.Right)
	ui.orangePips = frame(ui.top, { Size = UDim2.fromScale(0.44, 0.16), Position = UDim2.fromScale(0.53, 0.76) })
	buildPips(ui.orangePips, Enum.HorizontalAlignment.Left)

	-- Center banner, above the crosshair.
	ui.banner = text(gui, { Name = "Banner", Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.26), Size = UDim2.fromScale(0.6, 0.09), TextTransparency = 1, TextStrokeTransparency = 1 })
	ui.bannerSub = text(gui, { Name = "BannerSub", Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.fromScale(0.4, 0.05), TextTransparency = 1, TextStrokeTransparency = 1 })

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function showBanner(title, subtitle, color)
	bannerToken += 1
	local token = bannerToken
	ui.banner.Text, ui.bannerSub.Text = title, subtitle or ""
	ui.banner.TextColor3 = color or TEXT
	for _, label in { ui.banner, ui.bannerSub } do
		label.TextTransparency, label.TextStrokeTransparency = 0, 0.6
	end
	task.delay(Config.BANNER_DURATION, function()
		if token ~= bannerToken then
			return
		end
		local info = TweenInfo.new(0.4)
		for _, label in { ui.banner, ui.bannerSub } do
			TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- Clears the banner at once (back in the lobby, or when the result screen takes the center).
local function hideBanner()
	bannerToken += 1
	for _, label in { ui.banner, ui.bannerSub } do
		label.TextTransparency, label.TextStrokeTransparency = 1, 1
	end
end

local function setPips(container, alive, total, color)
	local pips = {}
	for _, child in container:GetChildren() do
		if child:IsA("Frame") then
			table.insert(pips, child)
		end
	end
	for index = #pips + 1, total do
		local pip = frame(container, { BackgroundTransparency = 0, Size = UDim2.fromScale(0.16, 1), LayoutOrder = index })
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.Parent = pip
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = pip
		pips[index] = pip
	end
	for index, pip in pips do
		pip.Visible = index <= total
		-- Alive pips sit nearest the center score.
		local fromCenter = if container == ui.bluePips then total - index + 1 else index
		pip.BackgroundColor3 = if fromCenter <= alive then color else DEAD_PIP
	end
end

local function onState(data)
	local fraction = if data.maxHealth > 0 then data.health / data.maxHealth else 0
	ui.healthFill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	ui.healthFill.BackgroundColor3 = if data.health <= LOW_HEALTH then LOW_HEALTH_COLOR else HEALTH_COLOR
	ui.healthText.Text = tostring(data.health)
	ui.armorFill.Size = UDim2.fromScale(math.clamp(data.armor / Config.Armor.HEAVY.points, 0, 1), 1)
	ui.armorText.Text = tostring(data.armor)
end

local function onAmmo(weaponId, mag, reserve, reloading)
	local weapon = Weapons.get(weaponId)
	ui.weaponName.Text = if reloading then "RELOADING" elseif weapon then string.upper(weapon.displayName) else ""
	if mag == nil then
		ui.ammoText.Text = "-"
	else
		ui.ammoText.Text = string.format("%d / %s", mag, if reserve < 0 then "∞" else tostring(reserve))
	end
end

local function onCredits(credits)
	ui.credits.Text = "$" .. tostring(credits)
end

local function formatTime(seconds)
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function refreshTop()
	if not round then
		ui.top.Visible = false
		ui.credits.Visible = false
		return
	end
	ui.top.Visible = true
	ui.credits.Visible = round.phase == "BuyPhase"
	local timeLeft = formatTime(round.endsAt - workspace:GetServerTimeNow())
	if round.mode == "dm" then
		ui.blueScore.Text, ui.scoreColon.Text, ui.orangeScore.Text = "", "", ""
		ui.blueScore.Size = UDim2.fromScale(0.94, 0.36)
		ui.blueScore.TextColor3 = TEXT
		ui.blueScore.TextXAlignment = Enum.TextXAlignment.Center
		-- Your kill target progress ("12 / 30") on top, then the timer and the leader.
		local players = score and score.players or {}
		local leader, you = players[1], nil -- the server sends Deathmatch rows in ranking order
		for _, row in players do
			if row.isYou then
				you = row
			end
		end
		ui.blueScore.Text = string.format("%d / %d", you and you.kills or 0, Config.DM_KILL_TARGET)
		ui.roundText.Text = timeLeft
		ui.bluePips.Visible, ui.orangePips.Visible = false, false
		if leader then
			ui.roundText.Text = string.format("%s   1st: %s %d", timeLeft, leader.name, leader.kills)
		end
		return
	end
	ui.blueScore.Size = UDim2.fromScale(0.42, 0.36)
	ui.blueScore.TextColor3 = Config.TEAM_COLORS.Blue
	ui.blueScore.TextXAlignment = Enum.TextXAlignment.Right
	ui.scoreColon.Text = ":"
	ui.blueScore.Text = string.format("BLUE %d", score and score.blue or 0)
	ui.orangeScore.Text = string.format("%d ORANGE", score and score.orange or 0)
	ui.roundText.Text = string.format("Round %d/%d   %s", round.round, round.maxRounds, timeLeft)
	ui.bluePips.Visible, ui.orangePips.Visible = true, true
	if score then
		setPips(ui.bluePips, score.blueAlive or 0, score.teamSize, Config.TEAM_COLORS.Blue)
		setPips(ui.orangePips, score.orangeAlive or 0, score.teamSize, Config.TEAM_COLORS.Orange)
	end
end

local function onRound(data)
	if data.phase == "Lobby" then
		round, score, lastPhaseKey = nil, nil, nil
		hideBanner()
		return
	end
	if data.phase == "MatchEnd" then
		hideBanner() -- the result screen owns the center now
	end
	round = data
	local key = data.phase .. data.round
	if key == lastPhaseKey then
		return
	end
	lastPhaseKey = key
	if data.phase == "BuyPhase" then
		showBanner("ROUND " .. data.round, "BUY PHASE")
	elseif data.phase == "RoundEnd" and data.winner then
		local you = player:GetAttribute("Team")
		local title = if you == nil then string.upper(data.winner) .. " WINS THE ROUND"
			elseif you == data.winner then "ROUND WON"
			else "ROUND LOST"
		local subtitle = if data.blue then string.format("BLUE %d : %d ORANGE", data.blue, data.orange) else nil
		showBanner(title, subtitle, Config.TEAM_COLORS[data.winner])
	elseif data.phase == "MatchIntro" then
		showBanner(string.upper(data.title), data.subtitle)
	elseif data.phase == "Live" and data.mode == "dm" then
		showBanner("DEATHMATCH", string.format("First to %d kills", Config.DM_KILL_TARGET))
	end
end

local function onScore(data)
	score = data
end

local function onTeamChanged()
	local team = player:GetAttribute("Team")
	ui.teamTag.Visible = team ~= nil
	if team then
		ui.teamTag.Text = string.upper(team) .. " TEAM"
		ui.teamTag.TextColor3 = Config.TEAM_COLORS[team] or TEXT
	end
end

-- Teammate nameplates (players and test bots). Enemies get none; Roblox's own name tags are off in a match.
local nameplates = {} -- [Instance (Player or bot Model)] = BillboardGui

local function nameplate(owner, adornee, name, team, folder)
	local plate = nameplates[owner]
	if not plate then
		plate = Instance.new("BillboardGui")
		plate.Name = name
		plate.Size = UDim2.fromScale(NAMEPLATE_SIZE.X, NAMEPLATE_SIZE.Y)
		plate.StudsOffsetWorldSpace = NAMEPLATE_OFFSET
		plate.AlwaysOnTop = true
		plate.LightInfluence = 0
		text(plate, { Text = name, Size = UDim2.fromScale(1, 1) })
		plate.Parent = folder
		nameplates[owner] = plate
	end
	plate.Adornee = adornee
	plate:FindFirstChildOfClass("TextLabel").TextColor3 = Config.TEAM_COLORS[team] or TEXT
end

local function updateNameplates(folder)
	local mine = player:GetAttribute("Team")
	local wanted = {}
	if mine then
		for _, other in Players:GetPlayers() do
			local head = other.Character and other.Character:FindFirstChild("Head")
			if other ~= player and head and other:GetAttribute("Team") == mine then
				wanted[other] = true
				nameplate(other, head, other.Name, mine, folder)
			end
		end
		local bots = workspace:FindFirstChild("TestBots")
		for _, model in (if bots then bots:GetChildren() else {}) do
			local head = model:FindFirstChild("Head")
			if head and model:GetAttribute("Team") == mine then
				wanted[model] = true
				nameplate(model, head, model:GetAttribute("DisplayName") or model.Name, mine, folder)
			end
		end
	end
	for owner, plate in nameplates do
		if not wanted[owner] then
			plate:Destroy()
			nameplates[owner] = nil
		end
	end
end

local function updateLayout(touchMode)
	if touchMode then
		ui.ammo.AnchorPoint = Vector2.new(0.5, 1)
		ui.ammo.Position = UDim2.fromScale(0.5, 0.975)
	else
		ui.ammo.AnchorPoint = Vector2.new(1, 1)
		ui.ammo.Position = UDim2.fromScale(0.985, 0.975)
	end
end

function HudController.Start()
	task.spawn(hideCoreGuis)
	build()
	updateLayout(InputController.isTouchMode())
	InputController.TouchModeChanged:Connect(updateLayout)
	Remotes.get("StateUpdate").OnClientEvent:Connect(onState)
	Remotes.get("AmmoUpdate").OnClientEvent:Connect(onAmmo)
	Remotes.get("CreditsUpdate").OnClientEvent:Connect(onCredits)
	Remotes.get("RoundUpdate").OnClientEvent:Connect(onRound)
	Remotes.get("ScoreUpdate").OnClientEvent:Connect(onScore)
	RunService.Heartbeat:Connect(refreshTop)
	player:GetAttributeChangedSignal("Team"):Connect(onTeamChanged)
	onTeamChanged()
	local plates = Instance.new("Folder")
	plates.Name = "Nameplates"
	plates.Parent = gui
	task.spawn(function()
		while true do
			updateNameplates(plates)
			task.wait(NAMEPLATE_INTERVAL)
		end
	end)
end

return HudController
