-- Utils: small shared helpers (clamp, lerp, hit-zone lookup for R15 part names, horizontal speed, signals).
-- Used by both server and client; holds no state and no tuning numbers.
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

return Utils
