-- WeaponController: Client side of shooting: fire timing, reload and equip requests, and local shot effects.
-- It only sends requests; the server decides hits, ammo and damage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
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
		CameraController.setFov(weapon.adsFov)
	else
		CameraController.resetFov()
	end
	updateSpeed()
end

local function shotInterval()
	return if weapon.melee then weapon.cooldown else 1 / weapon.rof
end

local function sendShot()
	local look = CameraController.getLookCFrame()
	Remotes.get("FireRequest"):FireServer(look.Position, look.LookVector, workspace:GetServerTimeNow())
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

local function onLoadoutUpdate(data)
	loadout = data
	if data.equippedSlot ~= equippedSlot then
		equipUntil = os.clock() + Config.EQUIP_TIME
	end
	equippedSlot = data.equippedSlot
	lastSlot = data.lastSlot
	weapon = Weapons.get(loadout[Weapons.SLOT_KEYS[equippedSlot]])
	if weapon and not weapon.auto then
		firing = false -- a trigger held from the previous weapon is not a new press
	end
	aiming = false
	CameraController.resetFov()
	updateSpeed()
	-- Still holding aim from the previous weapon: aim with the new one (the server cleared ADS on equip).
	if InputController.isAdsHeld() then
		setAiming(true)
	end
end

-- Temporary until the HUD (later phase): ammo goes to the Output.
local function onAmmoUpdate(weaponId, mag, reserve, reloading)
	if mag == nil then
		print(string.format("[Ammo] %s (melee)", weaponId))
		return
	end
	local reserveText = if reserve < 0 then "inf" else tostring(reserve)
	print(string.format("[Ammo] %s  %d / %s%s", weaponId, mag, reserveText, if reloading then "  (reloading)" else ""))
end

local function requestEquip(slot)
	if slot and slot ~= equippedSlot and loadout[Weapons.SLOT_KEYS[slot]] then
		Remotes.get("EquipRequest"):FireServer(slot)
	end
end

function WeaponController.getEquippedWeapon()
	return weapon
end

function WeaponController.isAiming()
	return aiming
end

function WeaponController.Start()
	Remotes.get("LoadoutUpdate").OnClientEvent:Connect(onLoadoutUpdate)
	Remotes.get("AmmoUpdate").OnClientEvent:Connect(onAmmoUpdate)
	Remotes.get("ShotFx").OnClientEvent:Connect(Tracers.draw)
	Remotes.get("DamageNumber").OnClientEvent:Connect(DamageNumbers.show)

	InputController.EquipSlot:Connect(requestEquip)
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
	end)
end

return WeaponController
