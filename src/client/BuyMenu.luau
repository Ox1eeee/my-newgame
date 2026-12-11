-- BuyMenu: Shows the buy menu during the buy phase and the free loadout menu in Deathmatch.
-- Sends BuyRequest / LoadoutRequest; the server decides if they are allowed. Opens with B (PC) or the BUY button
-- (mobile). The Deathmatch loadout menu also opens by itself in the match intro and while waiting to respawn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))

local BuyMenu = {}

local FONT = Enum.Font.GothamBold
local TEXT = Color3.new(1, 1, 1)
local DIM_TEXT = Color3.fromRGB(170, 172, 182)
local PANEL = Color3.fromRGB(15, 17, 22)
local ITEM = Color3.fromRGB(40, 44, 56)
local ITEM_DISABLED = Color3.fromRGB(28, 30, 36)
local CREDITS_COLOR = Color3.fromRGB(120, 230, 120)
local PRICE_TOO_HIGH = Color3.fromRGB(220, 90, 80)
local OWNED_COLOR = Color3.fromRGB(90, 200, 110)
local CLOSE_COLOR = Color3.fromRGB(205, 55, 45)
local MIN_TEXT = 9
local ITEM_HEIGHT = 0.17 -- of a column (0.68 of the screen): about 11.5% of the screen height
local ARMOR_NAMES = { LIGHT = "Light Armor", HEAVY = "Heavy Armor" }

local player = Players.LocalPlayer
local gui, panel, creditsLabel, timerLabel = nil, nil, nil, nil
local loadoutPanel, loadoutHint = nil, nil
local loadoutItems = {} -- { { slotKey, id, button, stroke } }
local matchMode = nil -- "team" | "dm" | nil (RoundUpdate.mode)
local choice = table.clone(Config.DM_DEFAULT_LOADOUT) -- Deathmatch primary + sidearm for the next spawn
local items = {} -- { { id, price, button, nameLabel, priceLabel, isOwned() } }
local open = false
local phase, endsAt = nil, 0
local credits = Config.STARTING_CREDITS
local loadout = {}
local armor = 0

local function label(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = TEXT
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	for key, value in props do
		l[key] = value
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = MIN_TEXT
	limit.Parent = l
	l.Parent = parent
	return l
end

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius, 0)
	c.Parent = parent
end

local function formatRof(rof)
	return if rof == math.floor(rof) then string.format("%d", rof) else string.format("%.1f", rof)
end

local function weaponStats(weapon)
	local damage = if weapon.pellets > 1
		then string.format("%dx%d", weapon.damage.body, weapon.pellets)
		else tostring(weapon.damage.body)
	return string.format("DMG %s   %s/s   MAG %d", damage, formatRof(weapon.rof), weapon.mag)
end

local function isAlive()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- The Deathmatch loadout menu replaces the buy menu during a Deathmatch.
local function isDeathmatch()
	return matchMode == "dm" and (phase == "MatchIntro" or phase == "Live")
end

local function refreshLoadout()
	loadoutHint.Text = if phase == "MatchIntro" then "Free. Applies now." else "Free. Applies at your next spawn."
	for _, item in loadoutItems do
		local selected = choice[item.slotKey] == item.id
		item.stroke.Enabled = selected
		item.button.BackgroundColor3 = if selected then Color3.fromRGB(45, 70, 55) else ITEM
	end
end

local function refresh()
	refreshLoadout()
	creditsLabel.Text = "$" .. tostring(credits)
	for _, item in items do
		local owned = item.isOwned()
		local affordable = credits >= item.price
		local usable = affordable and not owned
		item.button.BackgroundColor3 = if usable then ITEM else ITEM_DISABLED
		item.button.AutoButtonColor = usable
		item.nameLabel.TextTransparency = if usable or owned then 0 else 0.5
		item.statsLabel.TextTransparency = if usable or owned then 0 else 0.5
		item.priceLabel.Text = if owned then "OWNED" else "$" .. tostring(item.price)
		item.priceLabel.TextColor3 = if owned then OWNED_COLOR elseif affordable then CREDITS_COLOR else PRICE_TOO_HIGH
		item.stroke.Enabled = owned
	end
end

local function canOpen()
	return isDeathmatch() or (phase == "BuyPhase" and isAlive())
end

