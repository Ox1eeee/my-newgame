PROJECT BRIEF. Save this exact text as docs/DESIGN.md in a pull request, then STOP. Write no game code in this PR.

=== 0. HOW WE WORK ===
- One pull request per phase. After each PR, stop and wait for me to say "next".
- Every PR description must contain: what you built, files changed, a "How to test in Roblox Studio" checklist with exact things to look for, and a list of things you could NOT verify (you cannot run Roblox).
- Before opening a PR, run `rojo build -o /tmp/check.rbxl` and syntax-check every .luau file you changed (use ~/tools/luau/luau-compile --text <file> > /dev/null if that tool exists; if not, say so). Never commit .rbxl files.
- Keep PRs small. Do not refactor earlier phases unless fixing a bug, and say so when you do.
- If a rule is unclear or two rules conflict, pick the simplest option, list it under "Assumptions" in the PR, and carry on. Only ask me something if it is impossible to proceed.
- Everything is ORIGINAL: no names, maps, characters, logos, weapon names or sounds from Valorant, Counter-Strike or any other game. No Studio assets, no Toolbox models, no audio assets. Everything is built from basic Parts and code. No blood or gore: hit effects are small white/yellow sparks.
- Plain Luau. No frameworks, no external packages. Put a 2-line comment at the top of every module saying what it does.
- ALL tuning numbers live in src/shared/Config.luau and src/shared/Weapons.luau. Never hardcode them anywhere else.

=== 1. THE GAME ===
Working title STRIKE (Config.GAME_TITLE, easy to rename). A fast first-person team shooter for Roblox, playable on PC and mobile in the same match. Short matches. Mechanics inspired by tactical shooters (headshots, recoil, spread, armor, buy phase, round economy) but it is an original game with an original look: bright, clean, low-poly, teams are Blue and Orange.

=== 2. MODES AND FLOW ===
One server hosts ONE match at a time, max 10 players. Everyone starts in the LOBBY.
Modes (Config.Modes):
  1v1  teamSize 1, players 2    2v2  teamSize 2, players 4    3v3  teamSize 3, players 6
  4v4  teamSize 4, players 8    5v5  teamSize 5, players 10
  DM   free-for-all, 2 to 10 players (DM_MIN_PLAYERS default 4), first to DM_KILL_TARGET kills
Lobby has 6 queue pads (one per mode). Stepping on a pad joins that mode's queue; stepping off leaves it (a player is in only one queue). Each pad shows a billboard "1v1  1/2".
Team modes: when the queue holds the required number of players, a QUEUE_COUNTDOWN starts (cancel if someone leaves), then the match starts, teams are assigned randomly and evenly.
DM: when the queue has at least DM_MIN_PLAYERS, the countdown starts; players may still join until it ends (max 10).
If a match is already running, queues stay open for the next match and pads show "Match in progress".
After a match everyone returns to the lobby.
Lobby rules: PvP is OFF. Everyone has a free Assault Rifle + Pistol + Knife with infinite ammo for the shooting range. Only range dummies take damage.

=== 3. ROUND RULES (team modes) ===
Max rounds 5, first team to 3 round wins takes the match (MAX_ROUNDS = 5, ROUNDS_TO_WIN = 3). No side swap (the map is symmetrical).
Round states: Setup -> BuyPhase (15s) -> Live (75s) -> RoundEnd (5s) -> next round or MatchEnd (12s).
- Setup: respawn everyone at their team spawn with full health. Dead players lose their weapons (back to Pistol + Knife and 0 armor). Survivors keep weapons and armor.
- BuyPhase: invisible barriers block the spawn-room exits. Players can walk inside their spawn room and open the buy menu. Shooting is disabled.
- Live: barriers removed, shooting and damage enabled. One life: dead players spectate teammates until the round ends.
- Round win: all enemies eliminated. If both teams are wiped in the same instant, or time runs out, use this tiebreak in order: more players alive, more total health among alive players, more damage dealt this round, then random.
- RoundEnd: damage disabled, banner shows the winner and the score. Round income is paid here.
- A player who leaves counts as dead and is removed from the team. If a team has no players left, the other team wins the match immediately.
Deathmatch: no rounds, no buy menu. Instant respawn after DM_RESPAWN seconds at the safest spawn point (the one farthest from living enemies, picked randomly among the best 3). 2 seconds of spawn protection. Loadout is chosen from a simple menu at spawn (any primary + any sidearm, free). First to 30 kills wins. If DM_TIME_LIMIT ends, highest kills wins (tie = most damage dealt).

