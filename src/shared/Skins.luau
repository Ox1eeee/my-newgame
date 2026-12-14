-- Skins: every gun skin as data. Skins come in lines (themed collections); each line covers every weapon.
-- A line changes three things, all from basic Parts with no assets:
--   colors:    recolor by WeaponDesigns palette key: GM (body metal), BK (dark parts), ST (steel), LT (light),
--              and ACCENT (the weapon's accent strips and lenses). Keys left out keep the default color.
--   materials: the same keys, to an Enum.Material.
--   decor:     extra parts added to the gun, placed relative to its barrel line so one list fits every weapon.
-- Decor entry fields:
--   t      position along the weapon: 0 = the front tip, 1 = the back end (may go slightly below 0)
--   len    length along the weapon as a fraction of its total length (or size.Z in studs when len is nil)
--   size   Vector3 in studs: X = thickness sideways, Y = height, Z = length when len is nil
--   side   0 = centered, 1 = on the side of the body; mirror = true adds the same part on the other side
--   wrap   true: centered and as wide as the body plus size.X (a band around the gun)
--   up     studs above (+) or below (-) the barrel line
--   rot    Vector3 of degrees (X, Y, Z); Y and Z flip on the mirrored side. Z < 0 leans the top outward.
--   shape  "Block" (default) or "Wedge" (thin edge toward the front)
--   color, material, transparency; noKnife = true leaves the part off the knife
local Skins = {}

local rgb = Color3.fromRGB

-- Rarities, most common first. weight = crate odds in percent (they add up to 100). duplicateShards = shards
-- given for a duplicate. shardPrice = shards needed to buy a skin of this rarity directly.
Skins.Rarities = {
	{ id = "Common", color = rgb(170, 178, 190), weight = 60, duplicateShards = 10, shardPrice = 50 },
	{ id = "Rare", color = rgb(80, 150, 255), weight = 28, duplicateShards = 25, shardPrice = 150 },
	{ id = "Epic", color = rgb(190, 100, 255), weight = 10, duplicateShards = 75, shardPrice = 500 },
	{ id = "Legendary", color = rgb(255, 190, 60), weight = 2, duplicateShards = 250, shardPrice = 1500 },
}

local LINES = {
	{
		name = "Hazard",
		rarity = "Common",
		colors = { GM = rgb(245, 200, 40), BK = rgb(30, 30, 34), ST = rgb(70, 70, 76), LT = rgb(245, 200, 40), ACCENT = rgb(255, 90, 30) },
		materials = {},
		decor = {
			{ t = 0.14, wrap = true, size = Vector3.new(0.1, 0.5, 0.16), color = rgb(24, 24, 28), material = Enum.Material.SmoothPlastic },
			{ t = 0.24, wrap = true, size = Vector3.new(0.1, 0.5, 0.16), color = rgb(24, 24, 28), material = Enum.Material.SmoothPlastic },
			{ t = 0.34, wrap = true, size = Vector3.new(0.1, 0.5, 0.16), color = rgb(24, 24, 28), material = Enum.Material.SmoothPlastic },
		},
	},
	{
		name = "Voltline",
		rarity = "Rare",
		colors = { GM = rgb(24, 34, 70), BK = rgb(12, 16, 34), ST = rgb(190, 200, 220), LT = rgb(200, 215, 240), ACCENT = rgb(60, 230, 255) },
		materials = {},
		decor = {
			-- Energy rails along both sides.
			{ t = 0.3, len = 0.5, side = 1, mirror = true, size = Vector3.new(0.08, 0.14, 0), color = rgb(60, 230, 255), material = Enum.Material.Neon },
			{ t = 0.22, len = 0.3, side = 1, mirror = true, up = -0.2, size = Vector3.new(0.06, 0.08, 0), color = rgb(150, 240, 255), material = Enum.Material.Neon },
			-- Fork prongs above and below the muzzle.
			{ t = 0, up = 0.3, size = Vector3.new(0.18, 0.1, 1), color = rgb(190, 200, 220), material = Enum.Material.Metal, noKnife = true },
			{ t = 0, up = -0.3, size = Vector3.new(0.18, 0.1, 1), color = rgb(190, 200, 220), material = Enum.Material.Metal, noKnife = true },
			-- A floating energy blade above the gun, held by two posts.
			{ t = 0.3, len = 0.42, up = 0.75, size = Vector3.new(0.08, 0.1, 0), color = rgb(60, 230, 255), material = Enum.Material.Neon },
			{ t = 0.16, up = 0.55, size = Vector3.new(0.08, 0.4, 0.1), color = rgb(190, 200, 220), material = Enum.Material.Metal },
			{ t = 0.44, up = 0.55, size = Vector3.new(0.08, 0.4, 0.1), color = rgb(190, 200, 220), material = Enum.Material.Metal },
		},
	},
	{
		name = "Frostbite",
		rarity = "Epic",
		colors = { GM = rgb(225, 240, 250), BK = rgb(90, 130, 170), ST = rgb(170, 215, 245), LT = rgb(235, 248, 255), ACCENT = rgb(120, 220, 255) },
		materials = { GM = Enum.Material.Ice, LT = Enum.Material.Ice },
		decor = {
			-- Crystal shards growing up and out of both sides.
			{ t = 0.18, side = 1, mirror = true, up = 0.3, size = Vector3.new(0.16, 0.9, 0.24), rot = Vector3.new(-25, 0, -32), color = rgb(150, 220, 255), material = Enum.Material.Glass, transparency = 0.25 },
			{ t = 0.34, side = 1, mirror = true, up = 0.4, size = Vector3.new(0.18, 1.2, 0.28), rot = Vector3.new(-15, 0, -24), color = rgb(190, 235, 255), material = Enum.Material.Glass, transparency = 0.25 },
			{ t = 0.5, side = 1, mirror = true, up = 0.28, size = Vector3.new(0.14, 0.75, 0.22), rot = Vector3.new(-35, 0, -38), color = rgb(150, 220, 255), material = Enum.Material.Glass, transparency = 0.25 },
			-- An icicle under the barrel.
			{ t = 0.12, len = 0.22, up = -0.38, shape = "Wedge", size = Vector3.new(0.18, 0.4, 0), rot = Vector3.new(0, 0, 180), color = rgb(190, 235, 255), material = Enum.Material.Glass, transparency = 0.25, noKnife = true },
		},
	},
	{
		name = "Emberforge",
		rarity = "Legendary",
		colors = { GM = rgb(26, 22, 24), BK = rgb(12, 10, 12), ST = rgb(255, 170, 60), LT = rgb(255, 120, 40), ACCENT = rgb(255, 80, 20) },
		materials = { ST = Enum.Material.Neon },
		decor = {
			-- A molten core band around the body.
			{ t = 0.3, len = 0.12, wrap = true, size = Vector3.new(0.14, 0.24, 0), color = rgb(255, 120, 30), material = Enum.Material.Neon },
			-- Swept-back blade fins on top.
			{ t = 0.2, len = 0.22, side = 1, mirror = true, up = 0.45, shape = "Wedge", size = Vector3.new(0.09, 0.6, 0), rot = Vector3.new(0, 0, -14), color = rgb(40, 34, 36), material = Enum.Material.Metal },
			{ t = 0.44, len = 0.16, side = 1, mirror = true, up = 0.38, shape = "Wedge", size = Vector3.new(0.09, 0.45, 0), rot = Vector3.new(0, 0, -14), color = rgb(40, 34, 36), material = Enum.Material.Metal },
			-- A lower jaw blade under the barrel.
			{ t = 0.1, len = 0.2, up = -0.4, shape = "Wedge", size = Vector3.new(0.2, 0.44, 0), rot = Vector3.new(0, 0, 180), color = rgb(40, 34, 36), material = Enum.Material.Metal, noKnife = true },
			-- Glowing horns beside the muzzle.
			{ t = 0, side = 1, mirror = true, size = Vector3.new(0.1, 0.16, 0.9), rot = Vector3.new(0, 10, 0), color = rgb(255, 150, 40), material = Enum.Material.Neon, noKnife = true },
		},
	},
}

local WEAPON_IDS = { "Pistol", "HeavyPistol", "SMG", "Shotgun", "AssaultRifle", "SniperRifle", "Knife" }

local DEFINITIONS = {}
for _, weaponId in WEAPON_IDS do
	for _, line in LINES do
		table.insert(DEFINITIONS, {
			id = weaponId .. "_" .. line.name,
			weaponId = weaponId,
			name = line.name,
			rarity = line.rarity,
			colors = line.colors,
			materials = line.materials,
			decor = line.decor,
		})
	end
end

local byId = {}
local byWeapon = {}
local rarityById = {}
for index, rarity in Skins.Rarities do
	rarity.order = index
	rarityById[rarity.id] = rarity
end
for _, definition in DEFINITIONS do
	table.freeze(definition)
	byId[definition.id] = definition
	byWeapon[definition.weaponId] = byWeapon[definition.weaponId] or {}
	table.insert(byWeapon[definition.weaponId], definition)
end

Skins.List = DEFINITIONS

-- The skin with this id, or nil.
function Skins.get(skinId)
	return byId[skinId]
end

-- The skins of a weapon, most common first ({} for an unknown weapon).
function Skins.getForWeapon(weaponId)
	return byWeapon[weaponId] or {}
end

-- The rarity entry ({ id, color, weight, duplicateShards, shardPrice, order }) for a rarity id, or nil.
function Skins.getRarity(rarityId)
	return rarityById[rarityId]
end

return Skins
