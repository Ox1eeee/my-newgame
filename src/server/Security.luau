-- Security: Server checks that are not tied to one request. Request validation and rate limits live next to each
-- RemoteEvent handler (WeaponService, BuyService, QueueService, SpawnService).
-- Speed check: a character whose horizontal speed stays above SPEED_CHECK_MULTIPLIER x the fastest legal walk speed
-- for more than SPEED_CHECK_GRACE seconds is put back where it last moved legally, and its shots are ignored for
-- SPEED_CHECK_SHOT_BLOCK seconds. A single jump (a server teleport or spawn) never triggers it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))

local Security = {}

local trackers = {} -- [Player] = { character, position, time, safePivot, overSince }
local shotsBlockedUntil = {} -- [Player] = os.clock() time
local speedLimit = 0 -- studs/s, set in Start

-- True while the speed check is ignoring this player's shots (WeaponService).
function Security.isShotBlocked(player)
	local untilTime = shotsBlockedUntil[player]
	return untilTime ~= nil and os.clock() < untilTime
end

local function checkPlayer(player, now)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		trackers[player] = nil
		return
	end
	local tracker = trackers[player]
	if not tracker or tracker.character ~= character then
		trackers[player] = { character = character, position = root.Position, time = now, safePivot = character:GetPivot() }
		return
	end
	local delta = root.Position - tracker.position
	local speed = Vector3.new(delta.X, 0, delta.Z).Magnitude / math.max(now - tracker.time, 1e-3)
	tracker.position, tracker.time = root.Position, now
	if speed <= speedLimit then
		tracker.overSince = nil
		tracker.safePivot = character:GetPivot()
	elseif not tracker.overSince then
		tracker.overSince = now
	elseif now - tracker.overSince > Config.SPEED_CHECK_GRACE then
		character:PivotTo(tracker.safePivot)
		root.AssemblyLinearVelocity = Vector3.zero
		tracker.position, tracker.overSince = tracker.safePivot.Position, nil
		shotsBlockedUntil[player] = now + Config.SPEED_CHECK_SHOT_BLOCK
		warn(string.format("[Security] %s moved at %.1f studs/s (limit %.1f): teleported back", player.Name, speed, speedLimit))
	end
end

function Security.Start()
	local fastest = 1
	for _, weapon in Weapons.List do
		fastest = math.max(fastest, weapon.moveSpeedMult or 1)
	end
	speedLimit = Config.WALK_SPEED * fastest * Config.SPEED_CHECK_MULTIPLIER

	Players.PlayerRemoving:Connect(function(player)
		trackers[player] = nil
		shotsBlockedUntil[player] = nil
	end)
	task.spawn(function()
		while true do
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(checkPlayer, player, now)
				if not ok then
					warn("[Security] " .. tostring(err))
				end
			end
			task.wait(Config.SPEED_CHECK_INTERVAL)
		end
	end)
end

return Security
