-- Inventory: the skins screen (lobby only). Pick a weapon on the left, then a look on the right: the default
-- or any skin you own. I on PC, the SKINS button on mobile. The server decides what is owned and equipped.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local WeaponDesigns = require(Shared:WaitForChild("WeaponDesigns"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local Skins = require(Shared:WaitForChild("Skins"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))

local Inventory = {}

local PANEL_COLOR = Color3.fromRGB(22, 25, 32)
local CARD_COLOR = Color3.fromRGB(38, 42, 54)
local SELECTED_COLOR = Color3.fromRGB(70, 160, 255)
local LOCKED_COLOR = Color3.fromRGB(70, 76, 92)
local DEFAULT_COLOR = Color3.fromRGB(205, 210, 220)
local TEXT = Color3.new(1, 1, 1)
local FONT = Enum.Font.GothamBold
local PREVIEW_FOV = 30
local PREVIEW_MARGIN = 1.25
local IN_MATCH_ATTRIBUTE = "InMatch"

local player = Players.LocalPlayer
local gui, backdrop, openButton, shardsLabel, weaponColumn, cardArea
local weaponButtons = {} -- [weaponId] = TextButton
local open = false
local selectedWeapon = WeaponDesigns.Order[1]
local owned = {} -- [skinId] = true
local equipped = {} -- [weaponId] = skinId
local shards = 0

local function corner(parent, scale)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0.12, 0)
	c.Parent = parent
end

local function label(parent, text, size, position, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = color or TEXT
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent, text, size, position, color)
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.Size = size
	b.Position = position
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = TEXT
	b.Text = text
	corner(b)
	b.Parent = parent
	return b
end

-- A ViewportFrame showing the weapon from its right side (barrel pointing right) with the skin applied.
local function preview(parent, weaponId, skinId)
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 0.55)
	viewport.Ambient = Color3.fromRGB(200, 200, 200)
	viewport.LightColor = Color3.new(1, 1, 1)
	viewport.Parent = parent
	local model = WeaponModels.build(weaponId, "icon")
	local boundsCFrame, boundsSize = WeaponModels.getBounds(weaponId)
	if not model or not boundsCFrame then
		return
	end
	WeaponModels.applySkin(model, weaponId, skinId)
	model.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = PREVIEW_FOV
	local maxDimension = math.max(boundsSize.X, boundsSize.Y, boundsSize.Z)
	local distance = (maxDimension / 2) / math.tan(math.rad(PREVIEW_FOV / 2)) * PREVIEW_MARGIN
	local center = boundsCFrame.Position
	camera.CFrame = CFrame.lookAt(center + Vector3.new(distance, 0, 0), center)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

local function makeCard(index, count, weaponId, skin)
	local skinId = skin and skin.id
	local rarity = skin and Skins.getRarity(skin.rarity)
	local isOwned = skin == nil or owned[skinId] == true
	local isEquipped = equipped[weaponId] == skinId

	local width = 1 / count
	local card = Instance.new("Frame")
	card.BackgroundColor3 = CARD_COLOR
	card.Size = UDim2.fromScale(width - 0.02, 1)
	card.Position = UDim2.fromScale((index - 1) * width + 0.01, 0)
	corner(card, 0.06)
	card.Parent = cardArea
	if isEquipped then
		local stroke = Instance.new("UIStroke")
		stroke.Color = SELECTED_COLOR
		stroke.Thickness = 3
		stroke.Parent = card
	end

	preview(card, weaponId, skinId)
	label(card, if skin then skin.name else "Default", UDim2.fromScale(0.9, 0.12), UDim2.fromScale(0.05, 0.56))
	label(
		card,
		if rarity then string.upper(rarity.id) else "STANDARD",
		UDim2.fromScale(0.9, 0.08),
		UDim2.fromScale(0.05, 0.69),
		if rarity then rarity.color else DEFAULT_COLOR
	)
	local action = button(
		card,
		if isEquipped then "EQUIPPED" elseif isOwned then "EQUIP" else "LOCKED",
		UDim2.fromScale(0.8, 0.16),
		UDim2.fromScale(0.1, 0.8),
		if isEquipped then SELECTED_COLOR elseif isOwned then CARD_COLOR else LOCKED_COLOR
	)
	action.AutoButtonColor = isOwned and not isEquipped
	action.Active = isOwned and not isEquipped
	if isOwned and not isEquipped then
		local stroke = Instance.new("UIStroke")
		stroke.Color = TEXT
		stroke.Transparency = 0.4
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = action
		action.Activated:Connect(function()
			Remotes.get("SkinEquipRequest"):FireServer(weaponId, skinId)
		end)
	end
end

