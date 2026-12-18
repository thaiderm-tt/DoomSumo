--!strict
-- Fluid Hybrid Animation Controller (R15 AnimationConstraint + Legacy Motor6D + Optional Animator Clips)
-- Features per-joint exponential smoothing on RunService.PreSimulation so every punch, kick,
-- dodge, and anime Ultimate flows smoothly from one pose to the next without stiff snapping.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)

local AnimationController = {}

-- Optional Animator clip overrides (leave empty to use the fluid 60fps PreSimulation combo engine,
-- or drop custom short 0.35-0.75s Studio/Blender Asset IDs here).
-- Generated Studio clips archived on Roblox for Clip Editor reference:
--   M1_1 = "rbxassetid://138334857616018", M1_2 = "rbxassetid://104602535443687",
--   M1_3 = "rbxassetid://130727783658400", M1_4 = "rbxassetid://130470829537608"
local CUSTOM_ANIMATION_IDS: { [string]: string } = {}

type PoseAngles = {
	RootOffset: Vector3?,
	RootPitch: number?,
	RootYaw: number?,
	RootRoll: number?,
	WaistPitch: number?,
	WaistYaw: number?,
	WaistRoll: number?,
	HeadPitch: number?,
	HeadYaw: number?,
	RArmPitch: number?,
	RArmYaw: number?,
	RArmRoll: number?,
	RElbowPitch: number?,
	LArmPitch: number?,
	LArmYaw: number?,
	LArmRoll: number?,
	LElbowPitch: number?,
	RLegPitch: number?,
	RKneePitch: number?,
	LLegPitch: number?,
	LKneePitch: number?,
}

type ActionTrack = {
	Name: string,
	CharId: string,
	StartTime: number,
	Duration: number,
}

type LoopTrack = {
	Name: string,
	CharId: string,
	StartTime: number,
	Alpha: number,
	ExpiresAt: number?,
}

local activeActions: { [Model]: ActionTrack } = {}
local activeLoops: { [Model]: LoopTrack } = {}
local trackCache: { [Animator]: { [string]: AnimationTrack } } = {}
local activePlayingTrack: { [Model]: AnimationTrack } = {}

-- Smooth pose cache per joint so consecutive combo hits & returns glide seamlessly
local smoothedPose: { [Instance]: CFrame } = {}
local desiredThisFrame: { [Instance]: CFrame } = {}
local jointOwnerChar: { [Instance]: Model } = {}
local baseC0: { [Motor6D]: CFrame } = {}
local activeModifiedMotors: { [Motor6D]: boolean } = {}

local function isEvaluationThrottled(character: Model): boolean
	local hum = character:FindFirstChildOfClass("Humanoid")
	local animator = if hum then hum:FindFirstChildOfClass("Animator") else nil
	if animator then
		return (animator :: any).EvaluationThrottled == true
	end
	return false
end

local function isCFrameNearIdentity(cf: CFrame): boolean
	if cf.Position.Magnitude > 0.005 then
		return false
	end
	return cf.LookVector:Dot(Vector3.new(0, 0, -1)) > 0.99985
		and cf.UpVector:Dot(Vector3.new(0, 1, 0)) > 0.99985
end

local function queueJointPose(character: Model, joint: Instance?, cf: CFrame, weight: number)
	if not joint or weight <= 0.001 then
		return
	end
	desiredThisFrame[joint] = CFrame.identity:Lerp(cf, math.clamp(weight, 0, 1))
	jointOwnerChar[joint] = character
end

local function applyJointCFrame(character: Model, joint: Instance, cf: CFrame)
	if joint:IsA("AnimationConstraint") then
		if isEvaluationThrottled(character) then
			return
		end
		joint.Transform = cf * joint.Transform
	elseif joint:IsA("Motor6D") then
		local orig = baseC0[joint]
		if not orig then
			orig = joint.C0
			baseC0[joint] = orig
		end
		joint.C0 = orig * cf
		activeModifiedMotors[joint] = true
	end
end

local ACTION_DURATIONS: { [string]: number } = {
	M1_1 = 0.44,
	M1_2 = 0.44,
	M1_3 = 0.52,
	M1_4 = 0.78,
	PunchDash = 0.42,
	PunchImpact = 0.54,
	BounceFlip = 0.48,
	SlamImpact = 0.62,
	UltImpact = 0.72,
	HurtFlinch = 0.34,
	KnockbackTumble = 0.75,
	TeleportKick = 0.58,
	GuardBurst = 0.72,
	GuardVolley = 0.85,
	GuardSweep = 0.68,
	CastBeam = 0.58,
	CastOrb = 0.55,
	CastSlash = 0.52,
	CastSummon = 0.64,
	CastGrapple = 0.42,
	CastAirBoost = 0.52,
	CastInfinity = 0.55,
	UltBarrage = 2.05,
	UltBeamCharge = 0.65,
	UltBeamFire = 1.50,
	UltThrow = 0.95,
	UltDomain = 1.85,
	UltLightningBlitz = 1.45,
	UltMeteor = 1.35,
	LuffyHakiBurst = 0.72,
	LuffyUlt = 2.15,
	GokuTeleportKick = 0.58,
	GokuKiVolley = 0.85,
	GokuUltCharge = 0.68,
	GokuUltBeam = 1.55,
	NarutoTailWhip = 0.68,
	NarutoUltThrow = 0.95,
}

local function rad(deg: number): number
	return math.rad(deg)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function easeOutCubic(t: number): number
	local inv = 1 - math.clamp(t, 0, 1)
	return 1 - inv * inv * inv
end

local function easeInOutQuad(t: number): number
	local x = math.clamp(t, 0, 1)
	if x < 0.5 then
		return 2 * x * x
	end
	return 1 - ((-2 * x + 2) ^ 2) / 2
end

local function smoothBell(t: number, attackFrac: number, releaseStart: number): number
	if t < attackFrac then
		return easeOutCubic(t / math.max(0.01, attackFrac))
	elseif t > releaseStart then
		return 1 - easeInOutQuad(math.clamp((t - releaseStart) / math.max(0.01, 1 - releaseStart), 0, 1))
	end
	return 1
end

local function getJoint(character: Model, parentName: string, jointName: string): Instance?
	local part = character:FindFirstChild(parentName)
	if part then
		local direct = part:FindFirstChild(jointName)
		if direct and (direct:IsA("AnimationConstraint") or direct:IsA("Motor6D")) then
			return direct
		end
	end
	local desc = character:FindFirstChild(jointName, true)
	if desc and (desc:IsA("AnimationConstraint") or desc:IsA("Motor6D")) then
		return desc
	end
	return nil
end

