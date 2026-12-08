-- Utils: small shared helpers (clamp, lerp, hit-zone lookup for R15 part names, horizontal speed, signals).
-- Used by both server and client; holds no state and no tuning numbers (those come from Config).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Utils = {}

local HIT_ZONE_BY_PART = {
	Head = "head",

	UpperTorso = "body",
	LowerTorso = "body",
	LeftUpperArm = "body",
	LeftLowerArm = "body",
	LeftHand = "body",
	RightUpperArm = "body",
	RightLowerArm = "body",
	RightHand = "body",

	LeftUpperLeg = "limb",
	LeftLowerLeg = "limb",
	LeftFoot = "limb",
	RightUpperLeg = "limb",
	RightLowerLeg = "limb",
	RightFoot = "limb",
}

function Utils.clamp(value, min, max)
	return math.min(math.max(value, min), max)
end

function Utils.lerp(a, b, t)
	return a + (b - a) * t
end

-- "head" | "body" | "limb" for an R15 body part name, or nil for anything else (e.g. HumanoidRootPart).
function Utils.getHitZone(partName)
	return HIT_ZONE_BY_PART[partName]
end

-- Speed of a character along the ground in studs per second (vertical movement ignored).
-- Returns 0 if the character has no HumanoidRootPart.
function Utils.getHorizontalSpeed(character)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return 0
	end
	local velocity = root.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude
end

-- A minimal signal: signal:Connect(fn) returns { Disconnect = fn }; signal:Fire(...) calls every handler.
function Utils.createSignal()
	local handlers = {}
	local signal = {}
	function signal:Connect(handler)
		handlers[handler] = true
		return {
			Disconnect = function()
				handlers[handler] = nil
			end,
		}
	end
	function signal:Fire(...)
		for handler in handlers do
			handler(...)
		end
	end
	return signal
end

-- Hit zone for any part that was hit: dummy parts use their HitZone attribute ("Head" | "Body" | "Limb"),
-- accessories count as body, R15 parts use getHitZone, anything else on a character counts as body.
function Utils.getHitZoneFromPart(part)
	local attribute = part:GetAttribute("HitZone")
	if type(attribute) == "string" then
		return string.lower(attribute)
	end
	if part:FindFirstAncestorOfClass("Accessory") then
		return "body"
	end
	return Utils.getHitZone(part.Name) or "body"
end

function Utils.isFiniteNumber(value)
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

function Utils.isFiniteVector3(value)
	return typeof(value) == "Vector3"
		and Utils.isFiniteNumber(value.X)
		and Utils.isFiniteNumber(value.Y)
		and Utils.isFiniteNumber(value.Z)
end

-- Current spread cone (degrees, half-angle) for a weapon:
-- (spread + bloom) x stance multiplier (airborne > moving > crouch > stand) x ADS multiplier.
-- Scoped weapons (scopedSpread) use scopedSpread while aiming, plus the unscoped spread scaled by
-- how much the stance multiplier is above STAND (so moving / airborne still hurt accuracy).
function Utils.getSpread(weapon, bloom, character, crouching, aiming)
	local multipliers = Config.SpreadMultipliers
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local stance
	if humanoid and humanoid.FloorMaterial == Enum.Material.Air then
		stance = multipliers.AIRBORNE
	elseif Utils.getHorizontalSpeed(character) > Config.MOVING_SPEED_THRESHOLD then
		stance = multipliers.MOVING
	elseif crouching then
		stance = multipliers.CROUCH
	else
		stance = multipliers.STAND
	end
	if aiming and weapon.scopedSpread ~= nil then
		local penalty = math.max(0, stance - multipliers.STAND) * weapon.spread
		return weapon.scopedSpread + bloom + penalty
	end
	local adsMultiplier = if aiming then (weapon.adsSpreadMult or multipliers.ADS) else 1
	return (weapon.spread + bloom) * stance * adsMultiplier
end

-- A random unit direction within coneDegrees (half-angle) of direction, evenly spread over the cone's area.
-- Bloom right now from { value, lastShot } (it recovers at bloomRecoverRate after bloomRecoverDelay
-- without firing). Shared so the client's crosshair predicts exactly what the server uses.
function Utils.getBloom(weapon, bloom, now)
	if not bloom then
		return 0
	end
	local idle = now - bloom.lastShot - weapon.bloomRecoverDelay
	return math.max(0, bloom.value - weapon.bloomRecoverRate * math.max(0, idle))
end

-- The bloom state after firing one shot at `now` with `current` bloom.
function Utils.addBloom(weapon, current, now)
	return { value = math.min(weapon.bloomMax, current + weapon.bloomPerShot), lastShot = now }
end

function Utils.randomDirectionInCone(direction, coneDegrees, random)
	if coneDegrees <= 0 then
		return direction.Unit
	end
	local angle = math.rad(coneDegrees) * math.sqrt(random:NextNumber())
	local roll = random:NextNumber() * 2 * math.pi
	local frame = CFrame.lookAt(Vector3.zero, direction)
	return (frame * CFrame.Angles(0, 0, roll) * CFrame.Angles(angle, 0, 0)).LookVector
end

-- Allows at most maxPerSecond calls per key in each one-second window.
-- limiter:allow(key) -> boolean, limiter:clear(key) when the key (player) goes away.
function Utils.createRateLimiter(maxPerSecond)
	local windows = {}
	local limiter = {}
	function limiter:allow(key)
		local now = os.clock()
		local window = windows[key]
		if not window or now - window.start >= 1 then
			window = { start = now, count = 0 }
			windows[key] = window
		end
		window.count += 1
		return window.count <= maxPerSecond
	end
	function limiter:clear(key)
		windows[key] = nil
	end
	return limiter
end

return Utils
