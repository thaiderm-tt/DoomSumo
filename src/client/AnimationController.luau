--!strict
-- Procedural Motor6D.Transform Animation Controller (R15 & R6 compatible)
-- Drives M1 4-Hit Combos, Sprint (with Naruto Shinobi Run), Charge Windup, Punch Dash,
-- Bounce Flip, Slam Leap/Impact, Guard Block, Cliff Stall, and Ult Hover poses.
-- Modifies only Motor6D.Transform on RunService.Stepped so default animations resume cleanly.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local AnimationController = {}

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
local baseC0: { [Motor6D]: CFrame } = {}
local activeModifiedMotors: { [Motor6D]: boolean } = {}
local touchedMotorsThisFrame: { [Motor6D]: boolean } = {}

local function setMotorPose(m: Motor6D?, cf: CFrame, weight: number)
	if not m then
		return
	end
	local orig = baseC0[m]
	if not orig then
		orig = m.C0
		baseC0[m] = orig
	end
	m.C0 = orig * CFrame.identity:Lerp(cf, weight)
	touchedMotorsThisFrame[m] = true
	activeModifiedMotors[m] = true
end

local ACTION_DURATIONS: { [string]: number } = {
	M1_1 = 0.38,
	M1_2 = 0.38,
	M1_3 = 0.44,
	M1_4 = 0.52,
	PunchDash = 0.38,
	PunchImpact = 0.36,
	BounceFlip = 0.44,
	SlamImpact = 0.40,
	UltImpact = 0.52,
	HurtFlinch = 0.28,
	KnockbackTumble = 0.65,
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

local function smoothBell(t: number, attackFrac: number, releaseStart: number): number
	if t < attackFrac then
		return easeOutCubic(t / math.max(0.01, attackFrac))
	elseif t > releaseStart then
		return 1 - math.clamp((t - releaseStart) / math.max(0.01, 1 - releaseStart), 0, 1)
	end
	return 1
end

local function getMotor(character: Model, parentName: string, motorName: string): Motor6D?
	local part = character:FindFirstChild(parentName)
	if not part then
		return nil
	end
	local motor = part:FindFirstChild(motorName)
	if motor and motor:IsA("Motor6D") then
		return motor
	end
	return nil
end

local function evaluateActionPose(action: ActionTrack, now: number): (PoseAngles?, number)
	local t = math.clamp((now - action.StartTime) / action.Duration, 0, 1)
	local w = smoothBell(t, 0.22, 0.65)
	local name = action.Name
	local charId = action.CharId

	if name == "M1_1" then
		-- Wide Right Hook-Punch (high visibility from 3rd-person rear camera!)
		local snap = easeOutCubic(math.min(t * 3.0, 1))
		return {
			RootOffset = Vector3.new(0, 0, -0.35 * snap),
			WaistPitch = rad(-24 * snap),
			WaistYaw = rad(54 * snap),
			HeadYaw = rad(-38 * snap),
			RArmPitch = rad(lerp(-40, 106, snap)),
			RArmYaw = rad(lerp(28, -18, snap)),
			RArmRoll = rad(20 * (1 - snap)),
			RElbowPitch = rad(lerp(65, 8, snap)),
			LArmPitch = rad(-54 * snap),
			LArmRoll = rad(-28 * snap),
			LElbowPitch = rad(55 * snap),
		}, smoothBell(t, 0.12, 0.72)
	elseif name == "M1_2" then
		-- Wide Left Cross-Hook
		local snap = easeOutCubic(math.min(t * 3.0, 1))
		return {
			RootOffset = Vector3.new(0, 0, -0.35 * snap),
			WaistPitch = rad(-24 * snap),
			WaistYaw = rad(-56 * snap),
			HeadYaw = rad(40 * snap),
			LArmPitch = rad(lerp(-40, 106, snap)),
			LArmYaw = rad(lerp(-28, 18, snap)),
			LArmRoll = rad(-20 * (1 - snap)),
			LElbowPitch = rad(lerp(65, 10, snap)),
			RArmPitch = rad(-54 * snap),
			RArmRoll = rad(28 * snap),
			RElbowPitch = rad(55 * snap),
		}, smoothBell(t, 0.12, 0.72)
	elseif name == "M1_3" then
		-- 360-Degree Spinning Roundhouse Kick + Rising Uppercut!
		local spin = easeOutCubic(math.min(t * 1.45, 1)) * 360
		local kick = smoothBell(t, 0.18, 0.75)
		return {
			RootOffset = Vector3.new(0, 0.45 * kick, 0),
			RootYaw = rad(spin),
			WaistPitch = rad(14 * kick),
			RArmPitch = rad(136 * kick),
			RArmRoll = rad(24 * kick),
			RElbowPitch = rad(24 * kick),
			LArmPitch = rad(48 * kick),
			LArmRoll = rad(-46 * kick),
			RLegPitch = rad(96 * kick),
			RKneePitch = rad(-12 * kick),
			LLegPitch = rad(-18 * kick),
		}, smoothBell(t, 0.10, 0.80)
	elseif name == "M1_4" then
		-- Explosive Heavy Anime Finisher (wide open windup -> full-body double smash!)
		if t < 0.26 then
			local wind = easeOutCubic(t / 0.26)
			return {
				WaistPitch = rad(22 * wind),
				WaistYaw = rad(if charId == "Luffy" then 0 else -44 * wind),
				RArmPitch = rad(-58 * wind),
				RArmRoll = rad(44 * wind),
				LArmPitch = rad(if charId == "Luffy" then -58 * wind else 48 * wind),
				LArmRoll = rad(-44 * wind),
				RElbowPitch = rad(68 * wind),
				LElbowPitch = rad(68 * wind),
			}, 1
		else
			local strike = easeOutCubic(math.min((t - 0.26) / 0.34, 1))
			return {
				RootOffset = Vector3.new(0, -0.25 * strike, -0.55 * strike),
				WaistPitch = rad(-36 * strike),
				WaistYaw = rad(if charId == "Luffy" then 0 else 48 * strike),
				HeadYaw = rad(if charId == "Luffy" then 0 else -34 * strike),
				RArmPitch = rad(112 * strike),
				RElbowPitch = rad(6 * strike),
				LArmPitch = rad(if charId == "Luffy" then 112 * strike else -48 * strike),
				LArmRoll = rad(if charId == "Luffy" then 0 else -30 * strike),
				LElbowPitch = rad(if charId == "Luffy" then 6 * strike else 45 * strike),
				RLegPitch = rad(-30 * strike),
				LLegPitch = rad(34 * strike),
			}, smoothBell(t, 0.10, 0.78)
		end
	elseif name == "PunchDash" then
		return {
			WaistPitch = rad(-30),
			WaistYaw = rad(26),
			HeadPitch = rad(18),
			HeadYaw = rad(-20),
			RArmPitch = rad(105),
			RElbowPitch = rad(8),
			LArmPitch = rad(-48),
			LElbowPitch = rad(30),
			RLegPitch = rad(-28),
			LLegPitch = rad(32),
		}, smoothBell(t, 0.12, 0.78)
	elseif name == "PunchImpact" then
		local snap = easeOutCubic(math.min(t / 0.18, 1))
		return {
			RootOffset = Vector3.new(0, -0.18 * snap, -0.35 * snap),
			WaistPitch = rad(-32 * snap),
			WaistYaw = rad(52 * snap),
			HeadYaw = rad(-38 * snap),
			HeadPitch = rad(14 * snap),
			RArmPitch = rad(112 * snap),
			RElbowPitch = rad(6 * snap),
			LArmPitch = rad(-54 * snap),
			LArmRoll = rad(-22 * snap),
			LElbowPitch = rad(38 * snap),
			RLegPitch = rad(-32 * snap),
			LLegPitch = rad(36 * snap),
			LKneePitch = rad(-28 * snap),
		}, smoothBell(t, 0.08, 0.72)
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
		}, smoothBell(t, 0.15, 0.55)
	elseif name == "HurtFlinch" then
		-- Snappy recoil backward when struck
		local snap = easeOutCubic(math.min(t * 2.5, 1))
		return {
			WaistPitch = rad(24 * snap),
			WaistYaw = rad(-18 * snap),
			HeadPitch = rad(-26 * snap),
			RArmPitch = rad(-22 * snap),
			RArmRoll = rad(38 * snap),
			LArmPitch = rad(-18 * snap),
			LArmRoll = rad(-34 * snap),
		}, smoothBell(t, 0.15, 0.55)
	elseif name == "KnockbackTumble" then
		-- Dramatic backward tumble spin through the air at low HP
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
		}, smoothBell(t, 0.1, 0.78)
	end

	return nil, 0
