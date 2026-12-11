-- BuyMenu: Shows the buy menu during the buy phase and the free loadout menu in Deathmatch (later phase).
-- Sends BuyRequest; the server decides if the purchase is allowed. Opens with B (PC) or the BUY button (mobile).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local SettingsMenu = require(script.Parent:WaitForChild("SettingsMenu"))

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

local function refresh()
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

local function setOpen(value)
	if value and (phase ~= "BuyPhase" or not isAlive()) then
		value = false
	end
	if value == open then
		return
	end
	open = value
	gui.Enabled = value
	CameraController.setCursorFree(value or SettingsMenu.isOpen())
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

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "BuyMenu"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Enabled = false

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.53)
	panel.Size = UDim2.fromScale(0.86, 0.8)
	panel.BackgroundColor3 = PANEL
	panel.BackgroundTransparency = 0.1
	corner(panel, 0.03)
	panel.Parent = gui

	label(panel, { Text = "BUY", Size = UDim2.fromScale(0.15, 0.08), Position = UDim2.fromScale(0.03, 0.025) })
	creditsLabel = label(panel, { Text = "", TextColor3 = CREDITS_COLOR, Size = UDim2.fromScale(0.2, 0.08), Position = UDim2.fromScale(0.2, 0.025) })
	timerLabel = label(panel, { Text = "", TextColor3 = DIM_TEXT, Size = UDim2.fromScale(0.3, 0.06), Position = UDim2.fromScale(0.45, 0.035) })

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
	close.Parent = panel
	close.Activated:Connect(function()
		setOpen(false)
	end)

	addWeapons(addColumn(0.025, "SIDEARMS"), Weapons.SLOT_SIDEARM)
	addWeapons(addColumn(0.35, "PRIMARIES"), Weapons.SLOT_PRIMARY)
	local armorColumn = addColumn(0.675, "ARMOR")
	for index, key in { "LIGHT", "HEAVY" } do
		local item = Config.Armor[key]
		addItem(armorColumn, index, key, ARMOR_NAMES[key], item.price, string.format("%d armor", item.points), function()
			return armor >= item.points
		end)
	end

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
		phase, endsAt = data.phase, data.endsAt or 0
		if phase ~= "BuyPhase" then
			setOpen(false) -- closes automatically when the buy phase ends
		end
	end)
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
		if data.health <= 0 then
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
