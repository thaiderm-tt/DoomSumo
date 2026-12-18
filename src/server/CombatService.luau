--!strict
-- Authoritative server-side combat validation, cooldowns, Guard/Empowered mechanics,
-- Ultimate invulnerability + radial knockback, and Bounce/Stall tech reward handling.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local CombatService = {}

type PlayerCombatState = {
	HP: number,
	MaxHP: number,
	LastDamagedTime: number,
	BasicCharges: number,
	BasicRechargeProgress: number,
	ComboStep: number,
	LastM1Time: number,
	M1CooldownUntil: number,
	UltCharge: number,
	Cooldowns: { [string]: number }, -- os.clock() timestamps when ready
	IsGuarding: boolean,
	GuardUntil: number,
	GuardAbsorbed: number,
	EmpoweredUntil: number,
	InUltimate: boolean,
	UltEndTime: number,
	UltHitsDone: { [number]: boolean },
	PunchHitsDone: { [number]: boolean },
	PunchActiveUntil: number,
	PunchEmpowered: boolean,
	LastAttackerId: number?,
	LastAttackerName: string?,
	LastAttackTime: number,
	LastStallRewardTime: number,
	LastBounceTime: number,
}

local playerStates: { [number]: PlayerCombatState } = {}
local playerDataService: any = nil
local weaponService: any = nil
local dummyService: any = nil

local function getOrCreateState(player: Player): PlayerCombatState
	local st = playerStates[player.UserId]
	if st then
		return st
	end
	local created: PlayerCombatState = {
		HP = Constants.MAX_HP,
		MaxHP = Constants.MAX_HP,
		LastDamagedTime = 0,
		BasicCharges = 4,
		BasicRechargeProgress = 0,
		ComboStep = 0,
		LastM1Time = 0,
		M1CooldownUntil = 0,
		UltCharge = 0,
		Cooldowns = {
			Punch = 0,
			Slam = 0,
			Guard = 0,
		},
		IsGuarding = false,
		GuardUntil = 0,
		GuardAbsorbed = 0,
		EmpoweredUntil = 0,
		InUltimate = false,
		UltEndTime = 0,
		UltHitsDone = {},
		PunchHitsDone = {},
		PunchActiveUntil = 0,
		PunchEmpowered = false,
		LastAttackerId = nil,
		LastAttackerName = nil,
		LastAttackTime = 0,
		LastStallRewardTime = 0,
		LastBounceTime = 0,
	}
	playerStates[player.UserId] = created
	return created
end

local function getCharacterRoot(character: Model?): BasePart?
	if not character then
		return nil
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function serializeCombat(player: Player): { [string]: any }
	local st = getOrCreateState(player)
	local now = os.clock()
	return {
		HP = math.floor(st.HP + 0.5),
		MaxHP = st.MaxHP,
		KBMult = Constants.ComputeKnockbackMult(st.HP, st.MaxHP),
		BasicCharges = st.BasicCharges,
		ComboStep = st.ComboStep,
		UltCharge = math.floor(st.UltCharge),
		PunchCooldown = math.max(0, st.Cooldowns.Punch - now),
		SlamCooldown = math.max(0, st.Cooldowns.Slam - now),
		GuardCooldown = math.max(0, st.Cooldowns.Guard - now),
		IsGuarding = st.IsGuarding,
		EmpoweredLeft = math.max(0, st.EmpoweredUntil - now),
		InUltimate = st.InUltimate,
	}
end

function CombatService.SyncCombatState(player: Player)
	if playerDataService then
		playerDataService.SyncProfile(player, serializeCombat(player))
	end
end

function CombatService.ResetPlayerCombat(player: Player)
	local st = getOrCreateState(player)
	st.HP = Constants.MAX_HP
	st.MaxHP = Constants.MAX_HP
	st.LastDamagedTime = 0
	st.BasicCharges = 4
	st.BasicRechargeProgress = 0
	st.ComboStep = 0
	st.LastM1Time = 0
	st.M1CooldownUntil = 0
	st.UltCharge = 0
	st.Cooldowns.Punch = 0
	st.Cooldowns.Slam = 0
	st.Cooldowns.Guard = 0
	st.IsGuarding = false
	st.GuardUntil = 0
	st.GuardAbsorbed = 0
	st.EmpoweredUntil = 0
	st.InUltimate = false
	st.UltEndTime = 0
	st.PunchActiveUntil = 0
	st.PunchEmpowered = false
	st.LastAttackerId = nil
	st.LastAttackerName = nil
	st.LastAttackTime = 0

	if player.Character then
		player.Character:SetAttribute("HP", st.HP)
		player.Character:SetAttribute("MaxHP", st.MaxHP)
		if weaponService then
			local profile = playerDataService.GetProfile(player)
			weaponService.SetEmpoweredVisual(player.Character, profile.EquippedCharacter, false)
		end
	end
	CombatService.SyncCombatState(player)