=== 4. CONFIG VALUES (Config.luau) ===
GAME_TITLE = "STRIKE"
TESTING_MODE = false. When true: a match can start with 1 player and missing players are replaced by stationary "test bots" (no AI, 100 HP, no weapons, can be killed and count as players). Also enables debug keys (F5 cycle weapons, F9 toggle lobby/arena) and prints every hit to the Output.
PLAYER: MAX_HEALTH 100, WALK_SPEED 16, CROUCH_SPEED 8, JUMP_HEIGHT 4.5, FOV_DEFAULT 80, EQUIP_TIME 0.35, CROUCH_CAMERA_DROP 1.2
SENSITIVITY: SENS_DEFAULT 1.0 (range 0.2 to 3.0). Look degrees per pixel = 0.1 * sens on PC, 0.25 * sens on touch.
SPREAD MULTIPLIERS: STAND 1.0, MOVING 1.6, AIRBORNE 3.0, CROUCH 0.7, ADS 0.6 (ADS value overridden per weapon). MOVING means horizontal speed above 3 studs/s.
TIMERS: QUEUE_COUNTDOWN 10, MATCH_INTRO 5, BUY_PHASE 15, ROUND_LIVE 75, ROUND_END 5, MATCH_END 12
ROUNDS: MAX_ROUNDS 5, ROUNDS_TO_WIN 3
DM: DM_KILL_TARGET 30, DM_TIME_LIMIT 480, DM_RESPAWN 2, DM_SPAWN_PROTECTION 2, DM_MIN_PLAYERS 4, DM_MAX_PLAYERS 10
ECONOMY: STARTING_CREDITS 800, ROUND_WIN_REWARD 2000, ROUND_LOSS_REWARD 1500, LOSS_STREAK_BONUS 300 per consecutive loss capped at 600, KILL_REWARD 200, MAX_CREDITS 9000
ARMOR: LIGHT 25 points (price 400), HEAVY 50 points (price 1000). While armor > 0, body and limb hits send 66% of the damage to armor (armor points drop by that amount) and 34% to health. Headshots ignore armor. When armor is 0, full damage to health.
ASSISTS: counts if the player did at least 30 damage to the victim in the 8 seconds before the death.
RATE LIMITS: MAX_FIRE_REQUESTS_PER_SECOND 30, MAX_OTHER_REQUESTS_PER_SECOND 10
SPAWN PROTECTION and damage gating are described in section 3.