local function refresh()
	if not open then
		return
	end
	shardsLabel.Text = string.format("SHARDS  %d", shards)
	for weaponId, weaponButton in weaponButtons do
		weaponButton.BackgroundColor3 = if weaponId == selectedWeapon then SELECTED_COLOR else CARD_COLOR
	end
	cardArea:ClearAllChildren()
	local skins = Skins.getForWeapon(selectedWeapon)
	makeCard(1, #skins + 1, selectedWeapon, nil)
	for index, skin in skins do
		makeCard(index + 1, #skins + 1, selectedWeapon, skin)
	end
end

local function setOpen(value)
	value = value and not player:GetAttribute(IN_MATCH_ATTRIBUTE)
	open = value
	backdrop.Visible = value
	CameraController.setCursorFree(value, "inventory")
	if value then
		refresh()
	else
		cardArea:ClearAllChildren()
	end
end

local function updateOpenButton()
	openButton.Visible = InputController.isTouchMode() and not player:GetAttribute(IN_MATCH_ATTRIBUTE)
end

local function onSkinsUpdate(data)
	if type(data) ~= "table" then
		return
	end
	table.clear(owned)
	for _, skinId in data.owned or {} do
		owned[skinId] = true
	end
	equipped = data.equipped or {}
	shards = data.shards or 0
	refresh()
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Inventory"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9

	local openPosition = Config.MOBILE_TOP_BUTTONS.Inventory
	openButton = button(
		gui,
		"SKINS",
		UDim2.fromScale(Config.MOBILE_SMALL_BUTTON_SIZE * 1.6, Config.MOBILE_SMALL_BUTTON_SIZE),
		UDim2.fromScale(openPosition.X, openPosition.Y),
		PANEL_COLOR
	)
	openButton.Name = "InventoryButton"
	openButton.AnchorPoint = Vector2.new(0.5, 0.5)
	openButton.BackgroundTransparency = 0.35
	openButton.SizeConstraint = Enum.SizeConstraint.RelativeYY
	openButton.Activated:Connect(function()
		setOpen(not open)
	end)

	-- Active backdrop: clicks and touches on it don't reach the game.
	backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.5
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Visible = false
	backdrop.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.86)
	panel.BackgroundColor3 = PANEL_COLOR
	corner(panel, 0.03)
	panel.Parent = backdrop

	label(panel, "SKINS", UDim2.fromScale(0.3, 0.09), UDim2.fromScale(0.03, 0.03)).TextXAlignment = Enum.TextXAlignment.Left
	shardsLabel = label(panel, "", UDim2.fromScale(0.3, 0.07), UDim2.fromScale(0.5, 0.04), Skins.Rarities[2].color)
	shardsLabel.TextXAlignment = Enum.TextXAlignment.Right
	button(panel, "CLOSE", UDim2.fromScale(0.13, 0.1), UDim2.fromScale(0.84, 0.025), SELECTED_COLOR).Activated:Connect(function()
		setOpen(false)
	end)

	weaponColumn = Instance.new("Frame")
	weaponColumn.BackgroundTransparency = 1
	weaponColumn.Size = UDim2.fromScale(0.2, 0.8)
	weaponColumn.Position = UDim2.fromScale(0.03, 0.16)
	weaponColumn.Parent = panel
	local count = #WeaponDesigns.Order
	for index, weaponId in WeaponDesigns.Order do
		local weapon = Weapons.get(weaponId)
		local weaponButton = button(
			weaponColumn,
			weapon.displayName,
			UDim2.fromScale(1, 1 / count - 0.02),
			UDim2.fromScale(0, (index - 1) / count),
			CARD_COLOR
		)
		weaponButton.Activated:Connect(function()
			selectedWeapon = weaponId
			refresh()
		end)
		weaponButtons[weaponId] = weaponButton
	end

	cardArea = Instance.new("Frame")
	cardArea.BackgroundTransparency = 1
	cardArea.Size = UDim2.fromScale(0.72, 0.8)
	cardArea.Position = UDim2.fromScale(0.25, 0.16)
	cardArea.Parent = panel

	gui.Parent = player:WaitForChild("PlayerGui")
end

function Inventory.isOpen()
	return open
end

function Inventory.Start()
	build()
	updateOpenButton()
	Remotes.get("SkinsUpdate").OnClientEvent:Connect(onSkinsUpdate)
	InputController.InventoryToggle:Connect(function()
		setOpen(not open)
	end)
	InputController.TouchModeChanged:Connect(updateOpenButton)
	player:GetAttributeChangedSignal(IN_MATCH_ATTRIBUTE):Connect(function()
		updateOpenButton()
		if player:GetAttribute(IN_MATCH_ATTRIBUTE) then
			setOpen(false)
		end
	end)
end

return Inventory
