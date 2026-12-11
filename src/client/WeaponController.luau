-- WeaponController: Client side of shooting: fire timing, reload and equip requests, recoil, ADS and local shot effects.
-- It only sends requests; the server decides hits, ammo and damage. Muzzle flash, kick and recoil play instantly.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Utils = require(Shared:WaitForChild("Utils"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
local ViewModel = require(script.Parent:WaitForChild("ViewModel"))
local Tracers = require(script.Parent:WaitForChild("Tracers"))
local DamageNumbers = require(script.Parent:WaitForChild("DamageNumbers"))

local WeaponController = {}

local player = Players.LocalPlayer
local loadout = {}
local equippedSlot = nil
local lastSlot = nil
local weapon = nil
local equipUntil = 0
local firing = false
local fireLoopRunning = false
local nextShotTime = 0
local aiming = false

-- Local prediction from the server's last AmmoUpdate (only used to skip effects on shots that can't fire).
local mag = 0
local reloading = false

-- Same bloom formula as the server (Utils.getBloom / addBloom), so the crosshair matches the real spread.
local bloomByWeapon = {}

-- Recoil: index into the weapon's pattern, and the gun whose recovery settings apply.
local recoilIndex = 1
local lastShotTime = 0
local recoilWeapon = nil

local function isAlive()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function updateSpeed()
	local multiplier = 1
	if weapon then
		multiplier = if aiming and weapon.scopedMoveSpeedMult then weapon.scopedMoveSpeedMult else weapon.moveSpeedMult
	end
	MovementController.setSpeedMultiplier(multiplier)
end

local function setAiming(value)
	if value and (not weapon or weapon.melee) then
		value = false
	end
	if value == aiming then
		return
	end
	aiming = value
	Remotes.get("AdsState"):FireServer(value)
	if value then
		CameraController.setFov(weapon.adsFov, Config.ADS_TIME)
	else
		CameraController.resetFov(Config.ADS_TIME)
	end
	ViewModel.setAds(value)
	updateSpeed()
end

local function shotInterval()
	return if weapon.melee then weapon.cooldown else 1 / weapon.rof
end

local function applyRecoil(now)
	local pattern = Weapons.getRecoilPattern(weapon)
	CameraController.addRecoil(weapon.recoil.pitch, pattern[recoilIndex])
	recoilIndex = recoilIndex % Weapons.RECOIL_PATTERN_LENGTH + 1
	recoilWeapon = weapon
	lastShotTime = now
end

local function sendShot()
	local look = CameraController.getLookCFrame()
	Remotes.get("FireRequest"):FireServer(look.Position, look.LookVector, workspace:GetServerTimeNow())
	if weapon.melee then
		ViewModel.playFire()
		return
	end
	if reloading or mag <= 0 then
		return -- the server starts a reload instead of firing
	end
	local now = os.clock()
	mag -= 1
	local bloom = Utils.getBloom(weapon, bloomByWeapon[weapon.id], now)
	bloomByWeapon[weapon.id] = Utils.addBloom(weapon, bloom, now)
	ViewModel.playFire()
	applyRecoil(now)
end

-- Holds fire for auto weapons; semi-auto and the knife fire once per press (as soon as they are ready).
local function runFireLoop()
	if fireLoopRunning then
		return
	end
	fireLoopRunning = true
	while firing and weapon do
		local now = os.clock()
		if now >= nextShotTime and now >= equipUntil and isAlive() then
			sendShot()
			-- Keep the schedule while holding fire so low frame rates don't slow automatic weapons,
			-- but never schedule the next shot closer than the server accepts.
			local interval = shotInterval()
			nextShotTime = math.max(nextShotTime + interval, now + interval * Config.CLIENT_FIRE_MIN_GAP)
			if not weapon.auto then
				firing = false
			end
		end
		RunService.Heartbeat:Wait()
	end
	fireLoopRunning = false
end

-- After recoilRecoverDelay without firing, the camera returns toward the aim point at recoilRecover deg/s.
local function recoverRecoil(deltaTime)
	if not recoilWeapon or os.clock() - lastShotTime < recoilWeapon.recoilRecoverDelay then
		return
	end
	local recoilPitch, recoilYaw = CameraController.getRecoil()
	local offset = Vector2.new(recoilPitch, recoilYaw)
	local step = recoilWeapon.recoilRecover * deltaTime
	if offset.Magnitude <= step then
		CameraController.setRecoil(0, 0)
		recoilIndex = 1
		recoilWeapon = nil
		return
	end
	offset -= offset.Unit * step
	CameraController.setRecoil(offset.X, offset.Y)
end

local function onLoadoutUpdate(data)
	local previous = weapon
	local previousSlot = equippedSlot
	loadout = data
	equippedSlot = data.equippedSlot
	lastSlot = data.lastSlot
	weapon = Weapons.get(loadout[Weapons.SLOT_KEYS[equippedSlot]])
	if weapon ~= previous or equippedSlot ~= previousSlot then
		equipUntil = os.clock() + Config.EQUIP_TIME
		reloading = false
		ViewModel.setWeapon(weapon)
	end
	if weapon and not weapon.auto then
		firing = false -- a trigger held from the previous weapon is not a new press
	end
	aiming = false
	CameraController.resetFov(Config.ADS_TIME)
	ViewModel.setAds(false)
	updateSpeed()
	-- Still holding aim from the previous weapon: aim with the new one (the server cleared ADS on equip).
	if InputController.isAdsHeld() then
		setAiming(true)
	end
end

-- Ammo also goes to the Output until the HUD (later phase).
local function onAmmoUpdate(weaponId, newMag, reserve, newReloading)
	if newMag == nil then
		print(string.format("[Ammo] %s (melee)", weaponId))
		return
	end
	local current = weapon and weapon.id == weaponId
	if current then
		mag = newMag
		if newReloading and not reloading then
			ViewModel.playReload(weapon.reloadTime)
		end
		reloading = newReloading
	end
	local reserveText = if reserve < 0 then "inf" else tostring(reserve)
	print(string.format("[Ammo] %s  %d / %s%s", weaponId, newMag, reserveText, if newReloading then "  (reloading)" else ""))
end

local function requestEquip(slot)
	if slot and slot ~= equippedSlot and loadout[Weapons.SLOT_KEYS[slot]] then
		Remotes.get("EquipRequest"):FireServer(slot)
	end
end

-- Mobile swap button: the next slot (primary -> sidearm -> knife -> primary) that has a weapon.
local function equipNext()
	local count = #Weapons.SLOT_KEYS
	local slot = equippedSlot or Weapons.SLOT_PRIMARY
	for _ = 1, count - 1 do
		slot = slot % count + 1
		if loadout[Weapons.SLOT_KEYS[slot]] then
			requestEquip(slot)
			return
		end
	end
end

function WeaponController.getEquippedWeapon()
	return weapon
end

function WeaponController.isAiming()
	return aiming
end

-- The spread cone (degrees) the server would use for the next shot right now, or nil for melee / no weapon.
function WeaponController.getPredictedSpread()
	if not weapon or weapon.melee then
		return nil
	end
	local bloom = Utils.getBloom(weapon, bloomByWeapon[weapon.id], os.clock())
	return Utils.getSpread(weapon, bloom, player.Character, MovementController.isCrouching(), aiming)
end

function WeaponController.Start()
	Remotes.get("LoadoutUpdate").OnClientEvent:Connect(onLoadoutUpdate)
	Remotes.get("AmmoUpdate").OnClientEvent:Connect(onAmmoUpdate)
	Remotes.get("ShotFx").OnClientEvent:Connect(Tracers.draw)
	Remotes.get("DamageNumber").OnClientEvent:Connect(DamageNumbers.show)

	InputController.EquipSlot:Connect(requestEquip)
	InputController.EquipCycle:Connect(equipNext)
	InputController.SwapLast:Connect(function()
		requestEquip(lastSlot)
	end)
	InputController.ReloadPressed:Connect(function()
		Remotes.get("ReloadRequest"):FireServer()
	end)
	InputController.FireBegan:Connect(function()
		firing = true
		task.spawn(runFireLoop)
	end)
	InputController.FireEnded:Connect(function()
		firing = false
	end)
	InputController.AdsBegan:Connect(function()
		setAiming(true)
	end)
	InputController.AdsEnded:Connect(function()
		setAiming(false)
	end)
	InputController.DebugCycleWeapons:Connect(function()
		Remotes.get("DebugCycleWeapon"):FireServer()
	end)
	player.CharacterAdded:Connect(function()
		firing = false
		setAiming(false)
		bloomByWeapon = {}
		recoilIndex = 1
		recoilWeapon = nil
	end)
	RunService.RenderStepped:Connect(recoverRecoil)
end

return WeaponController
