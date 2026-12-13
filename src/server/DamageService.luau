-- DamageService: The only place that applies damage: hit zones, armor split, falloff, kills, assists and damage gating.
-- Decides whether damage is currently allowed (lobby, buy phase, round end, spawn protection).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))

local DamageService = {}

-- Player-vs-player damage is only on during the round Live phase / Deathmatch (RoundService, DeathmatchService).
local playerDamageEnabled = false
local dummies = {} -- [Model] = takeDamage(amount) -> health left
local bots = {} -- [Model] = TESTING_MODE test bot { name, team, alive, takeDamage(amount) -> health left }

function DamageService.setPlayerDamageEnabled(enabled)
	playerDamageEnabled = enabled
end

-- Range dummies register here so shots can damage them. takeDamage(amount) returns the health left.
function DamageService.registerDummy(model, takeDamage)
	dummies[model] = takeDamage
end

function DamageService.isDummy(model)
	return model ~= nil and dummies[model] ~= nil
end

-- TESTING_MODE test bots take match damage like players (see TestBots).
function DamageService.registerBot(model, bot)
	bots[model] = bot
end

function DamageService.unregisterBot(model)
	bots[model] = nil
end

function DamageService.getBot(model)
	return model and bots[model]
end

-- Models of the bots on a team (teammates are excluded from bullet raycasts).
function DamageService.getBotModels(team)
	local models = {}
	for model, bot in bots do
		if bot.team == team then
			table.insert(models, model)
		end
	end
	return models
end

-- Deathmatch spawn protection: invulnerable for `duration` seconds with a visible ForceField, ended early by firing.
function DamageService.protect(player, duration)
	local state = PlayerState.get(player)
	local character = player.Character
	if not state or not character then
		return
	end
	state.protectedUntil = os.clock() + duration
	local shield = Instance.new("ForceField")
	shield.Name = "SpawnShield"
	shield.Visible = true
	shield.Parent = character
	task.delay(duration, function()
		if shield.Parent then
			shield:Destroy()
		end
	end)
end

function DamageService.endProtection(player)
	local state = PlayerState.get(player)
	if state and state.protectedUntil > 0 then
		state.protectedUntil = 0
		local shield = player.Character and player.Character:FindFirstChild("SpawnShield")
		if shield then
			shield:Destroy()
		end
	end
end

-- Can this player shoot at all right now? Lobby: yes (range). Match: only while player damage is on.
function DamageService.canShoot(player)
	local state = PlayerState.get(player)
	return state ~= nil and state.alive and (not state.inMatch or playerDamageEnabled)
end

-- target = { kind = "dummy", model }, { kind = "bot", model, bot } or { kind = "player", player, humanoid }.
function DamageService.canDamage(attacker, target)
	local attackerState = PlayerState.get(attacker)
	if not attackerState or not attackerState.alive then
		return false
	end
	if target.kind == "dummy" then
		return true
	end
	if target.kind == "bot" then
		local bot = target.bot
		return bot.alive
			and playerDamageEnabled
			and attackerState.inMatch
			and (attackerState.team == nil or attackerState.team ~= bot.team)
	end
	local victim = target.player
	local victimState = PlayerState.get(victim)
	if victim == attacker or not victimState or not victimState.alive then
		return false
	end
	if not playerDamageEnabled or not attackerState.inMatch or not victimState.inMatch then
		return false -- PvP is off in the lobby and outside the live phase
	end
	if attackerState.team ~= nil and attackerState.team == victimState.team then
		return false -- no friendly fire
	end
	return os.clock() >= victimState.protectedUntil
end

local function damageFromRecent(entries, now)
	local total = 0
	for _, entry in entries do
		if now - entry.time <= Config.ASSIST_WINDOW then
			total += entry.amount
		end
	end
	return total
end

local function recordDamager(victimState, attacker, amount)
	local now = os.clock()
	local entries = victimState.recentDamagers[attacker] or {}
	for index = #entries, 1, -1 do
		if now - entries[index].time > Config.ASSIST_WINDOW then
			table.remove(entries, index)
		end
	end
	table.insert(entries, { time = now, amount = amount })
	victimState.recentDamagers[attacker] = entries
end

-- KILL_REWARD in team matches (Deathmatch has no economy). PlayerState caps credits at MAX_CREDITS.
local function payKillReward(attacker, attackerState)
	if attackerState.inMatch and attackerState.team ~= nil then
		PlayerState.set(attacker, "credits", attackerState.credits + Config.KILL_REWARD)
	end
end

