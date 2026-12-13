GUN DESIGN. Read docs/DESIGN.md first (sections 5, 6, 7). Also save this whole message as docs/ART_GUNS.md in the first PR. Two PRs: A (models, gallery, tools) then B (integration and effects). STOP after each and wait for me to say "next". Everything is built from basic Parts in code. No Studio assets, no meshes, no textures, no sounds. You cannot see Roblox, so every position below is a starting value that I will tune live with the nudge tool you will build.

=== CONVENTIONS ===
Units are studs. Every weapon is ONE Model whose PrimaryPart is a part named "Handle" (the grip), located at the model origin (0,0,0). Axes: +X right, +Y up, -Z is FORWARD (the barrel points toward -Z). All part positions below are relative to the Handle center.
Part flags: Anchored false once welded (use WeldConstraint to Handle), Massless true, CanCollide false, CanQuery false, CanTouch false, CastShadow false for any part under 0.25 studs, Name exactly as given.
Cylinder parts: Roblox cylinders point along X, so for "Cyl(Z)" build Size = (length, diameter, diameter) and rotate the part CFrame by Angles(0, 90 degrees, 0) so it points along Z. Provide one helper for this.
Palette (Color3.fromRGB): GM = 52,56,64 | BK = 28,30,36 | ST = 150,156,166 | LT = 205,210,220 | BRASS = 230,190,80
Accent colors: TEAL 40,210,190 (Pistol) | GOLD 255,205,50 (Heavy Pistol) | LIME 140,230,70 (SMG) | MAGENTA 230,80,170 (Shotgun) | ICE 170,215,255 (Assault Rifle) | VIOLET 150,90,255 (Sniper) | MINT 120,255,200 (Knife)
Materials: "Metal" parts use Enum.Material.Metal, "Plastic" = SmoothPlastic, "Neon" = Neon. Neon only for the thin accent strips and lenses.
Tilt note: "RotX -12" means rotate about the X axis by -12 degrees, which leans the TOP of the part toward the muzzle.
Every weapon must be recognizable by silhouette and accent color alone. Do not change sizes to be "nicer"; keep my numbers.

=== PART TABLES ===
Format: Name | Shape | Size (X,Y,Z) or Cyl(d=diameter, L=length) | Position | RotX | Color | Material
Attachments: "Muzzle" at the given position (the front of the barrel) and "Eject" (shell ejection port).

PISTOL (length about 1.6)
Handle | Block | 0.35,1.0,0.55 | 0,0,0 | -12 | BK | Plastic
Slide | Block | 0.4,0.45,1.6 | 0,0.72,-0.45 | 0 | GM | Metal
Frame | Block | 0.38,0.28,1.25 | 0,0.38,-0.45 | 0 | BK | Plastic
TriggerGuard | Block | 0.1,0.1,0.5 | 0,0.2,-0.55 | 0 | BK | Plastic
Trigger | Block | 0.08,0.22,0.08 | 0,0.3,-0.4 | 0 | ST | Metal
BarrelTip | Cyl(Z) d0.18 L0.25 | 0,0.72,-1.38 | - | ST | Metal
FrontSight | Block | 0.08,0.12,0.1 | 0,0.99,-1.2 | 0 | BK | Plastic
RearSight | Block | 0.2,0.1,0.1 | 0,0.98,0.2 | 0 | BK | Plastic
AccentStripe | Block | 0.42,0.07,0.9 | 0,0.78,-0.45 | 0 | TEAL | Neon
MagBase | Block | 0.3,0.12,0.5 | 0,-0.56,0.02 | -12 | GM | Metal
Muzzle (0,0.72,-1.52) | Eject (0.2,0.8,-0.3)