end

local function evaluateLoopPose(loop: LoopTrack, now: number): (PoseAngles?, number)
	local name = loop.Name
	local charId = loop.CharId
	local elapsed = now - loop.StartTime

	if name == "Sprint" then
		if charId == "Naruto" then
			-- Classic Shinobi Run: steep forward lean + both arms swept back!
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
			-- Athletic anime sprint lean + energetic arm pump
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
		return {
			WaistPitch = rad(-10),
			WaistYaw = rad(-42),
			HeadYaw = rad(34),
			RArmPitch = rad(-58 + tremble),
			RArmRoll = rad(18),
			RElbowPitch = rad(72),
			LArmPitch = rad(78),
			LArmYaw = rad(-16),
			LElbowPitch = rad(14),
		}, 1
	elseif name == "SlamLeap" then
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
	elseif name == "Guard" then
		-- Crossed-arm X-block in front of face/chest
		return {
			WaistPitch = rad(-14),
			HeadPitch = rad(6),
			RArmPitch = rad(84),
			RArmYaw = rad(42),
			RArmRoll = rad(-24),
			RElbowPitch = rad(82),
			LArmPitch = rad(84),
			LArmYaw = rad(-42),
			LArmRoll = rad(24),
			LElbowPitch = rad(82),
		}, 1
	elseif name == "Stall" then
		-- Cliff wall surfing & brace pose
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
	elseif name == "UltHover" then
		local pulse = math.sin(elapsed * 8) * 4
		if charId == "Goku" then
			-- Spirit Bomb: both arms raised high toward the sky
			return {
				WaistPitch = rad(10),
				HeadPitch = rad(-22),
				RArmPitch = rad(168 + pulse),
				RArmRoll = rad(12),
				RElbowPitch = rad(12),
				LArmPitch = rad(168 + pulse),
				LArmRoll = rad(-12),
				LElbowPitch = rad(12),
			}, 1
		elseif charId == "Naruto" then
			-- Rasenshuriken overhead hold
			return {
				WaistPitch = rad(-8),
				RArmPitch = rad(145 + pulse),
				RArmYaw = rad(15),
				RElbowPitch = rad(25),
				LArmPitch = rad(90),
				LElbowPitch = rad(55),
			}, 1
		else
			-- Luffy Bajrang Gun raised giant fist
			return {
				WaistPitch = rad(12),
				WaistYaw = rad(-20),
				RArmPitch = rad(165 + pulse),
				RElbowPitch = rad(10),
				LArmPitch = rad(30),
				LElbowPitch = rad(50),
			}, 1
		end
	end

	return nil, 0
