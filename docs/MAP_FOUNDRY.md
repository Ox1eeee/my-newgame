MAP DESIGN: "FOUNDRY". Read docs/DESIGN.md first (sections 3, 7, 8). Save this whole message as docs/MAP_FOUNDRY.md in the first PR. Two PRs: A (geometry, spawns, lighting) then B (validator and review tools). STOP after each. This REPLACES the map data from the earlier arena build, but keep the ArenaService API (setBarriers(open), getTeamSpawns(team), getDMSpawns()) so other code keeps working. You cannot see Roblox: follow the numbers exactly.

=== THEME AND SCALE ===
An industrial foundry yard: concrete, metal, wooden crates, a brick furnace in the center, pipes and a raised dock platform. Bright, clean, readable. No Studio assets. All parts Anchored, solid parts CanCollide true. Decor (pipes, hazard stripes, floor labels, neon trim) CanCollide false and CanQuery false. Keep the total under 400 parts.
Bounds: X -70..70, Z -100..100, floor top at Y = 0. Blue spawns at -Z, Orange at +Z.

=== HOW TO BUILD IT (important) ===
Only the BLUE half (center Z <= 0) is listed below. After building each part from the list, create its TWIN for the Orange side: twinCFrame = CFrame.Angles(0, math.pi, 0) * originalCFrame (a 180 degree rotation about the world origin, so (x,y,z) becomes (-x,y,-z)). Same size, material and color. Twin name = name with "Blue" replaced by "Orange" if it contains "Blue", otherwise name .. "_T". Parts flagged teamTint use Blue on the Blue half and Orange (240,140,50) on the twin. This gives a point-symmetric, fair map. The CENTER and OUTER lists are already symmetric: build them as listed with NO twins.
Helpers you need: makeBlock(name,size,pos,material,color), makeCyl(name,axis,diameter,length,pos,material,color) (axis "Y" = standing, "Z" = along Z; remember Roblox cylinders point along X, so rotate), makeRamp(name, bottomPos, topPos, width, thickness 1): a block of size (width, thickness, (top-bottom).Magnitude) with CFrame.lookAt(midpoint, topPos) then shifted down by thickness/2 along its own up axis so the TOP surface runs between the two points.
Group everything in Workspace.Arena under Models: Outer, BlueSide, OrangeSide, Center, Spawns.
Heights: tall walls 14, full cover 6 (crates), low cover 3.2 (players can shoot over it standing but are hidden crouched).
Colors: floor Concrete (138,140,146); walls Concrete (92,98,110); outer walls Concrete (74,78,88); crates WoodPlanks (176,128,78); low walls Concrete (120,124,134); pipes Metal (186,110,60); platform/ramp DiamondPlate (110,116,126); silo Metal (160,166,176); furnace walls Brick (150,76,58); furnace roof Metal (60,62,70); barrels Metal (190,60,50).

=== OUTER (no twins) ===
Floor | 140,2,200 | 0,-1,0
OuterWall_N | 148,30,4 | 0,15,-102
OuterWall_S | 148,30,4 | 0,15,102
OuterWall_W | 4,30,204 | -72,15,0
OuterWall_E | 4,30,204 | 72,15,0
Ceiling (invisible, collides, stops players from leaving) | 148,1,204 | 0,40,0

=== BLUE HALF (twins are created automatically) ===
Spawn room (inside X -26..26, Z -100..-80):
BlueSpawn_WallW | 2,14,20 | -26,7,-90
BlueSpawn_WallE | 2,14,20 | 26,7,-90
BlueSpawn_FrontFarW | 4,14,2 | -24,7,-80
BlueSpawn_FrontMid | 20,14,2 | 0,7,-80
BlueSpawn_FrontFarE | 4,14,2 | 24,7,-80
BlueSpawn_Roof | 52,1,20 | 0,14.5,-90 (Metal 60,62,70)
Barrier_Blue_W (invisible, collision group Barrier) | 12,14,2 | -16,7,-80
Barrier_Blue_E (invisible, collision group Barrier) | 12,14,2 | 16,7,-80
BlueSpawn_FloorTint (teamTint, no collision) | 48,0.2,20 | 0,0.1,-90
BlueSpawn_Trim (teamTint, Neon, no collision) | 48,0.6,0.6 | 0,11,-99.7
Exits are X -22..-10 and X 10..22. Sign: a SurfaceGui with the text "BLUE" (team color) on the +Z face of BlueSpawn_FrontMid.
Hazard stripes across each exit at Z -77: 6 alternating yellow (255,200,40) and black (30,30,30) blocks (2,0.1,2) per exit, spanning the exit width, no collision.
Team spawn points: TeamSpawn_Blue_1..5 at (-16,3.2,-91), (-8,3.2,-91), (0,3.2,-91), (8,3.2,-91), (16,3.2,-91), each facing +Z (toward the map center); the twin set TeamSpawn_Orange_1..5 comes from the twin rule.

