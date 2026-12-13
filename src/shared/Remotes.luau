-- Remotes: the one place that defines every RemoteEvent. The server creates them in
-- ReplicatedStorage.Remotes; clients wait for the server's copies. Use Remotes.get(name).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local FOLDER_NAME = "Remotes"

-- Client -> server requests.
Remotes.CLIENT_TO_SERVER = {
	"FireRequest", -- (origin, direction, clientTime)
	"ReloadRequest",
	"EquipRequest", -- (slot)
	"CrouchState", -- (bool)
	"AdsState", -- (bool)
	"BuyRequest", -- (itemId)
	"LoadoutRequest", -- (primary, sidearm)
	"QueueRequest", -- (modeId or nil)
	"SkinEquipRequest", -- (weaponId, skinId or nil for the default look)
	"DebugTeleport", -- TESTING_MODE only: F9 toggles lobby <-> arena center
	"DebugCycleWeapon", -- TESTING_MODE only: F5 puts the next weapon in the primary slot
}

-- Server -> client updates.
Remotes.SERVER_TO_CLIENT = {
	"StateUpdate",
	"AmmoUpdate",
	"CreditsUpdate",
	"LoadoutUpdate",
	"RoundUpdate",
	"ScoreUpdate",
	"KillFeed",
	"ShotFx",
	"HitConfirm",
	"DamageTaken",
	"DamageNumber",
	"QueueUpdate",
	"MatchResult",
	"SpectateTarget",
	"SkinsUpdate", -- ({ owned = {skinId}, equipped = { [weaponId] = skinId }, shards })
}

local known = {}
for _, list in { Remotes.CLIENT_TO_SERVER, Remotes.SERVER_TO_CLIENT } do
	for _, name in list do
		known[name] = true
	end
end

local folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		for name in known do
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		folder.Parent = ReplicatedStorage
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

-- The RemoteEvent with this name. Errors on a name that is not in the lists above.
function Remotes.get(name)
	assert(known[name], "Unknown remote: " .. tostring(name))
	if RunService:IsServer() then
		return folder:FindFirstChild(name)
	end
	return folder:WaitForChild(name)
end

return Remotes
