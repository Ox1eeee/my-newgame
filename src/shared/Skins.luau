-- Skins: every gun skin as data. A skin recolors a weapon's parts by WeaponDesigns palette key: GM (body metal),
-- BK (dark parts), ST (steel), LT (light), and ACCENT (the weapon's accent strips and lenses). Keys a skin
-- leaves out keep the default color. No assets: skins are colors only.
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

local function skin(weaponId, name, rarity, colors)
	return { id = weaponId .. "_" .. string.gsub(name, "%s", ""), weaponId = weaponId, name = name, rarity = rarity, colors = colors }
end

local DEFINITIONS = {
	skin("Pistol", "Sandstorm", "Common", { GM = rgb(196, 170, 120), BK = rgb(92, 78, 56) }),
	skin("Pistol", "Deep Sea", "Rare", { GM = rgb(30, 80, 140), BK = rgb(14, 30, 60), ACCENT = rgb(80, 220, 255) }),
	skin("Pistol", "Venom", "Epic", { GM = rgb(60, 20, 90), BK = rgb(24, 10, 36), ACCENT = rgb(150, 255, 60) }),
	skin("Pistol", "Solar Flare", "Legendary", { GM = rgb(250, 240, 225), BK = rgb(40, 30, 24), ST = rgb(255, 200, 80), ACCENT = rgb(255, 110, 30) }),

	skin("HeavyPistol", "Gunmetal Red", "Common", { GM = rgb(120, 40, 40), BK = rgb(40, 20, 20) }),
	skin("HeavyPistol", "Arctic", "Rare", { GM = rgb(225, 232, 240), BK = rgb(120, 140, 165), ACCENT = rgb(120, 200, 255) }),
	skin("HeavyPistol", "Royal", "Epic", { GM = rgb(50, 30, 110), BK = rgb(20, 14, 44), ST = rgb(230, 190, 90), ACCENT = rgb(255, 215, 90) }),
	skin("HeavyPistol", "Molten", "Legendary", { GM = rgb(30, 26, 26), BK = rgb(12, 10, 10), ST = rgb(255, 150, 60), ACCENT = rgb(255, 70, 20) }),

	skin("SMG", "Olive", "Common", { GM = rgb(96, 108, 70), BK = rgb(44, 50, 34) }),
	skin("SMG", "Bubblegum", "Rare", { GM = rgb(255, 150, 200), BK = rgb(110, 50, 90), ACCENT = rgb(120, 255, 240) }),
	skin("SMG", "Circuit", "Epic", { GM = rgb(20, 44, 40), BK = rgb(10, 20, 20), ST = rgb(200, 210, 215), ACCENT = rgb(0, 255, 170) }),
	skin("SMG", "Hornet", "Legendary", { GM = rgb(255, 205, 40), BK = rgb(18, 18, 20), ST = rgb(40, 40, 44), ACCENT = rgb(255, 255, 255) }),

	skin("Shotgun", "Walnut", "Common", { GM = rgb(90, 96, 104), BK = rgb(120, 78, 46) }),
	skin("Shotgun", "Coral", "Rare", { GM = rgb(250, 120, 100), BK = rgb(70, 40, 50), ACCENT = rgb(255, 230, 120) }),
	skin("Shotgun", "Toxic", "Epic", { GM = rgb(40, 56, 30), BK = rgb(16, 22, 14), ST = rgb(170, 190, 150), ACCENT = rgb(190, 255, 40) }),
	skin("Shotgun", "Dragon", "Legendary", { GM = rgb(170, 24, 30), BK = rgb(24, 12, 12), ST = rgb(240, 200, 90), ACCENT = rgb(255, 170, 40) }),

	skin("AssaultRifle", "Desert", "Common", { GM = rgb(200, 176, 130), BK = rgb(110, 92, 64) }),
	skin("AssaultRifle", "Cobalt", "Rare", { GM = rgb(40, 90, 200), BK = rgb(18, 30, 70), ACCENT = rgb(150, 220, 255) }),
	skin("AssaultRifle", "Nebula", "Epic", { GM = rgb(70, 30, 120), BK = rgb(20, 14, 50), ST = rgb(200, 170, 255), ACCENT = rgb(255, 90, 220) }),
	skin("AssaultRifle", "Aurum", "Legendary", { GM = rgb(240, 200, 80), BK = rgb(250, 248, 240), ST = rgb(255, 230, 150), ACCENT = rgb(120, 230, 255) }),

	skin("SniperRifle", "Forest", "Common", { GM = rgb(60, 90, 60), BK = rgb(30, 44, 30) }),
	skin("SniperRifle", "Glacier", "Rare", { GM = rgb(200, 230, 245), BK = rgb(70, 110, 150), ACCENT = rgb(90, 190, 255) }),
	skin("SniperRifle", "Phantom", "Epic", { GM = rgb(26, 26, 34), BK = rgb(10, 10, 14), ST = rgb(120, 120, 140), ACCENT = rgb(255, 60, 90) }),
	skin("SniperRifle", "Prism", "Legendary", { GM = rgb(245, 245, 250), BK = rgb(80, 60, 200), ST = rgb(60, 220, 200), ACCENT = rgb(255, 80, 200) }),

	skin("Knife", "Rust", "Common", { BK = rgb(110, 60, 36), LT = rgb(180, 150, 130) }),
	skin("Knife", "Sapphire", "Rare", { BK = rgb(20, 40, 100), LT = rgb(110, 170, 255), ACCENT = rgb(200, 235, 255) }),
	skin("Knife", "Amethyst", "Epic", { BK = rgb(40, 20, 70), ST = rgb(200, 170, 255), LT = rgb(180, 110, 255), ACCENT = rgb(255, 130, 240) }),
	skin("Knife", "Ember", "Legendary", { BK = rgb(20, 16, 16), ST = rgb(255, 190, 80), LT = rgb(255, 120, 40), ACCENT = rgb(255, 230, 120) }),
}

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
