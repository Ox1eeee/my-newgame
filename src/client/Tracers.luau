-- Tracers: draws the thin neon bullet tracer and a tiny impact spark for every ShotFx from the server.
-- Parts come from a small pool so rapid fire creates nothing new.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Tracers = {}

local POOL_SIZE = 24
local THICKNESS = 0.08
local SPARK_SIZE = 0.35
local TRACER_COLOR = Color3.fromRGB(255, 230, 150)
local SPARK_COLOR = Color3.fromRGB(255, 200, 80)

local folder = nil
local pools = {}

local function makePart(size, color)
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = folder
	return part
end

local function newPool(size, color)
	local pool = { parts = {}, tokens = {}, nextIndex = 1 }
	for index = 1, POOL_SIZE do
		pool.parts[index] = makePart(size, color)
	end
	return pool
end

local function show(pool, cframe, size)
	local index = pool.nextIndex
	pool.nextIndex = index % POOL_SIZE + 1
	local part = pool.parts[index]
	part.Size = size
	part.CFrame = cframe
	part.Transparency = 0
	local token = {}
	pool.tokens[index] = token
	task.delay(Config.TRACER_DURATION, function()
		if pool.tokens[index] == token then
			part.Transparency = 1
		end
	end)
end

function Tracers.draw(origin, endpoint, _weaponId, hit)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ShotFx"
		folder.Parent = workspace
		pools.tracer = newPool(Vector3.new(THICKNESS, THICKNESS, 1), TRACER_COLOR)
		pools.spark = newPool(Vector3.one * SPARK_SIZE, SPARK_COLOR)
	end
	local length = (endpoint - origin).Magnitude
	if length > 0.1 then
		show(
			pools.tracer,
			CFrame.lookAt(origin, endpoint) * CFrame.new(0, 0, -length / 2),
			Vector3.new(THICKNESS, THICKNESS, length)
		)
	end
	if hit then
		show(pools.spark, CFrame.new(endpoint), Vector3.one * SPARK_SIZE)
	end
end

return Tracers
