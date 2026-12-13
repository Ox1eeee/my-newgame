-- Config: every general tuning number for the game (docs/DESIGN.md section 4, plus the modes from section 2).
-- Weapon numbers live in Weapons.luau. No other file may hardcode tuning values.
local Config = {}

Config.GAME_TITLE = "STRIKE"

-- Testing. When true: a match can start with 1 player, missing players are replaced by stationary
-- test bots, the debug keys work, and every hit is printed to the Output.
Config.TESTING_MODE = false
Config.TEST_BOT_HEALTH = 100
Config.DEBUG_KEY_CYCLE_WEAPONS = Enum.KeyCode.F5
Config.DEBUG_KEY_TOGGLE_LOBBY_ARENA = Enum.KeyCode.F9
Config.DEBUG_KEY_GUN_GALLERY = Enum.KeyCode.F10 -- shows / hides the Gun Gallery (lobby only)
Config.WEAPON_MODEL_MAX_PARTS = 25 -- ModelReport warns above this

-- Server
Config.MAX_PLAYERS = 10

-- Weapons (server checks and lobby). Weapon stats themselves live in Weapons.luau.
Config.LOBBY_LOADOUT = { primary = "AssaultRifle", sidearm = "Pistol", knife = "Knife" } -- infinite ammo in the lobby
Config.FIRE_ORIGIN_MAX_DISTANCE = 6 -- studs between the claimed shot origin and the shooter's Head
Config.FIRE_INTERVAL_TOLERANCE = 0.9 -- shots may arrive this fraction of (1 / rof) apart, for network jitter
Config.CLIENT_FIRE_MIN_GAP = 0.92 -- the client never sends two shots closer than this fraction of (1 / rof); just above FIRE_INTERVAL_TOLERANCE so held fire can catch up after frame delays
Config.DIRECTION_UNIT_TOLERANCE = 0.01 -- how far the direction's length may be from 1
Config.TRACER_DURATION = 0.06 -- seconds a bullet tracer stays visible

-- Weapon feel (client only: view model, recoil, ADS, crosshair, hit markers)
Config.VIEWMODEL_OFFSET = Vector3.new(0.6, -0.6, -1.2) -- idle position in front of the camera (studs)
Config.VIEWMODEL_ADS_OFFSET = Vector3.new(0, -0.32, -1.0) -- aiming: centered under the crosshair
Config.VIEWMODEL_SCALE = 0.6 -- weapon models are sized for hands; shrink them in first person
Config.ADS_TIME = 0.15 -- seconds to aim in or out (FOV tween and view model move)
Config.VIEWMODEL_BOB_AMPLITUDE = Vector2.new(0.04, 0.03) -- studs sideways / up at full walk speed
Config.VIEWMODEL_BOB_FREQUENCY = 9 -- radians per second at WALK_SPEED
Config.VIEWMODEL_ADS_BOB_SCALE = 0.2 -- bob and sway while aiming
Config.VIEWMODEL_SWAY_PER_PIXEL = 0.004 -- radians of lag per pixel of mouse movement
Config.VIEWMODEL_SWAY_MAX = 0.08 -- radians
Config.VIEWMODEL_SWAY_RETURN = 10 -- how fast sway settles (per second)
Config.VIEWMODEL_KICK_BACK = 0.15 -- studs the weapon moves back per shot
Config.VIEWMODEL_KICK_ROTATION = 4 -- degrees the muzzle rotates up per shot
Config.VIEWMODEL_KICK_TIME = 0.08 -- seconds to settle after a shot
Config.VIEWMODEL_RELOAD_DIP = 0.6 -- studs down at the middle of a reload
Config.VIEWMODEL_RELOAD_TILT = 25 -- degrees of roll at the middle of a reload
Config.VIEWMODEL_EQUIP_DROP = 1.0 -- studs below the idle position when an equip starts
Config.VIEWMODEL_EQUIP_TILT = 40 -- degrees the muzzle points down when an equip starts
Config.MUZZLE_FLASH_DURATION = 0.05
Config.CROSSHAIR_MIN_GAP = 0.008 -- fraction of screen height, so the lines never touch at 0 spread
Config.HIT_MARKER_DURATION = 0.2
Config.HIT_MARKER_KILL_DURATION = 0.45
Config.HIT_MARKER_KILL_SCALE = 1.6
Config.DAMAGE_ARC_FADE = 1 -- seconds

