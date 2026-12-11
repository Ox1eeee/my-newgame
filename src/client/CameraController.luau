-- CameraController: First-person Scriptable camera at the Head (minus the smooth crouch drop), mouse look,
-- sensitivity, FOV and recoil offsets. Also turns the character to the camera yaw and hides the local body.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Utils = require(Shared:WaitForChild("Utils"))
local InputController = require(script.Parent:WaitForChild("InputController"))

local CameraController = {}

local RENDER_STEP_NAME = "STRIKECamera"

local player = Players.LocalPlayer
local yaw = 0 -- degrees
local pitch = 0 -- degrees
local recoilPitch = 0 -- degrees, added on top of pitch (phase 5)
local recoilYaw = 0
local sensitivity = { mouse = Config.SENS_DEFAULT, touch = Config.SENS_DEFAULT } -- per look source
local baseFov = Config.FOV_DEFAULT -- the settings menu FOV; ADS zooms relative to the weapon's adsFov
local cursorOwners = {} -- menus that need a free mouse: { [owner] = true } (settings, buy menu)
local fovValue = Instance.new("NumberValue") -- tweened by setFov
fovValue.Value = Config.FOV_DEFAULT
local fovTween = nil
local zoomed = false -- setFov (ADS) is active; resetFov clears it
local crouched = false
local crouchDrop = 0
local eyePosition = Vector3.zero
local hiddenParts = {}
local spectateModel = nil -- a teammate's character or test bot to watch in first person (SpectateController)
local spectateParts = {}

local function onLookDelta(delta, source)
	if GuiService.MenuIsOpen or next(cursorOwners) ~= nil then
		return
	end
	local perPixel = if source == "touch" then Config.LOOK_DEGREES_PER_PIXEL_TOUCH else Config.LOOK_DEGREES_PER_PIXEL_PC
	-- Zoomed in (ADS / scope): scale with the FOV ratio so the crosshair moves over the target at the same rate.
	local degrees = perPixel * (sensitivity[source] or sensitivity.mouse) * (fovValue.Value / baseFov)
	yaw -= delta.X * degrees
	-- Keep pitch + recoil inside the limit, so no mouse movement is lost to the render clamp.
	local limit = Config.CAMERA_PITCH_LIMIT
	pitch = Utils.clamp(pitch - delta.Y * degrees, -limit - recoilPitch, limit - recoilPitch)
end

local function trackHidden(instance)
	if instance:IsA("BasePart") or instance:IsA("Decal") then
		hiddenParts[instance] = true
	end
end

local function onCharacterAdded(character)
	table.clear(hiddenParts)
	for _, descendant in character:GetDescendants() do
		trackHidden(descendant)
	end
	character.DescendantAdded:Connect(trackHidden)
	character.DescendantRemoving:Connect(function(instance)
		hiddenParts[instance] = nil
	end)

	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root then
		local _, rootYaw = root.CFrame:ToOrientation()
		yaw = math.deg(rootYaw)
	end
	pitch = 0
	recoilPitch, recoilYaw = 0, 0
	crouched, crouchDrop = false, 0
end

