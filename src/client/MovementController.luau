-- MovementController: walk speed, jump height and crouch for the local character (default Roblox controls do the moving).
-- Crouch drops speed to CROUCH_SPEED, lowers the camera and tells the server through CrouchState.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))

local MovementController = {}

local player = Players.LocalPlayer
local humanoid = nil
local crouching = false
local speedMultiplier = 1 -- the equipped weapon's moveSpeedMult (later phases)

local function applySpeed()
	if humanoid then
		local base = if crouching then Config.CROUCH_SPEED else Config.WALK_SPEED
		humanoid.WalkSpeed = base * speedMultiplier
	end
end

local function setCrouching(value)
	crouching = value
	applySpeed()
	CameraController.setCrouched(value)
	Remotes.get("CrouchState"):FireServer(value)
end

local function onCharacterAdded(character)
	humanoid = character:WaitForChild("Humanoid")
	humanoid.AutoRotate = false
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Config.JUMP_HEIGHT
	crouching = InputController.isCrouching()
	applySpeed()
	CameraController.setCrouched(crouching)
	Remotes.get("CrouchState"):FireServer(crouching)
end

function MovementController.setSpeedMultiplier(multiplier)
	speedMultiplier = multiplier
	applySpeed()
end

function MovementController.isCrouching()
	return crouching
end

function MovementController.Start()
	InputController.CrouchChanged:Connect(setCrouching)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

return MovementController