local function setOpen(value)
	if value and not canOpen() then
		value = false
	end
	if value == open then
		return
	end
	open = value
	gui.Enabled = value
	panel.Visible = not isDeathmatch()
	loadoutPanel.Visible = isDeathmatch()
	CameraController.setCursorFree(value, "buy")
	if value then
		refresh()
	end
end

local function addItem(column, index, id, name, price, stats, isOwned)
	local button = Instance.new("TextButton")
	button.Name = id
	button.Text = ""
	button.BackgroundColor3 = ITEM
	button.Size = UDim2.new(1, 0, ITEM_HEIGHT, -4)
	button.Position = UDim2.fromScale(0, 0.09 + (index - 1) * ITEM_HEIGHT)
	corner(button, 0.15)
	local stroke = Instance.new("UIStroke")
	stroke.Color = OWNED_COLOR
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = false
	stroke.Parent = button
	button.Parent = column

	local item = {
		id = id,
		price = price,
		button = button,
		stroke = stroke,
		isOwned = isOwned,
		nameLabel = label(button, { Text = name, Size = UDim2.fromScale(0.62, 0.5), Position = UDim2.fromScale(0.05, 0.08) }),
		priceLabel = label(button, { Text = "", Size = UDim2.fromScale(0.3, 0.5), Position = UDim2.fromScale(0.66, 0.08), TextXAlignment = Enum.TextXAlignment.Right }),
		statsLabel = label(button, { Text = stats, TextColor3 = DIM_TEXT, Size = UDim2.fromScale(0.9, 0.32), Position = UDim2.fromScale(0.05, 0.6) }),
	}
	button.Activated:Connect(function()
		if open and not isOwned() and credits >= price then
			Remotes.get("BuyRequest"):FireServer(id)
		end
	end)
	table.insert(items, item)
end

local function addColumn(x, title)
	local column = Instance.new("Frame")
	column.BackgroundTransparency = 1
	column.Position = UDim2.fromScale(x, 0.13)
	column.Size = UDim2.fromScale(0.3, 0.85)
	column.Parent = panel
	label(column, { Text = title, TextColor3 = DIM_TEXT, Size = UDim2.fromScale(1, 0.07) })
	return column
end

local function addWeapons(column, slot)
	for index, weapon in Weapons.getBySlot(slot) do
		addItem(column, index, weapon.id, weapon.displayName, weapon.price, weaponStats(weapon), function()
			return loadout[Weapons.SLOT_KEYS[slot]] == weapon.id
		end)
	end
end

local function makeClose(parent)
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(0.985, 0.02)
	close.Size = UDim2.fromScale(0.1, 0.1)
	close.BackgroundColor3 = CLOSE_COLOR
	close.Font = FONT
	close.Text = "X"
	close.TextColor3 = TEXT
	close.TextScaled = true
	corner(close, 0.25)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = close
	close.Parent = parent
	close.Activated:Connect(function()
		setOpen(false)
	end)
end

local function makePanel(name)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.53)
	frame.Size = UDim2.fromScale(0.86, 0.8)
	frame.BackgroundColor3 = PANEL
	frame.BackgroundTransparency = 0.1
	corner(frame, 0.03)
	frame.Parent = gui
	makeClose(frame)
	return frame
end

-- Deathmatch loadout: one row of primaries, one row of sidearms. Buttons are 0.24 of the panel (about 19% of the screen).
local function addLoadoutRow(y, title, slot)
	label(loadoutPanel, { Text = title, TextColor3 = DIM_TEXT, Size = UDim2.fromScale(0.4, 0.06), Position = UDim2.fromScale(0.03, y) })
	local slotKey = Weapons.SLOT_KEYS[slot]
	for index, weapon in Weapons.getBySlot(slot) do
		local button = Instance.new("TextButton")
		button.Name = weapon.id
		button.Text = ""
		button.AutoButtonColor = true
		button.BackgroundColor3 = ITEM
		button.Position = UDim2.fromScale(0.03 + (index - 1) * 0.24, y + 0.07)
		button.Size = UDim2.fromScale(0.22, 0.24)
		corner(button, 0.12)
		local stroke = Instance.new("UIStroke")
		stroke.Color = OWNED_COLOR
		stroke.Thickness = 3
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button
		button.Parent = loadoutPanel
		label(button, { Text = weapon.displayName, Size = UDim2.fromScale(0.9, 0.42), Position = UDim2.fromScale(0.05, 0.1), TextXAlignment = Enum.TextXAlignment.Center })
		label(button, { Text = weaponStats(weapon), TextColor3 = DIM_TEXT, Size = UDim2.fromScale(0.9, 0.26), Position = UDim2.fromScale(0.05, 0.62), TextXAlignment = Enum.TextXAlignment.Center })
		button.Activated:Connect(function()
			if open and isDeathmatch() then
				choice[slotKey] = weapon.id
				Remotes.get("LoadoutRequest"):FireServer(choice.primary, choice.sidearm)
				refreshLoadout()
			end
		end)
		table.insert(loadoutItems, { slotKey = slotKey, id = weapon.id, button = button, stroke = stroke })
	end