end

function CombatService.ApplyStudioSelfDamage(player: Player, amount: number)
	local st = getOrCreateState(player)
	local now = os.clock()
	local oldHP = st.HP
	st.HP = math.max(Constants.MIN_HP, st.HP - amount)
	st.LastDamagedTime = now
	if player.Character then
		player.Character:SetAttribute("HP", st.HP)
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = st.HP
		end
	end
	local kbMult = Constants.ComputeKnockbackMult(st.HP, st.MaxHP)
	local root = getCharacterRoot(player.Character)
	local profile = playerDataService.GetProfile(player)
	Remotes.Get().HitFeedback:FireAllClients({
		AttackerUserId = 0,
		TargetName = player.Name,
		TargetUserId = player.UserId,
		TargetModel = player.Character,
		Position = if root then root.Position else Constants.ARENA_CENTER,
		Damage = math.max(1, math.floor(oldHP - st.HP + 0.5)),
		NewHP = math.floor(st.HP + 0.5),
		MaxHP = st.MaxHP,
		KBMult = kbMult,
		IsHeavy = true,
		IsEmpowered = false,
		CharacterId = profile.EquippedCharacter,
	})
	CombatService.SyncCombatState(player)
end

function CombatService.AddUltCharge(player: Player, amount: number)
	local st = getOrCreateState(player)
	st.UltCharge = math.clamp(st.UltCharge + amount, 0, Constants.ULT_MAX)
	CombatService.SyncCombatState(player)
end

function CombatService.IsPlayerInUltimate(player: Player): boolean
	local st = playerStates[player.UserId]
	return st ~= nil and st.InUltimate
end

function CombatService.ConsumeLastAttacker(victim: Player): (number?, string?)
	local st = playerStates[victim.UserId]
	if not st then
		return nil, nil
	end
	local id = st.LastAttackerId
	local name = st.LastAttackerName
	local age = os.clock() - st.LastAttackTime
	st.LastAttackerId = nil
	st.LastAttackerName = nil
	st.LastAttackTime = 0
	if id and age <= Constants.ASSIST_WINDOW then
		return id, name
	end
	return nil, nil
end

local function broadcastVFX(payload: Types.VFXPayload)
	Remotes.Get().BroadcastVFX:FireAllClients(payload)
end

