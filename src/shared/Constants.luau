--!strict
-- Shared game constants for Anime Doom Sumo

local Constants = {}

-- Arena Geometry (Spacious Grand Tournament Colosseum: 184-stud diameter!)
Constants.ARENA_CENTER = Vector3.new(0, 100, 0)
Constants.ARENA_RADIUS = 92
Constants.ARENA_DECK_THICKNESS = 7
Constants.KILL_PLANE_Y = 10
Constants.KILL_MIST_Y = 22
Constants.SPAWN_RING_RADIUS = 56
Constants.SPECTATOR_POS = Vector3.new(0, 174, -124)

-- Physics & Doom Sumo Tech Constants
Constants.GRAVITY = 150
Constants.BASE_WALK_SPEED = 20
Constants.SPRINT_WALK_SPEED = 34
Constants.CHARGE_WALK_SPEED = 14
Constants.GUARD_WALK_SPEED = 11
Constants.BASE_JUMP_POWER = 54

Constants.DEFAULT_FOV = 70
Constants.SPRINT_FOV = 82
Constants.DOUBLE_TAP_W_WINDOW = 0.30

Constants.M1_SWING_COOLDOWN = 0.26
Constants.M1_FINISHER_COOLDOWN = 0.55
Constants.M1_COMBO_RESET_TIME = 1.15

Constants.AIR_ACCEL = 85
Constants.MAX_AIR_SPEED = 52

Constants.JUMP_CANCEL_SPEED_MULT = 1.15
Constants.JUMP_CANCEL_UP_VELOCITY = 32
Constants.BOUNCE_WINDOW = 0.45
Constants.BOUNCE_COOLDOWN = 0.35
Constants.BOUNCE_MIN_HSPEED = 30
Constants.BOUNCE_MIN_UP = 48
Constants.BOUNCE_MAX_UP = 88

Constants.STALL_MAX_FALL_SPEED = -6.5
Constants.STALL_HOP_COOLDOWN = 0.9
Constants.STALL_HOP_UP = 34
Constants.STALL_REWARD_INTERVAL = 2.5

-- Round & Economy
Constants.MIN_PLAYERS_FOR_ROUND = 2
Constants.INTERMISSION_TIME = 8
Constants.ROUND_TIME_LIMIT = 150
Constants.WINNER_SHOW_TIME = 5
Constants.ASSIST_WINDOW = 7

Constants.COINS_RINGOUT = 75
Constants.COINS_WIN = 200
Constants.COINS_PARTICIPATION = 30
Constants.COINS_STALL_BONUS = 15
Constants.COINS_DUMMY_RINGOUT = 25

-- Ultimate Charge
Constants.ULT_MAX = 100
Constants.ULT_PASSIVE_PER_SEC = 1.2
Constants.ULT_GAIN_BASIC = 6
Constants.ULT_GAIN_PUNCH = 15
Constants.ULT_GAIN_SLAM = 12
Constants.ULT_GAIN_RINGOUT = 25

-- HP & Knockback Vulnerability Scaling (Smash/Sumo style: lower HP = launched farther!)
Constants.MAX_HP = 100
Constants.MIN_HP = 1
Constants.HP_REGEN_DELAY = 6.5
Constants.HP_REGEN_PER_SEC = 5
Constants.KB_SCALE_EXP = 1.35
Constants.KB_SCALE_BONUS = 1.45

Constants.DAMAGE_M1_LIGHT = 8
Constants.DAMAGE_M1_FINISHER = 16
Constants.DAMAGE_PUNCH_MIN = 14
Constants.DAMAGE_PUNCH_MAX = 28
Constants.DAMAGE_SLAM = 18
Constants.DAMAGE_ULT = 34

function Constants.ComputeKnockbackMult(hp: number, maxHp: number): number
	local safeMax = math.max(1, maxHp)
	local missingFrac = math.clamp(1 - (hp / safeMax), 0, 1)
	return 1.0 + (missingFrac ^ Constants.KB_SCALE_EXP) * Constants.KB_SCALE_BONUS
end

-- Remote Names
Constants.REMOTES_FOLDER = "Remotes"
Constants.REMOTE_EVENTS = {
	"UseSkill",
	"ApplyKnockback",
	"BroadcastVFX",
	"HitFeedback",
	"TechEvent",
	"StateSync",
	"RoundUpdate",
	"FeedEvent",
	"GuardState",
	"UltMove",
	"StudioDevAction",
}

Constants.REMOTE_FUNCTIONS = {
	"GetProfile",
	"BuyCharacter",
	"EquipCharacter",
	"PromptGamePass",
}

return Constants