end

local function buildLoadout()
	loadoutPanel = makePanel("Loadout")
	label(loadoutPanel, { Text = "LOADOUT", Size = UDim2.fromScale(0.25, 0.08), Position = UDim2.fromScale(0.03, 0.025) })
	loadoutHint = label(loadoutPanel, { Text = "", TextColor3 = CREDITS_COLOR, Size = UDim2.fromScale(0.5, 0.06), Position = UDim2.fromScale(0.3, 0.035) })
	addLoadoutRow(0.15, "PRIMARY", Weapons.SLOT_PRIMARY)
	addLoadoutRow(0.55, "SIDEARM", Weapons.SLOT_SIDEARM)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "BuyMenu"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Enabled = false

	panel = makePanel("Panel")

	label(panel, { Text = "BUY", Size = UDim2.fromScale(0.15, 0.08), Position = UDim2.fromScale(0.03, 0.025) })
	creditsLabel = label(panel, { Text = "", TextColor3 = CREDITS_COLOR, Size = UDim2.fromScale(0.2, 0.08), Position = UDim2.fromScale(0.2, 0.025) })
	timerLabel = label(panel, { Text = "", TextColor3 = DIM_TEXT, Size = UDim2.fromScale(0.3, 0.06), Position = UDim2.fromScale(0.45, 0.035) })

	addWeapons(addColumn(0.025, "SIDEARMS"), Weapons.SLOT_SIDEARM)
	addWeapons(addColumn(0.35, "PRIMARIES"), Weapons.SLOT_PRIMARY)
	local armorColumn = addColumn(0.675, "ARMOR")
	for index, key in { "LIGHT", "HEAVY" } do
		local item = Config.Armor[key]
		addItem(armorColumn, index, key, ARMOR_NAMES[key], item.price, string.format("%d armor", item.points), function()
			return armor >= item.points
		end)
	end
	buildLoadout()

	gui.Parent = player:WaitForChild("PlayerGui")
end

function BuyMenu.isOpen()
	return open
end

function BuyMenu.Start()
	build()
	InputController.BuyToggle:Connect(function()
		setOpen(not open)
	end)
	Remotes.get("RoundUpdate").OnClientEvent:Connect(function(data)
		local previous = phase
		phase, endsAt, matchMode = data.phase, data.endsAt or 0, data.mode
		if matchMode == "dm" and phase == "MatchIntro" then
			setOpen(true) -- pick a loadout during the intro
		elseif matchMode == "dm" and phase == "Live" and previous == "MatchIntro" then
			setOpen(false)
		elseif not canOpen() then
			setOpen(false) -- the buy menu closes automatically when the buy phase ends
		elseif open then
			refresh()
		end
	end)
	local function onCharacter(character)
		if isDeathmatch() and phase == "Live" then
			setOpen(false) -- respawned: back to the fight (B reopens it)
		end
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid.Died:Connect(function()
				if isDeathmatch() and phase == "Live" then
					setOpen(true) -- change the loadout while waiting to respawn
				end
			end)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	Remotes.get("CreditsUpdate").OnClientEvent:Connect(function(value)
		credits = value
		if open then
			refresh()
		end
	end)
	Remotes.get("LoadoutUpdate").OnClientEvent:Connect(function(data)
		loadout = data
		if open then
			refresh()
		end
	end)
	Remotes.get("StateUpdate").OnClientEvent:Connect(function(data)
		armor = data.armor
		if data.health <= 0 and not isDeathmatch() then
			setOpen(false)
		elseif open then
			refresh()
		end
	end)
	RunService.Heartbeat:Connect(function()
		if open then
			timerLabel.Text = string.format("closes in %ds", math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow())))
		end
	end)
end

return BuyMenu