local function applyKnockbackToPlayer(
	attacker: Player,
	victim: Player,
	velocity: Vector3,
	stunTime: number,
	baseDamage: number,
	isHeavy: boolean,
	isEmpowered: boolean
)
	if victim == attacker then
		return
	end
	local vState = getOrCreateState(victim)
	if vState.InUltimate then
		return
	end

	local finalVel = velocity
	local finalDamage = baseDamage
	local now = os.clock()

	if vState.IsGuarding and now <= vState.GuardUntil then
		local vProfile = playerDataService.GetProfile(victim)
		local vDef = CharacterConfig.Get(vProfile.EquippedCharacter)
		local guardCfg = vDef.Skills.Guard
		local mult = 1 - guardCfg.KnockbackReduction
		finalVel = velocity * mult
		finalDamage = math.max(1, math.floor(baseDamage * mult + 0.5))
		vState.GuardAbsorbed += velocity.Magnitude * guardCfg.KnockbackReduction

		local vRoot = getCharacterRoot(victim.Character)
		if vRoot then
			broadcastVFX({
				CharacterId = vProfile.EquippedCharacter,
				EffectType = "GuardBlock",
				Origin = vRoot.Position,
				UserId = victim.UserId,
			})
		end

		if vState.GuardAbsorbed >= guardCfg.EmpowerThreshold and vState.EmpoweredUntil < now then
			vState.EmpoweredUntil = now + guardCfg.EmpowerDuration
			vState.GuardAbsorbed = 0
			if victim.Character and weaponService then
				weaponService.SetEmpoweredVisual(victim.Character, vProfile.EquippedCharacter, true)
			end
			if vRoot then
				broadcastVFX({
					CharacterId = vProfile.EquippedCharacter,
					EffectType = "Empowered",
					Origin = vRoot.Position,
					UserId = victim.UserId,
				})
			end
			CombatService.SyncCombatState(victim)
		end
	end

	-- Apply damage (clamped at MIN_HP = 1 so Ring-Out remains the KO)
	vState.HP = math.max(Constants.MIN_HP, vState.HP - finalDamage)
	vState.LastDamagedTime = now
	local kbMult = Constants.ComputeKnockbackMult(vState.HP, vState.MaxHP)
	finalVel = finalVel * kbMult

	if victim.Character then
		victim.Character:SetAttribute("HP", vState.HP)
		local vHum = victim.Character:FindFirstChildOfClass("Humanoid")
		if vHum then
			vHum.Health = vState.HP
		end
	end

	vState.LastAttackerId = attacker.UserId
	vState.LastAttackerName = attacker.Name
	vState.LastAttackTime = now

	Remotes.Get().ApplyKnockback:FireClient(victim, finalVel, stunTime, attacker.UserId)
	CombatService.SyncCombatState(victim)

	local vRoot = getCharacterRoot(victim.Character)
	local aProfile = playerDataService.GetProfile(attacker)
	if vRoot then
		broadcastVFX({
			CharacterId = aProfile.EquippedCharacter,
			EffectType = "HitImpact",
			Origin = vRoot.Position,
			Direction = if finalVel.Magnitude > 0.1 then finalVel.Unit else Vector3.new(0, 1, 0),
			Scale = math.clamp(finalVel.Magnitude / 65, 0.75, 2.5),
		})

		local feedback: Types.HitFeedbackPayload = {
			AttackerUserId = attacker.UserId,
			TargetName = victim.Name,
			TargetUserId = victim.UserId,
			TargetModel = victim.Character,
			Position = vRoot.Position,
			Damage = math.floor(finalDamage + 0.5),
			NewHP = math.floor(vState.HP + 0.5),
			MaxHP = vState.MaxHP,
			KBMult = kbMult,
			IsHeavy = isHeavy or kbMult >= 1.75,
			IsEmpowered = isEmpowered,
			CharacterId = aProfile.EquippedCharacter,
		}
		Remotes.Get().HitFeedback:FireAllClients(feedback)
	end
end

local function applyKnockbackToDummy(
	attacker: Player,
	dummy: Model,
	velocity: Vector3,
	baseDamage: number,
	isHeavy: boolean,
	isEmpowered: boolean
)
	local hrp = dummy.PrimaryPart
	if not hrp then
		return
	end
	local curHP = tonumber(dummy:GetAttribute("HP")) or Constants.MAX_HP
	local maxHP = tonumber(dummy:GetAttribute("MaxHP")) or Constants.MAX_HP
	local newHP = math.max(Constants.MIN_HP, curHP - baseDamage)
	local kbMult = Constants.ComputeKnockbackMult(newHP, maxHP)
	local scaledVel = velocity * kbMult

	dummy:SetAttribute("HP", newHP)
	dummy:SetAttribute("LastDamagedTime", os.clock())
	dummy:SetAttribute("LastAttackerUserId", attacker.UserId)
	dummy:SetAttribute("LastHitTime", os.clock())

	local hum = dummy:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Health = newHP
	end

	hrp.AssemblyLinearVelocity = Vector3.new(scaledVel.X, math.max(scaledVel.Y, 14), scaledVel.Z)

	local aProfile = playerDataService.GetProfile(attacker)
	broadcastVFX({
		CharacterId = aProfile.EquippedCharacter,
		EffectType = "HitImpact",
		Origin = hrp.Position,
		Direction = if scaledVel.Magnitude > 0.1 then scaledVel.Unit else Vector3.new(0, 1, 0),
		Scale = math.clamp(scaledVel.Magnitude / 65, 0.75, 2.5),
	})

	local slot = tonumber(dummy:GetAttribute("DummySlot")) or 1
	local displayName = dummy:GetAttribute("DisplayName")
	local feedback: Types.HitFeedbackPayload = {
		AttackerUserId = attacker.UserId,
		TargetName = if type(displayName) == "string" then displayName else ("Sumo Dummy #" .. tostring(slot)),
		TargetModel = dummy,
		Position = hrp.Position,
		Damage = math.floor(baseDamage + 0.5),
		NewHP = math.floor(newHP + 0.5),
		MaxHP = maxHP,
		KBMult = kbMult,
		IsHeavy = isHeavy or kbMult >= 1.75,
		IsEmpowered = isEmpowered,
		CharacterId = aProfile.EquippedCharacter,
	}
	Remotes.Get().HitFeedback:FireAllClients(feedback)
