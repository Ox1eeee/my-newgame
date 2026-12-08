-- PlayerState: Holds each player's server-side match data (team, credits, armor, loadout, kills, deaths, assists).
-- The server's single record of who has what; other services read and change it through here. So far: crouching.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local PlayerState = {}

local states = {}

local function create(player)
	states[player] = {
		crouching = false,
	}
end

-- The player's state table, or nil if they have left.
function PlayerState.get(player)
	return states[player]
end

function PlayerState.isCrouching(player)
	local state = states[player]
	return state ~= nil and state.crouching
end

function PlayerState.Start()
	Players.PlayerAdded:Connect(create)
	for _, player in Players:GetPlayers() do
		create(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	Remotes.get("CrouchState").OnServerEvent:Connect(function(player, crouching)
		local state = states[player]
		if state and type(crouching) == "boolean" then
			state.crouching = crouching
		end
	end)
end

return PlayerState