-- Settings menu (client only, kept in memory)
Config.FOV_MIN = 70
Config.FOV_MAX = 100
Config.SENS_STEP = 0.1 -- slider step and +/- button step
Config.FOV_STEP = 1
Config.CROSSHAIR_COLORS = {
	Color3.fromRGB(255, 255, 255), -- white (default)
	Color3.fromRGB(80, 255, 120), -- green
	Color3.fromRGB(255, 230, 60), -- yellow
	Color3.fromRGB(60, 230, 255), -- cyan
	Color3.fromRGB(255, 90, 230), -- pink
	Color3.fromRGB(255, 70, 70), -- red
}
Config.MOBILE_ADS_TOGGLE_DEFAULT = true -- ADS button toggles; the setting can switch it to hold
Config.MOBILE_AUTO_FIRE_DEFAULT = false -- "Auto-fire when crosshair is on an enemy"

-- HUD (section 9)
Config.KILL_FEED_MAX = 5
Config.KILL_FEED_DURATION = 6 -- seconds before an entry fades out
Config.BANNER_DURATION = 2.5 -- center banners ("ROUND 3", "ROUND WON")
Config.TEAM_COLORS = {
	Blue = Color3.fromRGB(60, 130, 255),
	Orange = Color3.fromRGB(255, 140, 40),
}

-- Mobile buttons. Sizes are fractions of the screen height. Fire sits left of Roblox's Jump button;
-- Reload, Ads and Swap are placed relative to Fire's center and Crouch relative to Jump's center
-- (x, y in screen heights). Buttons are kept MOBILE_EDGE_MARGIN inside the screen edges.
Config.MOBILE_FIRE_SIZE = 0.24
Config.MOBILE_BUTTON_SIZE = 0.14
Config.MOBILE_SMALL_BUTTON_SIZE = 0.11
Config.MOBILE_FIRE_GAP = 0.03 -- between Fire and the Jump button
Config.MOBILE_FIRE_RAISE = 0.06 -- Fire's center sits this much above the Jump button's center
Config.MOBILE_EDGE_MARGIN = 0.02
Config.MOBILE_BUTTON_OFFSETS = {
	Reload = Vector2.new(-0.22, 0.05),
	Ads = Vector2.new(0.0, -0.23),
	Swap = Vector2.new(-0.2, -0.17),
}
Config.MOBILE_JUMP_OFFSETS = {
	Crouch = Vector2.new(0.0, -0.21),
}
-- Small buttons near the top: x is a fraction of the screen width, y of the height.
Config.MOBILE_TOP_BUTTONS = {
	Buy = Vector2.new(0.3, 0.1),
	Settings = Vector2.new(0.64, 0.1),
	Scoreboard = Vector2.new(0.7, 0.1),
	Inventory = Vector2.new(0.41, 0.1), -- lobby only
}

-- Range dummies
Config.DUMMY_HEALTH = 100
Config.DUMMY_RESPAWN = 3

-- Spawning
Config.LOBBY_RESPAWN_DELAY = 3 -- seconds after dying (outside a match) before respawning in the lobby
Config.SPAWN_ROOT_HEIGHT = 3 -- HumanoidRootPart height above the floor when a character is placed

-- Modes. teamSize is players per team; players is the exact number needed to start.
-- DM (free-for-all) uses minPlayers / maxPlayers instead.
Config.Modes = {
	{ id = "1v1", displayName = "1v1", teamSize = 1, players = 2 },
	{ id = "2v2", displayName = "2v2", teamSize = 2, players = 4 },
	{ id = "3v3", displayName = "3v3", teamSize = 3, players = 6 },
	{ id = "4v4", displayName = "4v4", teamSize = 4, players = 8 },
	{ id = "5v5", displayName = "5v5", teamSize = 5, players = 10 },
	{ id = "DM", displayName = "DM", freeForAll = true }, -- player limits filled in from DM_* below
}

-- Player
Config.MAX_HEALTH = 100
Config.WALK_SPEED = 16
Config.CROUCH_SPEED = 8
Config.JUMP_HEIGHT = 4.5
Config.FOV_DEFAULT = 80
Config.EQUIP_TIME = 0.35
Config.CROUCH_CAMERA_DROP = 1.2
Config.CROUCH_TRANSITION_SPEED = 12 -- how fast the camera eases into / out of the crouch drop (per second)
Config.CAMERA_PITCH_LIMIT = 80 -- degrees up and down

