-- Weapons: the full table of weapon stats (docs/DESIGN.md section 5) and helpers to look weapons up.
-- Every weapon tuning number lives here; nothing else may hardcode them.
local Weapons = {}

Weapons.SLOT_PRIMARY = 1
Weapons.SLOT_SIDEARM = 2
Weapons.SLOT_KNIFE = 3
Weapons.SLOT_KEYS = { "primary", "sidearm", "knife" } -- loadout field for each slot number

Weapons.DEFAULT_SIDEARM = "Pistol"
Weapons.DEFAULT_KNIFE = "Knife"

-- Each shot's sideways kick comes from a per-weapon pattern with this many entries.
Weapons.RECOIL_PATTERN_LENGTH = 30

-- Values shared by every gun unless a weapon overrides them.
local GUN_DEFAULTS = {
	pellets = 1,
	bloomRecoverDelay = 0.3, -- seconds without firing before bloom starts to recover
	bloomRecoverRate = 6, -- degrees per second
	recoilRecover = 8, -- degrees per second
	recoilRecoverDelay = 0.12, -- seconds without firing before the camera recovers
	maxRange = 400, -- studs
}

-- Units: damage per bullet (or per pellet), rof in shots per second, reloadTime in seconds,
-- spread / bloom / recoil in degrees, falloff ranges in studs (damage scales linearly from 1 at
-- fullRange down to farMult at farRange), adsFov in degrees.
local DEFINITIONS = {
	{
		id = "Pistol",
		displayName = "Pistol",
		slot = Weapons.SLOT_SIDEARM,
		price = 0,
		damage = { body = 26, head = 78, limb = 22 },
		rof = 6.5,
		auto = false,
		mag = 12,
		reserve = 36,
		reloadTime = 1.5,
		spread = 0.4,
		bloomPerShot = 0.6,
		bloomMax = 3.0,
		recoil = { pitch = 1.0, yaw = 0.3 },
		moveSpeedMult = 1.00,
		falloff = { fullRange = 40, farRange = 120, farMult = 0.75 },
		adsFov = 70,
		adsSpreadMult = 0.8,
	},
	{
		id = "HeavyPistol",
		displayName = "Heavy Pistol",
		slot = Weapons.SLOT_SIDEARM,
		price = 500,
		damage = { body = 55, head = 150, limb = 46 },
		rof = 2.2,
		auto = false,
		mag = 7,
		reserve = 21,
		reloadTime = 2.0,
		spread = 0.3,
		bloomPerShot = 1.2,
		bloomMax = 4.0,
		recoil = { pitch = 2.4, yaw = 0.5 },
		moveSpeedMult = 1.00,
		falloff = { fullRange = 50, farRange = 140, farMult = 0.80 },
		adsFov = 70,
		adsSpreadMult = 0.8,
	},
	{
		id = "SMG",
		displayName = "SMG",
		slot = Weapons.SLOT_PRIMARY,
		price = 1000,
		damage = { body = 18, head = 36, limb = 15 },
		rof = 12,
		auto = true,
		mag = 25,
		reserve = 75,
		reloadTime = 2.2,
		spread = 0.6,
		bloomPerShot = 0.35,
		bloomMax = 4.5,
		recoil = { pitch = 0.7, yaw = 0.4 },
		moveSpeedMult = 1.00,
		falloff = { fullRange = 30, farRange = 90, farMult = 0.60 },
		adsFov = 70,
		adsSpreadMult = 0.85,
	},
	{
		id = "Shotgun",
		displayName = "Shotgun",
		slot = Weapons.SLOT_PRIMARY,
		price = 1100,
		damage = { body = 11, head = 22, limb = 9 }, -- per pellet
		pellets = 8,
		rof = 1.1,
		auto = false,
		mag = 5,
		reserve = 20,
		reloadTime = 3.0,
		spread = 3.5, -- the cone the 8 pellets land in
		bloomPerShot = 0,
		bloomMax = 0,
		recoil = { pitch = 4.0, yaw = 0.5 },
		moveSpeedMult = 0.93,
		falloff = { fullRange = 25, farRange = 60, farMult = 0.15 }, -- per pellet
		adsFov = 75,
		adsSpreadMult = 0.9,
	},
	{
		id = "AssaultRifle",
		displayName = "Assault Rifle",
		slot = Weapons.SLOT_PRIMARY,
		price = 2700,
		damage = { body = 28, head = 84, limb = 23 },
		rof = 9.5,
		auto = true,
		mag = 30,
		reserve = 90,
		reloadTime = 2.5,
		spread = 0.25,
		bloomPerShot = 0.45,
		bloomMax = 5.0,
		recoil = { pitch = 0.9, yaw = 0.35 },
		moveSpeedMult = 0.92,
		falloff = { fullRange = 50, farRange = 160, farMult = 0.80 },
		adsFov = 60,
		adsSpreadMult = 0.6,
	},
	{
		id = "SniperRifle",
		displayName = "Sniper Rifle",
		slot = Weapons.SLOT_PRIMARY,
		price = 4300,
		damage = { body = 95, head = 250, limb = 75 },
		rof = 0.7,
		auto = false,
		mag = 5,
		reserve = 15,
		reloadTime = 3.5,
		spread = 5.0, -- unscoped
		scopedSpread = 0.0, -- scoped and standing; moving / airborne still apply the usual multipliers
		bloomPerShot = 0,
		bloomMax = 0,
		recoil = { pitch = 6.0, yaw = 0.3 },
		moveSpeedMult = 0.85,
		scopedMoveSpeedMult = 0.5,
		falloff = { fullRange = 200, farRange = 400, farMult = 1.0 },
		adsFov = 20,
		scopeOverlay = true,
	},
	{
		id = "Knife",
		displayName = "Knife",
		slot = Weapons.SLOT_KNIFE,
		price = 0,
		melee = true,
		meleeRange = 7, -- studs
		cooldown = 0.6, -- seconds
		damage = { front = 40, back = 100 },
		backstabConeDegrees = 100, -- "from behind" = the victim is looking away within this cone
		moveSpeedMult = 1.08,
	},
}

