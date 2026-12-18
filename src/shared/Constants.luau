--!strict
-- Shared game constants for Anime Doom Sumo (v17.0 — Expanded Arena, Rebalanced HP/KB, 10s OOB, Fast Respawn)

local Constants = {}

-- Arena Geometry (Massive 264-stud Diameter Grand Colosseum + Shallower Kill Plane!)
Constants.ARENA_CENTER = Vector3.new(0, 175, 0)
Constants.ARENA_RADIUS = 132
Constants.ARENA_DECK_THICKNESS = 7
Constants.KILL_PLANE_Y = 48
Constants.KILL_MIST_Y = 54
Constants.OOB_COUNTDOWN_SECONDS = 10.0
Constants.OOB_Y_THRESHOLD = Constants.ARENA_CENTER.Y - 3.5
Constants.OOB_RADIUS_BUFFER = 2.0
Constants.SPAWN_RING_RADIUS = 74
Constants.SPECTATOR_POS = Vector3.new(0, 345, -310)

-- Respawn & Match Flow
Constants.RESPAWN_COUNTDOWN_SECONDS = 3.0
Constants.ASSIST_WINDOW = 12.0

-- Physics & Doom Sumo Tech Constants
Constants.GRAVITY = 150
Constants.BASE_WALK_SPEED = 21
Constants.SPRINT_WALK_SPEED = 35
Constants.CHARGE_WALK_SPEED = 14
Constants.GUARD_WALK_SPEED = 11
Constants.BASE_JUMP_POWER = 55

Constants.DEFAULT_FOV = 72
Constants.SPRINT_FOV = 84

Constants.M1_SWING_COOLDOWN = 0.28
Constants.M1_FINISHER_COOLDOWN = 0.56
Constants.M1_COMBO_RESET_TIME = 1.15

Constants.AIR_ACCEL = 88
Constants.MAX_AIR_SPEED = 54

Constants.JUMP_CANCEL_SPEED_MULT = 1.15
Constants.JUMP_CANCEL_UP_VELOCITY = 32
Constants.BOUNCE_WINDOW = 0.45
Constants.BOUNCE_COOLDOWN = 0.35
Constants.BOUNCE_MIN_HSPEED = 30
Constants.BOUNCE_MIN_UP = 48
Constants.BOUNCE_MAX_UP = 88

-- Non-Sticky Smooth Wall Climb & Ledge Vault Constants
Constants.STALL_MAX_FALL_SPEED = -2.0
Constants.CLIMB_UP_SPEED = 36
Constants.CLIMB_SHIMMY_SPEED = 24
Constants.STALL_HOP_COOLDOWN = 0.30
Constants.STALL_HOP_UP = 62
Constants.CLIMB_MAX_STAMINA = 100
Constants.CLIMB_DRAIN_IDLE = 10
Constants.CLIMB_DRAIN_UP = 18
Constants.CLIMB_DRAIN_HOP = 10
Constants.CLIMB_RECHARGE_RATE = 95
Constants.STALL_REWARD_INTERVAL = 2.5

-- Economy
Constants.MIN_PLAYERS_FOR_ROUND = 2
Constants.INTERMISSION_TIME = 5
Constants.ROUND_TIME_LIMIT = 150
Constants.WINNER_SHOW_TIME = 4

Constants.COINS_RINGOUT = 80
Constants.COINS_WIN = 200
Constants.COINS_PARTICIPATION = 30
Constants.COINS_STALL_BONUS = 15
Constants.COINS_DUMMY_RINGOUT = 25

-- Ultimate Charge
Constants.ULT_MAX = 100
Constants.ULT_PASSIVE_PER_SEC = 1.1
Constants.ULT_GAIN_BASIC = 5
Constants.ULT_GAIN_PUNCH = 12
Constants.ULT_GAIN_SLAM = 10
Constants.ULT_GAIN_RINGOUT = 25

-- Rebalanced HP & High-Stakes Knockback Vulnerability Scaling
-- 250 HP prevents instant melting; low HP launches up to 3.85x farther (1 HP = instant ring-out danger!)
Constants.MAX_HP = 250
Constants.MIN_HP = 1
Constants.HP_REGEN_DELAY = 7.5
Constants.HP_REGEN_PER_SEC = 6
Constants.KB_SCALE_EXP = 1.45
Constants.KB_SCALE_BONUS = 2.85

-- Cooldown Floors & Damage Balance (keeps skills snappy without OP infinite spam)
Constants.MIN_Q_COOLDOWN = 4.5
Constants.MIN_E_COOLDOWN = 5.5
Constants.MIN_F_COOLDOWN = 7.0
Constants.SKILL_DAMAGE_SCALE = 0.80

Constants.DAMAGE_M1_LIGHT = 8
Constants.DAMAGE_M1_FINISHER = 16
Constants.DAMAGE_PUNCH_MIN = 14
Constants.DAMAGE_PUNCH_MAX = 28
Constants.DAMAGE_SLAM = 18
Constants.DAMAGE_ULT = 38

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
	"PlayerModeEvent",
}

Constants.REMOTE_FUNCTIONS = {
	"GetProfile",
	"BuyCharacter",
	"EquipCharacter",
	"PromptGamePass",
}

return Constants