HEAVY PISTOL (length about 2.4)
Handle | Block | 0.4,1.05,0.6 | 0,0,0 | -10 | BK | Plastic
Slide | Block | 0.5,0.55,1.95 | 0,0.8,-0.6 | 0 | GM | Metal
Frame | Block | 0.44,0.32,1.5 | 0,0.4,-0.55 | 0 | BK | Plastic
TriggerGuard | Block | 0.1,0.1,0.55 | 0,0.2,-0.6 | 0 | BK | Plastic
Trigger | Block | 0.08,0.24,0.08 | 0,0.3,-0.45 | 0 | ST | Metal
Barrel | Cyl(Z) d0.3 L0.5 | 0,0.78,-1.8 | - | ST | Metal
MuzzleBrake | Block | 0.5,0.3,0.3 | 0,0.78,-2.05 | 0 | BK | Metal
TopRib | Block | 0.18,0.08,1.6 | 0,1.1,-0.6 | 0 | BK | Metal
FrontSight | Block | 0.1,0.14,0.1 | 0,1.18,-1.45 | 0 | BK | Plastic
RearSight | Block | 0.26,0.12,0.12 | 0,1.17,0.15 | 0 | BK | Plastic
AccentStripe | Block | 0.52,0.09,1.1 | 0,0.85,-0.6 | 0 | GOLD | Neon
MagBase | Block | 0.34,0.14,0.55 | 0,-0.6,0.05 | -10 | GM | Metal
Muzzle (0,0.78,-2.2) | Eject (0.25,0.85,-0.3)

SMG (length about 3.1)
Handle | Block | 0.36,1.0,0.55 | 0,0,0 | -10 | BK | Plastic
Body | Block | 0.5,0.6,2.0 | 0,0.7,-0.8 | 0 | GM | Metal
TopRail | Block | 0.2,0.1,1.4 | 0,1.05,-0.8 | 0 | BK | Metal
Shroud | Block | 0.36,0.36,0.9 | 0,0.78,-2.25 | 0 | BK | Metal
BarrelTip | Cyl(Z) d0.2 L0.2 | 0,0.78,-2.8 | - | ST | Metal
MagBox | Block | 0.3,1.0,0.4 | 0,-0.1,-0.95 | 0 | GM | Metal
Stock | Block | 0.3,0.35,0.7 | 0,0.65,1.05 | 0 | BK | Plastic
ForeGrip | Block | 0.3,0.6,0.3 | 0,0.1,-1.7 | 0 | BK | Plastic
FrontSight | Block | 0.1,0.16,0.1 | 0,1.18,-1.6 | 0 | BK | Plastic
RearSight | Block | 0.2,0.12,0.1 | 0,1.16,-0.15 | 0 | BK | Plastic
AccentStripe | Block | 0.52,0.1,1.2 | 0,0.9,-0.8 | 0 | LIME | Neon
Muzzle (0,0.78,-2.95) | Eject (0.26,0.85,-0.3)

SHOTGUN (length about 4.3)
Handle | Block | 0.36,1.0,0.55 | 0,0,0 | -10 | BK | Plastic
Receiver | Block | 0.55,0.6,1.2 | 0,0.65,-0.45 | 0 | GM | Metal
Barrel | Cyl(Z) d0.34 L2.3 | 0,0.8,-2.2 | - | ST | Metal
MagTube | Cyl(Z) d0.26 L2.0 | 0,0.45,-2.05 | - | GM | Metal
MagCap | Cyl(Z) d0.3 L0.1 | 0,0.45,-3.1 | - | ST | Metal
Pump | Block | 0.5,0.4,0.9 | 0,0.42,-1.9 | 0 | BK | Plastic
PumpRingA | Block | 0.54,0.44,0.08 | 0,0.42,-1.5 | 0 | MAGENTA | Neon
PumpRingB | Block | 0.54,0.44,0.08 | 0,0.42,-2.3 | 0 | MAGENTA | Neon
Stock | Block | 0.42,0.62,1.2 | 0,0.5,1.0 | 0 | BK | Plastic
BeadSight | Block | 0.08,0.1,0.08 | 0,1.0,-3.25 | 0 | LT | Plastic
RearNotch | Block | 0.2,0.08,0.1 | 0,1.0,-0.3 | 0 | BK | Plastic
Muzzle (0,0.8,-3.45) | Eject (0.28,0.85,-0.5)

ASSAULT RIFLE (length about 5.5)
Handle | Block | 0.36,1.0,0.55 | 0,0,0 | -12 | BK | Plastic
Receiver | Block | 0.5,0.65,1.5 | 0,0.72,-0.6 | 0 | GM | Metal
Handguard | Block | 0.46,0.5,1.5 | 0,0.68,-2.1 | 0 | BK | Metal
Barrel | Cyl(Z) d0.18 L0.7 | 0,0.7,-3.2 | - | ST | Metal
MuzzleBrake | Block | 0.3,0.3,0.3 | 0,0.7,-3.65 | 0 | BK | Metal
Mag | Block | 0.32,1.1,0.45 | 0,-0.2,-0.75 | -10 | GM | Metal
Stock | Block | 0.38,0.7,1.2 | 0,0.58,1.05 | 0 | BK | Plastic
ButtPad | Block | 0.4,0.74,0.12 | 0,0.58,1.7 | 0 | GM | Plastic
TopRail | Block | 0.2,0.1,2.0 | 0,1.1,-0.85 | 0 | BK | Metal
Optic | Block | 0.3,0.34,0.5 | 0,1.32,-0.5 | 0 | GM | Metal
OpticLens | Block | 0.22,0.22,0.05 | 0,1.32,-0.78 | 0 | ICE | Neon
ForeGrip | Block | 0.28,0.5,0.28 | 0,0.2,-2.0 | 0 | BK | Plastic
AccentStripe | Block | 0.48,0.1,1.0 | 0,0.72,-2.1 | 0 | ICE | Plastic
Muzzle (0,0.7,-3.85) | Eject (0.26,0.85,-0.4)

SNIPER RIFLE (length about 6.7)
Handle | Block | 0.38,1.0,0.6 | 0,0,0 | -10 | BK | Plastic
Receiver | Block | 0.5,0.62,1.6 | 0,0.72,-0.6 | 0 | GM | Metal
Barrel | Cyl(Z) d0.24 L2.6 | 0,0.78,-2.7 | - | ST | Metal
Brake | Block | 0.38,0.38,0.45 | 0,0.78,-4.2 | 0 | BK | Metal
Stock | Block | 0.42,0.8,1.5 | 0,0.5,1.3 | 0 | BK | Plastic
CheekRest | Block | 0.3,0.25,0.8 | 0,1.0,1.2 | 0 | GM | Plastic
ButtPad | Block | 0.44,0.84,0.12 | 0,0.5,2.1 | 0 | GM | Plastic
ScopeTube | Cyl(Z) d0.42 L1.7 | 0,1.4,-0.7 | - | BK | Metal
ScopeFront | Cyl(Z) d0.5 L0.15 | 0,1.4,-1.62 | - | GM | Metal
ScopeFrontLens | Cyl(Z) d0.4 L0.04 | 0,1.4,-1.71 | - | VIOLET | Neon
ScopeRear | Cyl(Z) d0.5 L0.15 | 0,1.4,0.22 | - | GM | Metal
ScopeMountA | Block | 0.2,0.3,0.2 | 0,1.15,-0.2 | 0 | GM | Metal
ScopeMountB | Block | 0.2,0.3,0.2 | 0,1.15,-1.2 | 0 | GM | Metal
BoltHandle | Block | 0.4,0.1,0.1 | 0.3,0.85,-0.1 | 0 | ST | Metal
BoltKnob | Block | 0.16,0.16,0.16 | 0.52,0.85,-0.1 | 0 | ST | Metal
Mag | Block | 0.3,0.5,0.6 | 0,0.2,-0.6 | 0 | GM | Metal
BipodL | Block | 0.06,0.06,0.9 | -0.14,0.45,-2.3 | 0 | GM | Metal
BipodR | Block | 0.06,0.06,0.9 | 0.14,0.45,-2.3 | 0 | GM | Metal
AccentStripe | Block | 0.52,0.08,1.2 | 0,0.8,-0.6 | 0 | VIOLET | Neon
Muzzle (0,0.78,-4.45) | Eject (0.28,0.85,-0.3)

