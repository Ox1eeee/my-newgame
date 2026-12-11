-- TestBots: TESTING_MODE only. Builds stationary test bots (no AI, no weapons, TEST_BOT_HEALTH HP) that fill the
-- missing match slots. They can be killed, count as players for team logic, and are colored by team.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))

local TestBots = {}

local DM_COLOR = Color3.fromRGB(170, 170, 180)
local HEAD_COLOR = Color3.fromRGB(240, 235, 225)

local TORSO_OFFSET = Vector3.new(0, 3.7, 0) -- the PrimaryPart (Torso) above the base point

-- Offsets from the bot's base point on the floor. HitZone is what DamageService reads.
local PARTS = {
	{ name = "Head", shape = Enum.PartType.Ball, size = Vector3.new(1.6, 1.6, 1.6), offset = Vector3.new(0, 5.6, 0), zone = "Head", head = true },
	{ name = "Torso", size = Vector3.new(2, 2.2, 1), offset = TORSO_OFFSET, zone = "Body" },
	{ name = "LeftArm", size = Vector3.new(0.8, 2, 0.8), offset = Vector3.new(-1.45, 3.6, 0), zone = "Limb" },
	{ name = "RightArm", size = Vector3.new(0.8, 2, 0.8), offset = Vector3.new(1.45, 3.6, 0), zone = "Limb" },
	{ name = "LeftLeg", size = Vector3.new(0.9, 2.6, 0.9), offset = Vector3.new(-0.5, 1.3, 0), zone = "Limb" },
	{ name = "RightLeg", size = Vector3.new(0.9, 2.6, 0.9), offset = Vector3.new(0.5, 1.3, 0), zone = "Limb" },
}

local folder = nil
local bots = {}

local function getFolder()
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "TestBots"
		folder.Parent = workspace
	end
	return folder
end

-- Spawns a bot at a spawn CFrame (root height above the floor). team is "Blue", "Orange" or nil (DM).
-- Returns the bot: { name, team, alive, health, kills, deaths, assists, credits, model, spawnCFrame, takeDamage }.
function TestBots.spawn(name, team, spawnCFrame)
	local base = spawnCFrame - Vector3.new(0, Config.SPAWN_ROOT_HEIGHT, 0)
	local color = if team then Config.TEAM_COLORS[team] else DM_COLOR
	local model = Instance.new("Model")
	model.Name = name
	for _, spec in PARTS do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Shape = spec.shape or Enum.PartType.Block
		part.Size = spec.size
		part.CFrame = base * CFrame.new(spec.offset)
		part.Color = if spec.head then HEAD_COLOR else color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part:SetAttribute("HitZone", spec.zone)
		part.Parent = model
		if spec.name == "Torso" then
			model.PrimaryPart = part
		end
	end
	model:SetAttribute("Team", team)
	model:SetAttribute("DisplayName", name)
	model:SetAttribute("Health", Config.TEST_BOT_HEALTH)

	local bot = {
		name = name,
		team = team,
		alive = true,
		health = Config.TEST_BOT_HEALTH,
		kills = 0,
		deaths = 0,
		assists = 0,
		credits = Config.STARTING_CREDITS,
		model = model,
		spawnCFrame = spawnCFrame,
	}
	function bot.takeDamage(amount)
		if not bot.alive then
			return 0
		end
		bot.health = math.max(0, bot.health - amount)
		model:SetAttribute("Health", bot.health)
		if bot.health <= 0 then
			bot.alive = false
			bot.deaths += 1
			model.Parent = nil -- stays down until TestBots.reset (next round / DM respawn) or the match ends
		end
		return bot.health
	end
	DamageService.registerBot(model, bot)
	model.Parent = getFolder()
	table.insert(bots, bot)
	return bot
end

-- Puts a bot back at its spawn (or a new spawnCFrame) with full health (round Setup, Deathmatch respawn).
function TestBots.reset(bot, spawnCFrame)
	bot.spawnCFrame = spawnCFrame or bot.spawnCFrame
	bot.health = Config.TEST_BOT_HEALTH
	bot.alive = true
	bot.model:SetAttribute("Health", bot.health)
	bot.model:PivotTo(bot.spawnCFrame - Vector3.new(0, Config.SPAWN_ROOT_HEIGHT, 0) + TORSO_OFFSET)
	bot.model.Parent = getFolder()
end

-- Removes every bot.
function TestBots.clear()
	for _, bot in bots do
		DamageService.unregisterBot(bot.model)
		bot.model:Destroy()
	end
	table.clear(bots)
end

return TestBots