end

local function applyPoseR15(character: Model, pose: PoseAngles, weight: number)
	local function blendMotor(parentName: string, motorName: string, cf: CFrame)
		local m = getMotor(character, parentName, motorName)
		setMotorPose(m, cf, weight)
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
		local m = getMotor(character, parentName, motorName)
		setMotorPose(m, cf, weight)
	end

	local torsoPitch = -(pose.WaistPitch or 0) + (pose.RootPitch or 0)
	local torsoYaw = pose.WaistYaw or pose.RootYaw or 0
	local torsoRoll = pose.WaistRoll or pose.RootRoll or 0
	if pose.RootOffset or torsoPitch ~= 0 or torsoYaw ~= 0 or torsoRoll ~= 0 then
		-- R6 RootJoint local space: +X leans forward, +Z twists yaw
		local off = pose.RootOffset or Vector3.zero
		local cf = CFrame.new(off.X, -off.Z, off.Y) * CFrame.Angles(torsoPitch, torsoRoll, torsoYaw)
		blendMotor("HumanoidRootPart", "RootJoint", cf)
	end

	if pose.HeadPitch or pose.HeadYaw then
		blendMotor("Torso", "Neck", CFrame.Angles(-(pose.HeadPitch or 0), 0, pose.HeadYaw or 0))
	end

	if pose.RArmPitch or pose.RArmYaw or pose.RArmRoll then
		-- R6 Right Shoulder: +Z swings arm forward
		blendMotor(
			"Torso",
			"Right Shoulder",
			CFrame.Angles(-(pose.RArmRoll or 0), pose.RArmYaw or 0, pose.RArmPitch or 0)
		)
	end

	if pose.LArmPitch or pose.LArmYaw or pose.LArmRoll then
		-- R6 Left Shoulder: -Z swings arm forward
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

function AnimationController.PlayAction(character: Model, actionName: string, charId: string, durationOverride: number?)
	if not character or not character.Parent then
		return
	end
	local dur = durationOverride or ACTION_DURATIONS[actionName] or 0.3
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

local function stepAllAnimations()
	local now = os.clock()

	-- 0. Subtle Combat Idle Stance when standing still with no active loop/action
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if character and character.Parent and not activeLoops[character] and not activeActions[character] then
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
		else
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
		else
			local pose, weight = evaluateActionPose(action, now)
			if pose then
				applyPose(character, pose, weight)
			end
		end
	end

	-- 3. Restore original C0 on any motor no longer actively posed this frame
	for m, _ in pairs(activeModifiedMotors) do
		if not m.Parent then
			activeModifiedMotors[m] = nil
			baseC0[m] = nil
		elseif not touchedMotorsThisFrame[m] then
			local orig = baseC0[m]
			if orig then
				m.C0 = orig
			end
			activeModifiedMotors[m] = nil
		end
	end
	table.clear(touchedMotorsThisFrame)
end

function AnimationController.Init()
	-- Drive via Motor6D.C0 delta on both Stepped & Heartbeat (100% immune to R15 Retargeting & Animator)
	RunService.Stepped:Connect(stepAllAnimations)
	RunService.Heartbeat:Connect(stepAllAnimations)
end

return AnimationController