end

-- Helper to find enemy targets (Players + Dummies) inside a sphere
local function getTargetsInSphere(attacker: Player, center: Vector3, radius: number): ({ Player }, { Model })
	local hitPlayers: { Player } = {}
	local hitDummies: { Model } = {}

	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= attacker then
			local root = getCharacterRoot(other.Character)
			if root and (root.Position - center).Magnitude <= radius then
				table.insert(hitPlayers, other)
			end
		end
	end

	if dummyService then
		for _, dummy in ipairs(dummyService.GetDummies()) do
			local root = dummy.PrimaryPart
			if root and (root.Position - center).Magnitude <= radius then
				table.insert(hitDummies, dummy)
			end
		end
	end

	return hitPlayers, hitDummies
end

local function handleBasicSkill(player: Player, def: Types.CharacterDefinition, st: PlayerCombatState, aimDir: Vector3)
	local root = getCharacterRoot(player.Character)
	local now = os.clock()
	if not root or now < st.M1CooldownUntil then
		return
	end

	if (now - st.LastM1Time) > Constants.M1_COMBO_RESET_TIME then
		st.ComboStep = 0
	end
	st.ComboStep = (st.ComboStep % 4) + 1
	st.LastM1Time = now
	local step = st.ComboStep
	local isFinisher = (step == 4)
	st.M1CooldownUntil = now + (if isFinisher then 0.42 else 0.18)

	local cfg = def.Skills.Basic
	local flatDir = Vector3.new(aimDir.X, 0, aimDir.Z)
	if flatDir.Magnitude < 0.01 then
		local lv = root.CFrame.LookVector
		flatDir = Vector3.new(lv.X, 0, lv.Z)
	end
	if flatDir.Magnitude < 0.01 then
		flatDir = Vector3.new(0, 0, -1)
	end
	flatDir = flatDir.Unit

	local origin = root.Position + flatDir * 1.6
	local flatOrigin = Vector3.new(root.Position.X, 0, root.Position.Z) + flatDir * 0.8
	local reach = if isFinisher then cfg.Range else math.min(cfg.Range, 14.5)
	local hitRad = cfg.HitRadius + (if isFinisher then 4.5 else 4.0)

	-- Close-range horizontal melee sweep (immune to 3rd-person downward camera tilt!)
	local bestDist = reach + 10
	local bestPlayer: Player? = nil
	local bestDummy: Model? = nil
	local hitPos = origin + flatDir * (if isFinisher then 9 else 6)

	local function checkCandidate(tPos: Vector3): (boolean, number)
		if math.abs(tPos.Y - root.Position.Y) > 9.5 then
			return false, 999
		end
		local rawFlat = Vector3.new(tPos.X - root.Position.X, 0, tPos.Z - root.Position.Z)
		local rawDist = rawFlat.Magnitude
		local flatTo = Vector3.new(tPos.X, 0, tPos.Z) - flatOrigin
		local proj = flatTo:Dot(flatDir)
		local perp = (flatTo - flatDir * math.max(0, proj)).Magnitude

		-- Generous close-quarters melee zone OR forward weapon sweep
		if (rawDist <= 9.5 and proj >= -3.0) or (proj >= -1.5 and proj <= reach and perp <= hitRad) then
			return true, math.max(0, proj)
		end
		return false, 999
	end

	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local oRoot = getCharacterRoot(other.Character)
			if oRoot then
				local okHit, score = checkCandidate(oRoot.Position)
				if okHit and score < bestDist then
					bestDist = score
					bestPlayer = other
					bestDummy = nil
					hitPos = oRoot.Position
				end
			end
		end
	end

	if dummyService then
		for _, dummy in ipairs(dummyService.GetDummies()) do
			local dRoot = dummy.PrimaryPart
			if dRoot then
				local okHit, score = checkCandidate(dRoot.Position)
				if okHit and score < bestDist then
					bestDist = score
					bestDummy = dummy
					bestPlayer = nil
					hitPos = dRoot.Position
				end
			end
		end
	end

	local kbMult = if isFinisher then 1.55 else 0.72
	local upMult = if isFinisher then 1.45 else 0.75
	local ultGain = if isFinisher then (Constants.ULT_GAIN_BASIC + 4) else Constants.ULT_GAIN_BASIC
	local kb = flatDir * (cfg.Knockback * kbMult) + Vector3.new(0, cfg.UpKnockback * upMult, 0)

	local dmg = if isFinisher then Constants.DAMAGE_M1_FINISHER else Constants.DAMAGE_M1_LIGHT
	if bestPlayer then
		applyKnockbackToPlayer(player, bestPlayer, kb, if isFinisher then 0.28 else 0.14, dmg, isFinisher, false)
		st.UltCharge = math.clamp(st.UltCharge + ultGain, 0, Constants.ULT_MAX)
	elseif bestDummy then
		applyKnockbackToDummy(player, bestDummy, kb, dmg, isFinisher, false)
		st.UltCharge = math.clamp(st.UltCharge + ultGain, 0, Constants.ULT_MAX)
	end

	broadcastVFX({
		CharacterId = def.Id,
		EffectType = "Basic",
		Origin = origin,
		Direction = flatDir,
		TargetPosition = hitPos,
		ComboStep = step,
		UserId = player.UserId,
	})
	CombatService.SyncCombatState(player)
end

local function handlePunchSkill(player: Player, def: Types.CharacterDefinition, st: PlayerCombatState, payload: { [string]: any })
	local root = getCharacterRoot(player.Character)
	if not root then
		return
	end
	local now = os.clock()
	local phase = payload.Phase
	local cfg = def.Skills.Punch

	if phase == "Start" then
		if now < st.Cooldowns.Punch then
			return
		end
		st.Cooldowns.Punch = now + cfg.Cooldown
		st.PunchActiveUntil = now + cfg.DashTime + 0.18
		table.clear(st.PunchHitsDone)

		local isEmpowered = st.EmpoweredUntil > now
		st.PunchEmpowered = isEmpowered
		if isEmpowered then
			st.EmpoweredUntil = 0
			if player.Character and weaponService then
				weaponService.SetEmpoweredVisual(player.Character, def.Id, false)
			end
		end

		local dir = if typeof(payload.Direction) == "Vector3" then (payload.Direction :: Vector3).Unit else root.CFrame.LookVector
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "PunchStart",
			Origin = root.Position,
			Direction = dir,
			Scale = if isEmpowered then 1.45 else 1.0,
			UserId = player.UserId,
		})
		CombatService.SyncCombatState(player)
	elseif phase == "HitCheck" then
		if now > st.PunchActiveUntil then
			return
		end
		local chargeAlpha = math.clamp(tonumber(payload.ChargeAlpha) or 0.5, 0, 1)
		local dir = if typeof(payload.Direction) == "Vector3" then (payload.Direction :: Vector3).Unit else root.CFrame.LookVector
		local flatDir = Vector3.new(dir.X, 0, dir.Z)
		if flatDir.Magnitude < 0.01 then
			flatDir = root.CFrame.LookVector
		end
		flatDir = flatDir.Unit

		local powerMult = (0.55 + 0.45 * chargeAlpha) * (if st.PunchEmpowered then 1.38 else 1.0)
		local punchDmg = (Constants.DAMAGE_PUNCH_MIN + (Constants.DAMAGE_PUNCH_MAX - Constants.DAMAGE_PUNCH_MIN) * chargeAlpha)
			* (if st.PunchEmpowered then 1.3 else 1.0)
		local checkOrigin = root.Position
		if typeof(payload.ImpactPosition) == "Vector3" and ((payload.ImpactPosition :: Vector3) - root.Position).Magnitude <= 14 then
			checkOrigin = payload.ImpactPosition :: Vector3
		end
		local checkCenter = checkOrigin + dir * 2.6
		local hitPlayers, hitDummies = getTargetsInSphere(player, checkCenter, cfg.HitboxRadius)
		local hitAny = false
		local impactPos: Vector3? = nil

		for _, victim in ipairs(hitPlayers) do
			if not st.PunchHitsDone[victim.UserId] then
				st.PunchHitsDone[victim.UserId] = true
				hitAny = true
				if not impactPos then
					local vr = getCharacterRoot(victim.Character)
					impactPos = if vr then vr.Position else checkCenter
				end
				local kb = flatDir * (cfg.Knockback * powerMult) + Vector3.new(0, cfg.UpKnockback * powerMult, 0)
				applyKnockbackToPlayer(player, victim, kb, 0.35, punchDmg, true, st.PunchEmpowered)
				st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_PUNCH, 0, Constants.ULT_MAX)
			end
		end

		for _, dummy in ipairs(hitDummies) do
			local slot = tonumber(dummy:GetAttribute("DummySlot")) or 0
			local key = -100 - slot
			if not st.PunchHitsDone[key] then
				st.PunchHitsDone[key] = true
				hitAny = true
				if not impactPos then
					local dr = getCharacterRoot(dummy)
					impactPos = if dr then dr.Position else checkCenter
				end
				local kb = flatDir * (cfg.Knockback * powerMult) + Vector3.new(0, cfg.UpKnockback * powerMult, 0)
				applyKnockbackToDummy(player, dummy, kb, punchDmg, true, st.PunchEmpowered)
				st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_PUNCH, 0, Constants.ULT_MAX)
			end
		end

		if hitAny then
			st.PunchActiveUntil = 0
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "PunchImpact",
				Origin = impactPos or checkCenter,
				Direction = flatDir,
				Scale = if st.PunchEmpowered then 1.45 else 1.15,
				UserId = player.UserId,
			})
		end
		CombatService.SyncCombatState(player)
	end