local function update(deltaTime)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = fovValue.Value
	if GuiService.MenuIsOpen or next(cursorOwners) ~= nil then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	end

	local target = if crouched then Config.CROUCH_CAMERA_DROP else 0
	crouchDrop = Utils.lerp(crouchDrop, target, math.min(1, deltaTime * Config.CROUCH_TRANSITION_SPEED))

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	local alive = humanoid and humanoid.Health > 0

	if root and alive then
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(yaw), 0)
	end
	if head then
		eyePosition = head.Position - Vector3.new(0, crouchDrop, 0)
	end

	local spectateHead = spectateModel and spectateModel.Parent and spectateModel:FindFirstChild("Head")
	local spectateRoot = spectateModel
		and (spectateModel:FindFirstChild("HumanoidRootPart") or spectateModel.PrimaryPart)
	if spectateHead and spectateRoot then
		-- First person from the watched player's head, facing where their body faces.
		local look = spectateRoot.CFrame.LookVector
		camera.CFrame = CFrame.lookAt(spectateHead.Position, spectateHead.Position + Vector3.new(look.X, 0, look.Z))
		for _, part in spectateModel:GetDescendants() do
			if part:IsA("BasePart") or part:IsA("Decal") then
				part.LocalTransparencyModifier = 1
				spectateParts[part] = true
			end
		end
	else
		local lookPitch = Utils.clamp(pitch + recoilPitch, -Config.CAMERA_PITCH_LIMIT, Config.CAMERA_PITCH_LIMIT)
		camera.CFrame = CFrame.new(eyePosition)
			* CFrame.Angles(0, math.rad(yaw + recoilYaw), 0)
			* CFrame.Angles(math.rad(lookPitch), 0, 0)
	end

	-- Re-applied every frame because Roblox's own camera scripts may reset it.
	for part in hiddenParts do
		part.LocalTransparencyModifier = 1
	end
end

-- Watches another character (or test bot) in first person; nil returns to the local player's own view.
function CameraController.setSpectateTarget(model)
	if model == spectateModel then
		return
	end
	for part in spectateParts do
		part.LocalTransparencyModifier = 0
	end
	table.clear(spectateParts)
	spectateModel = model
end

-- Recoil (phase 5): adds a kick in degrees on top of the player's aim.
function CameraController.addRecoil(pitchDegrees, yawDegrees)
	recoilPitch = math.min(recoilPitch + pitchDegrees, Config.CAMERA_PITCH_LIMIT - pitch)
	recoilYaw += yawDegrees
end

-- Current recoil offset in degrees, and a setter used when the camera recovers.
function CameraController.getRecoil()
	return recoilPitch, recoilYaw
end

function CameraController.setRecoil(pitchDegrees, yawDegrees)
	recoilPitch, recoilYaw = pitchDegrees, yawDegrees
end

local function applyFov(newFov, duration)
	if fovTween then
		fovTween:Cancel()
		fovTween = nil
	end
	if not duration or duration <= 0 then
		fovValue.Value = newFov
		return
	end
	fovTween = TweenService:Create(fovValue, TweenInfo.new(duration, Enum.EasingStyle.Quad), { Value = newFov })
	fovTween:Play()
end

-- Tweens the FOV to newFov (a zoom, e.g. ADS) over `duration` seconds (instant when duration is nil or 0).
function CameraController.setFov(newFov, duration)
	zoomed = true
	applyFov(newFov, duration)
end

function CameraController.resetFov(duration)
	zoomed = false
	applyFov(baseFov, duration)
end

function CameraController.getFov()
	return fovValue.Value
end

-- source: "mouse" | "touch" (separate values in the settings menu).
function CameraController.setSensitivity(value, source)
	sensitivity[source or "mouse"] = Utils.clamp(value, Config.SENS_MIN, Config.SENS_MAX)
end

function CameraController.getSensitivity(source)
	return sensitivity[source or "mouse"]
end

-- The unzoomed FOV from the settings menu. Applies now unless the player is zoomed in.
function CameraController.setBaseFov(value)
	baseFov = Utils.clamp(value, Config.FOV_MIN, Config.FOV_MAX)
	if not zoomed then
		applyFov(baseFov)
	end
end

function CameraController.getBaseFov()
	return baseFov
end

-- Frees the mouse and stops looking while any owner (a menu name, default "settings") wants it free.
function CameraController.setCursorFree(free, owner)
	cursorOwners[owner or "settings"] = if free then true else nil
end

function CameraController.isCursorFree()
	return next(cursorOwners) ~= nil
end

function CameraController.setCrouched(value)
	crouched = value
end

-- The camera's current CFrame (where shots come from in later phases).
function CameraController.getLookCFrame()
	return workspace.CurrentCamera.CFrame
end

function CameraController.Start()
	InputController.LookDelta:Connect(onLookDelta)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController
