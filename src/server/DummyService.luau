-- DummyService: Creates the shooting-range dummies (head, body, two legs) and their floating damage numbers.
-- Dummies have 100 HP and respawn a few seconds after being destroyed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))

local DummyService = {}

local BODY_COLOR = Color3.fromRGB(235, 200, 120)
local HEAD_COLOR = Color3.fromRGB(245, 225, 170)
local LIMB_COLOR = Color3.fromRGB(200, 160, 90)

-- Offsets from the dummy's base point on the floor. HitZone is what DamageService reads.
local PARTS = {
	{ name = "Head", shape = Enum.PartType.Ball, size = Vector3.new(2, 2, 2), offset = Vector3.new(0, 7, 0), zone = "Head", color = HEAD_COLOR },
	{ name = "Body", size = Vector3.new(3, 3, 1.5), offset = Vector3.new(0, 4.5, 0), zone = "Body", color = BODY_COLOR },
	{ name = "LeftLeg", size = Vector3.new(1.2, 3, 1.2), offset = Vector3.new(-0.75, 1.5, 0), zone = "Limb", color = LIMB_COLOR },
	{ name = "RightLeg", size = Vector3.new(1.2, 3, 1.2), offset = Vector3.new(0.75, 1.5, 0), zone = "Limb", color = LIMB_COLOR },
}

local function buildDummy(index, basePosition, parent)
	-- Face the firing line (-Z).
	local base = CFrame.lookAt(basePosition, basePosition - Vector3.zAxis)
	local model = Instance.new("Model")
	model.Name = "Dummy" .. index
	for _, spec in PARTS do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Shape = spec.shape or Enum.PartType.Block
		part.Size = spec.size
		part.CFrame = base * CFrame.new(spec.offset)
		part.Color = spec.color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part:SetAttribute("HitZone", spec.zone)
		part.Parent = model
		if spec.name == "Body" then
			model.PrimaryPart = part
		end
	end

	local health = Config.DUMMY_HEALTH
	model:SetAttribute("Health", health)
	model.Parent = parent

	DamageService.registerDummy(model, function(amount)
		if health <= 0 then
			return 0
		end
		health = math.max(0, health - amount)
		model:SetAttribute("Health", health)
		if health <= 0 then
			model.Parent = nil
			task.delay(Config.DUMMY_RESPAWN, function()
				health = Config.DUMMY_HEALTH
				model:SetAttribute("Health", health)
				model.Parent = parent
			end)
		end
		return health
	end)
end

function DummyService.Start()
	local folder = Instance.new("Folder")
	folder.Name = "RangeDummies"
	folder.Parent = workspace
	for index, position in LobbyService.getDummyPositions() do
		buildDummy(index, position, folder)
	end
end

return DummyService