end

local function handleSlamSkill(player: Player, def: Types.CharacterDefinition, st: PlayerCombatState, payload: { [string]: any })
	local root = getCharacterRoot(player.Character)
	if not root then
		return
	end
	local now = os.clock()
	local phase = payload.Phase
	local cfg = def.Skills.Slam

	if phase == "Launch" then
		if now < st.Cooldowns.Slam then
			return
		end
		st.Cooldowns.Slam = now + cfg.Cooldown
		local dir = if typeof(payload.Direction) == "Vector3" then (payload.Direction :: Vector3).Unit else root.CFrame.LookVector
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "SlamLaunch",
			Origin = root.Position,
			Direction = dir,
			UserId = player.UserId,
		})
		CombatService.SyncCombatState(player)
	elseif phase == "Impact" then
		local impactPos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else root.Position
		if (impactPos - root.Position).Magnitude > 22 then
			impactPos = root.Position
		end

		local hitPlayers, hitDummies = getTargetsInSphere(player, impactPos, cfg.SlamRadius)
		for _, victim in ipairs(hitPlayers) do
			local vRoot = getCharacterRoot(victim.Character)
			if vRoot then
				local outDir = Vector3.new(vRoot.Position.X - impactPos.X, 0, vRoot.Position.Z - impactPos.Z)
				if outDir.Magnitude < 0.1 then
					outDir = Vector3.new(1, 0, 0)
				end
				outDir = outDir.Unit
				local kb = outDir * cfg.Knockback + Vector3.new(0, cfg.UpKnockback, 0)
				applyKnockbackToPlayer(player, victim, kb, 0.3, Constants.DAMAGE_SLAM, true, false)
				st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)
			end
		end

		for _, dummy in ipairs(hitDummies) do
			local dRoot = dummy.PrimaryPart
			if dRoot then
				local outDir = Vector3.new(dRoot.Position.X - impactPos.X, 0, dRoot.Position.Z - impactPos.Z)
				if outDir.Magnitude < 0.1 then
					outDir = Vector3.new(1, 0, 0)
				end
				outDir = outDir.Unit
				local kb = outDir * cfg.Knockback + Vector3.new(0, cfg.UpKnockback, 0)
				applyKnockbackToDummy(player, dummy, kb, Constants.DAMAGE_SLAM, true, false)
				st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)
			end
		end

		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "SlamImpact",
			Origin = impactPos,
			Scale = cfg.SlamRadius / 18,
			UserId = player.UserId,
		})
		CombatService.SyncCombatState(player)
	end
end