-- Deathmatch: remembers when a player first reached DM_KILL_TARGET, so the first to get there wins.
local function countKill(attackerState)
	attackerState.kills += 1
	if attackerState.team == nil and attackerState.kills >= Config.DM_KILL_TARGET and not attackerState.reachedTargetAt then
		attackerState.reachedTargetAt = os.clock()
	end
end

local function onKill(attacker, victim, weaponId, headshot)
	local attackerState = PlayerState.get(attacker)
	local victimState = PlayerState.get(victim)
	countKill(attackerState)
	payKillReward(attacker, attackerState)
	victimState.deaths += 1

	local now = os.clock()
	local assisters = {}
	for damager, entries in victimState.recentDamagers do
		local damagerState = PlayerState.get(damager)
		if damager ~= attacker and damagerState and damageFromRecent(entries, now) >= Config.ASSIST_MIN_DAMAGE then
			damagerState.assists += 1
			table.insert(assisters, damager.Name)
		end
	end

	Remotes.get("KillFeed"):FireAllClients({
		killer = attacker.Name,
		killerTeam = attackerState.team,
		victim = victim.Name,
		victimTeam = victimState.team,
		weaponId = weaponId,
		headshot = headshot,
		assisters = assisters,
	})
end

-- Applies one hit. damage is already zone damage x falloff. Returns (damage dealt, killed).
-- Armor: while armor > 0, body and limb hits send ARMOR_DAMAGE_SHARE to armor and HEALTH_DAMAGE_SHARE
-- to health; any armor damage beyond the armor left goes to health. Headshots ignore armor.
function DamageService.applyHit(attacker, target, damage, zone, weaponId)
	if target.kind == "dummy" then
		local takeDamage = dummies[target.model]
		if not takeDamage then
			return 0, false
		end
		local wasAlive = (target.model:GetAttribute("Health") or 0) > 0
		local killed = takeDamage(damage) <= 0
		if killed and wasAlive then
			-- Range kills go to the shooter's kill feed only (no stats).
			local attackerState = PlayerState.get(attacker)
			Remotes.get("KillFeed"):FireClient(attacker, {
				killer = attacker.Name,
				killerTeam = attackerState and attackerState.team,
				victim = target.model.Name,
				weaponId = weaponId,
				headshot = zone == "head",
				assisters = {},
			})
		end
		return damage, killed
	end

	if target.kind == "bot" then
		local bot = target.bot
		local attackerState = PlayerState.get(attacker)
		if not bot.alive or not attackerState then
			return 0, false
		end
		attackerState.damageDealtThisRound += damage
		local killed = bot.takeDamage(damage) <= 0
		if killed then
			countKill(attackerState)
			payKillReward(attacker, attackerState)
			Remotes.get("KillFeed"):FireAllClients({
				killer = attacker.Name,
				killerTeam = attackerState.team,
				victim = bot.name,
				victimTeam = bot.team,
				weaponId = weaponId,
				headshot = zone == "head",
				assisters = {},
			})
		end
		return damage, killed
	end

	local victim, humanoid = target.player, target.humanoid
	local victimState = PlayerState.get(victim)
	local attackerState = PlayerState.get(attacker)
	if not humanoid or humanoid.Health <= 0 or not victimState or not attackerState then
		return 0, false
	end

	local healthDamage = damage
	if zone ~= "head" and victimState.armor > 0 then
		local armorDamage = damage * Config.ARMOR_DAMAGE_SHARE
		healthDamage = damage * Config.HEALTH_DAMAGE_SHARE
		if armorDamage > victimState.armor then
			healthDamage += armorDamage - victimState.armor
			armorDamage = victimState.armor
		end
		PlayerState.setArmor(victim, victimState.armor - armorDamage)
	end
	humanoid.Health = math.max(0, humanoid.Health - healthDamage)

	attackerState.damageDealtThisRound += damage
	recordDamager(victimState, attacker, damage)

	local attackerRoot = attacker.Character and attacker.Character:FindFirstChild("HumanoidRootPart")
	Remotes.get("DamageTaken"):FireClient(victim, attackerRoot and attackerRoot.Position, damage)

	local killed = humanoid.Health <= 0
	if killed then
		onKill(attacker, victim, weaponId, zone == "head")
	end
	return damage, killed
end

-- Tells the attacker about a hit: HitConfirm (zone, killed) and DamageNumber (position, amount, zone, killed).
function DamageService.notifyHit(attacker, position, amount, zone, killed)
	if attacker.Parent ~= Players then
		return
	end
	Remotes.get("HitConfirm"):FireClient(attacker, zone, killed)
	Remotes.get("DamageNumber"):FireClient(attacker, position, math.floor(amount + 0.5), zone, killed)
end

return DamageService
