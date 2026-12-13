-- ArenaBuilder: builds the "Foundry" map (docs/MAP_FOUNDRY.md) from FoundryMap data as Workspace.Arena, grouped
-- into the Models Outer, BlueSide, OrangeSide, Center and Spawns. Every BlueHalf entry gets an Orange twin.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FoundryMap = require(script.Parent:WaitForChild("FoundryMap"))

local ArenaBuilder = {}

local TWIN = CFrame.Angles(0, math.pi, 0) -- 180 degrees about the world origin: (x, y, z) -> (-x, y, -z)
local RAMP_THICKNESS = 1
local CYLINDER_ROTATION = {
	Y = CFrame.Angles(0, 0, math.rad(90)), -- Roblox cylinders point along X
	Z = CFrame.Angles(0, math.rad(90), 0),
}
local DM_MARKER_COLOR = Color3.fromRGB(255, 255, 120)
local SPAWN_PAD_Y = 0.3 -- pad center above the floor under the spawn point (clear of the floor tint)
local LABEL_YAW = math.pi -- turns the Blue floor labels so their text reads for players walking out of Blue's side
local LABEL_COLOR = Color3.fromRGB(255, 255, 255)
local SIGN_PIXELS_PER_STUD = 20

local function finishPart(part, name, cframe, material, color, parent)
	part.Name = name
	part.CFrame = cframe
	part.Material = material
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.Parent = parent
	return part
end

local function makeBlock(name, size, cframe, material, color, parent)
	local part = Instance.new("Part")
	part.Size = size
	return finishPart(part, name, cframe, material, color, parent)
end

-- axis "Y" = standing, "Z" = along Z.
local function makeCyl(name, axis, diameter, length, cframe, material, color, parent)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(length, diameter, diameter)
	return finishPart(part, name, cframe * CYLINDER_ROTATION[axis], material, color, parent)
end

-- CFrame and size of a ramp whose TOP surface runs from bottomPos to topPos.
local function rampPlacement(bottomPos, topPos, width)
	local cframe = CFrame.lookAt((bottomPos + topPos) / 2, topPos) * CFrame.new(0, -RAMP_THICKNESS / 2, 0)
	return cframe, Vector3.new(width, RAMP_THICKNESS, (topPos - bottomPos).Magnitude)
end

local function setDecor(part)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local function makeSign(part, face, text, color)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SIGN_PIXELS_PER_STUD
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.8, 0.5)
	label.Position = UDim2.fromScale(0.1, 0.25)
	label.BackgroundTransparency = 1
	label.TextColor3 = color
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local function twinName(name)
	if string.find(name, "Blue", 1, true) then
		return (string.gsub(name, "Blue", "Orange"))
	end
	return name .. "_T"
end

-- Builds one FoundryMap entry. twin = true builds its Orange twin instead. Returns the part.
local function buildEntry(entry, parent, twin)
	local style = FoundryMap.Styles[entry.style]
	local material, color = style[1], style[2]
	if entry.teamTint then
		color = if twin then FoundryMap.ORANGE_TINT else Config.TEAM_COLORS.Blue
	end
	local name = if twin then twinName(entry.name) else entry.name
	local part
	if entry.kind == "cyl" then
		local cframe = CFrame.new(entry.position)
		part = makeCyl(name, entry.axis, entry.diameter, entry.length, if twin then TWIN * cframe else cframe, material, color, parent)
	elseif entry.kind == "ramp" then
		local cframe, size = rampPlacement(entry.bottom, entry.top, entry.width)
		part = makeBlock(name, size, if twin then TWIN * cframe else cframe, material, color, parent)
	else
		local cframe = CFrame.new(entry.position)
		part = makeBlock(name, entry.size, if twin then TWIN * cframe else cframe, material, color, parent)
	end
	if entry.decor then
		setDecor(part)
	end
	if entry.invisible then
		part.Transparency = 1
		part.CastShadow = false
	end
	if entry.barrier then
		part.CanQuery = false
		part.CanTouch = false
		part.CollisionGroup = "Barrier"
	end
	if entry.light then
		local light = Instance.new("PointLight")
		light.Color = FoundryMap.GLOW_LIGHT.color
		light.Range = FoundryMap.GLOW_LIGHT.range
		light.Brightness = FoundryMap.GLOW_LIGHT.brightness
		light.Parent = part
	end
	if entry.sign then
		local team = if twin then "Orange" else "Blue"
		if entry.sign.team then
			makeSign(part, entry.sign.face, string.upper(team), if twin then FoundryMap.ORANGE_TINT else Config.TEAM_COLORS.Blue)
		else
			makeSign(part, entry.sign.face, entry.sign.text, FoundryMap.Styles.Glow[2])
		end
	end
	return part
end

local function makeFloorLabel(name, cframe, text, parent)
	local part = makeBlock(name, FoundryMap.LABEL_SIZE, cframe, Enum.Material.SmoothPlastic, LABEL_COLOR, parent)
	part.Transparency = 1
	setDecor(part)
	makeSign(part, Enum.NormalId.Top, text, LABEL_COLOR)
end

local function makeSpawnPad(name, spawnCFrame, color, visible, parent)
	local position = spawnCFrame.Position
	local floorY = position.Y - 3.2 -- spawn points sit 3.2 above the surface they stand on
	local cframe = spawnCFrame.Rotation + Vector3.new(position.X, floorY + SPAWN_PAD_Y, position.Z)
	local pad = makeBlock(name, FoundryMap.SPAWN_PAD_SIZE, cframe, Enum.Material.Neon, color, parent)
	setDecor(pad)
	pad.Transparency = if visible then 0 else 1
end

local function makeModel(name, parent)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- Builds the arena and returns:
-- { model, barriers = {Part} (both exits of both spawn rooms), teamSpawns = { Blue = {CFrame}, Orange = {CFrame} },
--   spawnRooms = { Blue = { cframe, size }, Orange = { cframe, size } }, dmSpawns = {CFrame}, center = CFrame }
-- options.showSpawnMarkers shows the spawn pads as small neon pads (TESTING_MODE).
function ArenaBuilder.build(options)
	local showPads = options ~= nil and options.showSpawnMarkers == true
	local arena = makeModel("Arena", nil)
	local outer = makeModel("Outer", arena)
	local blueSide = makeModel("BlueSide", arena)
	local orangeSide = makeModel("OrangeSide", arena)
	local center = makeModel("Center", arena)
	local spawns = makeModel("Spawns", arena)

	for _, entry in FoundryMap.Outer do
		buildEntry(entry, outer, false)
	end
	for _, entry in FoundryMap.Center do
		buildEntry(entry, center, false)
	end

	local barriers = {}
	for _, entry in FoundryMap.BlueHalf do
		local blue = buildEntry(entry, blueSide, false)
		local orange = buildEntry(entry, orangeSide, true)
		if entry.barrier then
			table.insert(barriers, blue)
			table.insert(barriers, orange)
		end
	end

	local hazards = FoundryMap.Hazards
	for exitName, firstX in hazards.exits do
		for index = 1, hazards.count do
			local name = string.format("Hazard_%s_%d", exitName, index)
			local cframe = CFrame.new(firstX + (index - 1) * hazards.size.X, hazards.y, hazards.z)
			local color = FoundryMap.HAZARD_COLORS[(index - 1) % #FoundryMap.HAZARD_COLORS + 1]
			setDecor(makeBlock(name, hazards.size, cframe, Enum.Material.SmoothPlastic, color, blueSide))
			setDecor(makeBlock(name .. "_T", hazards.size, TWIN * cframe, Enum.Material.SmoothPlastic, color, orangeSide))
		end
	end

	for index, label in FoundryMap.Labels do
		local cframe = CFrame.new(label.position) * CFrame.Angles(0, LABEL_YAW, 0)
		makeFloorLabel("Label_" .. index, cframe, label.text, blueSide)
		makeFloorLabel("Label_" .. index .. "_T", TWIN * cframe, label.text, orangeSide)
	end

	local teamSpawns = { Blue = {}, Orange = {} }
	for index, position in FoundryMap.TeamSpawns do
		local blue = CFrame.lookAt(position, position + Vector3.zAxis) -- facing +Z, the map center
		local orange = TWIN * blue
		teamSpawns.Blue[index], teamSpawns.Orange[index] = blue, orange
		makeSpawnPad("TeamSpawn_Blue_" .. index, blue, Config.TEAM_COLORS.Blue, showPads, spawns)
		makeSpawnPad("TeamSpawn_Orange_" .. index, orange, FoundryMap.ORANGE_TINT, showPads, spawns)
	end

	-- Blue-half points are DMSpawn_1..6, their twins DMSpawn_7..12. Each faces the map center.
	local dmSpawns = {}
	local half = #FoundryMap.DMSpawns
	for index, position in FoundryMap.DMSpawns do
		local cframe = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
		dmSpawns[index], dmSpawns[index + half] = cframe, TWIN * cframe
	end
	for index, cframe in dmSpawns do
		makeSpawnPad("DMSpawn_" .. index, cframe, DM_MARKER_COLOR, showPads, spawns)
	end

	arena.Parent = workspace
	local room = FoundryMap.BlueSpawnRoom
	return {
		model = arena,
		barriers = barriers,
		teamSpawns = teamSpawns,
		spawnRooms = {
			Blue = room,
			Orange = { cframe = TWIN * room.cframe, size = room.size },
		},
		dmSpawns = dmSpawns,
		center = FoundryMap.DebugDrop,
	}
end

return ArenaBuilder