Courtyard (Z -80..-56):
Crate_C1 | 6,6,6 | -32,3,-70
Crate_C1b (stacked) | 6,6,6 | -32,9,-70
Crate_C2 | 6,6,6 | 32,3,-70
LowWall_Mid | 14,3.2,2 | 0,1.6,-66
LowWall_W | 2,3.2,12 | -54,1.6,-66
LowWall_E | 2,3.2,12 | 54,1.6,-66
Container_W | 16,7,7 | -60,3.5,-76 (CorrugatedMetal 196,84,66)
Container_E | 16,7,7 | 60,3.5,-76 (CorrugatedMetal 74,140,150)
Barrel_1 | Cyl(Y) d2.4 h3.6 | -8,1.8,-72
Barrel_2 | Cyl(Y) d2.4 h3.6 | 10,1.8,-74

Mid Plaza (X -38..38, Z -56..-22), open to the courtyard:
TallStack_M1 | 6,12,6 | -14,6,-44
TallStack_M2 | 6,12,6 | 24,6,-42
LowWall_M1 | 10,3.2,2 | 6,1.6,-50
LowWall_M2 | 2,3.2,10 | -24,1.6,-52
Crate_M3 | 6,6,6 | 0,3,-34
Crate_M4 | 6,6,6 | -26,3,-30
Barrel_3 | Cyl(Y) d2.4 h3.6 | -30,1.8,-40
Barrel_4 | Cyl(Y) d2.4 h3.6 | 22,1.8,-24

PIPES lane (west side, X -70..-40, Z -56..-22), with a wall at X = -40 and a gate:
WestWall_A | 2,14,12 | -40,7,-50
WestWall_B | 2,14,14 | -40,7,-29
(gate opening at Z -44..-36, 8 wide)
Crate_WL1 | 6,6,6 | -58,3,-34
Crate_WL2 | 6,6,6 | -48,3,-50
LowWall_WL | 8,3.2,2 | -52,1.6,-26
Barrel_5 | Cyl(Y) d2.4 h3.6 | -64,1.8,-44
Pipe_W1 (decor) | Cyl(Z) d3 L34 | -67.5,9,-39
Pipe_W2 (decor) | Cyl(Z) d2 L34 | -64,12,-39

DOCKS lane (east side, X 40..70, Z -56..-22), with a wall at X = 40 and a gate:
EastWall_A | 2,14,18 | 40,7,-47
EastWall_B | 2,14,8 | 40,7,-26
(gate opening at Z -38..-30, 8 wide)
Platform_E | 16,4,16 | 58,2,-46 (DiamondPlate)
Ramp_E | makeRamp bottom (58,0,-28), top (58,4,-38), width 8
PlatformCover_1 | 10,3.2,2 | 58,5.6,-52
PlatformCover_2 | 2,3.2,12 | 51,5.6,-46
Crate_EL2 | 6,6,6 | 47,3,-28
Crate_EL3 | 6,6,6 | 66,3,-22
Barrel_6 | Cyl(Y) d2.4 h3.6 | 64,1.8,-34
Pipe_E1 (decor) | Cyl(Z) d3 L34 | 67.5,9,-39

Courts (Z -22..-3; the Furnace sits between them):
Crate_SC1 | 6,6,6 | -56,3,-12
Crate_SC2 | 6,6,6 | -62,3,-6
Silo_W | Cyl(Y) d10 h16 | -32,8,-17
LowWall_CW | 2,3.2,12 | -44,1.6,-8
Container_CC | 16,7,7 | 50,3.5,-9 (CorrugatedMetal 74,140,150)
Crate_CC2 | 6,6,6 | 36,3,-14
LowWall_CE | 2,3.2,12 | 30,1.6,-6

DM spawn points (twins become DMSpawn_7..12):
DMSpawn_1 (-58,3.2,-62) | DMSpawn_2 (56,3.2,-62) | DMSpawn_3 (-20,3.2,-52) | DMSpawn_4 (22,3.2,-46) | DMSpawn_5 (-52,3.2,-42) | DMSpawn_6 (-46,3.2,-17)

=== CENTER: THE FURNACE (no twins, build exactly) ===
Footprint X -20..20, Z -16..16, walls 14 high, with 2 doorways on each of the north and south faces and one doorway on each of the east and west faces.
F_Front_W | 6,14,2 | -17,7,-16 ; F_Front_M | 16,14,2 | 0,7,-16 ; F_Front_E | 6,14,2 | 17,7,-16
F_Back_W | 6,14,2 | -17,7,16 ; F_Back_M | 16,14,2 | 0,7,16 ; F_Back_E | 6,14,2 | 17,7,16
(doorways at X -14..-8 and X 8..14 on both faces)
F_Side_W1 | 2,14,12 | -20,7,-10 ; F_Side_W2 | 2,14,12 | -20,7,10
F_Side_E1 | 2,14,12 | 20,7,-10 ; F_Side_E2 | 2,14,12 | 20,7,10
(side doorways at Z -4..4)
F_Roof | 42,1,34 | 0,14.5,0
F_Pillar | 6,14,6 | 0,7,0
F_Cover1 | 10,3.2,2 | -9,1.6,-7 ; F_Cover2 | 10,3.2,2 | 9,1.6,7
F_Floor (Slate 66,56,52, no collision) | 36,0.2,28 | 0,0.1,0
F_Glow1 (Neon 255,140,40, no collision) | 36,0.4,0.4 | 0,13.5,-8 ; F_Glow2 | 36,0.4,0.4 | 0,13.5,8
PointLight (color 255,150,60, range 30, brightness 2) inside each glow part.
A SurfaceGui "FURNACE" on the outer face of F_Front_M and F_Back_M.

=== FLOOR LABELS (decor, readable from above; SurfaceGui on the Top face of a thin transparent part 12 x 0.1 x 6) ===
"PIPES" at (-55,0.15,-40) | "DOCKS" at (55,0.15,-58) | "MID" at (0,0.15,-40) | "SILO COURT" at (-50,0.15,-16) | "CONTAINER COURT" at (45,0.15,-17) | "DOCK PLATFORM" on top of the platform at (58,4.15,-46)
Labels are twinned with the rest of the half (so they read correctly from the other team's side).

=== LIGHTING (ArenaService.applyLighting) ===
Lighting: Brightness 2.5, ClockTime 15, GeographicLatitude 35, Ambient (110,115,125), OutdoorAmbient (140,145,155), EnvironmentDiffuseScale 0.4, EnvironmentSpecularScale 0.3, ShadowSoftness 0.2. Add Atmosphere (Density 0.25, Offset 0.1, Color 200,210,225, Haze 0.5), Bloom (Intensity 0.25, Size 14, Threshold 1), ColorCorrection (Saturation 0.1, Contrast 0.08), SunRays (Intensity 0.04). Set StreamingEnabled false.

=== SPAWN API ===
getTeamSpawns(team) returns the 5 CFrames of that team (facing the map center); getDMSpawns() returns the 12 CFrames. Spawn pads are invisible 4x0.2x4 parts named as above. TESTING_MODE shows them as small neon pads.

PR A acceptance: rojo build passes, the map matches the lists, every Blue part has an Orange twin, both teams have 5 spawns plus barriers on both exits, and the lighting applies without errors.

=== PR B: VALIDATOR AND REVIEW TOOLS (TESTING_MODE only) ===
1. MapValidator.run() prints PASS/FAIL for:
   a) Symmetry: for every collidable part under Arena, find a part at the point-mirrored position (-x,y,-z) with the same size and material (ignore team colors). List any that don't match.
   b) Reachability: use PathfindingService with AgentRadius 2, AgentHeight 5, AgentCanJump true to check paths from every team spawn to every other team spawn, every DM spawn, and the center (0,3,0). List failures.
   c) Stuck check: for every spawn point, check that GetPartBoundsInBox(spawn CFrame, Vector3.new(3,6,3)) only hits the floor.
   d) Sightlines: cast 400 random eye-height rays (Y 5) between random floor points and report the 5 longest clear lines. FAIL if any is longer than 110 studs. For a failure, add a Crate (6,6,6) to the BLUE half list near the midpoint (the twin keeps it symmetrical), document the change in the PR, and rerun.
   e) Part count (must stay under 400) and collision group setup (Barrier exists on both exits).
2. Overview camera: press F8 to toggle a top-down view (camera at (0,260,0) looking straight down, FOV 40) with the team spawns and DM spawns marked in neon and the floor labels visible; F8 again returns to normal.
3. Print a concise table of results at the end. Report anything you could not verify.
PR B acceptance: the validator prints all five checks and I can see the whole map in the overview.