local function handleGuardSkill(player: Player, def: Types.CharacterDefinition, st: PlayerCombatState)
	local root = getCharacterRoot(player.Character)
	if not root then
		return
	end
	local now = os.clock()
	local cfg = def.Skills.Guard
	if now < st.Cooldowns.Guard then
		return
	end

	st.Cooldowns.Guard = now + cfg.Cooldown
	st.IsGuarding = true
	st.GuardUntil = now + cfg.Duration
	st.GuardAbsorbed = 0

	broadcastVFX({
		CharacterId = def.Id,
		EffectType = "GuardStart",
		Origin = root.Position,
		Scale = cfg.Duration,
		Duration = cfg.Duration,
		UserId = player.UserId,
	})
	CombatService.SyncCombatState(player)
end

local function handleUltimateSkill(player: Player, def: Types.CharacterDefinition, st: PlayerCombatState, payload: { [string]: any })
	local root = getCharacterRoot(player.Character)
	if not root then
		return
	end
	local now = os.clock()
	local phase = payload.Phase
	local cfg = def.Skills.Ultimate

	if phase == "Start" then
		if st.UltCharge < Constants.ULT_MAX or st.InUltimate then
			return
		end
		st.UltCharge = 0
		st.InUltimate = true
		st.UltEndTime = now + cfg.AirDuration + 1.2
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "UltStart",
			Origin = root.Position,
			UserId = player.UserId,
		})
		CombatService.SyncCombatState(player)
	elseif phase == "Impact" then
		if not st.InUltimate then
			return
		end
		st.InUltimate = false
		local impactPos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else root.Position
		-- Clamp impact within reasonable arena envelope
		local center = Constants.ARENA_CENTER
		local flatOffset = Vector3.new(impactPos.X - center.X, 0, impactPos.Z - center.Z)
		if flatOffset.Magnitude > Constants.ARENA_RADIUS + 42 then
			flatOffset = flatOffset.Unit * (Constants.ARENA_RADIUS + 42)
			impactPos = Vector3.new(center.X + flatOffset.X, impactPos.Y, center.Z + flatOffset.Z)
		end

		local hitPlayers, hitDummies = getTargetsInSphere(player, impactPos, cfg.Radius)
		for _, victim in ipairs(hitPlayers) do
			local vRoot = getCharacterRoot(victim.Character)
			if vRoot then
				local outDir = Vector3.new(vRoot.Position.X - impactPos.X, 0, vRoot.Position.Z - impactPos.Z)
				if outDir.Magnitude < 0.1 then
					outDir = Vector3.new(1, 0, 0)
				end
				outDir = outDir.Unit
				local kb = outDir * cfg.Knockback + Vector3.new(0, cfg.UpKnockback, 0)
				applyKnockbackToPlayer(player, victim, kb, 0.5, Constants.DAMAGE_ULT, true, true)
			end
		end

		for _, dummy in ipairs(hitDummies) do
			local dRoot = dummy.PrimaryPart
			if dRoot then
				local outDir = Vector3.new(dRoot.Position.X - impactPos.X, 0, dRoot.Position.Z - impactPos.Z)
				if outDir.Magnitude < 0.1 then
					outDir = Vector3.new(1, 0, 0)
				end
				outDir = outDir.Unit
				local kb = outDir * cfg.Knockback + Vector3.new(0, cfg.UpKnockback, 0)
				applyKnockbackToDummy(player, dummy, kb, Constants.DAMAGE_ULT, true, true)
			end
		end

		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "UltImpact",
			Origin = impactPos,
			Scale = cfg.Radius / 24,
			UserId = player.UserId,
		})
		CombatService.SyncCombatState(player)
	end
end

