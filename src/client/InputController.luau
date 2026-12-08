-- InputController: Reads keyboard, mouse and touch input and turns it into game actions (fire, aim, reload, crouch, equip).
-- Other client modules listen to it instead of reading input themselves. So far: the TESTING_MODE F9 teleport.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local InputController = {}

function InputController.Start()
	if not Config.TESTING_MODE then
		return
	end
	-- gameProcessed is ignored on purpose: Roblox's Developer Console also uses F9 and consumes the key.
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Config.DEBUG_KEY_TOGGLE_LOBBY_ARENA then
			Remotes.get("DebugTeleport"):FireServer()
		end
	end)
end

return InputController