local function evaluateActionPose(action: ActionTrack, now: number): (PoseAngles?, number)
	local t = math.clamp((now - action.StartTime) / action.Duration, 0, 1)
	local name = action.Name
	local charId = action.CharId
	local def = CharacterConfig.Get(charId)
	local aStyle = def.AnimStyle

	if name == "M1_1" then
		local p = if t < 0.20
			then -easeOutCubic(t / 0.20) * 0.25
			else easeOutCubic(math.min((t - 0.20) / 0.30, 1))
		local w = smoothBell(t, 0.14, 0.78)
		if aStyle == "KickMaster" then
			return {
				RootOffset = Vector3.new(0, 0.18 * math.max(0, p), -0.35 * math.max(0, p)),
				WaistPitch = rad(18 * math.max(0, p)),
				WaistYaw = rad(lerp(-24, 52, math.max(0, p))),
				RArmPitch = rad(-40),
				LArmPitch = rad(55),
				RLegPitch = rad(lerp(-20, 108, math.max(0, p))),
				RKneePitch = rad(lerp(-65, -8, math.max(0, p))),
			}, w
		elseif aStyle == "ThreeSword" or aStyle == "OneHandSword" or aStyle == "HeavyCleaver" or aStyle == "EmperorHaki" or aStyle == "DualBladeSpin" then
			local wide = if aStyle == "HeavyCleaver" then 1.25 else 1.0
			return {
				RootOffset = Vector3.new(0, 0, -0.44 * math.max(0, p)),
				WaistPitch = rad(-24 * math.max(0, p)),
				WaistYaw = rad(lerp(-58, 62, (p + 0.25) / 1.25)),
				HeadYaw = rad(-34 * math.max(0, p)),
				RArmPitch = rad(lerp(110, 42, math.max(0, p)) * wide),
				RArmYaw = rad(lerp(-54, 68, (p + 0.25) / 1.25)),
				RElbowPitch = rad(lerp(42, 10, math.max(0, p))),
				LArmPitch = rad(if (aStyle == "ThreeSword" or aStyle == "DualBladeSpin") then 88 * math.max(0, p) else -48 * math.max(0, p)),
				LArmYaw = rad(lerp(30, -45, math.max(0, p))),
			}, w
		elseif aStyle == "MartialStaff" or aStyle == "PrayerPalms" then
			return {
				RootOffset = Vector3.new(0, 0, -0.34 * math.max(0, p)),
				WaistPitch = rad(-20 * p),
				WaistYaw = rad(lerp(-32, 48, math.max(0, p))),
				HeadYaw = rad(lerp(20, -32, math.max(0, p))),
				RArmPitch = rad(lerp(24, 86, math.max(0, p))),
				RArmYaw = rad(lerp(-44, 38, math.max(0, p))),
				RArmRoll = rad(22),
				RElbowPitch = rad(lerp(60, 16, math.max(0, p))),
				LArmPitch = rad(50 * math.max(0, p)),
				LArmYaw = rad(lerp(-16, 40, math.max(0, p))),
				LElbowPitch = rad(44),
			}, w
		elseif aStyle == "ShinobiKunai" or aStyle == "AssassinBlitz" then
			return {
				RootOffset = Vector3.new(0, 0, -0.40 * math.max(0, p)),
				WaistPitch = rad(-26 * math.max(0, p)),
				WaistYaw = rad(lerp(-32, 54, math.max(0, p))),
				HeadYaw = rad(-34 * math.max(0, p)),
				RArmPitch = rad(lerp(115, 48, math.max(0, p))),
				RArmYaw = rad(lerp(-32, 44, math.max(0, p))),
				RArmRoll = rad(-28 * math.max(0, p)),
				RElbowPitch = rad(lerp(48, 14, math.max(0, p))),
				LArmPitch = rad(-58 * math.max(0, p)),
				LElbowPitch = rad(26),
			}, w
		else
			return {
				RootOffset = Vector3.new(0, 0, -0.45 * math.max(0, p)),
				WaistPitch = rad(-28 * math.max(0, p)),
				WaistYaw = rad(lerp(-28, 52, (p + 0.25) / 1.25)),
				HeadYaw = rad(-36 * math.max(0, p)),
				RArmPitch = rad(lerp(-48, 108, (p + 0.25) / 1.25)),
				RArmYaw = rad(lerp(16, -10, math.max(0, p))),
				RElbowPitch = rad(lerp(76, 6, math.max(0, p))),
				LArmPitch = rad(-54 * math.max(0, p)),
				LArmRoll = rad(-24 * math.max(0, p)),
				LElbowPitch = rad(48),
			}, w
		end
	elseif name == "M1_2" then
		local s = easeOutCubic(math.min(t / 0.45, 1))
		local w = smoothBell(t, 0.12, 0.78)
		if aStyle == "KickMaster" then
			return {
				RootOffset = Vector3.new(0, 0.22 * s, -0.38 * s),
				WaistPitch = rad(20 * s),
				WaistYaw = rad(lerp(44, -58, s)),
				RArmPitch = rad(40),
				LArmPitch = rad(-45),
				LLegPitch = rad(lerp(-18, 114, s)),
				LKneePitch = rad(lerp(-60, -8, s)),
			}, w
		elseif aStyle == "ThreeSword" or aStyle == "OneHandSword" or aStyle == "HeavyCleaver" or aStyle == "EmperorHaki" or aStyle == "DualBladeSpin" then
			return {
				RootOffset = Vector3.new(0, 0, -0.42 * s),
				WaistPitch = rad(-22 * s),
				WaistYaw = rad(lerp(56, -62, s)),
				HeadYaw = rad(lerp(-28, 36, s)),
				RArmPitch = rad(lerp(44, 108, s)),
				RArmYaw = rad(lerp(58, -58, s)),
				RElbowPitch = rad(14),
				LArmPitch = rad(if (aStyle == "ThreeSword" or aStyle == "DualBladeSpin") then 104 * s else 52 * s),
				LArmYaw = rad(lerp(-40, 48, s)),
			}, w
		elseif aStyle == "MartialStaff" or aStyle == "PrayerPalms" then
			return {
				RootOffset = Vector3.new(0, 0, -0.34 * s),
				WaistPitch = rad(-20 * s),
				WaistYaw = rad(lerp(44, -52, s)),
				HeadYaw = rad(lerp(-30, 36, s)),
				RArmPitch = rad(lerp(82, 74, s)),
				RArmYaw = rad(lerp(38, -42, s)),
				RElbowPitch = rad(24),
				LArmPitch = rad(lerp(40, 98, s)),
				LArmYaw = rad(20 * s),
				LElbowPitch = rad(lerp(56, 12, s)),
			}, w
		elseif aStyle == "ShinobiKunai" or aStyle == "AssassinBlitz" then
			return {
				RootOffset = Vector3.new(0, 0.12 * s, -0.38 * s),
				WaistPitch = rad(-24 * s),
				WaistYaw = rad(lerp(48, -54, s)),
				HeadYaw = rad(lerp(-30, 38, s)),
				RArmPitch = rad(88 * s),
				RArmYaw = rad(36 * s),
				RElbowPitch = rad(16),
				LArmPitch = rad(lerp(20, 96, s)),
				LArmYaw = rad(-34 * s),
				LElbowPitch = rad(16),
			}, w
		else
			return {
				RootOffset = Vector3.new(0, 0, -0.38 * s),
				WaistPitch = rad(-24 * s),
				WaistYaw = rad(lerp(46, -58, s)),
				HeadYaw = rad(lerp(-32, 42, s)),
				LArmPitch = rad(lerp(-38, 108, s)),
				LArmYaw = rad(lerp(-32, 18, s)),
				LArmRoll = rad(-22 * (1 - s)),
				LElbowPitch = rad(lerp(68, 8, s)),
				RArmPitch = rad(lerp(90, -52, s)),
				RArmRoll = rad(26 * s),
				RElbowPitch = rad(52 * s),
			}, w
		end
	elseif name == "M1_3" then
		local w = smoothBell(t, 0.10, 0.80)
		if aStyle == "DualBladeSpin" or aStyle == "ThreeSword" then
			local spin = easeOutCubic(math.min(t * 1.4, 1)) * 360
			return {
				RootOffset = Vector3.new(0, 0.42 * smoothBell(t, 0.12, 0.8), 0),
				RootYaw = rad(-40 + spin),
				WaistPitch = rad(-28),
				RArmPitch = rad(85),
				RArmRoll = rad(64),
				LArmPitch = rad(85),
				LArmRoll = rad(-64),
				RLegPitch = rad(32),
				LLegPitch = rad(-24),
			}, w
		elseif aStyle == "Brawler" or aStyle == "KickMaster" then
			local arc = if t < 0.42 then easeOutCubic(t / 0.42) else (1 - easeOutCubic((t - 0.42) / 0.58) * 1.15)
			local lift = math.clamp(arc, -0.2, 1)
			return {
				RootOffset = Vector3.new(0, 0.55 * math.max(0, lift), 0),
				WaistPitch = rad(lerp(-24, 18, math.max(0, lift))),
				WaistYaw = rad(lerp(-44, 0, easeOutCubic(math.min(t * 2.5, 1)))),
				RArmPitch = rad(-38),
				LArmPitch = rad(-38),
				RLegPitch = rad(144 * lift),
				RKneePitch = rad(-6),
				LLegPitch = rad(-14),
			}, w
		elseif aStyle == "ShinobiKunai" or aStyle == "AssassinBlitz" then
			local spin = easeOutCubic(math.min(t * 1.35, 1)) * 360
			local kick = smoothBell(t, 0.16, 0.78)
			return {
				RootOffset = Vector3.new(0, 0.68 * kick, -0.22 * kick),
				RootPitch = rad(spin * 0.45),
				RootYaw = rad(-40 + spin * 0.75),
				RArmPitch = rad(-45 * kick),
				LArmPitch = rad(112 * kick),
				RLegPitch = rad(114 * kick),
				LLegPitch = rad(-26 * kick),
			}, w
		else
			local spin = easeOutCubic(math.min(t * 1.45, 1)) * 360
			local kick = smoothBell(t, 0.16, 0.78)
			return {
				RootOffset = Vector3.new(0, 0.50 * kick, 0),
				RootYaw = rad(-44 + spin),
				WaistPitch = rad(16 * kick),
				RArmPitch = rad(136 * kick),
				RArmRoll = rad(26 * kick),
				RElbowPitch = rad(22 * kick),
				LArmPitch = rad(52 * kick),
				LArmRoll = rad(-46 * kick),
				RLegPitch = rad(104 * kick),
				RKneePitch = rad(-10 * kick),
				LLegPitch = rad(-18 * kick),
			}, w
		end
	elseif name == "M1_4" then
		local w = smoothBell(t, 0.10, 0.84)
		if aStyle == "KickMaster" then
			local spin = easeOutCubic(math.min(t * 1.3, 1)) * 360
			return {
				RootOffset = Vector3.new(0, 0.55 * smoothBell(t, 0.15, 0.75), -0.45 * t),
				RootPitch = rad(-spin),
				WaistPitch = rad(-24),
				RArmPitch = rad(-50),
				LArmPitch = rad(-50),
				RLegPitch = rad(132),
				LLegPitch = rad(-34),
			}, w
		elseif aStyle == "HeavyCleaver" or aStyle == "OneHandSword" or aStyle == "ThreeSword" or aStyle == "EmperorHaki" or aStyle == "DualBladeSpin" then
			if t < 0.25 then
				local wind = easeOutCubic(t / 0.25)
				return {
					RootOffset = Vector3.new(0, 0.28 * wind, 0),
					WaistPitch = rad(28 * wind),
					RArmPitch = rad(158 * wind),
					LArmPitch = rad(142 * wind),
					RElbowPitch = rad(22),
				}, 1
			else
				local cleave = easeOutCubic(math.min((t - 0.25) / 0.30, 1))
				return {
					RootOffset = Vector3.new(0, -0.35 * cleave, -0.68 * cleave),
					WaistPitch = rad(-48 * cleave),
					WaistYaw = rad(42 * cleave),
					RArmPitch = rad(lerp(158, 22, cleave)),
					LArmPitch = rad(lerp(142, 18, cleave)),
					RElbowPitch = rad(6),
					RLegPitch = rad(-34 * cleave),
					LLegPitch = rad(40 * cleave),
				}, w
			end
		elseif aStyle == "MartialStaff" or aStyle == "PrayerPalms" then
			if t < 0.26 then
				local wind = easeOutCubic(t / 0.26)
				return {
					WaistPitch = rad(18 * wind),
					WaistYaw = rad(-42 * wind),
					RArmPitch = rad(-54 * wind),
					RElbowPitch = rad(78 * wind),
					LArmPitch = rad(42 * wind),
				}, 1
			else
				local snap = easeOutCubic(math.min((t - 0.26) / 0.34, 1))
				return {
					RootOffset = Vector3.new(0, -0.20 * snap, -0.62 * snap),
					WaistPitch = rad(-34 * snap),
					WaistYaw = rad(44 * snap),
					HeadYaw = rad(-30 * snap),
					RArmPitch = rad(108 * snap),
					RElbowPitch = rad(4 * snap),
					LArmPitch = rad(84 * snap),
					LArmYaw = rad(22 * snap),
					LElbowPitch = rad(16 * snap),
					RLegPitch = rad(-36 * snap),
					LLegPitch = rad(42 * snap),
				}, w
			end
		else
			if t < 0.28 then
				local wind = easeOutCubic(t / 0.28)
				return {
					WaistPitch = rad(26 * wind),
					RArmPitch = rad(-72 * wind),
					RArmRoll = rad(48 * wind),
					LArmPitch = rad(-72 * wind),
					LArmRoll = rad(-48 * wind),
					RElbowPitch = rad(58 * wind),
					LElbowPitch = rad(58 * wind),
				}, 1
			else
				local strike = easeOutCubic(math.min((t - 0.28) / 0.32, 1))
				return {
					RootOffset = Vector3.new(0, -0.26 * strike, -0.64 * strike),
					WaistPitch = rad(-38 * strike),
					RArmPitch = rad(116 * strike),
					RElbowPitch = rad(4 * strike),
					LArmPitch = rad(116 * strike),
					LElbowPitch = rad(4 * strike),
					RLegPitch = rad(-32 * strike),
					LLegPitch = rad(36 * strike),
				}, w
			end
		end
	elseif name == "PunchDash" then
		local w = smoothBell(t, 0.12, 0.80)
		if aStyle == "DualBladeSpin" then
			return {
				RootYaw = rad(t * 720),
				WaistPitch = rad(-40),
				RArmPitch = rad(90),
				RArmRoll = rad(75),
				LArmPitch = rad(90),
				LArmRoll = rad(-75),
			}, w
		elseif aStyle == "KickMaster" then
			return {
				WaistPitch = rad(32),
				RArmPitch = rad(-48),
				LArmPitch = rad(-48),
				RLegPitch = rad(118),
				LLegPitch = rad(-24),
			}, w
		elseif aStyle == "ShinobiKunai" or aStyle == "AssassinBlitz" then
			return {
				RootOffset = Vector3.new(0, -0.22, 0),
				WaistPitch = rad(-38),
				WaistYaw = rad(22),
				HeadPitch = rad(22),
				RArmPitch = rad(102),
				RElbowPitch = rad(12),
				LArmPitch = rad(82),
				LArmYaw = rad(24),
				LElbowPitch = rad(28),
				RLegPitch = rad(-32),
				LLegPitch = rad(36),
			}, w
		else
			return {
				WaistPitch = rad(-32),
				WaistYaw = rad(24),
				HeadPitch = rad(18),
				RArmPitch = rad(112),
				RElbowPitch = rad(8),
				LArmPitch = rad(-54),
				LElbowPitch = rad(28),
				RLegPitch = rad(-32),
				LLegPitch = rad(30),
			}, w
		end
	elseif name == "PunchImpact" then
		local snap = easeOutCubic(math.min(t / 0.20, 1))
		local w = smoothBell(t, 0.08, 0.78)
		return {
			RootOffset = Vector3.new(0, -0.18 * snap, -0.40 * snap),
			WaistPitch = rad(-34 * snap),
			WaistYaw = rad(50 * snap),
			HeadYaw = rad(-36 * snap),
			RArmPitch = rad(116 * snap),
			RElbowPitch = rad(6 * snap),
			LArmPitch = rad(-52 * snap),
			LArmRoll = rad(-22 * snap),
			RLegPitch = rad(-32 * snap),
			LLegPitch = rad(36 * snap),
		}, w
	elseif name == "GuardBurst" or name == "LuffyHakiBurst" then
		local snap = easeOutCubic(math.min(t / 0.22, 1))
		return {
			RootOffset = Vector3.new(0, -0.18 * snap, 0),
			WaistPitch = rad(22 * snap),
			HeadPitch = rad(-24 * snap),
			RArmPitch = rad(-28 * snap),
			RArmRoll = rad(68 * snap),
			RElbowPitch = rad(25),
			LArmPitch = rad(-28 * snap),
			LArmRoll = rad(-68 * snap),
			LElbowPitch = rad(25),
			RLegPitch = rad(24),
			LLegPitch = rad(-20),
		}, smoothBell(t, 0.10, 0.72)
	elseif name == "GuardVolley" or name == "GokuKiVolley" then
		local alt = math.sin(t * 36)
		return {
			RootOffset = Vector3.new(0, -0.18, 0),
			WaistPitch = rad(-22),
			WaistYaw = rad(alt * 28),
			RArmPitch = rad(84 + alt * 26),
			RElbowPitch = rad(if alt > 0 then 8 else 65),
			LArmPitch = rad(84 - alt * 26),
			LElbowPitch = rad(if alt < 0 then 8 else 65),
			RLegPitch = rad(-20),
			LLegPitch = rad(24),
		}, smoothBell(t, 0.10, 0.85)
	elseif name == "GuardSweep" or name == "NarutoTailWhip" then
		local spin = easeOutCubic(math.min(t * 1.3, 1)) * 360
		return {
			RootOffset = Vector3.new(0, -0.28, 0),
			RootYaw = rad(spin),
			WaistPitch = rad(-32),
			RArmPitch = rad(58),
			RArmRoll = rad(52),
			LArmPitch = rad(58),
			LArmRoll = rad(-52),
			RLegPitch = rad(32),
			LLegPitch = rad(-28),
		}, smoothBell(t, 0.10, 0.78)
	elseif name == "TeleportKick" or name == "GokuTeleportKick" then
		local spin = easeOutCubic(math.min(t * 1.4, 1)) * 180
		return {
			RootOffset = Vector3.new(0, 0.3 * (1 - t), -0.35),
			RootPitch = rad(spin * 0.25),
			WaistPitch = rad(-26),
			RArmPitch = rad(-48),
			LArmPitch = rad(65),
			RLegPitch = rad(lerp(135, -18, t)),
			LLegPitch = rad(-22),
		}, smoothBell(t, 0.10, 0.78)
	elseif name == "UltBarrage" or name == "LuffyUlt" then
		if t < 0.22 then
			local w = easeOutCubic(t / 0.22)
			return {
				RootOffset = Vector3.new(0, -0.36 * w, 0),
				WaistPitch = rad(18 * w),
				RArmPitch = rad(-48 * w),
				RArmRoll = rad(42 * w),
				LArmPitch = rad(-48 * w),
				LArmRoll = rad(-42 * w),
			}, 1
		elseif t < 0.78 then
			local rapid = math.sin((t - 0.22) * 86)
			return {
				RootOffset = Vector3.new(0, -0.22, -0.3),
				WaistPitch = rad(-28),
				WaistYaw = rad(rapid * 22),
				RArmPitch = rad(98 + rapid * 26),
				RElbowPitch = rad(if rapid > 0 then 6 else 72),
				LArmPitch = rad(98 - rapid * 26),
				LElbowPitch = rad(if rapid < 0 then 6 else 72),
				RLegPitch = rad(-24),
				LLegPitch = rad(28),
			}, 1
		else
			local f = easeOutCubic(math.min((t - 0.78) / 0.14, 1))
			return {
				RootOffset = Vector3.new(0, -0.45 * f, -0.65 * f),
				WaistPitch = rad(-42 * f),
				RArmPitch = rad(124 * f),
				LArmPitch = rad(124 * f),
				RElbowPitch = rad(6),
				LElbowPitch = rad(6),
			}, smoothBell((t - 0.78) / 0.22, 0.1, 0.65)
		end
	elseif name == "UltBeamCharge" or name == "GokuUltCharge" then
		local tremble = math.sin(t * 64) * 3.5
		if aStyle == "PrayerPalms" then
			return {
				RootOffset = Vector3.new(0, -0.28, 0),
				WaistPitch = rad(-14),
				RArmPitch = rad(68 + tremble),
				RArmYaw = rad(38),
				RElbowPitch = rad(78),
				LArmPitch = rad(68 - tremble),
				LArmYaw = rad(-38),
				LElbowPitch = rad(78),
			}, 1
		else
			return {
				RootOffset = Vector3.new(0, -0.34, 0),
				WaistPitch = rad(-22),
				WaistYaw = rad(-48),
				HeadYaw = rad(42),
				RArmPitch = rad(14 + tremble),
				RArmYaw = rad(-26),
				RElbowPitch = rad(98),
				LArmPitch = rad(24 - tremble),
				LArmYaw = rad(38),
				LElbowPitch = rad(90),
				RLegPitch = rad(32),
				LLegPitch = rad(-28),
				RKneePitch = rad(-45),
			}, 1
		end
	elseif name == "UltBeamFire" or name == "GokuUltBeam" then
		local vib = math.sin(t * 90) * 2.5
		return {
			RootOffset = Vector3.new(0, -0.28, -0.25),
			WaistPitch = rad(-28),
			HeadPitch = rad(14),
			RArmPitch = rad(96 + vib),
			RArmYaw = rad(14),
			RElbowPitch = rad(8),
			LArmPitch = rad(96 - vib),
			LArmYaw = rad(-14),
			LElbowPitch = rad(8),
			RLegPitch = rad(-34),
			LLegPitch = rad(38),
			LKneePitch = rad(-25),
		}, smoothBell(t, 0.06, 0.88)
	elseif name == "UltThrow" or name == "NarutoUltThrow" then
		if t < 0.55 then
			local lift = easeOutCubic(t / 0.25)
			local vib = math.sin(t * 60) * 3
			return {
				RootOffset = Vector3.new(0, 0.25 * lift, 0),
				WaistPitch = rad(14 * lift),
				WaistYaw = rad(-28 * lift),
				RArmPitch = rad(162 + vib),
				RElbowPitch = rad(14),
				LArmPitch = rad(78),
				LElbowPitch = rad(45),
			}, 1
		else
			local hurl = easeOutCubic(math.min((t - 0.55) / 0.22, 1))
			return {
				RootOffset = Vector3.new(0, -0.25 * hurl, -0.52 * hurl),
				WaistPitch = rad(-40 * hurl),
				WaistYaw = rad(48 * hurl),
				HeadYaw = rad(-34 * hurl),
				RArmPitch = rad(lerp(158, 92, hurl)),
				RElbowPitch = rad(6),
				LArmPitch = rad(-56 * hurl),
				RLegPitch = rad(-32 * hurl),
				LLegPitch = rad(36 * hurl),
			}, smoothBell((t - 0.55) / 0.45, 0.1, 0.75)
		end
	elseif name == "UltDomain" then
		if aStyle == "DualBladeSpin" then
			return {
				RootOffset = Vector3.new(0, 0.45, 0),
				RootYaw = rad(t * 1440),
				WaistPitch = rad(-32),
				RArmPitch = rad(90),
				RArmRoll = rad(78),
				LArmPitch = rad(90),
				LArmRoll = rad(-78),
			}, smoothBell(t, 0.08, 0.85)
		else
			local lift = smoothBell(t, 0.18, 0.82)
			local tremble = math.sin(t * 42) * 3
			return {
				RootOffset = Vector3.new(0, 0.55 * lift, 0),
				WaistPitch = rad(-12),
				HeadPitch = rad(-14),
				RArmPitch = rad(88 + tremble),
				RArmYaw = rad(34),
				RElbowPitch = rad(82),
				LArmPitch = rad(88 - tremble),
				LArmYaw = rad(-34),
				LElbowPitch = rad(82),
			}, lift
		end
	elseif name == "UltLightningBlitz" then
		if t < 0.22 then
			local c = easeOutCubic(t / 0.22)
			return {
				RootOffset = Vector3.new(0, -0.58 * c, 0),
				WaistPitch = rad(-48 * c),
				RArmPitch = rad(-35 * c),
				LArmPitch = rad(68 * c),
				RLegPitch = rad(58 * c),
				RKneePitch = rad(-85 * c),
			}, 1
		else
			local zig = math.sin(t * 50) * 36
			return {
				RootOffset = Vector3.new(0, -0.22, -0.55),
				WaistPitch = rad(-44),
				WaistYaw = rad(zig),
				RArmPitch = rad(114),
				LArmPitch = rad(-58),
				RLegPitch = rad(-36),
				LLegPitch = rad(40),
			}, smoothBell((t - 0.22) / 0.78, 0.08, 0.75)
		end
	elseif name == "UltMeteor" then
		local armCross = easeOutCubic(math.min(t / 0.4, 1))
		return {
			RootOffset = Vector3.new(0, 0.85 * smoothBell(t, 0.2, 0.8), 0),
			WaistPitch = rad(20 * armCross),
			HeadPitch = rad(-26 * armCross),
			RArmPitch = rad(84 * armCross),
			RArmYaw = rad(52 * armCross),
			RElbowPitch = rad(85 * armCross),
			LArmPitch = rad(84 * armCross),
			LArmYaw = rad(-52 * armCross),
			LElbowPitch = rad(85 * armCross),
		}, smoothBell(t, 0.12, 0.82)
	elseif name == "CastBeam" then
		local push = easeOutCubic(math.min(t / 0.28, 1))
		return {
			RootOffset = Vector3.new(0, -0.18 * push, -0.25 * push),
			WaistPitch = rad(-26 * push),
			RArmPitch = rad(96 * push),
			RElbowPitch = rad(8),
			LArmPitch = rad(94 * push),
			LElbowPitch = rad(8),
		}, smoothBell(t, 0.10, 0.78)
	elseif name == "CastOrb" or name == "CastSlash" then
		local s = easeOutCubic(math.min(t / 0.32, 1))
		return {
			RootOffset = Vector3.new(0, 0, -0.35 * s),
			WaistPitch = rad(-28 * s),
			WaistYaw = rad(lerp(-44, 52, s)),
			RArmPitch = rad(lerp(135, 65, s)),
			RElbowPitch = rad(10),
			LArmPitch = rad(-38 * s),
		}, smoothBell(t, 0.10, 0.76)
	elseif name == "CastSummon" or name == "CastInfinity" then
		local snap = easeOutCubic(math.min(t / 0.25, 1))
		return {
			RootOffset = Vector3.new(0, 0.2 * snap, 0),
			WaistPitch = rad(-12 * snap),
			RArmPitch = rad(88 * snap),
			RArmYaw = rad(28 * snap),
			RElbowPitch = rad(65 * snap),
			LArmPitch = rad(88 * snap),
			LArmYaw = rad(-28 * snap),
			LElbowPitch = rad(65 * snap),
		}, smoothBell(t, 0.10, 0.78)
	elseif name == "CastGrapple" or name == "CastAirBoost" then
		return {
			RootOffset = Vector3.new(0, 0.25, -0.2),
			WaistPitch = rad(-32),
			RArmPitch = rad(118),
			LArmPitch = rad(118),
			RLegPitch = rad(-34),
			RKneePitch = rad(-55),
			LLegPitch = rad(-24),
			LKneePitch = rad(-40),
		}, smoothBell(t, 0.08, 0.80)
	elseif name == "BounceFlip" then
		local flipAngle = t * 360
		return {
			RootPitch = rad(flipAngle),
			WaistPitch = rad(-28),
			RArmPitch = rad(45),
			LArmPitch = rad(45),
			RElbowPitch = rad(75),
			LElbowPitch = rad(75),
			RLegPitch = rad(65),
			LLegPitch = rad(65),
			RKneePitch = rad(-85),
			LKneePitch = rad(-85),
		}, 1
	elseif name == "SlamImpact" or name == "UltImpact" then
		if name == "SlamImpact" and charId == "Luffy" and t > 0.24 then
			local rapid = math.sin(t * 52)
			return {
				RootOffset = Vector3.new(0, -0.24, -0.2),
				WaistPitch = rad(-28),
				WaistYaw = rad(rapid * 18),
				RArmPitch = rad(96 + rapid * 24),
				RElbowPitch = rad(if rapid > 0 then 8 else 65),
				LArmPitch = rad(96 - rapid * 24),
				LElbowPitch = rad(if rapid < 0 then 8 else 65),
				RLegPitch = rad(-24),
				LLegPitch = rad(28),
			}, smoothBell(t, 0.1, 0.84)
		end
		local depth = if name == "UltImpact" then 1.2 else 1.0
		return {
			RootOffset = Vector3.new(0, -0.65 * depth, 0),
			WaistPitch = rad(-46 * depth),
			HeadPitch = rad(22),
			RArmPitch = rad(42),
			LArmPitch = rad(42),
			RArmRoll = rad(22),
			LArmRoll = rad(-22),
			RElbowPitch = rad(28),
			LElbowPitch = rad(28),
			RLegPitch = rad(52),
			RKneePitch = rad(-75),
			LLegPitch = rad(-18),
			LKneePitch = rad(-45),
		}, smoothBell(t, 0.12, 0.72)
	elseif name == "HurtFlinch" then
		local snap = easeOutCubic(math.min(t * 2.5, 1))
		return {
			WaistPitch = rad(24 * snap),
			WaistYaw = rad(-18 * snap),
			HeadPitch = rad(-26 * snap),
			RArmPitch = rad(-22 * snap),
			RArmRoll = rad(38 * snap),
			LArmPitch = rad(-18 * snap),
			LArmRoll = rad(-34 * snap),
		}, smoothBell(t, 0.15, 0.60)
	elseif name == "KnockbackTumble" then
		local spin = -t * 340
		return {
			RootPitch = rad(spin),
			WaistPitch = rad(26),
			HeadPitch = rad(-22),
			RArmPitch = rad(65),
			RArmRoll = rad(55),
			LArmPitch = rad(65),
			LArmRoll = rad(-55),
			RLegPitch = rad(42),
			LLegPitch = rad(-18),
			RKneePitch = rad(-60),
		}, smoothBell(t, 0.1, 0.80)
	end

	return nil, 0
