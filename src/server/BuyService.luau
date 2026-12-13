-- BuyService: Validates buy requests during the buy phase and charges credits for weapons and armor.
-- Also handles the free Deathmatch loadout requests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Utils = require(Shared:WaitForChild("Utils"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local RoundService = require(script.Parent:WaitForChild("RoundService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))
local DeathmatchService = require(script.Parent:WaitForChild("DeathmatchService"))

local BuyService = {}

local limiter = Utils.createRateLimiter(Config.MAX_OTHER_REQUESTS_PER_SECOND)

-- True if the player may buy right now: team match, BuyPhase, alive, inside their own spawn room.
local function canBuy(player, state)
	if not state.inMatch or not state.team or not state.alive or RoundService.getPhase() ~= "BuyPhase" then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root ~= nil and humanoid ~= nil and humanoid.Health > 0 and ArenaService.isInSpawnRoom(state.team, root.Position)
end

-- BuyRequest(itemId): a weapon id (primary or sidearm) or an armor key from Config.Armor ("LIGHT" / "HEAVY").
-- Invalid requests are silently rejected.
local function onBuyRequest(player, itemId)
	local state = PlayerState.get(player)
	if not limiter:allow(player) or type(itemId) ~= "string" or not state or not canBuy(player, state) then
		return
	end

	local armor = Config.Armor[itemId]
	if armor then
		-- Armor sets the points (no stacking) and only if it is an upgrade.
		if armor.points <= state.armor or state.credits < armor.price then
			return
		end
		PlayerState.set(player, "credits", state.credits - armor.price)
		PlayerState.setArmor(player, armor.points)
		return
	end

	local weapon = Weapons.get(itemId)
	if not weapon or weapon.melee or (weapon.slot ~= Weapons.SLOT_PRIMARY and weapon.slot ~= Weapons.SLOT_SIDEARM) then
		return
	end
	-- One weapon per slot: a new one replaces the old one (no refund). Buying the one you hold does nothing.
	if state.loadout[Weapons.SLOT_KEYS[weapon.slot]] == itemId or state.credits < weapon.price then
		return
	end
	PlayerState.set(player, "credits", state.credits - weapon.price)
	WeaponService.giveWeapon(player, itemId)
end

-- LoadoutRequest(primary, sidearm): the free Deathmatch loadout for the next spawn. During the match intro (no damage
-- yet) it is given right away so the first life can use it too.
local function onLoadoutRequest(player, primaryId, sidearmId)
	local state = PlayerState.get(player)
	if not limiter:allow(player) or not state or type(primaryId) ~= "string" or type(sidearmId) ~= "string" then
		return
	end
	local primary, sidearm = Weapons.get(primaryId), Weapons.get(sidearmId)
	if not primary or primary.slot ~= Weapons.SLOT_PRIMARY or not sidearm or sidearm.slot ~= Weapons.SLOT_SIDEARM then
		return
	end
	state.dmChoice = { primary = primaryId, sidearm = sidearmId }
	if state.inMatch and state.team == nil and state.alive and MatchService.getState() == "MatchIntro" then
		DeathmatchService.applyLoadout(player)
		WeaponService.giveWeapon(player, sidearmId)
		WeaponService.giveWeapon(player, primaryId) -- equipped last
	end
end

function BuyService.Start()
	Remotes.get("BuyRequest").OnServerEvent:Connect(onBuyRequest)
	Remotes.get("LoadoutRequest").OnServerEvent:Connect(onLoadoutRequest)
	Players.PlayerRemoving:Connect(function(player)
		limiter:clear(player)
	end)
end

return BuyService
