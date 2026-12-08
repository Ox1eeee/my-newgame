-- WeaponModels: builds a simple Part model for each weapon (Handle, Barrel or Blade, and a Muzzle Attachment).
-- The server welds the equipped one to a character's RightHand; later phases reuse it for the view model.
local WeaponModels = {}

local GRIP_OFFSET = CFrame.new(0, -0.35, -0.3) -- Handle position relative to the RightHand

local DARK = Color3.fromRGB(45, 48, 56)
local MID = Color3.fromRGB(90, 96, 110)
local ACCENT = Color3.fromRGB(80, 200, 255)
local BLADE = Color3.fromRGB(210, 215, 225)

-- body = Handle size (Z is the length, barrel points along -Z); barrel = barrel size; extra = optional top part.
local SPECS = {
	Pistol = { body = Vector3.new(0.3, 0.6, 0.9), barrel = Vector3.new(0.22, 0.22, 0.5), color = DARK },
	HeavyPistol = { body = Vector3.new(0.35, 0.7, 1.1), barrel = Vector3.new(0.28, 0.28, 0.6), color = MID },
	SMG = { body = Vector3.new(0.35, 0.7, 1.5), barrel = Vector3.new(0.22, 0.22, 0.6), color = DARK },
	Shotgun = { body = Vector3.new(0.4, 0.55, 2.4), barrel = Vector3.new(0.3, 0.3, 1.1), color = MID },
	AssaultRifle = { body = Vector3.new(0.35, 0.7, 2.2), barrel = Vector3.new(0.2, 0.2, 0.9), color = DARK },
	SniperRifle = {
		body = Vector3.new(0.35, 0.6, 2.8),
		barrel = Vector3.new(0.2, 0.2, 1.6),
		extra = Vector3.new(0.3, 0.3, 1.0), -- scope
		color = MID,
	},
	Knife = { body = Vector3.new(0.25, 0.3, 0.6), blade = Vector3.new(0.08, 0.3, 1.1), color = DARK },
}

local function makePart(name, size, cframe, color, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false -- bullets never hit weapon models
	part.CanTouch = false
	part.Parent = parent
	return part
end

local function weld(a, b)
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = a
	constraint.Part1 = b
	constraint.Parent = a
end

-- A new, unparented Model for the weapon id, or nil for an unknown id.
function WeaponModels.build(weaponId)
	local spec = SPECS[weaponId]
	if not spec then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Weapon_" .. weaponId

	local handle = makePart("Handle", spec.body, CFrame.identity, spec.color, model)
	model.PrimaryPart = handle

	local front = spec.barrel or spec.blade
	local frontName = if spec.blade then "Blade" else "Barrel"
	local frontColor = if spec.blade then BLADE else spec.color
	local frontPart = makePart(
		frontName,
		front,
		CFrame.new(0, spec.body.Y / 4, -(spec.body.Z + front.Z) / 2),
		frontColor,
		model
	)
	weld(handle, frontPart)

	if spec.extra then
		local extra = makePart("Scope", spec.extra, CFrame.new(0, (spec.body.Y + spec.extra.Y) / 2, 0), ACCENT, model)
		weld(handle, extra)
	end

	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0, -front.Z / 2)
	muzzle.Parent = frontPart

	return model
end

-- Moves the model into the hand and welds it there. Parent the model to the character afterwards.
function WeaponModels.attachToHand(model, hand)
	model:PivotTo(hand.CFrame * GRIP_OFFSET)
	weld(model.PrimaryPart, hand) -- parented to the Handle, so it is destroyed with the model
end

-- The Muzzle attachment of a built model, or nil.
function WeaponModels.getMuzzle(model)
	return model and model:FindFirstChild("Muzzle", true)
end

return WeaponModels
