-- DamageNumbers: floating numbers at the hit point for damage this player dealt (DamageNumber remote).
-- Headshots are red, kills are bigger; each number rises and fades out.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local DamageNumbers = {}

local DURATION = 0.8
local RISE = Vector3.new(0, 2.5, 0)
local SIZE = UDim2.fromScale(3, 1.2) -- studs
local KILL_SIZE = UDim2.fromScale(4, 1.6)
local BODY_COLOR = Color3.new(1, 1, 1)
local HEAD_COLOR = Color3.fromRGB(255, 80, 80)

function DamageNumbers.show(position, amount, zone, killed)
	local anchor = Instance.new("Attachment")
	anchor.Name = "DamageNumber"
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain

	local billboard = Instance.new("BillboardGui")
	billboard.Size = if killed then KILL_SIZE else SIZE
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = tostring(amount)
	label.TextColor3 = if zone == "head" then HEAD_COLOR else BODY_COLOR
	label.TextStrokeTransparency = 0.4
	label.Parent = billboard

	local info = TweenInfo.new(DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, { StudsOffsetWorldSpace = RISE }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, DURATION + 0.1)
end

return DamageNumbers
