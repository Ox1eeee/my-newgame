-- PlayerState: Holds each player's server-side match data (team, credits, armor, loadout, kills, deaths, assists).
-- The server's single record of who has what; other services read and change it through here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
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
	}
end

local function create(player)
	states[player] = newState()
	player:SetAttribute(PlayerState.ARMOR_ATTRIBUTE, 0)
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
	else
		state[key] = value
	end
end

function PlayerState.setArmor(player, value)
	local state = states[player]
	if state then
		state.armor = math.max(0, value)
		player:SetAttribute(PlayerState.ARMOR_ATTRIBUTE, state.armor)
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
