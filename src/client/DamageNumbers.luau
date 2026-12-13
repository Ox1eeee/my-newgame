-- DamageNumbers: floating numbers at the hit point for damage this player dealt (DamageNumber remote).
-- Headshots are red, kills are bigger; each number rises and fades out. A fixed pool of POOL_SIZE billboards is
-- reused (oldest first), so rapid fire creates no new Instances and never shows more than POOL_SIZE at once.
local TweenService = game:GetService("TweenService")

local DamageNumbers = {}

local POOL_SIZE = 12
local DURATION = 0.8
local RISE = Vector3.new(0, 2.5, 0)
local SIZE = UDim2.fromScale(3, 1.2) -- studs
local KILL_SIZE = UDim2.fromScale(4, 1.6)
local BODY_COLOR = Color3.new(1, 1, 1)
local HEAD_COLOR = Color3.fromRGB(255, 80, 80)

local pool = nil
local nextIndex = 1

local function makeEntry()
	local anchor = Instance.new("Attachment")
	anchor.Name = "DamageNumber"
	anchor.Parent = workspace.Terrain

	local billboard = Instance.new("BillboardGui")
	billboard.Size = SIZE
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Enabled = false
	billboard.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextStrokeTransparency = 0.4
	label.Parent = billboard

	local info = TweenInfo.new(DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	return {
		anchor = anchor,
		billboard = billboard,
		label = label,
		rise = TweenService:Create(billboard, info, { StudsOffsetWorldSpace = RISE }),
		fade = TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }),
		token = 0,
	}
end

function DamageNumbers.show(position, amount, zone, killed)
	if not pool then
		pool = {}
		for index = 1, POOL_SIZE do
			pool[index] = makeEntry()
		end
	end
	local entry = pool[nextIndex]
	nextIndex = nextIndex % POOL_SIZE + 1

	entry.rise:Cancel()
	entry.fade:Cancel()
	entry.anchor.WorldPosition = position
	entry.billboard.Size = if killed then KILL_SIZE else SIZE
	entry.billboard.StudsOffsetWorldSpace = Vector3.zero
	entry.billboard.Enabled = true
	entry.label.Text = tostring(amount)
	entry.label.TextColor3 = if zone == "head" then HEAD_COLOR else BODY_COLOR
	entry.label.TextTransparency, entry.label.TextStrokeTransparency = 0, 0.4
	entry.rise:Play()
	entry.fade:Play()

	entry.token += 1
	local token = entry.token
	task.delay(DURATION, function()
		if entry.token == token then
			entry.billboard.Enabled = false
		end
	end)
end

return DamageNumbers
