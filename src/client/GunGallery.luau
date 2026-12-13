-- GunGallery (TESTING_MODE only): F10 in the lobby shows or hides a row of 7 pedestals, each with a weapon spinning
-- above it and a billboard (name, price, damage), plus a player-sized SIZE REFERENCE block at the left end.
-- Built locally on this client only; nothing replicates.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local WeaponDesigns = require(Shared:WaitForChild("WeaponDesigns"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local InputController = require(script.Parent:WaitForChild("InputController"))

local GunGallery = {}

local PEDESTAL_SIZE = Vector3.new(4, 1.2, 4)
local PEDESTAL_X = { -24, -16, -8, 0, 8, 16, 24 } -- relative to the lobby center
local ROW_Z = -100 -- relative to the lobby center: the -Z end, behind the range firing line (pads are on -X)
local FLOAT_HEIGHT = 2.2 -- weapon above the pedestal top
local SPIN_SPEED = math.rad(30) -- per second, around Y
local REFERENCE_SIZE = Vector3.new(2, 5, 1) -- a player
local REFERENCE_X = -32
local PEDESTAL_COLOR = Color3.fromRGB(235, 238, 244)
local REFERENCE_COLOR = Color3.fromRGB(255, 120, 80)
local BILLBOARD_SIZE = UDim2.fromScale(5, 1.6)
local BILLBOARD_OFFSET = Vector3.new(0, 2, 0)

local gallery = nil -- Model while shown
local spinning = {} -- { model, base: CFrame }
local spinConnection = nil
local angle = 0

local function makePart(name, size, cframe, color, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.Parent = parent
	return part
end

local function damageText(weapon)
	local damage = weapon.damage
	if weapon.melee then
		return string.format("DMG %d / %d back", damage.front, damage.back)
	elseif (weapon.pellets or 1) > 1 then
		return string.format("DMG %d x%d", damage.body, weapon.pellets)
	end
	return string.format("DMG %d", damage.body)
end

local function makeBillboard(adornee, weaponId, parent)
	local weapon = Weapons.get(weaponId)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = BILLBOARD_SIZE
	billboard.StudsOffset = BILLBOARD_OFFSET
	billboard.Adornee = adornee
	billboard.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	label.BackgroundTransparency = 0.25
	label.TextColor3 = WeaponModels.getAccent(weaponId)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = string.format("%s\n$%d  %s", weapon.displayName, weapon.price, damageText(weapon))
	label.Parent = billboard
	billboard.Parent = parent
end

local function hide()
	if spinConnection then
		spinConnection:Disconnect()
		spinConnection = nil
	end
	if gallery then
		gallery:Destroy()
		gallery = nil
	end
	table.clear(spinning)
end

local function show()
	local lobby = workspace:FindFirstChild("Lobby")
	local floor = lobby and lobby:FindFirstChild("Floor")
	if not floor then
		return
	end
	local origin = floor.Position + Vector3.new(0, floor.Size.Y / 2, 0) -- top center of the lobby floor
	gallery = Instance.new("Model")
	gallery.Name = "GunGallery"

	makePart(
		"SizeReference",
		REFERENCE_SIZE,
		CFrame.new(origin + Vector3.new(REFERENCE_X, REFERENCE_SIZE.Y / 2, ROW_Z)),
		REFERENCE_COLOR,
		gallery
	)
	for index, weaponId in WeaponDesigns.Order do
		local center = origin + Vector3.new(PEDESTAL_X[index], 0, ROW_Z)
		local pedestal = makePart("Pedestal_" .. weaponId, PEDESTAL_SIZE, CFrame.new(center + Vector3.new(0, PEDESTAL_SIZE.Y / 2, 0)), PEDESTAL_COLOR, gallery)
		local model = WeaponModels.build(weaponId, "icon")
		if model then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored = true
				end
			end
			local base = CFrame.new(center + Vector3.new(0, PEDESTAL_SIZE.Y + FLOAT_HEIGHT, 0))
			model:PivotTo(base)
			model.Parent = gallery
			table.insert(spinning, { model = model, base = base })
			makeBillboard(model.PrimaryPart, weaponId, pedestal)
		end
	end
	gallery.Parent = workspace

	spinConnection = RunService.RenderStepped:Connect(function(deltaTime)
		angle = (angle + SPIN_SPEED * deltaTime) % (2 * math.pi)
		local spin = CFrame.Angles(0, angle, 0)
		for _, entry in spinning do
			entry.model:PivotTo(entry.base * spin)
		end
	end)
end

local function toggle()
	if gallery then
		hide()
	elseif not Players.LocalPlayer:GetAttribute("InMatch") then
		show()
	end
end

function GunGallery.Start()
	if not Config.TESTING_MODE then
		return
	end
	InputController.DebugGunGallery:Connect(toggle)
	Players.LocalPlayer:GetAttributeChangedSignal("InMatch"):Connect(function()
		if Players.LocalPlayer:GetAttribute("InMatch") then
			hide()
		end
	end)
end

return GunGallery
