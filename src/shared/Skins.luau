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

-- The dragon body kit shared by the dragon lines: a head around the muzzle (jaws, fangs, eyes, horns), back
-- ridges, wings and a tail. Everything above the barrel sits to the sides, so the sights stay clear.
-- p = { scale, bone, glow, wing } colors; ridgeMaterial is the material of the back ridges and wings.
local function dragonDecor(p, ridgeMaterial, ridgeTransparency)
	local metal = Enum.Material.Metal
	local neon = Enum.Material.Neon
	return {
		-- Head: upper and lower jaw around the muzzle, so shots come out of the mouth.
		{ t = 0.03, len = 0.16, up = 0.22, shape = "Wedge", size = Vector3.new(0.44, 0.22, 0), color = p.scale, material = metal, noKnife = true },
		{ t = 0.04, len = 0.13, up = -0.24, shape = "Wedge", size = Vector3.new(0.36, 0.2, 0), rot = Vector3.new(0, 0, 180), color = p.scale, material = metal, noKnife = true },
		{ t = 0, side = 1, mirror = true, up = 0.02, size = Vector3.new(0.06, 0.18, 0.06), color = p.bone, material = Enum.Material.SmoothPlastic, noKnife = true },
		{ t = 0.07, side = 1, mirror = true, up = 0.2, size = Vector3.new(0.05, 0.09, 0.16), color = p.glow, material = neon },
		-- Horns sweeping back, up and out.
		{ t = 0.15, side = 1, mirror = true, up = 0.5, size = Vector3.new(0.1, 0.14, 0.9), rot = Vector3.new(-24, 16, 0), color = p.bone, material = Enum.Material.SmoothPlastic },
		-- A glowing chest band.
		{ t = 0.27, len = 0.06, wrap = true, size = Vector3.new(0.12, 0.3, 0), color = p.glow, material = neon },
		-- Back ridges along both sides of the top.
		{ t = 0.3, len = 0.1, side = 1, mirror = true, up = 0.42, shape = "Wedge", size = Vector3.new(0.08, 0.5, 0), rot = Vector3.new(0, 0, -16), color = p.wing, material = ridgeMaterial, transparency = ridgeTransparency },
		{ t = 0.42, len = 0.08, side = 1, mirror = true, up = 0.36, shape = "Wedge", size = Vector3.new(0.08, 0.38, 0), rot = Vector3.new(0, 0, -16), color = p.wing, material = ridgeMaterial, transparency = ridgeTransparency },
		-- Wings spread out to the sides.
		{ t = 0.5, len = 0.2, side = 1, mirror = true, up = 0.3, shape = "Wedge", size = Vector3.new(0.06, 0.9, 0), rot = Vector3.new(0, 0, -62), color = p.wing, material = ridgeMaterial, transparency = ridgeTransparency },
		-- Tail spike off the back end.
		{ t = 1.03, len = 0.08, shape = "Wedge", size = Vector3.new(0.14, 0.24, 0), rot = Vector3.new(0, 180, 0), color = p.scale, material = metal },
	}
end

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
			-- Floating energy blades above both sides, each held by two posts.
			{ t = 0.3, len = 0.42, side = 1, mirror = true, up = 0.62, size = Vector3.new(0.08, 0.1, 0), rot = Vector3.new(0, 0, -20), color = rgb(60, 230, 255), material = Enum.Material.Neon },
			{ t = 0.16, side = 1, mirror = true, up = 0.42, size = Vector3.new(0.08, 0.4, 0.1), rot = Vector3.new(0, 0, -20), color = rgb(190, 200, 220), material = Enum.Material.Metal },
			{ t = 0.44, side = 1, mirror = true, up = 0.42, size = Vector3.new(0.08, 0.4, 0.1), rot = Vector3.new(0, 0, -20), color = rgb(190, 200, 220), material = Enum.Material.Metal },
		},
	},
	{
		name = "Frost Wyrm",
		rarity = "Epic",
		colors = { GM = rgb(200, 228, 245), BK = rgb(60, 100, 150), ST = rgb(235, 245, 255), LT = rgb(225, 242, 255), ACCENT = rgb(110, 220, 255) },
		materials = { GM = Enum.Material.Ice, LT = Enum.Material.Ice },
		decor = dragonDecor(
			{ scale = rgb(150, 200, 235), bone = rgb(240, 248, 255), glow = rgb(90, 220, 255), wing = rgb(170, 225, 255) },
			Enum.Material.Glass,
			0.25
		),
	},
	{
		name = "Inferno Drake",
		rarity = "Legendary",
		colors = { GM = rgb(120, 18, 22), BK = rgb(24, 12, 12), ST = rgb(255, 170, 60), LT = rgb(255, 120, 40), ACCENT = rgb(255, 90, 20) },
		materials = { ST = Enum.Material.Neon },
		decor = dragonDecor(
			{ scale = rgb(150, 24, 26), bone = rgb(245, 225, 180), glow = rgb(255, 140, 30), wing = rgb(40, 20, 22) },
			Enum.Material.Metal,
			0
		),
	},
}

local WEAPON_IDS = { "Pistol", "HeavyPistol", "SMG", "Shotgun", "AssaultRifle", "SniperRifle", "Knife" }

local DEFINITIONS = {}
for _, weaponId in WEAPON_IDS do
	for _, line in LINES do
		table.insert(DEFINITIONS, {
			id = weaponId .. "_" .. string.gsub(line.name, "%s", ""),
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
