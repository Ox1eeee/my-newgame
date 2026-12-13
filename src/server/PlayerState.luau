-- PlayerState: Holds each player's server-side match data (team, credits, armor, loadout, kills, deaths, assists).
-- The server's single record of who has what; other services read and change it through here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Weapons = require(Shared:WaitForChild("Weapons"))

local PlayerState = {}

PlayerState.ARMOR_ATTRIBUTE = "Armor"

local states = {}

local function newState()
	return {
		team = nil, -- "Blue" | "Orange" | nil (lobby or DM)
		inMatch = false, -- false = in the lobby (PvP off)
		alive = false,
		loadout = { primary = nil, sidearm = Weapons.DEFAULT_SIDEARM, knife = Weapons.DEFAULT_KNIFE },
		equippedSlot = Weapons.SLOT_SIDEARM,
		lastSlot = Weapons.SLOT_KNIFE,
		ammo = {}, -- [weaponId] = { mag, reserve }
		infiniteAmmo = false,
		armor = 0,
		credits = Config.STARTING_CREDITS,
		kills = 0,
		deaths = 0,
		assists = 0,
		damageDealtThisRound = 0,
		recentDamagers = {}, -- [attacker Player] = { { time, amount }, ... }
		crouching = false,
		ads = false,
		dmChoice = table.clone(Config.DM_DEFAULT_LOADOUT), -- Deathmatch loadout for the next spawn (kept between matches)
		protectedUntil = 0, -- Deathmatch spawn protection (os.clock time)
	}
end

-- StateUpdate { health, maxHealth, armor, equippedSlot } for the HUD.
function PlayerState.sendState(player)
	local state = states[player]
	if not state or player.Parent ~= Players then
		return
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	Remotes.get("StateUpdate"):FireClient(player, {
		health = if humanoid then math.ceil(humanoid.Health) else 0,
		maxHealth = if humanoid then humanoid.MaxHealth else Config.MAX_HEALTH,
		armor = math.ceil(state.armor),
		equippedSlot = state.equippedSlot,
	})
end

function PlayerState.sendCredits(player)
	local state = states[player]
	if state and player.Parent == Players then
		Remotes.get("CreditsUpdate"):FireClient(player, state.credits)
	end
end

local function create(player)
	states[player] = newState()
	player:SetAttribute(PlayerState.ARMOR_ATTRIBUTE, 0)
	PlayerState.sendCredits(player)
end

-- Clears everything a match changed (team, stats, credits, armor, protection) so the next match starts clean.
-- The loadout is restored by WeaponService on the next lobby spawn; dmChoice is kept on purpose (last selection).
function PlayerState.resetMatchState(player)
	local state = states[player]
	if not state then
		return
	end
	state.inMatch = false
	state.team = nil
	state.kills, state.deaths, state.assists = 0, 0, 0
	state.damageDealtThisRound = 0
	state.recentDamagers = {}
	state.reachedTargetAt = nil
	state.protectedUntil = 0
	state.infiniteAmmo = false
	state.credits = Config.STARTING_CREDITS
	PlayerState.sendCredits(player)
	PlayerState.setArmor(player, 0)
end

-- The player's state table, or nil if they have left.
function PlayerState.get(player)
	return states[player]
end

-- Sets one field. Armor also updates the player's Armor attribute; credits are clamped to MAX_CREDITS.
function PlayerState.set(player, key, value)
	local state = states[player]
	if not state then
		return
	end
	if key == "armor" then
		PlayerState.setArmor(player, value)
	elseif key == "credits" then
		state.credits = math.clamp(value, 0, Config.MAX_CREDITS)
		PlayerState.sendCredits(player)
	else
		state[key] = value
		if key == "equippedSlot" then
			PlayerState.sendState(player)
		end
	end
end

function PlayerState.setArmor(player, value)
	local state = states[player]
	if state then
		state.armor = math.max(0, value)
		player:SetAttribute(PlayerState.ARMOR_ATTRIBUTE, state.armor)
		PlayerState.sendState(player)
	end
end

-- Id of the weapon in the equipped slot, or nil.
function PlayerState.getEquippedWeaponId(player)
	local state = states[player]
	return state and state.loadout[Weapons.SLOT_KEYS[state.equippedSlot]]
end

-- { mag, reserve } for a weapon, created full the first time it is asked for.
function PlayerState.getAmmo(player, weaponId)
	local state = states[player]
	local weapon = Weapons.get(weaponId)
	if not state or not weapon or weapon.melee then
		return nil
	end
	if not state.ammo[weaponId] then
		state.ammo[weaponId] = { mag = weapon.mag, reserve = weapon.reserve }
	end
	return state.ammo[weaponId]
end

-- Refills a weapon's mag and reserve.
function PlayerState.fillAmmo(player, weaponId)
	local state = states[player]
	local weapon = Weapons.get(weaponId)
	if state and weapon and not weapon.melee then
		state.ammo[weaponId] = { mag = weapon.mag, reserve = weapon.reserve }
	end
end

function PlayerState.isCrouching(player)
	local state = states[player]
	return state ~= nil and state.crouching
end

function PlayerState.Start()
	Players.PlayerAdded:Connect(create)
	for _, player in Players:GetPlayers() do
		if not states[player] then
			create(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return PlayerState
