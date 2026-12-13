-- Server entry point: requires every server module in the order given in docs/DESIGN.md section 7.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
require(Shared:WaitForChild("Weapons"))
require(Shared:WaitForChild("Remotes"))
require(Shared:WaitForChild("Utils"))

local MODULE_ORDER = {
	"PlayerState",
	"ArenaService",
	"LobbyService",
	"SpawnService",
	"DamageService",
	"WeaponService",
	"DummyService",
	"QueueService",
	"MatchService",
	"RoundService",
	"DeathmatchService",
	"BuyService",
	"Security",
	"SkinService",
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

if Config.TESTING_MODE then
	require(Shared:WaitForChild("WeaponModels")).report(Config.WEAPON_MODEL_MAX_PARTS)
end

print(string.format("[%s] server started", Config.GAME_TITLE))