=== 5. WEAPONS (Weapons.luau, table driven) ===
Damage zones: part named Head = head. LowerTorso, UpperTorso and all arm/hand parts = body. All leg/foot parts = limb. Accessory hits count as body. Dummy parts use Attribute HitZone = "Head" | "Body" | "Limb".
Fields per weapon: id, displayName, slot (1 primary, 2 sidearm, 3 knife), price, damage {body, head, limb}, pellets, rof (shots per second), auto (bool), mag, reserve, reloadTime, spread (degrees), bloomPerShot, bloomMax, bloomRecoverDelay 0.3 and bloomRecoverRate 6 deg/s, recoil {pitch, yaw}, recoilRecover 8 deg/s after 0.12s idle, moveSpeedMult, falloff {fullRange, farRange, farMult} in studs (linear between), adsFov, adsSpreadMult, maxRange 400.
  Pistol          slot2 price 0     dmg 26/78/22     rof 6.5 semi  mag 12 res 36 reload 1.5 spread 0.4 bloom 0.6 max 3.0 recoil 1.0/0.3  speed 1.00 falloff 40/120/0.75 adsFov 70 adsSpread 0.8
  Heavy Pistol    slot2 price 500   dmg 55/150/46    rof 2.2 semi  mag 7  res 21 reload 2.0 spread 0.3 bloom 1.2 max 4.0 recoil 2.4/0.5  speed 1.00 falloff 50/140/0.80 adsFov 70 adsSpread 0.8
  SMG             slot1 price 1000  dmg 18/36/15     rof 12  auto  mag 25 res 75 reload 2.2 spread 0.6 bloom 0.35 max 4.5 recoil 0.7/0.4 speed 1.00 falloff 30/90/0.60  adsFov 70 adsSpread 0.85
  Shotgun         slot1 price 1100  dmg 11/22/9 PER PELLET, pellets 8 within a 3.5 degree cone, rof 1.1 semi, mag 5 res 20 reload 3.0, bloom 0, recoil 4.0/0.5, speed 0.93, falloff 25/60/0.15 per pellet, adsFov 75 adsSpread 0.9
  Assault Rifle   slot1 price 2700  dmg 28/84/23     rof 9.5 auto  mag 30 res 90 reload 2.5 spread 0.25 bloom 0.45 max 5.0 recoil 0.9/0.35 speed 0.92 falloff 50/160/0.80 adsFov 60 adsSpread 0.6
  Sniper Rifle    slot1 price 4300  dmg 95/250/75    rof 0.7 semi  mag 5  res 15 reload 3.5 unscoped spread 5.0, scoped spread 0.0 (when standing; moving adds the usual multipliers) recoil 6.0/0.3 speed 0.85 (0.5 while scoped), falloff 200/400/1.0, adsFov 20, scope overlay
  Knife           slot3 price 0     melee range 7 studs, cooldown 0.6s, damage 40 front / 100 from behind (victim looking away within a 100 degree cone), speed 1.08
Recoil: each shot kicks the camera up by recoil.pitch degrees and sideways by a deterministic per-weapon yaw pattern (a 30-entry table generated from a seeded formula, so players can learn it). After the weapon stops firing for 0.12s the camera recovers at recoilRecover.
Spread: the SERVER picks the final bullet direction inside the current spread cone (client never decides). Current spread = (spread + bloom) * stance multiplier. Bloom grows by bloomPerShot per shot up to bloomMax and recovers after bloomRecoverDelay.
Loadout defaults: Pistol + Knife, 0 armor.

=== 6. CONTROLS ===
PC: WASD move, mouse look (mouse locked), Left Mouse fire, Right Mouse hold = ADS/scope, R reload, Space jump, C or Left Ctrl hold = crouch, 1/2/3 equip primary/sidearm/knife, Q swap to last weapon, B buy menu (buy phase only), Tab hold = scoreboard, Esc = Roblox menu (releases the mouse).
Mobile: default Roblox movement thumbstick on the left, drag anywhere on the right half of the screen to look, and these buttons made with ContextActionService touch buttons (use ContextActionService:GetButton to set size/position): Fire (largest, near the default Jump button), ADS, Reload, Crouch, weapon-swap, and small Buy and Scoreboard buttons near the top. Sizes in scale (not pixels), minimum 15% of screen height for Fire, 10% for the others, never overlapping the crosshair or the HUD. Optional toggle in settings: "Auto-fire when crosshair is on an enemy" (off by default).
Mobile and PC players play in the same matches. No aim assist.
Settings menu (client only, no saving yet): look sensitivity (0.2 to 3.0), FOV (70 to 100), crosshair color.