end

local function evaluateLoopPose(loop: LoopTrack, now: number): (PoseAngles?, number)
	local name = loop.Name
	local charId = loop.CharId
	local elapsed = now - loop.StartTime
	local def = CharacterConfig.Get(charId)
	local aStyle = def.AnimStyle

	if name == "Sprint" then
		if aStyle == "ShinobiKunai" or aStyle == "AssassinBlitz" then
			local bob = math.sin(elapsed * 16) * 4
			return {
				WaistPitch = rad(-30 + bob * 0.4),
				HeadPitch = rad(20),
				RArmPitch = rad(-72 + bob),
				RArmRoll = rad(14),
				RElbowPitch = rad(12),
				LArmPitch = rad(-72 - bob),
				LArmRoll = rad(-14),
				LElbowPitch = rad(12),
			}, 0.92
		else
			local swing = math.sin(elapsed * 15) * 42
			return {
				WaistPitch = rad(-20),
				HeadPitch = rad(14),
				RArmPitch = rad(12 + swing),
				RElbowPitch = rad(70),
				LArmPitch = rad(12 - swing),
				LElbowPitch = rad(70),
			}, 0.78
		end
	elseif name == "PunchCharge" then
		local tremble = math.sin(elapsed * 48) * (1.5 + loop.Alpha * 4.5)
		if aStyle == "AssassinBlitz" or aStyle == "OneHandSword" then
			return {
				RootOffset = Vector3.new(0, -0.35, 0),
				WaistPitch = rad(-34),
				WaistYaw = rad(-40),
				RArmPitch = rad(-24 + tremble),
				RElbowPitch = rad(75),
				LArmPitch = rad(58),
			}, 1
		elseif aStyle == "MartialStaff" or aStyle == "ShinobiKunai" then
			return {
				RootOffset = Vector3.new(0, -0.22, 0),
				WaistPitch = rad(-20),
				WaistYaw = rad(-38),
				HeadYaw = rad(30),
				RArmPitch = rad(-38 + tremble),
				RElbowPitch = rad(84),
				LArmPitch = rad(58),
				LElbowPitch = rad(48),
			}, 1
		else
			return {
				WaistPitch = rad(-10),
				WaistYaw = rad(-46),
				HeadYaw = rad(38),
				RArmPitch = rad(-68 + tremble),
				RArmRoll = rad(22),
				RElbowPitch = rad(72),
				LArmPitch = rad(78),
				LArmYaw = rad(-16),
				LElbowPitch = rad(14),
			}, 1
		end
	elseif name == "SlamLeap" then
		if aStyle == "ShinobiKunai" or aStyle == "DualBladeSpin" or aStyle == "ThreeSword" then
			return {
				RootPitch = rad(elapsed * 520),
				WaistPitch = rad(-30),
				RArmPitch = rad(-55),
				LArmPitch = rad(-55),
				RLegPitch = rad(65),
				LLegPitch = rad(65),
				RKneePitch = rad(-88),
				LKneePitch = rad(-88),
			}, 1
		else
			return {
				WaistPitch = rad(-16),
				HeadPitch = rad(-15),
				RArmPitch = rad(148),
				LArmPitch = rad(148),
				RElbowPitch = rad(35),
				LElbowPitch = rad(35),
				RLegPitch = rad(38),
				LLegPitch = rad(24),
				RKneePitch = rad(-55),
				LKneePitch = rad(-40),
			}, 0.95
		end
	elseif name == "Guard" then
		return {
			WaistPitch = rad(-16),
			HeadPitch = rad(8),
			RArmPitch = rad(86),
			RArmYaw = rad(44),
			RArmRoll = rad(-24),
			RElbowPitch = rad(84),
			LArmPitch = rad(86),
			LArmYaw = rad(-44),
			LArmRoll = rad(24),
			LElbowPitch = rad(84),
		}, 1
	elseif name == "Climb" then
		local step = math.sin(elapsed * 12)
		return {
			WaistPitch = rad(-12),
			HeadPitch = rad(-26),
			RArmPitch = rad(132 + step * 34),
			RElbowPitch = rad(38 - step * 26),
			LArmPitch = rad(132 - step * 34),
			LElbowPitch = rad(38 + step * 26),
			RLegPitch = rad(36 - step * 28),
			RKneePitch = rad(-56 + step * 28),
			LLegPitch = rad(36 + step * 28),
			LKneePitch = rad(-56 - step * 28),
		}, 0.95
	elseif name == "Stall" then
		local sway = math.sin(elapsed * 6) * 5
		return {
			WaistPitch = rad(-22),
			WaistRoll = rad(sway),
			RArmPitch = rad(55),
			RArmRoll = rad(48),
			RElbowPitch = rad(35),
			LArmPitch = rad(55),
			LArmRoll = rad(-48),
			LElbowPitch = rad(35),
			RLegPitch = rad(36),
			RKneePitch = rad(-55),
			LLegPitch = rad(22),
			LKneePitch = rad(-40),
		}, 0.85
	end

	return nil, 0
end

local function applyPoseR15(character: Model, pose: PoseAngles, weight: number)
	local function blendMotor(parentName: string, motorName: string, cf: CFrame)
		local joint = getJoint(character, parentName, motorName)
		queueJointPose(character, joint, cf, weight)
	end

	if pose.RootOffset or pose.RootPitch or pose.RootYaw or pose.RootRoll then
		local cf = CFrame.new(pose.RootOffset or Vector3.zero)
			* CFrame.Angles(-(pose.RootPitch or 0), pose.RootYaw or 0, pose.RootRoll or 0)
		blendMotor("LowerTorso", "Root", cf)
	end

	if pose.WaistPitch or pose.WaistYaw or pose.WaistRoll then
		blendMotor(
			"UpperTorso",
			"Waist",
			CFrame.Angles(pose.WaistPitch or 0, pose.WaistYaw or 0, pose.WaistRoll or 0)
		)
	end

	if pose.HeadPitch or pose.HeadYaw then
		blendMotor("Head", "Neck", CFrame.Angles(pose.HeadPitch or 0, pose.HeadYaw or 0, 0))
	end

	if pose.RArmPitch or pose.RArmYaw or pose.RArmRoll then
		blendMotor(
			"RightUpperArm",
			"RightShoulder",
			CFrame.Angles(pose.RArmPitch or 0, pose.RArmYaw or 0, pose.RArmRoll or 0)
		)
	end
	if pose.RElbowPitch then
		blendMotor("RightLowerArm", "RightElbow", CFrame.Angles(pose.RElbowPitch, 0, 0))
	end

	if pose.LArmPitch or pose.LArmYaw or pose.LArmRoll then
		blendMotor(
			"LeftUpperArm",
			"LeftShoulder",
			CFrame.Angles(pose.LArmPitch or 0, pose.LArmYaw or 0, pose.LArmRoll or 0)
		)
	end
	if pose.LElbowPitch then
		blendMotor("LeftLowerArm", "LeftElbow", CFrame.Angles(pose.LElbowPitch, 0, 0))
	end

	if pose.RLegPitch then
		blendMotor("RightUpperLeg", "RightHip", CFrame.Angles(pose.RLegPitch, 0, 0))
	end
	if pose.RKneePitch then
		blendMotor("RightLowerLeg", "RightKnee", CFrame.Angles(pose.RKneePitch, 0, 0))
	end
	if pose.LLegPitch then
		blendMotor("LeftUpperLeg", "LeftHip", CFrame.Angles(pose.LLegPitch, 0, 0))
	end
	if pose.LKneePitch then
		blendMotor("LeftLowerLeg", "LeftKnee", CFrame.Angles(pose.LKneePitch, 0, 0))
	end
end

local function applyPoseR6(character: Model, pose: PoseAngles, weight: number)
	local function blendMotor(parentName: string, motorName: string, cf: CFrame)
		local joint = getJoint(character, parentName, motorName)
		queueJointPose(character, joint, cf, weight)
	end

	local torsoPitch = -(pose.WaistPitch or 0) + (pose.RootPitch or 0)
	local torsoYaw = pose.WaistYaw or pose.RootYaw or 0
	local torsoRoll = pose.WaistRoll or pose.RootRoll or 0
	if pose.RootOffset or torsoPitch ~= 0 or torsoYaw ~= 0 or torsoRoll ~= 0 then
		local off = pose.RootOffset or Vector3.zero
		local cf = CFrame.new(off.X, -off.Z, off.Y) * CFrame.Angles(torsoPitch, torsoRoll, torsoYaw)
		blendMotor("HumanoidRootPart", "RootJoint", cf)
	end

	if pose.HeadPitch or pose.HeadYaw then
		blendMotor("Torso", "Neck", CFrame.Angles(-(pose.HeadPitch or 0), 0, pose.HeadYaw or 0))
	end

	if pose.RArmPitch or pose.RArmYaw or pose.RArmRoll then
		blendMotor(
			"Torso",
			"Right Shoulder",
			CFrame.Angles(-(pose.RArmRoll or 0), pose.RArmYaw or 0, pose.RArmPitch or 0)
		)
	end

	if pose.LArmPitch or pose.LArmYaw or pose.LArmRoll then
		blendMotor(
			"Torso",
			"Left Shoulder",
			CFrame.Angles(pose.LArmRoll or 0, pose.LArmYaw or 0, -(pose.LArmPitch or 0))
		)
	end

	if pose.RLegPitch then
		blendMotor("Torso", "Right Hip", CFrame.Angles(0, 0, pose.RLegPitch))
	end
	if pose.LLegPitch then
		blendMotor("Torso", "Left Hip", CFrame.Angles(0, 0, -pose.LLegPitch))
	end
end

local function applyPose(character: Model, pose: PoseAngles, weight: number)
	if weight <= 0.001 then
		return
	end
	if character:FindFirstChild("LowerTorso") then
		applyPoseR15(character, pose, weight)
	else
		applyPoseR6(character, pose, weight)
	end
end

local function getOrLoadTrack(animator: Animator, animId: string): AnimationTrack?
	local perAnimator = trackCache[animator]
	if not perAnimator then
		perAnimator = {}
		trackCache[animator] = perAnimator
	end
	local cached = perAnimator[animId]
	if cached then
		return cached
	end

	local ok, loaded = pcall(function()
		local anim = Instance.new("Animation")
		anim.AnimationId = animId
		local track = animator:LoadAnimation(anim)
		anim:Destroy()
		return track
	end)
	if ok and loaded then
		perAnimator[animId] = loaded
		return loaded
	end
	return nil
end

function AnimationController.PlayAction(character: Model, actionName: string, charId: string, durationOverride: number?)
	if not character or not character.Parent then
		return
	end

	local animId = CUSTOM_ANIMATION_IDS[charId .. "_" .. actionName] or CUSTOM_ANIMATION_IDS[actionName]
	if animId and animId ~= "" then
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum and hum.RigType == Enum.HumanoidRigType.R15 then
			local animator = hum:FindFirstChildOfClass("Animator")
			if not animator then
				local created = Instance.new("Animator")
				created.Parent = hum
				animator = created
			end
			if animator then
				local track = getOrLoadTrack(animator, animId)
				if track then
					local prev = activePlayingTrack[character]
					if prev and prev ~= track and prev.IsPlaying then
						prev:Stop(0.08)
					end
					track.Priority = Enum.AnimationPriority.Action2
					track.Looped = false
					local targetDur = durationOverride or ACTION_DURATIONS[actionName] or 0.45
					track:Play(0.08, 1.0, 1.0)
					if track.Length > 0.05 then
						track:AdjustSpeed(math.clamp(track.Length / targetDur, 0.75, 2.5))
					end
					activePlayingTrack[character] = track
					activeActions[character] = nil
					return
				end
			end
		end
	end

	local dur = durationOverride or ACTION_DURATIONS[actionName] or 0.38
	activeActions[character] = {
		Name = actionName,
		CharId = charId,
		StartTime = os.clock(),
		Duration = math.max(0.1, dur),
	}