KNIFE (blade points toward -Z)
Handle | Block | 0.3,0.3,0.95 | 0,0,0 | 0 | BK | Plastic
Pommel | Block | 0.34,0.34,0.14 | 0,0,0.5 | 0 | ST | Metal
Guard | Block | 0.8,0.2,0.14 | 0,0,-0.55 | 0 | ST | Metal
Blade | Block | 0.1,0.45,1.5 | 0,0.05,-1.37 | 0 | LT | Metal
BladeTip | Block | 0.1,0.3,0.45 | 0,0,-2.2 | 35 | LT | Metal
SpineAccent | Block | 0.12,0.06,1.3 | 0,0.3,-1.3 | 0 | MINT | Neon

=== PR A: MODELS, GALLERY, TOOLS ===
1. src/shared/WeaponDesigns.luau holds the tables above as DATA (one entry per weapon: parts, attachments, sight point, accent color). Do not hardcode part lists in builder code.
2. src/shared/WeaponModels.luau: WeaponModels.build(weaponId, mode) builds the Model from the data; mode is "view", "world" or "icon" (all identical geometry for now). Build each weapon once per client/server, cache it, and return clones. Also WeaponModels.getAccent(weaponId) and WeaponModels.getBounds(weaponId).
3. Replace the placeholder weapon models from Phase 4 with these. Keep the same function names where the rest of the code calls them.
4. TESTING_MODE ModelReport: at startup print for every weapon the number of parts, the bounding box size, and the muzzle position. Each weapon must be 25 parts or fewer.
5. TESTING_MODE Gun Gallery (press F10 in the lobby): on a row of 7 pedestals (Block 4,1.2,4 at X = -24,-16,-8,0,8,16,24 on the side of the lobby opposite the queue pads) show each weapon floating 2.2 studs above its pedestal, spinning slowly (30 degrees per second around Y). Above each, a BillboardGui with the name, price and damage. At the left end of the row put a SIZE REFERENCE block (2,5,1) to represent a player.
6. TESTING_MODE Nudge tool (details in PR B). Just create the module skeleton here and stub it.
Acceptance for A: rojo build passes, all syntax checks pass, the gallery shows seven distinct weapons, and no weapon has more than 25 parts.