function CombatService.Init(pDataService: any, wService: any, dService: any)
	playerDataService = pDataService
	weaponService = wService
	dummyService = dService

	local remotes = Remotes.Get()

	remotes.UseSkill.OnServerEvent:Connect(function(player: Player, slot: string, payload: any)
		if type(slot) ~= "string" then
			return
		end
		if type(payload) ~= "table" then
			payload = {}
		end

		playerDataService.LogOnboardingStep(player, 2, "FirstSkillUsed")
		local profile = playerDataService.GetProfile(player)
		local def = CharacterConfig.Get(profile.EquippedCharacter)
		local st = getOrCreateState(player)

		if slot == "Basic" then
			local aimDir = if typeof(payload.Direction) == "Vector3" then payload.Direction else Vector3.new(0, 0, -1)
			handleBasicSkill(player, def, st, aimDir)
		elseif slot == "Punch" then
			handlePunchSkill(player, def, st, payload)
		elseif slot == "Slam" then
			handleSlamSkill(player, def, st, payload)
		elseif slot == "Guard" then
			handleGuardSkill(player, def, st)
		elseif slot == "Ultimate" then
			handleUltimateSkill(player, def, st, payload)
		end
	end)

	remotes.TechEvent.OnServerEvent:Connect(function(player: Player, techType: string, spotName: any, duration: any)
		if type(techType) ~= "string" then
			return
		end
		local st = getOrCreateState(player)
		local now = os.clock()

		if techType == "OpenedShop" then
			playerDataService.LogOnboardingStep(player, 5, "OpenedShop")
			return
		end

		local root = getCharacterRoot(player.Character)
		local profile = playerDataService.GetProfile(player)

		if techType == "Bounce" or techType == "JumpCancel" then
			playerDataService.LogOnboardingStep(player, 3, "FirstBounceOrStall")
			if now - st.LastBounceTime >= 0.25 and root then
				st.LastBounceTime = now
				broadcastVFX({
					CharacterId = profile.EquippedCharacter,
					EffectType = techType,
					Origin = root.Position,
					UserId = player.UserId,
				})
			end
		elseif techType == "Stall" then
			playerDataService.LogOnboardingStep(player, 3, "FirstBounceOrStall")
			local stallDur = tonumber(duration) or 0
			if stallDur > 0 then
				playerDataService.RecordStall(player, stallDur)
			end
			if now - st.LastStallRewardTime >= Constants.STALL_REWARD_INTERVAL then
				st.LastStallRewardTime = now
				playerDataService.AddCoins(player, Constants.COINS_STALL_BONUS)
				if root then
					broadcastVFX({
						CharacterId = profile.EquippedCharacter,
						EffectType = "Stall",
						Origin = root.Position,
						SpotName = if type(spotName) == "string" then spotName else "Cliff",
						UserId = player.UserId,
					})
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		playerStates[player.UserId] = nil
	end)

	-- Periodic recharge, guard expiry, empower expiry, and passive ult tick
	local syncAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		syncAccum += dt
		local shouldSync = syncAccum >= 0.35
		if shouldSync then
			syncAccum = 0
		end

		for _, player in ipairs(Players:GetPlayers()) do
			local st = playerStates[player.UserId]
			if not st then
				continue
			end

			local profile = playerDataService.GetProfile(player)
			local def = CharacterConfig.Get(profile.EquippedCharacter)

			-- Basic charge regeneration
			if st.BasicCharges < def.Skills.Basic.MaxCharges then
				st.BasicRechargeProgress += dt
				if st.BasicRechargeProgress >= def.Skills.Basic.RechargeTime then
					st.BasicRechargeProgress -= def.Skills.Basic.RechargeTime
					st.BasicCharges += 1
				end
			else
				st.BasicRechargeProgress = 0
			end

			-- Passive Ultimate Charge
			if not st.InUltimate and st.UltCharge < Constants.ULT_MAX then
				st.UltCharge = math.min(Constants.ULT_MAX, st.UltCharge + Constants.ULT_PASSIVE_PER_SEC * dt)
			end

			-- Guard expiry
			if st.IsGuarding and now >= st.GuardUntil then
				st.IsGuarding = false
				CombatService.SyncCombatState(player)
			end

			-- Empowered expiry
			if st.EmpoweredUntil > 0 and now >= st.EmpoweredUntil then
				st.EmpoweredUntil = 0
				if player.Character and weaponService then
					weaponService.SetEmpoweredVisual(player.Character, profile.EquippedCharacter, false)
				end
			end

			-- Out-of-combat HP regeneration
			if st.HP < st.MaxHP and (now - st.LastDamagedTime) >= Constants.HP_REGEN_DELAY then
				st.HP = math.min(st.MaxHP, st.HP + Constants.HP_REGEN_PER_SEC * dt)
				if player.Character then
					player.Character:SetAttribute("HP", st.HP)
					local hum = player.Character:FindFirstChildOfClass("Humanoid")
					if hum then
						hum.Health = st.HP
					end
				end
			end

			-- Ultimate safety timeout
			if st.InUltimate and now >= st.UltEndTime then
				st.InUltimate = false
			end

			if shouldSync then
				CombatService.SyncCombatState(player)
			end
		end
	end)
end

return CombatService
