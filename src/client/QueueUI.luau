-- QueueUI: Shows which queue the player is in, the countdown, and a Leave queue button.
-- Updates from the server's QueueUpdate remote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local InputController = require(script.Parent:WaitForChild("InputController"))

local QueueUI = {}

local FONT = Enum.Font.GothamBold
local TEXT = Color3.new(1, 1, 1)
local DIM_TEXT = Color3.fromRGB(190, 192, 200)
local PANEL = Color3.fromRGB(15, 17, 22)
local LEAVE_COLOR = Color3.fromRGB(205, 55, 45)
local MIN_TEXT = 10

local player = Players.LocalPlayer
local panel, title, status, leaveButton = nil, nil, nil, nil

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius, 0)
	c.Parent = parent
end

local function label(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = TEXT
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	for key, value in props do
		l[key] = value
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = MIN_TEXT
	limit.Parent = l
	l.Parent = parent
	return l
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "QueueUI"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false

	-- Bottom-center, above the ammo panel on phones and clear of the crosshair and touch buttons.
	panel = Instance.new("Frame")
	panel.Name = "Queue"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.fromScale(0.5, 0.83)
	panel.Size = UDim2.fromScale(0.32, 0.16)
	panel.BackgroundColor3 = PANEL
	panel.BackgroundTransparency = 0.25
	panel.Visible = false
	corner(panel, 0.15)
	panel.Parent = gui

	title = label(panel, { Size = UDim2.fromScale(0.6, 0.42), Position = UDim2.fromScale(0.05, 0.1) })
	status = label(panel, { TextColor3 = DIM_TEXT, Size = UDim2.fromScale(0.6, 0.3), Position = UDim2.fromScale(0.05, 0.58) })

	local leave = Instance.new("TextButton")
	leave.Name = "Leave"
	leave.AnchorPoint = Vector2.new(1, 0.5)
	leave.Position = UDim2.fromScale(0.96, 0.5)
	leave.Size = UDim2.fromScale(0.3, 0.76)
	leave.BackgroundColor3 = LEAVE_COLOR
	leave.Font = FONT
	leave.Text = "LEAVE"
	leave.TextColor3 = TEXT
	leave.TextScaled = true
	corner(leave, 0.25)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0.22, 0), UDim.new(0.22, 0)
	padding.Parent = leave
	leave.Parent = panel
	leave.Activated:Connect(function()
		Remotes.get("QueueRequest"):FireServer(nil)
	end)
	leaveButton = leave

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function onQueueUpdate(data)
	panel.Visible = data ~= nil
	if not data then
		return
	end
	title.Text = string.format("Queued for %s  %d/%d", data.displayName, data.count, data.needed)
	status.Text = if data.inProgress then "Match in progress, you're next"
		elseif data.countdown then string.format("Starting in %d", data.countdown)
		else "Waiting for players"
end

local function updateLeaveText(touchMode)
	leaveButton.Text = if touchMode then "LEAVE" else "LEAVE (L)"
end

function QueueUI.Start()
	build()
	updateLeaveText(InputController.isTouchMode())
	InputController.TouchModeChanged:Connect(updateLeaveText)
	InputController.LeaveQueuePressed:Connect(function()
		if panel.Visible then
			Remotes.get("QueueRequest"):FireServer(nil)
		end
	end)
	Remotes.get("QueueUpdate").OnClientEvent:Connect(onQueueUpdate)
end

return QueueUI
