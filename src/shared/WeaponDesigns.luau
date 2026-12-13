-- WeaponDesigns: the part tables from docs/ART_GUNS.md as data. WeaponModels builds every weapon from these.
-- Units are studs, relative to the Handle center (the grip) at the model origin. +X right, +Y up, -Z forward.
-- Each part: name, then either size (Block) or cylinder + diameter + length (a cylinder along Z), position,
-- optional rotX (degrees about X; negative leans the top toward the muzzle), a Palette key and a Materials key.
-- attachments: Muzzle (front of the barrel) and Eject (shell port). sight: the ADS sight point
-- (X = sightY, the height; Y = sightZ, along Z), nil for the knife.
local WeaponDesigns = {}

WeaponDesigns.Palette = {
	GM = Color3.fromRGB(52, 56, 64),
	BK = Color3.fromRGB(28, 30, 36),
	ST = Color3.fromRGB(150, 156, 166),
	LT = Color3.fromRGB(205, 210, 220),
	BRASS = Color3.fromRGB(230, 190, 80),
	TEAL = Color3.fromRGB(40, 210, 190),
	GOLD = Color3.fromRGB(255, 205, 50),
	LIME = Color3.fromRGB(140, 230, 70),
	MAGENTA = Color3.fromRGB(230, 80, 170),
	ICE = Color3.fromRGB(170, 215, 255),
	VIOLET = Color3.fromRGB(150, 90, 255),
	MINT = Color3.fromRGB(120, 255, 200),
}

WeaponDesigns.Materials = {
	Metal = Enum.Material.Metal,
	Plastic = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
}

-- Weapon ids in gallery order.
WeaponDesigns.Order = { "Pistol", "HeavyPistol", "SMG", "Shotgun", "AssaultRifle", "SniperRifle", "Knife" }

