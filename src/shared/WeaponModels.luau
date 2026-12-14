-- WeaponModels: builds each weapon Model from WeaponDesigns (docs/ART_GUNS.md). One template per weapon is built
-- on first use and cached; build() returns clones. The Handle (the grip) is the PrimaryPart and the model pivot
-- sits at the Handle center with no tilt, so PivotTo places the grip even though the Handle itself is tilted.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponDesigns = require(Shared:WaitForChild("WeaponDesigns"))
local Skins = require(Shared:WaitForChild("Skins"))

local WeaponModels = {}

local GRIP_OFFSET = CFrame.new(0, -0.35, -0.3) -- Handle position relative to the RightHand
local NO_SHADOW_BELOW = 0.25 -- parts with any dimension under this cast no shadow
local CYLINDER_TO_Z = CFrame.Angles(0, math.rad(90), 0) -- Roblox cylinders point along X

local SKIN_DECOR_PREFIX = "SkinDecor_"
local SKIN_DECOR_REACH = 0.15 -- a part this far above or below the barrel line still counts as the body there
local SKIN_DECOR_MIN_HALF_WIDTH = 0.1 -- used where the weapon has no body at that point (past the muzzle)

local templates = {} -- [weaponId] = Model
local bounds = {} -- [weaponId] = { cframe, size }

-- A cylinder Part pointing along Z.
local function makeCylinderZ(diameter, length)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(length, diameter, diameter)
	return part, CYLINDER_TO_Z
end

local function makePart(spec)
	local part, rotation
	if spec.cylinder then
		part, rotation = makeCylinderZ(spec.diameter, spec.length)
	else
		part, rotation = Instance.new("Part"), CFrame.Angles(math.rad(spec.rotX or 0), 0, 0)
		part.Size = spec.size
	end
	part.Name = spec.name
	part.CFrame = CFrame.new(spec.position) * rotation
	part.Color = WeaponDesigns.Palette[spec.color]
	part.Material = WeaponDesigns.Materials[spec.material]
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false -- bullets never hit weapon models
	part.CanTouch = false
	local size = part.Size
	part.CastShadow = math.min(size.X, size.Y, size.Z) >= NO_SHADOW_BELOW
	return part
end

local function buildTemplate(weaponId)
	local design = WeaponDesigns.Weapons[weaponId]
	if not design then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Weapon_" .. weaponId
	local handle
	for _, spec in design.parts do
		local part = makePart(spec)
		if spec.name == "Handle" then
			handle = part
		end
		part.Parent = model
	end
	assert(handle, "WeaponDesigns." .. weaponId .. " has no Handle")
	model.PrimaryPart = handle
	handle.PivotOffset = handle.CFrame:Inverse() -- pivot = model origin, untilted
	for _, part in model:GetChildren() do
		if part ~= handle then
			local constraint = Instance.new("WeldConstraint")
			constraint.Part0 = handle
			constraint.Part1 = part
			constraint.Parent = part
		end
	end
	for name, position in design.attachments do
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.CFrame = handle.CFrame:ToObjectSpace(CFrame.new(position))
		attachment.Parent = handle
	end
	local cframe, size = model:GetBoundingBox()
	bounds[weaponId] = { cframe = cframe, size = size }
	return model
end

local function getTemplate(weaponId)
	if templates[weaponId] == nil then
		templates[weaponId] = buildTemplate(weaponId) or false
	end
	return templates[weaponId] or nil
end

-- A new, unparented Model for the weapon id, or nil for an unknown id. mode is "view", "world" or "icon"
-- (identical geometry for now).
function WeaponModels.build(weaponId, mode)
	local _ = mode
	local template = getTemplate(weaponId)
	return template and template:Clone()
end

-- The box a part spec fills in model space, ignoring its small tilt: (center, size).
local function specBox(spec)
	local size = if spec.cylinder then Vector3.new(spec.diameter, spec.diameter, spec.length) else spec.size
	return spec.position, size
end

-- Where skin decor goes on a weapon: the front and back ends, and the height of the barrel line.
local function getDecorFrame(design)
	local front, back, frontY = math.huge, -math.huge, 0
	for _, spec in design.parts do
		local position, size = specBox(spec)
		if position.Z - size.Z / 2 < front then
			front = position.Z - size.Z / 2
			frontY = position.Y
		end
		back = math.max(back, position.Z + size.Z / 2)
	end
	local muzzle = design.attachments.Muzzle
	return front, back - front, if muzzle then muzzle.Y else frontY
end