=== PR B: INTEGRATION AND EFFECTS ===
7. WORLD (what other players see). Weld each equipped weapon to the character's UpperTorso (not the hand), with C0 offsets from Config.WORLD_GRIP[weaponId], starting values: Pistol (0.85,-0.25,-0.8), Heavy Pistol (0.85,-0.25,-0.85), SMG (0.85,-0.2,-0.9), Shotgun (0.8,-0.2,-0.9), Assault Rifle (0.8,-0.15,-0.95), Sniper (0.8,-0.15,-0.95), Knife (0.9,-0.4,-0.7) with a rotation of -20 degrees on X. Try to raise the right arm forward by adjusting the RightShoulder C0 by a rotation about X (value in Config.ARM_RAISE, start at 80 degrees, flip the sign if it looks wrong). Replicate the aim pitch (clamped to +-60 degrees) from clients about 15 times a second with an UnreliableRemoteEvent, and tilt the Neck Motor6D and the weapon weld pitch from it. If any of this fails, it must not break shooting: wrap it so errors only print a warning. I will tune the values.
8. VIEW MODEL (what the player sees). Hip offsets relative to the camera: Pistol (0.55,-0.6,-1.2), Heavy Pistol (0.6,-0.65,-1.3), SMG (0.6,-0.7,-1.5), Shotgun (0.65,-0.75,-1.7), Assault Rifle (0.65,-0.75,-1.7), Sniper (0.7,-0.8,-1.9), Knife (0.6,-0.5,-1.1) tilted 10 degrees on X and -15 on Y.
   ADS offset formula: CFrame.new(0, -sightY, -d - sightZ), where (sightY, sightZ, d) are: Pistol (0.98, 0.2, 0.6), Heavy Pistol (1.17, 0.15, 0.6), SMG (1.16, -0.15, 0.6), Shotgun (1.0, -0.3, 0.6), Assault Rifle (1.32, -0.25, 0.7), Sniper (1.4, 0.3, 0.5). Tween between hip and ADS over 0.12s.
   Arms: right hand = Block 0.38,0.4,0.5 skin color (255,204,153) at the Handle; right forearm = Block 0.42,0.42,1.4 in the team sleeve color (Blue 70,120,220 / Orange 240,140,50), positioned back and down toward the camera from the hand (start at (0.12,-0.2,0.95) relative to the Handle). Left (support) hand = Block 0.35,0.35,0.35 at: Pistol (-0.28,-0.15,0.0), Heavy Pistol (-0.3,-0.15,0.0), SMG (0,0.1,-1.7), Shotgun (0,0.2,-1.9) (moves back and forth with the pump), Assault Rifle (0,0.2,-2.0), Sniper (0,0.4,-1.4), none for Knife. Left forearm is a sleeve-colored Block 0.4,0.4,1.4 trailing back and left from the support hand.
9. EFFECTS (client only, pooled, never create Instances per frame).
   Muzzle flash: two crossed neon parts (0.9 x 0.12 x 0.12 and the same rotated 90 degrees) plus a PointLight (color 255,220,150, range 10, brightness 2.5), at the Muzzle attachment for 0.045s. Size multiplier per weapon: Pistol 0.45, Heavy Pistol 0.7, SMG 0.5, Shotgun 1.0, Assault Rifle 0.65, Sniper 1.1.
   Tracer: width 0.05 (Sniper 0.1), colored with the weapon accent, lasting 0.06s (Sniper 0.12s).
   Impact sparks: 5 small parts (0.15) flying outward at about 12 studs/s for 0.18s. World hits use color 255,235,170; player hits use white. No blood.
   Shell ejection (pool of 10): a BRASS part (0.1,0.1,0.28) launched from the Eject attachment with random velocity (right 6-9, up 4-7) and gravity, no collision, lifetime 0.7s. Pistols, SMG and Assault Rifle eject on every shot; Shotgun ejects 0.35s after each shot; Sniper ejects 0.5s after each shot; Knife never.
   Reload: the part named Mag/MagBase/MagBox slides down 1.0 stud over the first 25% of the reload, hides, then rises back from below between 65% and 90%. For the Shotgun, the Pump slides back and forth instead.
10. BUY MENU PREVIEWS. Each item card shows a ViewportFrame with WeaponModels.build(id,"icon"). Camera: looking from the +X side so the barrel points right; fov 30; distance = (maxDimension/2) / tan(rad(fov/2)) * 1.25; centered on the model bounding box. Slowly rotate the model +-15 degrees around Y. The kill feed shows each weapon name colored with its accent color.
11. NUDGE TOOL (TESTING_MODE only). Pressing ] or [ cycles through the tunables for the equipped weapon (viewHip, viewAds, worldGrip, supportHand, armRaise). Arrow keys move X/Y, PageUp/PageDown move Z, comma/period rotate Y, hold Shift for a fine step (0.02) instead of 0.1. Every change prints one line to the Output like: TUNE AR viewHip = CFrame.new(0.65,-0.75,-1.7) * CFrame.Angles(0,0,0). I will paste those lines to you, and you will write them into Config.
Acceptance for B: the equipped weapon shows in first person with arms, ADS lines up with the sights, other players see the weapon on the chest, the flash/tracer/sparks/shells/mag-drop work, the buy menu previews render, and the nudge tool prints values. Report anything you could not verify.