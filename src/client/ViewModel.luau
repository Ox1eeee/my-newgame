-- ViewModel: Shows the local player's first-person arms and weapon (Parts from WeaponModels) in front of the camera.
-- Idle offset, walk bob, look sway, fire kick, reload dip, equip raise and ADS move; tweens and math only, no animation assets.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Utils = require(Shared:WaitForChild("Utils"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local InputController = require(script.Parent:WaitForChild("InputController"))

local ViewModel = {}

local RENDER_STEP_NAME = "STRIKEViewModel"
local SLEEVE_COLOR = Color3.fromRGB(60, 66, 80)
local GLOVE_COLOR = Color3.fromRGB(30, 32, 38)
local FLASH_COLOR = Color3.fromRGB(255, 210, 110)
local HIDDEN_CFRAME = CFrame.new(0, -1e5, 0)

-- Arms relative to the weapon Handle (before VIEWMODEL_SCALE): right hand on the grip, left hand under the barrel.
local ARMS = {
	{ name = "RightArm", size = Vector3.new(0.45, 0.45, 2.2), cframe = CFrame.new(0.25, -0.45, 1.1) * CFrame.Angles(math.rad(12), math.rad(8), 0) },
	{ name = "LeftArm", size = Vector3.new(0.45, 0.45, 2.4), cframe = CFrame.new(-0.55, -0.4, -0.2) * CFrame.Angles(math.rad(10), math.rad(-35), 0) },
}

local player = Players.LocalPlayer
local folder = nil -- Model under the camera
local parts = {} -- every view model part
local offsets = {} -- [part] = CFrame relative to the view model root
local muzzle = nil -- Attachment
local flash = nil
local flashUntil = 0
local currentWeapon = nil
local scopeHidden = false

local adsAlpha = Instance.new("NumberValue") -- 0 hip, 1 aimed
local kickAlpha = Instance.new("NumberValue") -- 1 right after a shot
local reloadAlpha = Instance.new("NumberValue") -- 1 at the middle of a reload
local equipAlpha = Instance.new("NumberValue") -- 1 at the start of an equip
local tweens = {}

local bobPhase = 0
local sway = Vector2.zero
local swayTarget = Vector2.zero

local function tween(value, info, target)
	if tweens[value] then
		tweens[value]:Cancel()
	end
	local t = TweenService:Create(value, info, { Value = target })
	tweens[value] = t
	t:Play()
	return t
end

local function makePart(name, size, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function clear()
	if folder then
		folder:Destroy()
	end
	folder, muzzle, flash = nil, nil, nil
	table.clear(parts)
	table.clear(offsets)
end

local function build(weapon)
	clear()
	if not weapon then
		return
	end
	local model = WeaponModels.build(weapon.id)
	if not model then
		return
	end
	model:ScaleTo(Config.VIEWMODEL_SCALE)
	local root = model:GetPivot() -- the untilted grip; the Handle part itself is tilted

	folder = Instance.new("Model")
	folder.Name = "ViewModel"
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CastShadow = false
			table.insert(parts, part)
			offsets[part] = root:ToObjectSpace(part.CFrame)
		end
	end
	model.Parent = folder

	for _, spec in ARMS do
		local arm = makePart(spec.name, spec.size * Config.VIEWMODEL_SCALE, SLEEVE_COLOR)
		local cframe = spec.cframe
		arm.Parent = folder
		table.insert(parts, arm)
		offsets[arm] = cframe.Rotation + cframe.Position * Config.VIEWMODEL_SCALE

		local hand = makePart(spec.name .. "Hand", Vector3.one * 0.5 * Config.VIEWMODEL_SCALE, GLOVE_COLOR)
		hand.Parent = folder
		table.insert(parts, hand)
		offsets[hand] = offsets[arm] * CFrame.new(0, 0, -spec.size.Z / 2 * Config.VIEWMODEL_SCALE)
	end

	muzzle = WeaponModels.getMuzzle(model)
	if muzzle then
		flash = makePart("MuzzleFlash", Vector3.one * 0.25, FLASH_COLOR, Enum.Material.Neon)
		flash.Shape = Enum.PartType.Ball
		flash.Transparency = 1
		local light = Instance.new("PointLight")
		light.Color = FLASH_COLOR
		light.Range = 8
		light.Brightness = 3
		light.Enabled = false
		light.Parent = flash
		flash.Parent = folder
	end
	folder.Parent = workspace.CurrentCamera
end

local function isAlive()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0, character, humanoid
end

local function update(deltaTime)
	if not folder then
		return
	end
	local alive, character, humanoid = isAlive()
	local camera = workspace.CurrentCamera
	if folder.Parent ~= camera then
		folder.Parent = camera
	end

	local cframes = table.create(#parts)
	if not alive or scopeHidden then
		for index = 1, #parts do
			cframes[index] = HIDDEN_CFRAME
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		if flash then
			flash.CFrame = HIDDEN_CFRAME
		end
		return
	end

	local ads = adsAlpha.Value
	local motionScale = Utils.lerp(1, Config.VIEWMODEL_ADS_BOB_SCALE, ads)

	-- Walk bob, scaled by horizontal speed; none in the air.
	local speed = Utils.getHorizontalSpeed(character)
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local speedRatio = if grounded then math.min(1, speed / Config.WALK_SPEED) else 0
	bobPhase += deltaTime * Config.VIEWMODEL_BOB_FREQUENCY * speedRatio
	local amplitude = Config.VIEWMODEL_BOB_AMPLITUDE * speedRatio * motionScale
	local bob = Vector3.new(math.sin(bobPhase) * amplitude.X, -math.abs(math.cos(bobPhase)) * amplitude.Y, 0)

	-- Sway lags behind the look direction, then settles.
	local settle = math.min(1, deltaTime * Config.VIEWMODEL_SWAY_RETURN)
	sway = sway:Lerp(swayTarget, settle)
	swayTarget = swayTarget:Lerp(Vector2.zero, settle)

	local kick = kickAlpha.Value
	local reload = reloadAlpha.Value
	local equip = equipAlpha.Value
	local offset = Config.VIEWMODEL_OFFSET:Lerp(Config.VIEWMODEL_ADS_OFFSET, ads)

	local root = camera.CFrame
		* CFrame.new(offset + bob)
		* CFrame.Angles(sway.Y * motionScale, sway.X * motionScale, 0)
		* CFrame.new(0, -Config.VIEWMODEL_RELOAD_DIP * reload - Config.VIEWMODEL_EQUIP_DROP * equip, Config.VIEWMODEL_KICK_BACK * kick)
		* CFrame.Angles(
			math.rad(Config.VIEWMODEL_KICK_ROTATION * kick - Config.VIEWMODEL_EQUIP_TILT * equip),
			0,
			math.rad(Config.VIEWMODEL_RELOAD_TILT * reload)
		)

	for index, part in parts do
		cframes[index] = root * offsets[part]
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)

	if flash then
		local visible = os.clock() < flashUntil
		flash.CFrame = if visible and muzzle then CFrame.new(muzzle.WorldPosition) else HIDDEN_CFRAME
		flash.Transparency = if visible then 0 else 1
		flash.PointLight.Enabled = visible
	end
end

-- The weapon trails the look direction: turning right swings it left, looking up dips it.
local function onLookDelta(delta)
	local max = Config.VIEWMODEL_SWAY_MAX
	swayTarget = Vector2.new(
		Utils.clamp(swayTarget.X + delta.X * Config.VIEWMODEL_SWAY_PER_PIXEL, -max, max),
		Utils.clamp(swayTarget.Y + delta.Y * Config.VIEWMODEL_SWAY_PER_PIXEL, -max, max)
	)
end

-- Shows `weapon` (a Weapons entry or nil) and plays the equip raise over EQUIP_TIME.
function ViewModel.setWeapon(weapon)
	if currentWeapon ~= weapon or not folder then
		currentWeapon = weapon
		build(weapon)
	end
	ViewModel.stopReload()
	equipAlpha.Value = 1
	tween(equipAlpha, TweenInfo.new(Config.EQUIP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), 0)
end

-- Fire kick and muzzle flash, played the moment the shot is sent.
function ViewModel.playFire()
	kickAlpha.Value = 1
	tween(kickAlpha, TweenInfo.new(Config.VIEWMODEL_KICK_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), 0)
	if currentWeapon and not currentWeapon.melee then
		flashUntil = os.clock() + Config.MUZZLE_FLASH_DURATION
	end
end

-- Dips the weapon down and back up over `duration` seconds.
function ViewModel.playReload(duration)
	reloadAlpha.Value = 0
	tween(reloadAlpha, TweenInfo.new(duration / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true), 1)
end

function ViewModel.stopReload()
	tween(reloadAlpha, TweenInfo.new(Config.ADS_TIME), 0)
end

-- Moves the weapon to the center (aimed) or back to the hip over ADS_TIME.
function ViewModel.setAds(aiming)
	tween(adsAlpha, TweenInfo.new(Config.ADS_TIME, Enum.EasingStyle.Quad), if aiming then 1 else 0)
end

function ViewModel.getAdsAlpha()
	return adsAlpha.Value
end

-- Hidden while looking through the sniper scope.
function ViewModel.setScopeHidden(hidden)
	scopeHidden = hidden
end

function ViewModel.Start()
	InputController.LookDelta:Connect(onLookDelta)
	player.CharacterAdded:Connect(function()
		adsAlpha.Value = 0
		reloadAlpha.Value = 0
		scopeHidden = false
	end)
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, update)
end

return ViewModel