local byId = {}
local bySlot = {}
Weapons.List = {}

for _, weapon in DEFINITIONS do
	if not weapon.melee then
		for key, value in GUN_DEFAULTS do
			if weapon[key] == nil then
				weapon[key] = value
			end
		end
	end
	table.freeze(weapon)
	byId[weapon.id] = weapon
	bySlot[weapon.slot] = bySlot[weapon.slot] or {}
	table.insert(bySlot[weapon.slot], weapon)
	table.insert(Weapons.List, weapon)
end

-- The weapon with this id (e.g. "AssaultRifle"), or nil.
function Weapons.get(id)
	return byId[id]
end

-- Damage multiplier at a distance: 1 up to fullRange, then linear down to farMult at farRange and beyond.
function Weapons.getFalloffMultiplier(weapon, distance)
	local falloff = weapon.falloff
	if not falloff or distance <= falloff.fullRange then
		return 1
	end
	if distance >= falloff.farRange then
		return falloff.farMult
	end
	local t = (distance - falloff.fullRange) / (falloff.farRange - falloff.fullRange)
	return 1 + (falloff.farMult - 1) * t
end

-- Every gun (all weapons except melee), in table order.
-- The weapon's 30-entry sideways recoil pattern in degrees (deterministic, so players can learn it).
-- Seeded per weapon id: a slow sine drift plus a small seeded wobble, scaled by recoil.yaw.
local recoilPatterns = {}
function Weapons.getRecoilPattern(weapon)
	local pattern = recoilPatterns[weapon.id]
	if pattern then
		return pattern
	end
	local seed = 0
	for index = 1, #weapon.id do
		seed = (seed * 31 + string.byte(weapon.id, index)) % 2147483647
	end
	local random = Random.new(seed)
	local phase = random:NextNumber() * 2 * math.pi
	pattern = {}
	for shot = 1, Weapons.RECOIL_PATTERN_LENGTH do
		local drift = math.sin(phase + shot * 0.35)
		local wobble = random:NextNumber(-0.5, 0.5)
		pattern[shot] = weapon.recoil.yaw * (drift + wobble)
	end
	recoilPatterns[weapon.id] = pattern
	return pattern
end

function Weapons.getGuns()
	local guns = {}
	for _, weapon in Weapons.List do
		if not weapon.melee then
			table.insert(guns, weapon)
		end
	end
	return guns
end

-- Every weapon in a slot (1 primary, 2 sidearm, 3 knife), in table order. Empty list if none.
function Weapons.getBySlot(slot)
	return bySlot[slot] or {}
end

return Weapons