-- Sensitivity. Look degrees per pixel = LOOK_DEGREES_PER_PIXEL_* x sens.
Config.SENS_DEFAULT = 1.0
Config.SENS_MIN = 0.2
Config.SENS_MAX = 3.0
Config.LOOK_DEGREES_PER_PIXEL_PC = 0.1
Config.LOOK_DEGREES_PER_PIXEL_TOUCH = 0.25

-- Spread multipliers (the ADS value is overridden per weapon by adsSpreadMult).
Config.SpreadMultipliers = {
	STAND = 1.0,
	MOVING = 1.6,
	AIRBORNE = 3.0,
	CROUCH = 0.7,
	ADS = 0.6,
}
Config.MOVING_SPEED_THRESHOLD = 3 -- studs/s of horizontal speed above which a player counts as MOVING

-- Queue and match flow
Config.MATCH_LOADOUT = { sidearm = "Pistol", knife = "Knife" } -- team modes: primaries are bought in the buy phase
Config.QUEUE_CHECK_INTERVAL = 0.25 -- seconds between queue pad checks
Config.QUEUE_PAD_HEIGHT = 6 -- studs above a pad's top that still count as standing on it

-- Timers (seconds)
Config.QUEUE_COUNTDOWN = 10
Config.MATCH_INTRO = 5
Config.BUY_PHASE = 15
Config.ROUND_LIVE = 75
Config.ROUND_END = 5
Config.MATCH_END = 12

-- Rounds (team modes)
Config.MAX_ROUNDS = 5
Config.ROUNDS_TO_WIN = 3

-- Deathmatch
Config.DM_KILL_TARGET = 30
Config.DM_TIME_LIMIT = 480
Config.DM_RESPAWN = 2
Config.DM_SPAWN_PROTECTION = 2
Config.DM_MIN_PLAYERS = 4
Config.DM_MAX_PLAYERS = 10
Config.DM_DEFAULT_LOADOUT = { primary = "AssaultRifle", sidearm = "Pistol" } -- until the player picks one
Config.DM_SAFE_SPAWN_CHOICES = 3 -- respawn picks randomly among this many spawns farthest from living enemies

-- Economy
Config.STARTING_CREDITS = 800
Config.ROUND_WIN_REWARD = 2000
Config.ROUND_LOSS_REWARD = 1500
Config.LOSS_STREAK_BONUS = 300 -- per consecutive loss
Config.LOSS_STREAK_BONUS_CAP = 600
Config.KILL_REWARD = 200
Config.MAX_CREDITS = 9000

-- Armor. While armor > 0, body and limb hits send ARMOR_DAMAGE_SHARE of the damage to armor and
-- HEALTH_DAMAGE_SHARE to health. Headshots ignore armor. At 0 armor, health takes full damage.
Config.Armor = {
	LIGHT = { points = 25, price = 400 },
	HEAVY = { points = 50, price = 1000 },
}
Config.ARMOR_DAMAGE_SHARE = 0.66
Config.HEALTH_DAMAGE_SHARE = 0.34

-- Assists: at least ASSIST_MIN_DAMAGE to the victim within ASSIST_WINDOW seconds before the death.
Config.ASSIST_MIN_DAMAGE = 30
Config.ASSIST_WINDOW = 8

-- Rate limits
Config.MAX_FIRE_REQUESTS_PER_SECOND = 30
Config.MAX_OTHER_REQUESTS_PER_SECOND = 10

-- Skins (SkinService). Skin data, rarities, odds and shard values live in Skins.luau.
Config.SKINS_DATASTORE = "PlayerSkins_v1"
Config.SKINS_SAVE_RETRIES = 3

-- Server speed check (Security)
Config.SPEED_CHECK_MULTIPLIER = 1.5 -- x the fastest legal walk speed (WALK_SPEED x the highest moveSpeedMult)
Config.SPEED_CHECK_GRACE = 1 -- seconds above the limit before the character is put back
Config.SPEED_CHECK_SHOT_BLOCK = 2 -- seconds its shots are ignored afterwards
Config.SPEED_CHECK_INTERVAL = 0.1 -- seconds between position samples

-- DM player limits come from the DM_* values so they are only written once.
for _, mode in Config.Modes do
	if mode.freeForAll then
		mode.minPlayers = Config.DM_MIN_PLAYERS
		mode.maxPlayers = Config.DM_MAX_PLAYERS
	end
end

-- Mode lookup by id, e.g. Config.getMode("3v3").
function Config.getMode(modeId)
	for _, mode in Config.Modes do
		if mode.id == modeId then
			return mode
		end
	end
	return nil
end

return Config