WeaponDesigns.Weapons = {
	Pistol = {
		accent = "TEAL",
		sight = Vector2.new(0.98, 0.2),
		attachments = {
			Muzzle = Vector3.new(0,0.72,-1.52),
			Eject = Vector3.new(0.2,0.8,-0.3),
		},
		parts = {
			{ name = "Handle", size = Vector3.new(0.35,1.0,0.55), position = Vector3.new(0,0,0), rotX = -12, color = "BK", material = "Plastic" },
			{ name = "Slide", size = Vector3.new(0.4,0.45,1.6), position = Vector3.new(0,0.72,-0.45), color = "GM", material = "Metal" },
			{ name = "Frame", size = Vector3.new(0.38,0.28,1.25), position = Vector3.new(0,0.38,-0.45), color = "BK", material = "Plastic" },
			{ name = "TriggerGuard", size = Vector3.new(0.1,0.1,0.5), position = Vector3.new(0,0.2,-0.55), color = "BK", material = "Plastic" },
			{ name = "Trigger", size = Vector3.new(0.08,0.22,0.08), position = Vector3.new(0,0.3,-0.4), color = "ST", material = "Metal" },
			{ name = "BarrelTip", cylinder = true, diameter = 0.18, length = 0.25, position = Vector3.new(0,0.72,-1.38), color = "ST", material = "Metal" },
			{ name = "FrontSight", size = Vector3.new(0.08,0.12,0.1), position = Vector3.new(0,0.99,-1.2), color = "BK", material = "Plastic" },
			{ name = "RearSight", size = Vector3.new(0.2,0.1,0.1), position = Vector3.new(0,0.98,0.2), color = "BK", material = "Plastic" },
			{ name = "AccentStripe", size = Vector3.new(0.42,0.07,0.9), position = Vector3.new(0,0.78,-0.45), color = "TEAL", material = "Neon" },
			{ name = "MagBase", size = Vector3.new(0.3,0.12,0.5), position = Vector3.new(0,-0.56,0.02), rotX = -12, color = "GM", material = "Metal" },
		},
	},
	HeavyPistol = {
		accent = "GOLD",
		sight = Vector2.new(1.17, 0.15),
		attachments = {
			Muzzle = Vector3.new(0,0.78,-2.2),
			Eject = Vector3.new(0.25,0.85,-0.3),
		},
		parts = {
			{ name = "Handle", size = Vector3.new(0.4,1.05,0.6), position = Vector3.new(0,0,0), rotX = -10, color = "BK", material = "Plastic" },
			{ name = "Slide", size = Vector3.new(0.5,0.55,1.95), position = Vector3.new(0,0.8,-0.6), color = "GM", material = "Metal" },
			{ name = "Frame", size = Vector3.new(0.44,0.32,1.5), position = Vector3.new(0,0.4,-0.55), color = "BK", material = "Plastic" },
			{ name = "TriggerGuard", size = Vector3.new(0.1,0.1,0.55), position = Vector3.new(0,0.2,-0.6), color = "BK", material = "Plastic" },
			{ name = "Trigger", size = Vector3.new(0.08,0.24,0.08), position = Vector3.new(0,0.3,-0.45), color = "ST", material = "Metal" },
			{ name = "Barrel", cylinder = true, diameter = 0.3, length = 0.5, position = Vector3.new(0,0.78,-1.8), color = "ST", material = "Metal" },
			{ name = "MuzzleBrake", size = Vector3.new(0.5,0.3,0.3), position = Vector3.new(0,0.78,-2.05), color = "BK", material = "Metal" },
			{ name = "TopRib", size = Vector3.new(0.18,0.08,1.6), position = Vector3.new(0,1.1,-0.6), color = "BK", material = "Metal" },
			{ name = "FrontSight", size = Vector3.new(0.1,0.14,0.1), position = Vector3.new(0,1.18,-1.45), color = "BK", material = "Plastic" },
			{ name = "RearSight", size = Vector3.new(0.26,0.12,0.12), position = Vector3.new(0,1.17,0.15), color = "BK", material = "Plastic" },
			{ name = "AccentStripe", size = Vector3.new(0.52,0.09,1.1), position = Vector3.new(0,0.85,-0.6), color = "GOLD", material = "Neon" },
			{ name = "MagBase", size = Vector3.new(0.34,0.14,0.55), position = Vector3.new(0,-0.6,0.05), rotX = -10, color = "GM", material = "Metal" },
		},
	},
	SMG = {
		accent = "LIME",
		sight = Vector2.new(1.16, -0.15),
		attachments = {
			Muzzle = Vector3.new(0,0.78,-2.95),
			Eject = Vector3.new(0.26,0.85,-0.3),
		},
		parts = {
			{ name = "Handle", size = Vector3.new(0.36,1.0,0.55), position = Vector3.new(0,0,0), rotX = -10, color = "BK", material = "Plastic" },
			{ name = "Body", size = Vector3.new(0.5,0.6,2.0), position = Vector3.new(0,0.7,-0.8), color = "GM", material = "Metal" },
			{ name = "TopRail", size = Vector3.new(0.2,0.1,1.4), position = Vector3.new(0,1.05,-0.8), color = "BK", material = "Metal" },
			{ name = "Shroud", size = Vector3.new(0.36,0.36,0.9), position = Vector3.new(0,0.78,-2.25), color = "BK", material = "Metal" },
			{ name = "BarrelTip", cylinder = true, diameter = 0.2, length = 0.2, position = Vector3.new(0,0.78,-2.8), color = "ST", material = "Metal" },
			{ name = "MagBox", size = Vector3.new(0.3,1.0,0.4), position = Vector3.new(0,-0.1,-0.95), color = "GM", material = "Metal" },
			{ name = "Stock", size = Vector3.new(0.3,0.35,0.7), position = Vector3.new(0,0.65,1.05), color = "BK", material = "Plastic" },
			{ name = "ForeGrip", size = Vector3.new(0.3,0.6,0.3), position = Vector3.new(0,0.1,-1.7), color = "BK", material = "Plastic" },
			{ name = "FrontSight", size = Vector3.new(0.1,0.16,0.1), position = Vector3.new(0,1.18,-1.6), color = "BK", material = "Plastic" },
			{ name = "RearSight", size = Vector3.new(0.2,0.12,0.1), position = Vector3.new(0,1.16,-0.15), color = "BK", material = "Plastic" },
			{ name = "AccentStripe", size = Vector3.new(0.52,0.1,1.2), position = Vector3.new(0,0.9,-0.8), color = "LIME", material = "Neon" },
		},
	},
	Shotgun = {
		accent = "MAGENTA",
		sight = Vector2.new(1.0, -0.3),
		attachments = {
			Muzzle = Vector3.new(0,0.8,-3.45),
			Eject = Vector3.new(0.28,0.85,-0.5),
		},
		parts = {
			{ name = "Handle", size = Vector3.new(0.36,1.0,0.55), position = Vector3.new(0,0,0), rotX = -10, color = "BK", material = "Plastic" },
			{ name = "Receiver", size = Vector3.new(0.55,0.6,1.2), position = Vector3.new(0,0.65,-0.45), color = "GM", material = "Metal" },
			{ name = "Barrel", cylinder = true, diameter = 0.34, length = 2.3, position = Vector3.new(0,0.8,-2.2), color = "ST", material = "Metal" },
			{ name = "MagTube", cylinder = true, diameter = 0.26, length = 2.0, position = Vector3.new(0,0.45,-2.05), color = "GM", material = "Metal" },
			{ name = "MagCap", cylinder = true, diameter = 0.3, length = 0.1, position = Vector3.new(0,0.45,-3.1), color = "ST", material = "Metal" },
			{ name = "Pump", size = Vector3.new(0.5,0.4,0.9), position = Vector3.new(0,0.42,-1.9), color = "BK", material = "Plastic" },
			{ name = "PumpRingA", size = Vector3.new(0.54,0.44,0.08), position = Vector3.new(0,0.42,-1.5), color = "MAGENTA", material = "Neon" },
			{ name = "PumpRingB", size = Vector3.new(0.54,0.44,0.08), position = Vector3.new(0,0.42,-2.3), color = "MAGENTA", material = "Neon" },
			{ name = "Stock", size = Vector3.new(0.42,0.62,1.2), position = Vector3.new(0,0.5,1.0), color = "BK", material = "Plastic" },
			{ name = "BeadSight", size = Vector3.new(0.08,0.1,0.08), position = Vector3.new(0,1.0,-3.25), color = "LT", material = "Plastic" },
			{ name = "RearNotch", size = Vector3.new(0.2,0.08,0.1), position = Vector3.new(0,1.0,-0.3), color = "BK", material = "Plastic" },
		},
	},
	AssaultRifle = {
		accent = "ICE",
		sight = Vector2.new(1.32, -0.25),
		attachments = {
			Muzzle = Vector3.new(0,0.7,-3.85),
			Eject = Vector3.new(0.26,0.85,-0.4),
		},
		parts = {
			{ name = "Handle", size = Vector3.new(0.36,1.0,0.55), position = Vector3.new(0,0,0), rotX = -12, color = "BK", material = "Plastic" },
			{ name = "Receiver", size = Vector3.new(0.5,0.65,1.5), position = Vector3.new(0,0.72,-0.6), color = "GM", material = "Metal" },
			{ name = "Handguard", size = Vector3.new(0.46,0.5,1.5), position = Vector3.new(0,0.68,-2.1), color = "BK", material = "Metal" },
			{ name = "Barrel", cylinder = true, diameter = 0.18, length = 0.7, position = Vector3.new(0,0.7,-3.2), color = "ST", material = "Metal" },
			{ name = "MuzzleBrake", size = Vector3.new(0.3,0.3,0.3), position = Vector3.new(0,0.7,-3.65), color = "BK", material = "Metal" },
			{ name = "Mag", size = Vector3.new(0.32,1.1,0.45), position = Vector3.new(0,-0.2,-0.75), rotX = -10, color = "GM", material = "Metal" },
			{ name = "Stock", size = Vector3.new(0.38,0.7,1.2), position = Vector3.new(0,0.58,1.05), color = "BK", material = "Plastic" },
			{ name = "ButtPad", size = Vector3.new(0.4,0.74,0.12), position = Vector3.new(0,0.58,1.7), color = "GM", material = "Plastic" },
			{ name = "TopRail", size = Vector3.new(0.2,0.1,2.0), position = Vector3.new(0,1.1,-0.85), color = "BK", material = "Metal" },
			{ name = "Optic", size = Vector3.new(0.3,0.34,0.5), position = Vector3.new(0,1.32,-0.5), color = "GM", material = "Metal" },
			{ name = "OpticLens", size = Vector3.new(0.22,0.22,0.05), position = Vector3.new(0,1.32,-0.78), color = "ICE", material = "Neon" },
			{ name = "ForeGrip", size = Vector3.new(0.28,0.5,0.28), position = Vector3.new(0,0.2,-2.0), color = "BK", material = "Plastic" },
			{ name = "AccentStripe", size = Vector3.new(0.48,0.1,1.0), position = Vector3.new(0,0.72,-2.1), color = "ICE", material = "Plastic" },
		},
	},
	SniperRifle = {
		accent = "VIOLET",
		sight = Vector2.new(1.4, 0.3),
		attachments = {
			Muzzle = Vector3.new(0,0.78,-4.45),
			Eject = Vector3.new(0.28,0.85,-0.3),
		},
		parts = {
			{ name = "Handle", size = Vector3.new(0.38,1.0,0.6), position = Vector3.new(0,0,0), rotX = -10, color = "BK", material = "Plastic" },
			{ name = "Receiver", size = Vector3.new(0.5,0.62,1.6), position = Vector3.new(0,0.72,-0.6), color = "GM", material = "Metal" },
			{ name = "Barrel", cylinder = true, diameter = 0.24, length = 2.6, position = Vector3.new(0,0.78,-2.7), color = "ST", material = "Metal" },
			{ name = "Brake", size = Vector3.new(0.38,0.38,0.45), position = Vector3.new(0,0.78,-4.2), color = "BK", material = "Metal" },
			{ name = "Stock", size = Vector3.new(0.42,0.8,1.5), position = Vector3.new(0,0.5,1.3), color = "BK", material = "Plastic" },
			{ name = "CheekRest", size = Vector3.new(0.3,0.25,0.8), position = Vector3.new(0,1.0,1.2), color = "GM", material = "Plastic" },
			{ name = "ButtPad", size = Vector3.new(0.44,0.84,0.12), position = Vector3.new(0,0.5,2.1), color = "GM", material = "Plastic" },
			{ name = "ScopeTube", cylinder = true, diameter = 0.42, length = 1.7, position = Vector3.new(0,1.4,-0.7), color = "BK", material = "Metal" },
			{ name = "ScopeFront", cylinder = true, diameter = 0.5, length = 0.15, position = Vector3.new(0,1.4,-1.62), color = "GM", material = "Metal" },
			{ name = "ScopeFrontLens", cylinder = true, diameter = 0.4, length = 0.04, position = Vector3.new(0,1.4,-1.71), color = "VIOLET", material = "Neon" },
			{ name = "ScopeRear", cylinder = true, diameter = 0.5, length = 0.15, position = Vector3.new(0,1.4,0.22), color = "GM", material = "Metal" },
			{ name = "ScopeMountA", size = Vector3.new(0.2,0.3,0.2), position = Vector3.new(0,1.15,-0.2), color = "GM", material = "Metal" },
			{ name = "ScopeMountB", size = Vector3.new(0.2,0.3,0.2), position = Vector3.new(0,1.15,-1.2), color = "GM", material = "Metal" },
			{ name = "BoltHandle", size = Vector3.new(0.4,0.1,0.1), position = Vector3.new(0.3,0.85,-0.1), color = "ST", material = "Metal" },
			{ name = "BoltKnob", size = Vector3.new(0.16,0.16,0.16), position = Vector3.new(0.52,0.85,-0.1), color = "ST", material = "Metal" },
			{ name = "Mag", size = Vector3.new(0.3,0.5,0.6), position = Vector3.new(0,0.2,-0.6), color = "GM", material = "Metal" },
			{ name = "BipodL", size = Vector3.new(0.06,0.06,0.9), position = Vector3.new(-0.14,0.45,-2.3), color = "GM", material = "Metal" },
			{ name = "BipodR", size = Vector3.new(0.06,0.06,0.9), position = Vector3.new(0.14,0.45,-2.3), color = "GM", material = "Metal" },
			{ name = "AccentStripe", size = Vector3.new(0.52,0.08,1.2), position = Vector3.new(0,0.8,-0.6), color = "VIOLET", material = "Neon" },
		},
	},
	Knife = {
		accent = "MINT",
		attachments = {},
		parts = {
			{ name = "Handle", size = Vector3.new(0.3,0.3,0.95), position = Vector3.new(0,0,0), color = "BK", material = "Plastic" },
			{ name = "Pommel", size = Vector3.new(0.34,0.34,0.14), position = Vector3.new(0,0,0.5), color = "ST", material = "Metal" },
			{ name = "Guard", size = Vector3.new(0.8,0.2,0.14), position = Vector3.new(0,0,-0.55), color = "ST", material = "Metal" },
			{ name = "Blade", size = Vector3.new(0.1,0.45,1.5), position = Vector3.new(0,0.05,-1.37), color = "LT", material = "Metal" },
			{ name = "BladeTip", size = Vector3.new(0.1,0.3,0.45), position = Vector3.new(0,0,-2.2), rotX = 35, color = "LT", material = "Metal" },
			{ name = "SpineAccent", size = Vector3.new(0.12,0.06,1.3), position = Vector3.new(0,0.3,-1.3), color = "MINT", material = "Neon" },
		},
	},
}

return WeaponDesigns
