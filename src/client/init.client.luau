-- Client entry point: requires every client module in the order given in docs/DESIGN.md section 7.
-- The modules are empty for now; later phases fill them in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
require(Shared:WaitForChild("Weapons"))
require(Shared:WaitForChild("Remotes"))
require(Shared:WaitForChild("Utils"))

local MODULE_ORDER = {
	"InputController",
	"CameraController",
	"MovementController",
	"ViewModel",
	"WeaponController",
	"MobileControls",
	"HudController",
	"Crosshair",
	"KillFeed",
	"Scoreboard",
	"BuyMenu",
	"SettingsMenu",
	"SpectateController",
	"QueueUI",
}

local modules = {}
for _, name in MODULE_ORDER do
	modules[name] = require(script:WaitForChild(name))
end

-- Modules that need to set something up expose Start(); they run in the same order.
for _, name in MODULE_ORDER do
	local module = modules[name]
	if type(module.Start) == "function" then
		module.Start()
	end
end

print(string.format("[%s] client started", Config.GAME_TITLE))
