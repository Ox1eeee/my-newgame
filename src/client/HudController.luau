-- HudController: Draws the main HUD: health, armor, ammo, weapon name, score, round, timer, credits and banners.
-- Only displays values the server sends. So far: hides Roblox's default hotbar, health bar and player list.
local StarterGui = game:GetService("StarterGui")

local HudController = {}

local HIDDEN_CORE_GUIS = {
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.Health,
	Enum.CoreGuiType.PlayerList,
}
local CORE_GUI_RETRIES = 10
local CORE_GUI_RETRY_DELAY = 0.5

local function hideCoreGuis()
	for _ = 1, CORE_GUI_RETRIES do
		local ok = pcall(function()
			for _, coreGui in HIDDEN_CORE_GUIS do
				StarterGui:SetCoreGuiEnabled(coreGui, false)
			end
		end)
		if ok then
			return
		end
		task.wait(CORE_GUI_RETRY_DELAY)
	end
end

function HudController.Start()
	task.spawn(hideCoreGuis)
end

return HudController
