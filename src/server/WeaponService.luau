-- WeaponService: Validates fire, reload and equip requests and keeps ammo, bloom and fire-rate state on the server.
-- Picks the final bullet direction inside the spread cone and raycasts the shot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Utils = require(Shared:WaitForChild("Utils"))
local PlayerState = require(script.Parent:WaitForChild("PlayerState"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local Security = require(script.Parent:WaitForChild("Security"))

local WeaponService = {}

local ZONE_PRIORITY = { head = 3, body = 2, limb = 1 }
local BACKSTAB_DOT = 0 -- set in Start from the knife's backstab cone
local MELEE_ORIGIN_SLACK = 0.5 -- studs beyond the crouch camera drop a knife swing may start from the head

local random = Random.new()
local fireLimiter = Utils.createRateLimiter(Config.MAX_FIRE_REQUESTS_PER_SECOND)
local otherLimiter = Utils.createRateLimiter(Config.MAX_OTHER_REQUESTS_PER_SECOND)

-- Per-player weapon timing that is not part of PlayerState.
-- { equipUntil, lastFire, reloading, reloadToken, bloom = { [weaponId] = { value, lastShot } }, model }
local runtime = {}

local function getRuntime(player)
	local rt = runtime[player]
	if not rt then
		rt = { equipUntil = 0, lastFire = 0, reloading = false, reloadToken = 0, bloom = {}, model = nil }
		runtime[player] = rt
	end
	return rt
end

local function sendAmmo(player)
	local state = PlayerState.get(player)
	local weaponId = PlayerState.getEquippedWeaponId(player)
	local weapon = Weapons.get(weaponId)
	if not state or not weapon then
		return
	end
	if weapon.melee then
		Remotes.get("AmmoUpdate"):FireClient(player, weaponId, nil, nil, false)
		return
	end
	local ammo = PlayerState.getAmmo(player, weaponId)
	local reserve = if state.infiniteAmmo then -1 else ammo.reserve -- -1 = infinite
	Remotes.get("AmmoUpdate"):FireClient(player, weaponId, ammo.mag, reserve, getRuntime(player).reloading)
end

local function sendLoadout(player)
	local state = PlayerState.get(player)
	Remotes.get("LoadoutUpdate"):FireClient(player, {
		primary = state.loadout.primary,
		sidearm = state.loadout.sidearm,
		knife = state.loadout.knife,
		equippedSlot = state.equippedSlot,
		lastSlot = state.lastSlot,
	})
end

local function cancelReload(rt)
	rt.reloadToken += 1
	rt.reloading = false
end

local function attachModel(player, weaponId)
	local rt = getRuntime(player)
	if rt.model then
		rt.model:Destroy()
		rt.model = nil
	end
	local character = player.Character
	local hand = character and character:FindFirstChild("RightHand")
	local model = hand and WeaponModels.build(weaponId)
	if model then
		WeaponModels.attachToHand(model, hand)
		model.Parent = character
		rt.model = model
	end
end

-- Equips a slot. force re-equips the same slot (used on spawn and after the loadout changes).
local function equip(player, slot, force)
	local state = PlayerState.get(player)
	local weaponId = state and state.loadout[Weapons.SLOT_KEYS[slot]]
	if not weaponId or (slot == state.equippedSlot and not force) then
		return
	end
	local rt = getRuntime(player)
	cancelReload(rt)
	if slot ~= state.equippedSlot then
		state.lastSlot = state.equippedSlot
	end
	PlayerState.set(player, "equippedSlot", slot)
	state.ads = false
	rt.equipUntil = os.clock() + Config.EQUIP_TIME
	attachModel(player, weaponId)
	sendLoadout(player)
	sendAmmo(player)
end

local function startReload(player)
	local state = PlayerState.get(player)
	local rt = getRuntime(player)
	local weaponId = PlayerState.getEquippedWeaponId(player)
	local weapon = Weapons.get(weaponId)
	if not state or not state.alive or not weapon or weapon.melee or rt.reloading then
		return
	end
	local ammo = PlayerState.getAmmo(player, weaponId)
	if ammo.mag >= weapon.mag or (not state.infiniteAmmo and ammo.reserve <= 0) then
		return
	end
	rt.reloading = true
	rt.reloadToken += 1
	local token = rt.reloadToken
	sendAmmo(player)
	task.delay(weapon.reloadTime, function()
		-- Cancelled by switching weapon, dying, respawning or leaving.
		if runtime[player] ~= rt or rt.reloadToken ~= token or not state.alive then
			return
		end
		rt.reloading = false
		local needed = weapon.mag - ammo.mag
		if state.infiniteAmmo then
			ammo.mag = weapon.mag
		else
			local taken = math.min(needed, ammo.reserve)
			ammo.mag += taken
			ammo.reserve -= taken
		end
		sendAmmo(player)
	end)
end

-- Bloom right now (it recovers at bloomRecoverRate after bloomRecoverDelay without firing).
local function currentBloom(rt, weapon, now)
	return Utils.getBloom(weapon, rt.bloom[weapon.id], now)
end

local function addBloom(rt, weapon, now, value)
	rt.bloom[weapon.id] = Utils.addBloom(weapon, value, now)
end

local function buildRaycastParams(player)
	local state = PlayerState.get(player)
	local exclude = { player.Character }
	for _, barrier in ArenaService.getBarriers() do
		table.insert(exclude, barrier)
	end
	for _, other in Players:GetPlayers() do
		local otherState = PlayerState.get(other)
		local humanoid = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
		-- Teammates (no friendly fire) and bodies of the dead (they stay until the next round) don't block shots.
		local teammate = state.team ~= nil and otherState ~= nil and otherState.team == state.team
		if other ~= player and other.Character and (teammate or not humanoid or humanoid.Health <= 0) then
			table.insert(exclude, other.Character)
		end
	end
	if state.team ~= nil then
		for _, model in DamageService.getBotModels(state.team) do
			table.insert(exclude, model)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	return params
end

-- { kind = "dummy", model, root } or { kind = "player", player, humanoid, root } for a hit part, or nil.
local function resolveTarget(part)
	local model = part:FindFirstAncestorOfClass("Model")
	if not model then
		return nil
	end
	if DamageService.isDummy(model) then
		return { kind = "dummy", model = model, root = model.PrimaryPart, name = model.Name }
	end
	local bot = DamageService.getBot(model)
	if bot then
		return { kind = "bot", model = model, bot = bot, root = model.PrimaryPart, name = bot.name }
	end
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		return {
			kind = "player",
			player = victim,
			model = model,
			humanoid = model:FindFirstChildOfClass("Humanoid"),
			root = model:FindFirstChild("HumanoidRootPart"),
			name = victim.Name,
		}
	end
	return nil
end

local function logHit(player, target, zone, distance, damage, weaponId)
	if Config.TESTING_MODE then
		print(
			string.format(
				"[Hit] %s -> %s | %s | zone %s | %.1f studs | %.1f damage",
				player.Name,
				target.name,
				weaponId,
				zone,
				distance,
				damage
			)
		)
	end
end

-- Victim looking away from the attacker, within the knife's backstab cone.
local function isBehind(attackerRoot, victimRoot)
	if not attackerRoot or not victimRoot then
		return false
	end
	local toVictim = victimRoot.Position - attackerRoot.Position
	toVictim = Vector3.new(toVictim.X, 0, toVictim.Z)
	local look = victimRoot.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if toVictim.Magnitude < 1e-3 or look.Magnitude < 1e-3 then
		return false
	end
	return toVictim.Unit:Dot(look.Unit) >= BACKSTAB_DOT
end

local function fireMelee(player, weapon, origin, direction)
	local result = workspace:Raycast(origin, direction * weapon.meleeRange, buildRaycastParams(player))
	local target = result and resolveTarget(result.Instance)
	if not target or not DamageService.canDamage(player, target) then
		return
	end
	local zone = Utils.getHitZoneFromPart(result.Instance)
	local attackerRoot = player.Character:FindFirstChild("HumanoidRootPart")
	local damage = if isBehind(attackerRoot, target.root) then weapon.damage.back else weapon.damage.front
	local dealt, killed = DamageService.applyHit(player, target, damage, zone, weapon.id)
	logHit(player, target, zone, (result.Position - origin).Magnitude, dealt, weapon.id)
	DamageService.notifyHit(player, result.Position, dealt, zone, killed)
end

local function fireGun(player, weapon, origin, direction, rt, now)
	local state = PlayerState.get(player)
	local bloom = currentBloom(rt, weapon, now)
	local spread = Utils.getSpread(weapon, bloom, player.Character, state.crouching, state.ads)
	addBloom(rt, weapon, now, bloom)

	local params = buildRaycastParams(player)
	local muzzle = WeaponModels.getMuzzle(rt.model)
	local fxOrigin = if muzzle then muzzle.WorldPosition else origin
	local hitsByModel = {}

	for _ = 1, weapon.pellets do
		local pelletDirection = Utils.randomDirectionInCone(direction, spread, random)
		local result = workspace:Raycast(origin, pelletDirection * weapon.maxRange, params)
		local endpoint = if result then result.Position else origin + pelletDirection * weapon.maxRange
		Remotes.get("ShotFx"):FireAllClients(fxOrigin, endpoint, weapon.id, result ~= nil)

		local target = result and resolveTarget(result.Instance)
		if target and DamageService.canDamage(player, target) then
			local zone = Utils.getHitZoneFromPart(result.Instance)
			local distance = (result.Position - origin).Magnitude
			local damage = weapon.damage[zone] * Weapons.getFalloffMultiplier(weapon, distance)
			local dealt, killed = DamageService.applyHit(player, target, damage, zone, weapon.id)
			logHit(player, target, zone, distance, dealt, weapon.id)

			local entry = hitsByModel[target.model]
			if not entry then
				entry = { amount = 0, zone = zone, killed = false, position = result.Position }
				hitsByModel[target.model] = entry
			end
			entry.amount += dealt
			entry.killed = entry.killed or killed
			if ZONE_PRIORITY[zone] > ZONE_PRIORITY[entry.zone] then
				entry.zone = zone
			end
		end
	end

	-- One damage number per target per shot (a shotgun blast shows its pellets added together).
	for _, entry in hitsByModel do
		DamageService.notifyHit(player, entry.position, entry.amount, entry.zone, entry.killed)
	end
end

-- Rejects silently if any check fails (docs/DESIGN.md: server is the only authority).
local function onFireRequest(player, origin, direction, clientTime)
	if not fireLimiter:allow(player) then
		return
	end
	if not Utils.isFiniteVector3(origin) or not Utils.isFiniteVector3(direction) or not Utils.isFiniteNumber(clientTime) then
		return
	end
	local state = PlayerState.get(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not state or not state.alive or not head or Security.isShotBlocked(player) then
		return
	end
	if math.abs(direction.Magnitude - 1) > Config.DIRECTION_UNIT_TOLERANCE then
		return
	end
	local fromHead = origin - head.Position
	if fromHead.Magnitude > Config.FIRE_ORIGIN_MAX_DISTANCE then
		return
	end
	if fromHead.Magnitude > 1e-3 and workspace:Raycast(head.Position, fromHead, buildRaycastParams(player)) then
		return -- the claimed origin is behind a wall (shooting through cover)
	end
	if not DamageService.canShoot(player) then
		return
	end
	local weapon = Weapons.get(PlayerState.getEquippedWeaponId(player))
	local rt = getRuntime(player)
	local now = os.clock()
	if not weapon or now < rt.equipUntil or rt.reloading then
		return
	end
	local interval = if weapon.melee then weapon.cooldown else 1 / weapon.rof
	if now - rt.lastFire < interval * Config.FIRE_INTERVAL_TOLERANCE then
		return
	end
	DamageService.endProtection(player) -- firing ends Deathmatch spawn protection

	if weapon.melee then
		rt.lastFire = now
		-- The camera (crouch drop included) is the swing origin; anything farther from the head is clamped to the
		-- head so the knife's reach can't be stretched.
		local meleeOrigin = if fromHead.Magnitude <= Config.CROUCH_CAMERA_DROP + MELEE_ORIGIN_SLACK then origin else head.Position
		fireMelee(player, weapon, meleeOrigin, direction.Unit)
		return
	end

	local ammo = PlayerState.getAmmo(player, weapon.id)
	if ammo.mag <= 0 then
		startReload(player) -- auto-reload when fire is pressed on an empty mag
		return
	end
	rt.lastFire = now
	ammo.mag -= 1
	fireGun(player, weapon, origin, direction.Unit, rt, now)
	sendAmmo(player)
end

local function onEquipRequest(player, slot)
	if not otherLimiter:allow(player) or type(slot) ~= "number" or Weapons.SLOT_KEYS[slot] == nil then
		return
	end
	local state = PlayerState.get(player)
	if state and state.alive then
		equip(player, slot, false)
	end
end

local function onReloadRequest(player)
	if otherLimiter:allow(player) then
		startReload(player)
	end
end

local function onBoolState(key)
	return function(player, value)
		local state = PlayerState.get(player)
		if otherLimiter:allow(player) and state and type(value) == "boolean" then
			if key == "ads" then
				local weapon = Weapons.get(PlayerState.getEquippedWeaponId(player))
				value = value and weapon ~= nil and not weapon.melee
			end
			state[key] = value
		end
	end
end

-- TESTING_MODE: F5 puts the next gun from the weapons table in the primary slot.
local function onDebugCycleWeapon(player)
	local state = PlayerState.get(player)
	if not Config.TESTING_MODE or not otherLimiter:allow(player) or not state or not state.alive then
		return
	end
	local guns = Weapons.getGuns()
	local nextIndex = 1
	for index, weapon in guns do
		if weapon.id == state.loadout.primary then
			nextIndex = index % #guns + 1
		end
	end
	local weaponId = guns[nextIndex].id
	state.loadout.primary = weaponId
	PlayerState.fillAmmo(player, weaponId)
	equip(player, Weapons.SLOT_PRIMARY, true)
	print(string.format("[Debug] %s primary -> %s", player.Name, weaponId))
end

-- Puts a weapon in its slot (replacing the old one) with full ammo and equips it (BuyService).
function WeaponService.giveWeapon(player, weaponId)
	local state = PlayerState.get(player)
	local weapon = Weapons.get(weaponId)
	if not state or not weapon then
		return
	end
	state.loadout[Weapons.SLOT_KEYS[weapon.slot]] = weaponId
	PlayerState.fillAmmo(player, weaponId)
	equip(player, weapon.slot, true)
end

local function onCharacterAdded(player, character)
	local state = PlayerState.get(player)
	if not state then
		return
	end
	local rt = getRuntime(player)
	cancelReload(rt)
	rt.bloom = {}
	rt.lastFire = 0
	rt.model = nil
	state.alive = true
	state.recentDamagers = {}
	state.crouching = false
	state.ads = false

	if not state.inMatch then
		-- Lobby: free rifle + pistol + knife with infinite ammo.
		state.loadout = table.clone(Config.LOBBY_LOADOUT)
		state.infiniteAmmo = true
		for _, weaponId in state.loadout do
			PlayerState.fillAmmo(player, weaponId)
		end
	end

	local humanoid = character:WaitForChild("Humanoid")
	humanoid.Died:Connect(function()
		state.alive = false
		cancelReload(rt)
	end)

	character:WaitForChild("RightHand", 5)
	local slot = if state.loadout.primary then Weapons.SLOT_PRIMARY else Weapons.SLOT_SIDEARM
	equip(player, slot, true)
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

function WeaponService.Start()
	local knife = Weapons.get(Weapons.DEFAULT_KNIFE)
	BACKSTAB_DOT = math.cos(math.rad(knife.backstabConeDegrees / 2))

	Remotes.get("FireRequest").OnServerEvent:Connect(onFireRequest)
	Remotes.get("EquipRequest").OnServerEvent:Connect(onEquipRequest)
	Remotes.get("ReloadRequest").OnServerEvent:Connect(onReloadRequest)
	Remotes.get("CrouchState").OnServerEvent:Connect(onBoolState("crouching"))
	Remotes.get("AdsState").OnServerEvent:Connect(onBoolState("ads"))
	Remotes.get("DebugCycleWeapon").OnServerEvent:Connect(onDebugCycleWeapon)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		runtime[player] = nil
		fireLimiter:clear(player)
		otherLimiter:clear(player)
	end)
end

return WeaponService