end

function AnimationController.SetLoop(character: Model, loopName: string?, charId: string, alpha: number?, duration: number?)
	if not character or not character.Parent then
		return
	end
	if not loopName then
		activeLoops[character] = nil
		return
	end

	local existing = activeLoops[character]
	local expiresAt = if duration then (os.clock() + duration) else nil
	if existing and existing.Name == loopName and existing.CharId == charId then
		existing.Alpha = alpha or existing.Alpha
		if expiresAt then
			existing.ExpiresAt = expiresAt
		end
		return
	end

	activeLoops[character] = {
		Name = loopName,
		CharId = charId,
		StartTime = os.clock(),
		Alpha = alpha or 0,
		ExpiresAt = expiresAt,
	}
end

function AnimationController.PlayForUserId(userId: number, mode: string, name: string, charId: string, duration: number?)
	local player = Players:GetPlayerByUserId(userId)
	if not player or not player.Character then
		return
	end
	if mode == "Action" then
		AnimationController.PlayAction(player.Character, name, charId, duration)
	elseif mode == "Loop" then
		AnimationController.SetLoop(player.Character, name, charId, 0.5, duration)
	elseif mode == "ClearLoop" then
		AnimationController.SetLoop(player.Character, nil, charId)
	end
end

local function stepAllAnimations(dt: number)
	local now = os.clock()
	local safeDt = math.clamp(dt, 1 / 240, 0.08)
	local activeAlpha = 1 - math.exp(-22 * safeDt)
	local returnAlpha = 1 - math.exp(-13 * safeDt)

	table.clear(desiredThisFrame)

	for char, track in pairs(activePlayingTrack) do
		if not char.Parent or not track.IsPlaying then
			activePlayingTrack[char] = nil
		end
	end

	-- 0. Subtle Combat Idle Stance when standing still with no active loop/action/track
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if character and character.Parent and not activeLoops[character] and not activeActions[character] and not activePlayingTrack[character] then
			local hum = character:FindFirstChildOfClass("Humanoid")
			if hum and hum.MoveDirection.Magnitude < 0.05 and hum.Health > 0 then
				local state = hum:GetState()
				if state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed then
					local breathe = math.sin(now * 3.4) * 3.5
					applyPose(character, {
						WaistPitch = rad(-6 + breathe * 0.3),
						WaistYaw = rad(-14),
						HeadYaw = rad(12),
						RArmPitch = rad(32 + breathe),
						RElbowPitch = rad(78),
						LArmPitch = rad(44 - breathe),
						LElbowPitch = rad(84),
					}, 0.35)
				end
			end
		end
	end

	-- 1. Sustained Loops (lower priority)
	for character, loop in pairs(activeLoops) do
		if not character.Parent or (loop.ExpiresAt and now >= loop.ExpiresAt) then
			activeLoops[character] = nil
		elseif not activePlayingTrack[character] then
			local pose, weight = evaluateLoopPose(loop, now)
			if pose then
				applyPose(character, pose, weight)
			end
		end
	end

	-- 2. One-Shot Skill/Combo Actions (higher priority — overrides Loops & Idle)
	for character, action in pairs(activeActions) do
		if not character.Parent or (now - action.StartTime) >= action.Duration then
			activeActions[character] = nil
		elseif not activePlayingTrack[character] then
			local pose, weight = evaluateActionPose(action, now)
			if pose then
				applyPose(character, pose, weight)
			end
		end
	end

	-- 3. Smoothly interpolate every desired joint and apply; decay released joints gracefully to identity
	for joint, targetCF in pairs(desiredThisFrame) do
		local owner = jointOwnerChar[joint]
		if not joint.Parent or not owner or not owner.Parent then
			desiredThisFrame[joint] = nil
			smoothedPose[joint] = nil
			jointOwnerChar[joint] = nil
		else
			local prev = smoothedPose[joint] or CFrame.identity
			local nextCF = prev:Lerp(targetCF, activeAlpha)
			smoothedPose[joint] = nextCF
			applyJointCFrame(owner, joint, nextCF)
		end
	end

	for joint, prev in pairs(smoothedPose) do
		if not desiredThisFrame[joint] then
			local owner = jointOwnerChar[joint]
			if not joint.Parent or not owner or not owner.Parent then
				smoothedPose[joint] = nil
				jointOwnerChar[joint] = nil
				if joint:IsA("Motor6D") then
					activeModifiedMotors[joint] = nil
					baseC0[joint] = nil
				end
			else
				local decayed = prev:Lerp(CFrame.identity, returnAlpha)
				if isCFrameNearIdentity(decayed) then
					smoothedPose[joint] = nil
					jointOwnerChar[joint] = nil
					if joint:IsA("Motor6D") then
						local orig = baseC0[joint]
						if orig then
							joint.C0 = orig
						end
						activeModifiedMotors[joint] = nil
					end
				else
					smoothedPose[joint] = decayed
					applyJointCFrame(owner, joint, decayed)
				end
			end
		end
	end
end

function AnimationController.Init()
	task.spawn(function()
		local toPreload = {}
		local seen: { [string]: boolean } = {}
		for _, id in pairs(CUSTOM_ANIMATION_IDS) do
			if id ~= "" and not seen[id] then
				seen[id] = true
				local anim = Instance.new("Animation")
				anim.AnimationId = id
				table.insert(toPreload, anim)
			end
		end
		if #toPreload > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(toPreload)
			end)
			for _, anim in ipairs(toPreload) do
				anim:Destroy()
			end
		end
	end)
	RunService.PreSimulation:Connect(stepAllAnimations)
end

return AnimationController