-- Half the width of the weapon body at this point along it (the widest part that covers z near height y).
local function halfWidthAt(design, y, z)
	local half = 0
	for _, spec in design.parts do
		local position, size = specBox(spec)
		if math.abs(z - position.Z) <= size.Z / 2 and math.abs(y - position.Y) <= size.Y / 2 + SKIN_DECOR_REACH then
			half = math.max(half, size.X / 2)
		end
	end
	return if half > 0 then half else SKIN_DECOR_MIN_HALF_WIDTH
end

local function addDecor(model, design, entry, index, sideSign)
	local front, length, axisY = getDecorFrame(design)
	local size = entry.size
	if entry.len then
		size = Vector3.new(size.X, size.Y, entry.len * length)
	end
	local y = axisY + (entry.up or 0)
	local z = front + entry.t * length
	local half = halfWidthAt(design, axisY, z)
	local x = 0
	if entry.wrap then
		size = Vector3.new(half * 2 + size.X, size.Y, size.Z)
	elseif entry.side then
		x = sideSign * entry.side * (half + size.X / 2)
	end
	local rot = entry.rot or Vector3.zero
	local part = Instance.new(if entry.shape == "Wedge" then "WedgePart" else "Part")
	part.Name = SKIN_DECOR_PREFIX .. index .. if sideSign < 0 then "_L" else ""
	part.Size = size
	part.Color = entry.color
	part.Material = entry.material
	part.Transparency = entry.transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = model:GetPivot()
		* CFrame.new(x, y, z)
		* CFrame.Angles(math.rad(rot.X), math.rad(rot.Y * sideSign), math.rad(rot.Z * sideSign))
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = model.PrimaryPart
	constraint.Part1 = part
	constraint.Parent = part
	part.Parent = model
end

-- Applies a skin (Skins.luau) to a built model: recolors it, changes materials and adds the skin's extra
-- parts. Does nothing for nil, an unknown skin, or a skin that belongs to another weapon.
function WeaponModels.applySkin(model, weaponId, skinId)
	local skin = skinId and Skins.get(skinId)
	local design = WeaponDesigns.Weapons[weaponId]
	if not model or not model.PrimaryPart or not skin or not design or skin.weaponId ~= weaponId then
		return
	end
	for _, spec in design.parts do
		local part = model:FindFirstChild(spec.name)
		if part then
			local key = if spec.color == design.accent then "ACCENT" else spec.color
			part.Color = skin.colors[key] or part.Color
			part.Material = skin.materials[key] or part.Material
		end
	end
	for index, entry in skin.decor do
		if not (entry.noKnife and weaponId == "Knife") then
			addDecor(model, design, entry, index, 1)
			if entry.mirror then
				addDecor(model, design, entry, index, -1)
			end
		end
	end
end

-- The weapon's accent Color3 (white for an unknown id).
function WeaponModels.getAccent(weaponId)
	local design = WeaponDesigns.Weapons[weaponId]
	return if design then WeaponDesigns.Palette[design.accent] else Color3.new(1, 1, 1)
end

-- The bounding box of the weapon in model space: (cframe, size), or nil for an unknown id.
function WeaponModels.getBounds(weaponId)
	if not getTemplate(weaponId) then
		return nil
	end
	local box = bounds[weaponId]
	return box.cframe, box.size
end

-- Moves the model into the hand and welds it there. Parent the model to the character afterwards.
function WeaponModels.attachToHand(model, hand)
	model:PivotTo(hand.CFrame * GRIP_OFFSET)
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = model.PrimaryPart
	constraint.Part1 = hand
	constraint.Parent = model.PrimaryPart -- destroyed with the model
end

-- The Muzzle attachment of a built model, or nil.
function WeaponModels.getMuzzle(model)
	return model and model:FindFirstChild("Muzzle", true)
end

-- TESTING_MODE ModelReport: part count, bounding box size and muzzle position of every weapon.
function WeaponModels.report(maxParts)
	for _, weaponId in WeaponDesigns.Order do
		local model = getTemplate(weaponId)
		local count = 0
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				count += 1
			end
		end
		local _, size = WeaponModels.getBounds(weaponId)
		local muzzle = WeaponDesigns.Weapons[weaponId].attachments.Muzzle
		local line = string.format(
			"[ModelReport] %-12s parts %2d  size (%.2f, %.2f, %.2f)  muzzle %s",
			weaponId,
			count,
			size.X,
			size.Y,
			size.Z,
			if muzzle then string.format("(%.2f, %.2f, %.2f)", muzzle.X, muzzle.Y, muzzle.Z) else "none"
		)
		if count > maxParts then
			warn(line .. string.format("  OVER %d PARTS", maxParts))
		else
			print(line)
		end
	end
end

return WeaponModels