=== 7. CODE LAYOUT AND RULES ===
src/shared: Config, Weapons, Remotes, Utils (clamp, lerp, hit-zone lookup helpers).
src/server (entry init.server.luau starts services in this order): PlayerState, ArenaService, LobbyService, SpawnService, DamageService, WeaponService, DummyService, QueueService, MatchService, RoundService, DeathmatchService, BuyService, Security.
src/client (entry init.client.luau): InputController, CameraController, ViewModel, WeaponController, MobileControls, HudController, Crosshair, KillFeed, Scoreboard, BuyMenu, SettingsMenu, SpectateController, QueueUI.
- The SERVER IS THE ONLY AUTHORITY for health, armor, ammo, credits, teams, round state, kills, damage and winners. Clients only send requests.
- Remotes are RemoteEvents created in one place (Remotes.luau): FireRequest(origin, direction, clientTime), ReloadRequest, EquipRequest(slot), CrouchState(bool), AdsState(bool), BuyRequest(itemId), LoadoutRequest(primary, sidearm), QueueRequest(modeId or nil). Server to client: StateUpdate, AmmoUpdate, CreditsUpdate, LoadoutUpdate, RoundUpdate, ScoreUpdate, KillFeed, ShotFx, HitConfirm, DamageTaken, DamageNumber, QueueUpdate, MatchResult, SpectateTarget.
- Humanoid.Health is the source of truth for health (MaxHealth 100). Armor is an Attribute on the player. Disable the default health regen (empty Script named "Health" in StarterCharacterScripts).
- Players.CharacterAutoLoads = false. Server loads characters manually with player:LoadCharacter() and then places them.
- Assume R15 characters. Local player's own body is hidden in first person; a simple weapon model built from Parts is welded to other players' right hands.
- Collision groups: players do not collide with each other; spawn barriers collide with players; bullets are raycasts (no bullet parts).
- UI is built from code, scale-based sizes, safe-area aware, no hover-only interactions. Text must stay readable on small phones.

=== 8. MAP: "FOUNDRY" (one arena used by all modes) ===
Built entirely in code by ArenaBuilder from a data table describing HALF of the map (negative Z), which is mirrored to the other half (z -> -z, rotated 180 degrees) so the map is perfectly symmetrical.
- Bounds X -70..70, Z -100..100, floor top at Y = 0 (floor thickness 2). Outer walls 28 high, 4 thick, floor color light grey, walls dark grey.
- Spawn rooms at each end: Z 82..100 (Orange) and Z -100..-82 (Blue), X -25..25, with a 20-stud-wide exit in the front wall. A barrier slot at each exit (invisible CanCollide part, 20 x 28 x 1).
- Three lanes: left (X -70..-25), middle (X -22..22), right (X 25..70). Divider walls (3 thick, 14 high) at X = +-23.5 from |Z| 10 to 60, leaving a crossing gap in the center (|Z| < 10).
- Cover: middle lane crates 6x6x6 at (0,3,-30), (0,3,30), (+-10,3,0). Side lane walls 10x6x2 at (+-50,3,+-25) and (+-55,3,0).
- Raised platforms 20x4x16 at (+-55,2,+-55) with a 12-wide ramp leading up.
- Team spawn points: 5 per team at Z = +-91, X = -16,-8,0,8,16, facing the map center.
- DM spawn points: 12 around the map (mirrored list: (-55,3,-70), (0,3,-62), (55,3,-70), (-45,3,-35), (45,3,-35), (0,3,0) plus mirrors). Mark them with small neon pads only when TESTING_MODE is true.
Lobby: separate area at world position (0, 0, 400), floor 100 x 220, low invisible walls, 20x20 spawn zone in the middle, 6 queue pads (10x0.5x10, 14 apart) along one edge, and a shooting range lane (30 wide, 160 long) with 6 dummies at 15, 30, 50, 80, 120 and 150 studs from a firing line.
Range dummies: simple Part models (head sphere + body block + two legs) with Attributes HitZone, 100 HP, floating damage numbers, respawn after 3s.

=== 9. UI LIST ===
Crosshair center (4 lines + optional dot, gap grows with current spread). Health and armor bottom-left. Ammo "25 / 75" and weapon name bottom-right. Top center: "BLUE 2 : 1 ORANGE", "Round 3/5", timer, and alive-player pips under each team. Credits near the top-left (buy phase only). Kill feed top-right, last 5 entries, fades after 6s. Hit marker (white X, red for headshot, bigger for a kill). Damage direction arcs around the crosshair, fade 1s. Center banners ("BUY PHASE", "ROUND 3", "ROUND WON"). Scoreboard (Tab or button): two team columns with name, K/D/A, and credits for teammates only. Buy menu. Spectate bar. Queue UI with a "Leave queue" button. Match result screen.

=== 10. NOT IN SCOPE (do not build unless I ask) ===
Plant/defuse objective, abilities or agents, ranks and matchmaking, skins and purchases, DataStore saving, AI bots, voice, multiple maps, multiple concurrent matches, gamepad support, audio.

When you have saved this file, open the PR and STOP.