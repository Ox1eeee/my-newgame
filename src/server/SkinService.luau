-- SkinService: owns every player's skins: which skins they own, the skin equipped on each weapon, and their
-- shards. Saved in a DataStore between sessions. Clients only ask to equip; the server decides what is owned.
-- With TESTING_MODE on, every skin counts as owned (nothing extra is saved).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Skins = require(Shared:WaitForChild("Skins"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Utils = require(Shared:WaitForChild("Utils"))

local SkinService = {}

local limiter = Utils.createRateLimiter(Config.MAX_OTHER_REQUESTS_PER_SECOND)
local store = nil -- nil when DataStores are unavailable (Studio without API access): skins then last one session
local profiles = {} -- [Player] = { owned = { [skinId] = true }, equipped = { [weaponId] = skinId }, shards, loaded, dirty }

local function key(player)
	return "u_" .. player.UserId
end

-- Keeps only what is still valid: known skins, equipped skins that are owned and match their weapon.
local function sanitize(data)
	local profile = { owned = {}, equipped = {}, savedEquipped = {}, shards = 0 }
	if type(data) ~= "table" then
		return profile
	end
	if type(data.owned) == "table" then
		for _, skinId in data.owned do
			if type(skinId) == "string" and Skins.get(skinId) then
				profile.owned[skinId] = true
			end
		end
	end
	if type(data.equipped) == "table" then
		for weaponId, skinId in data.equipped do
			local skin = type(skinId) == "string" and Skins.get(skinId)
			if skin and skin.weaponId == weaponId and profile.owned[skinId] then
				profile.equipped[weaponId] = skinId
				profile.savedEquipped[weaponId] = skinId
			end
		end
	end
	if Utils.isFiniteNumber(data.shards) then
		profile.shards = math.max(0, math.floor(data.shards))
	end
	return profile
end

-- forSave leaves out equipped skins that are not really owned (TESTING_MODE lets you equip any skin): their
-- weapons keep the selection that was saved before.
local function serialize(profile, forSave)
	local owned = {}
	for skinId in profile.owned do
		table.insert(owned, skinId)
	end
	table.sort(owned)
	local equipped = {}
	for weaponId, skinId in profile.equipped do
		if not forSave or profile.owned[skinId] then
			equipped[weaponId] = skinId
		elseif profile.savedEquipped[weaponId] then
			equipped[weaponId] = profile.savedEquipped[weaponId]
		end
	end
	return { owned = owned, equipped = equipped, shards = profile.shards }
end

function SkinService.owns(player, skinId)
	local profile = profiles[player]
	if not profile or not Skins.get(skinId) then
		return false
	end
	return Config.TESTING_MODE or profile.owned[skinId] == true
end

-- The skin id equipped on a weapon, or nil for the default look.
function SkinService.getEquipped(player, weaponId)
	local profile = profiles[player]
	return profile and profile.equipped[weaponId]
end

local function send(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = serialize(profile)
	if Config.TESTING_MODE then
		data.owned = {}
		for _, skin in Skins.List do
			table.insert(data.owned, skin.id)
		end
	end
	Remotes.get("SkinsUpdate"):FireClient(player, data)
end

local function save(player)
	local profile = profiles[player]
	-- Never save a profile that failed to load: it would overwrite the player's real data with an empty one.
	if not store or not profile or not profile.loaded or not profile.dirty then
		return
	end
	local data = serialize(profile, true)
	for attempt = 1, Config.SKINS_SAVE_RETRIES do
		local ok, err = pcall(store.SetAsync, store, key(player), data)
		if ok then
			profile.dirty = false
			return
		end
		warn(string.format("[SkinService] save failed for %s (try %d): %s", player.Name, attempt, tostring(err)))
		task.wait(1)
	end
end

local function load(player)
	local profile = sanitize(nil)
	profile.loaded = store == nil
	if store then
		local ok, data = pcall(store.GetAsync, store, key(player))
		if ok then
			profile = sanitize(data)
			profile.loaded = true
		else
			warn(string.format("[SkinService] load failed for %s: %s", player.Name, tostring(data)))
		end
	end
	if player.Parent ~= Players then
		return -- left while loading
	end
	profiles[player] = profile
	send(player)
end

local function onEquipRequest(player, weaponId, skinId)
	if not limiter:allow(player) then
		return
	end
	local profile = profiles[player]
	if not profile or type(weaponId) ~= "string" or not Weapons.get(weaponId) then
		return
	end
	if skinId ~= nil then
		local skin = type(skinId) == "string" and Skins.get(skinId)
		if not skin or skin.weaponId ~= weaponId or not SkinService.owns(player, skinId) then
			return
		end
	end
	if profile.equipped[weaponId] ~= skinId then
		profile.equipped[weaponId] = skinId
		if skinId == nil or profile.owned[skinId] then
			profile.savedEquipped[weaponId] = skinId
			profile.dirty = true
		end
	end
	send(player)
end

function SkinService.Start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.SKINS_DATASTORE)
	end)
	if ok then
		store = result
	else
		warn("[SkinService] DataStore unavailable, skins will not be saved: " .. tostring(result))
	end

	Remotes.get("SkinEquipRequest").OnServerEvent:Connect(onEquipRequest)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(load, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
		limiter:clear(player)
	end)
	-- Shutdown: hold the server open until every save has finished (Roblox allows up to 30 seconds).
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				save(player)
				pending -= 1
			end)
		end
		while pending > 0 do
			task.wait(0.1)
		end
	end)
end

return SkinService
