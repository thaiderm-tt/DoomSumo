--!strict
-- Authoritative Server-Side Canon Combat Engine for Anime Doom Sumo (All 35 Fighters)
-- Every Q / E / F / R skill executes strictly according to its canon CastType (NO forced Doomfist basekit!).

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
	Cooldowns: { [string]: number },
	IsGuarding: boolean,
	GuardUntil: number,
	GuardAbsorbed: number,
	GuardReduction: number,
	InfinityUntil: number,
	EmpoweredUntil: number,
	InUltimate: boolean,
	UltEndTime: number,
	UltAimDir: Vector3,
	BlitzHitsDone: { [number]: boolean },
	BlitzActiveUntil: number,
	BlitzEmpowered: boolean,
	LastAttackerId: number?,
	LastAttackerName: string?,
	LastAttackTime: number,
	LastStallRewardTime: number,
	LastBounceTime: number,
	SpawnShield: boolean,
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
		GuardReduction = 0.78,
		InfinityUntil = 0,
		EmpoweredUntil = 0,
		InUltimate = false,
		UltEndTime = 0,
		UltAimDir = Vector3.new(0, 0, -1),
		BlitzHitsDone = {},
		BlitzActiveUntil = 0,
		BlitzEmpowered = false,
		LastAttackerId = nil,
		LastAttackerName = nil,
		LastAttackTime = 0,
		LastStallRewardTime = 0,
		LastBounceTime = 0,
		SpawnShield = false,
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

local function clampFlatDir(dir: Vector3?, fallbackRoot: BasePart?): Vector3
	local d = dir or Vector3.new(0, 0, -1)
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.05 and fallbackRoot then
		local lv = fallbackRoot.CFrame.LookVector
		flat = Vector3.new(lv.X, 0, lv.Z)
	end
	if flat.Magnitude < 0.05 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

local function clampToArenaEnvelope(pos: Vector3): Vector3
	local center = Constants.ARENA_CENTER
	local flatOff = Vector3.new(pos.X - center.X, 0, pos.Z - center.Z)
	local maxR = Constants.ARENA_RADIUS + 34
	if flatOff.Magnitude > maxR then
		flatOff = flatOff.Unit * maxR
		return Vector3.new(center.X + flatOff.X, pos.Y, center.Z + flatOff.Z)
	end
	return pos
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
	st.InfinityUntil = 0
	st.EmpoweredUntil = 0
	st.InUltimate = false
	st.UltEndTime = 0
	st.BlitzActiveUntil = 0
	st.BlitzEmpowered = false
	st.LastAttackerId = nil
	st.LastAttackerName = nil
	st.LastAttackTime = 0

	if player.Character then
		player.Character:SetAttribute("HP", st.HP)
		player.Character:SetAttribute("MaxHP", st.MaxHP)
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.MaxHealth = st.MaxHP
			hum.Health = st.HP
		end
		if weaponService then
			local profile = playerDataService.GetProfile(player)
			weaponService.SetEmpoweredVisual(player.Character, profile.EquippedCharacter, false)
		end
	end
	CombatService.SyncCombatState(player)
end

function CombatService.HasSpawnShield(player: Player): boolean
	local st = playerStates[player.UserId]
	return st ~= nil and st.SpawnShield == true
end

function CombatService.GrantSpawnShield(player: Player)
	local st = getOrCreateState(player)
	st.SpawnShield = true
	local char = player.Character
	if not char then
		return
	end
	char:SetAttribute("HasSpawnShield", true)
	local oldFF = char:FindFirstChild("SpawnShieldFF")
	if oldFF then
		oldFF:Destroy()
	end
	local ff = Instance.new("ForceField")
	ff.Name = "SpawnShieldFF"
	ff.Visible = false
	ff.Parent = char

	local hrp = getCharacterRoot(char)
	if hrp then
		local oldBubble = char:FindFirstChild("SpawnShieldBubble")
		if oldBubble then
			oldBubble:Destroy()
		end
		local bubble = Instance.new("Part")
		bubble.Name = "SpawnShieldBubble"
		bubble.Shape = Enum.PartType.Ball
		bubble.Size = Vector3.new(8.2, 8.2, 8.2)
		bubble.Color = Color3.fromRGB(95, 225, 255)
		bubble.Material = Enum.Material.ForceField
		bubble.Transparency = 0.25
		bubble.CanCollide = false
		bubble.CanQuery = false
		bubble.CanTouch = false
		bubble.Massless = true
		bubble.Anchored = false
		bubble.CastShadow = false
		bubble.CFrame = hrp.CFrame
		bubble.Parent = char

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hrp
		weld.Part1 = bubble
		weld.Parent = bubble
	end
end

function CombatService.BreakSpawnShield(player: Player)
	local st = playerStates[player.UserId]
	if st then
		if not st.SpawnShield then
			return
		end
		st.SpawnShield = false
	end
	local char = player.Character
	if char then
		char:SetAttribute("HasSpawnShield", false)
		local ff = char:FindFirstChild("SpawnShieldFF")
		if ff then
			ff:Destroy()
		end
		local bubble = char:FindFirstChild("SpawnShieldBubble")
		if bubble then
			bubble:Destroy()
		end
	end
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

local applyKnockbackToPlayer: (Player, Player, Vector3, number, number, boolean, boolean) -> ()
local applyKnockbackToDummy: (Player, Model, Vector3, number, boolean, boolean) -> ()
local fireRadialPulse: (Player, Types.CharacterDefinition, Vector3, number, number, number, number, string, string?, string?) -> ()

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

local function getTargetsInLine(attacker: Player, origin: Vector3, dir: Vector3, length: number, width: number): ({ Player }, { Model })
	local hitPlayers: { Player } = {}
	local hitDummies: { Model } = {}
	local flatDir = clampFlatDir(dir, nil)

	local function isInBeam(targetPos: Vector3): boolean
		if math.abs(targetPos.Y - origin.Y) > 14 then
			return false
		end
		local delta = Vector3.new(targetPos.X - origin.X, 0, targetPos.Z - origin.Z)
		local proj = delta:Dot(flatDir)
		if proj < -2.0 or proj > length then
			return false
		end
		local perp = (delta - flatDir * math.max(0, proj)).Magnitude
		return perp <= width
	end

	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= attacker then
			local root = getCharacterRoot(other.Character)
			if root and isInBeam(root.Position) then
				table.insert(hitPlayers, other)
			end
		end
	end

	if dummyService then
		for _, dummy in ipairs(dummyService.GetDummies()) do
			local root = dummy.PrimaryPart
			if root and isInBeam(root.Position) then
				table.insert(hitDummies, dummy)
			end
		end
	end

	return hitPlayers, hitDummies
end

local function findNearestTargetToRay(attacker: Player, origin: Vector3, dir: Vector3, range: number, maxPerp: number): (Player?, Model?, Vector3?)
	local flatDir = clampFlatDir(dir, nil)
	local bestScore = math.huge
	local bestP: Player? = nil
	local bestD: Model? = nil
	local bestPos: Vector3? = nil

	local function check(tPos: Vector3): number?
		if math.abs(tPos.Y - origin.Y) > 22 then
			return nil
		end
		local delta = Vector3.new(tPos.X - origin.X, 0, tPos.Z - origin.Z)
		local proj = delta:Dot(flatDir)
		if proj < 1.5 or proj > range then
			return nil
		end
		local perp = (delta - flatDir * proj).Magnitude
		if perp <= maxPerp then
			return proj + perp * 2.5
		end
		return nil
	end

	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= attacker then
			local r = getCharacterRoot(other.Character)
			if r then
				local sc = check(r.Position)
				if sc and sc < bestScore then
					bestScore = sc
					bestP = other
					bestD = nil
					bestPos = r.Position
				end
			end
		end
	end

	if dummyService then
		for _, dummy in ipairs(dummyService.GetDummies()) do
			local r = dummy.PrimaryPart
			if r then
				local sc = check(r.Position)
				if sc and sc < bestScore then
					bestScore = sc
					bestD = dummy
					bestP = nil
					bestPos = r.Position
				end
			end
		end
	end

	return bestP, bestD, bestPos
end

applyKnockbackToPlayer = function(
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
	if vState.InUltimate or vState.SpawnShield then
		return
	end
	if victim.Character and victim.Character:GetAttribute("HasSpawnShield") == true then
		return
	end

	local finalVel = velocity
	local finalDamage = math.clamp(math.floor(baseDamage * Constants.SKILL_DAMAGE_SCALE + 0.5), 1, 56)
	local now = os.clock()

	if vState.IsGuarding and now <= vState.GuardUntil then
		local vProfile = playerDataService.GetProfile(victim)
		local mult = 1 - vState.GuardReduction
		finalVel = velocity * mult
		finalDamage = math.max(1, math.floor(baseDamage * mult + 0.5))
		vState.GuardAbsorbed += velocity.Magnitude * vState.GuardReduction

		local vRoot = getCharacterRoot(victim.Character)
		if vRoot then
			broadcastVFX({
				CharacterId = vProfile.EquippedCharacter,
				EffectType = "GuardBlock",
				Origin = vRoot.Position,
				UserId = victim.UserId,
			})
		end
	end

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

applyKnockbackToDummy = function(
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

fireRadialPulse = function(
	player: Player,
	def: Types.CharacterDefinition,
	center: Vector3,
	radius: number,
	dmg: number,
	kbForce: number,
	upKB: number,
	effectType: string,
	vfxTag: string?,
	modelTag: string?
)
	local hitPlayers, hitDummies = getTargetsInSphere(player, center, radius)
	for _, victim in ipairs(hitPlayers) do
		local vRoot = getCharacterRoot(victim.Character)
		if vRoot then
			local outDir = Vector3.new(vRoot.Position.X - center.X, 0, vRoot.Position.Z - center.Z)
			outDir = if outDir.Magnitude < 0.1 then Vector3.new(1, 0, 0) else outDir.Unit
			applyKnockbackToPlayer(player, victim, outDir * kbForce + Vector3.new(0, upKB, 0), 0.32, dmg, true, true)
		end
	end
	for _, dummy in ipairs(hitDummies) do
		local dRoot = dummy.PrimaryPart
		if dRoot then
			local outDir = Vector3.new(dRoot.Position.X - center.X, 0, dRoot.Position.Z - center.Z)
			outDir = if outDir.Magnitude < 0.1 then Vector3.new(1, 0, 0) else outDir.Unit
			applyKnockbackToDummy(player, dummy, outDir * kbForce + Vector3.new(0, upKB, 0), dmg, true, true)
		end
	end

	broadcastVFX({
		CharacterId = def.Id,
		EffectType = effectType,
		VfxTag = vfxTag,
		ModelTag = modelTag,
		Origin = center,
		Scale = radius / 16,
		UserId = player.UserId,
	})
end

-- =========================================================================
-- SKILL 1: M1 BASIC 4-HIT COMBO
-- =========================================================================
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
	local cfg = def.Skills.Basic
	local style = cfg.Style or "HeavyPunch"
	local clientCd = if isFinisher then cfg.FinisherCooldown else cfg.SwingCooldown
	st.M1CooldownUntil = now + math.max(0.12, clientCd - 0.05)

	local flatDir = clampFlatDir(aimDir, root)
	local origin = root.Position + flatDir * 1.6
	local flatOrigin = Vector3.new(root.Position.X, 0, root.Position.Z) + flatDir * 0.8

	local extraReach = if (style == "BladeCrescent" or style == "CardFan" or style == "LightningSnap" or style == "GiantCleave") then 2.5 else 0
	local reach = (if isFinisher then cfg.Range else math.min(cfg.Range, 15)) + extraReach
	local cleaveMult = if (style == "TripleSlash" or style == "DualSpin" or style == "GiantCleave") then 1.18 else 1.0
	local hitRad = (cfg.HitRadius * cleaveMult) + (if isFinisher then 4.5 else 4.0)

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

	local kbScale = if (style == "TitanSmash" or style == "GiantCleave") then 1.15 else 1.0
	local kbMult = (if isFinisher then 1.55 else 0.72) * kbScale
	local upMult = if isFinisher then 1.45 else 0.75
	local ultGain = if isFinisher then (Constants.ULT_GAIN_BASIC + 4) else Constants.ULT_GAIN_BASIC
	local kb = flatDir * (cfg.Knockback * kbMult) + Vector3.new(0, cfg.UpKnockback * upMult, 0)

	local stepDamages = cfg.StepDamages or { 8, 8, 10, 16 }
	local dmg = stepDamages[step] or (if isFinisher then 16 else 8)
	local isCrit = (style == "BlackFlashCrit" and isFinisher)
	if isCrit then
		dmg = math.floor(dmg * 1.35 + 0.5)
	end

	if bestPlayer then
		applyKnockbackToPlayer(player, bestPlayer, kb, if isFinisher then 0.28 else 0.14, dmg, isFinisher or isCrit, isCrit)
		st.UltCharge = math.clamp(st.UltCharge + ultGain, 0, Constants.ULT_MAX)
	elseif bestDummy then
		applyKnockbackToDummy(player, bestDummy, kb, dmg, isFinisher or isCrit, isCrit)
		st.UltCharge = math.clamp(st.UltCharge + ultGain, 0, Constants.ULT_MAX)
	end

	if (style == "CloneBonus" or (isFinisher and (style == "TripleSlash" or style == "DualSpin"))) and (step >= 3) and (bestPlayer or bestDummy) then
		local targetPlayer = bestPlayer
		local targetDummy = bestDummy
		local cloneKB = flatDir * 18 + Vector3.new(0, 14, 0)
		task.delay(0.09, function()
			if not player.Parent then
				return
			end
			local fxPos = hitPos
			if targetPlayer and targetPlayer.Parent and targetPlayer.Character then
				local tRoot = getCharacterRoot(targetPlayer.Character)
				if tRoot then
					fxPos = tRoot.Position
				end
				applyKnockbackToPlayer(player, targetPlayer, cloneKB, 0.12, 4, false, false)
				st.UltCharge = math.clamp(st.UltCharge + 2, 0, Constants.ULT_MAX)
			elseif targetDummy and targetDummy.Parent then
				local dRoot = targetDummy.PrimaryPart
				if dRoot then
					fxPos = dRoot.Position
				end
				applyKnockbackToDummy(player, targetDummy, cloneKB, 4, false, false)
				st.UltCharge = math.clamp(st.UltCharge + 2, 0, Constants.ULT_MAX)
			end
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "FlankFollowUp",
				VfxTag = cfg.VfxTag,
				Origin = fxPos,
				Direction = flatDir,
				UserId = player.UserId,
			})
		end)
	elseif isCrit and (bestPlayer or bestDummy) then
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "BlackFlashBurst",
			VfxTag = cfg.VfxTag,
			Origin = hitPos,
			Direction = flatDir,
			Scale = 1.2,
			UserId = player.UserId,
		})
	end

	broadcastVFX({
		CharacterId = def.Id,
		EffectType = "Basic",
		VfxTag = cfg.VfxTag,
		Origin = origin,
		Direction = flatDir,
		TargetPosition = hitPos,
		ComboStep = step,
		UserId = player.UserId,
	})
	CombatService.SyncCombatState(player)
end

-- =========================================================================
-- CANON SKILL EXECUTOR (All 17 CastTypes across Q, E, F, R!)
-- =========================================================================
local function resolveSlotConfig(def: Types.CharacterDefinition, slot: string): any
	if slot == "Punch" then
		return def.Skills.Punch
	elseif slot == "Slam" then
		return def.Skills.Slam
	elseif slot == "Guard" then
		return def.Skills.Guard
	elseif slot == "Ultimate" then
		return def.Skills.Ultimate
	end
	return nil
end

local function checkAndConsumeCooldown(st: PlayerCombatState, slot: string, cfg: any, isUlt: boolean): boolean
	local now = os.clock()
	if isUlt then
		if st.UltCharge < Constants.ULT_MAX or st.InUltimate then
			return false
		end
		st.UltCharge = 0
		st.InUltimate = true
		st.UltEndTime = now + (cfg.AirDuration or 2.0) + 0.55
		return true
	else
		local readyAt = st.Cooldowns[slot] or 0
		if now < readyAt then
			return false
		end
		local minFloor = if slot == "Punch" then Constants.MIN_Q_COOLDOWN elseif slot == "Slam" then Constants.MIN_E_COOLDOWN else Constants.MIN_F_COOLDOWN
		local finalCd = math.max(cfg.Cooldown or minFloor, minFloor)
		st.Cooldowns[slot] = now + finalCd
		return true
	end
end

local function applySlotHitToLine(
	player: Player,
	st: PlayerCombatState,
	origin: Vector3,
	dir: Vector3,
	length: number,
	width: number,
	dmg: number,
	kbSpeed: number,
	upKB: number,
	isHeavy: boolean,
	ultGain: number
): boolean
	local flatDir = clampFlatDir(dir, nil)
	local kb = flatDir * kbSpeed + Vector3.new(0, upKB, 0)
	local lPlayers, lDummies = getTargetsInLine(player, origin, flatDir, length, width)
	local hitAny = false
	for _, victim in ipairs(lPlayers) do
		hitAny = true
		applyKnockbackToPlayer(player, victim, kb, 0.35, dmg, isHeavy, true)
		st.UltCharge = math.clamp(st.UltCharge + ultGain, 0, Constants.ULT_MAX)
	end
	for _, dummy in ipairs(lDummies) do
		hitAny = true
		applyKnockbackToDummy(player, dummy, kb, dmg, isHeavy, true)
		st.UltCharge = math.clamp(st.UltCharge + ultGain, 0, Constants.ULT_MAX)
	end
	return hitAny
end

local function executeCanonSkill(
	player: Player,
	def: Types.CharacterDefinition,
	st: PlayerCombatState,
	slot: string,
	payload: { [string]: any }
)
	local root = getCharacterRoot(player.Character)
	if not root then
		return
	end
	local cfg = resolveSlotConfig(def, slot)
	if not cfg then
		return
	end

	local now = os.clock()
	local isUlt = (slot == "Ultimate")
	local castType: string = cfg.CastType or "BlitzDash"
	local style: string = cfg.Style or castType
	local vfxTag: string = cfg.VfxTag or ""
	local modelTag: string? = cfg.ModelTag
	local phase: string = if type(payload.Phase) == "string" then payload.Phase else "Cast"
	local flatDir = clampFlatDir(if typeof(payload.Direction) == "Vector3" then payload.Direction else nil, root)
	local aimPoint = if typeof(payload.AimPoint) == "Vector3"
		then (payload.AimPoint :: Vector3)
		else (root.Position + flatDir * (cfg.Range or 42))
	local range = cfg.Range or 48
	local dmg = cfg.Damage or cfg.MaxDamage or 22
	local kbForce = cfg.Knockback or 92
	local upKB = cfg.UpKnockback or 44

	-- ---------------------------------------------------------------------
	-- 1. BLITZ DASH (Chargeable or Instant Dash-Strike with Stop-on-Hit!)
	-- ---------------------------------------------------------------------
	if castType == "BlitzDash" then
		if phase == "ChargeStart" then
			if now < (st.Cooldowns[slot] or 0) then
				return
			end
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "PunchChargeStart",
				VfxTag = vfxTag,
				Origin = root.Position,
				UserId = player.UserId,
			})
			return
		elseif phase == "Start" or phase == "Cast" then
			if isUlt and style == "LightningDragon" then
				if not checkAndConsumeCooldown(st, slot, cfg, true) then
					return
				end
				st.UltAimDir = flatDir
				broadcastVFX({
					CharacterId = def.Id,
					EffectType = "UltDragonCharge",
					VfxTag = vfxTag,
					Origin = root.Position,
					Direction = flatDir,
					UserId = player.UserId,
				})
				for hop = 0, 3 do
					task.delay(0.28 + hop * 0.22, function()
						if not player.Parent then
							return
						end
						local pRoot = getCharacterRoot(player.Character)
						local curPos = if pRoot then pRoot.Position else root.Position
						local aimDir = st.UltAimDir
						local sideVec = Vector3.new(-aimDir.Z, 0, aimDir.X)
						local zigSign = if (hop % 2 == 0) then 1 else -1
						local segStart = curPos + aimDir * (hop * 12) + sideVec * (zigSign * 4)
						local segEnd = segStart + aimDir * 24 - sideVec * (zigSign * 8)
						applySlotHitToLine(player, st, segStart, segEnd - segStart, 28, 9.0, 10, 56, 26, true, 0)
						broadcastVFX({
							CharacterId = def.Id,
							EffectType = "UltDragonBlitz",
							VfxTag = vfxTag,
							Origin = segStart,
							TargetPosition = segEnd,
							Direction = aimDir,
							UserId = player.UserId,
						})
					end)
				end
				task.delay(1.28, function()
					st.InUltimate = false
					if not player.Parent then
						return
					end
					local pRoot = getCharacterRoot(player.Character)
					local basePos = if pRoot then pRoot.Position else root.Position
					local finPos = clampToArenaEnvelope(basePos + st.UltAimDir * 36)
					fireRadialPulse(player, def, finPos, 30, dmg, kbForce, upKB, "UltImpact", vfxTag)
					CombatService.SyncCombatState(player)
				end)
				CombatService.SyncCombatState(player)
				return
			end

			if not checkAndConsumeCooldown(st, slot, cfg, false) then
				return
			end
			st.BlitzActiveUntil = now + (cfg.DashTime or 0.34) + 0.18
			table.clear(st.BlitzHitsDone)
			st.BlitzEmpowered = st.EmpoweredUntil > now
			if st.BlitzEmpowered then
				st.EmpoweredUntil = 0
				if player.Character and weaponService then
					weaponService.SetEmpoweredVisual(player.Character, def.Id, false)
				end
			end
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "PunchStart",
				VfxTag = vfxTag,
				Origin = root.Position,
				Direction = flatDir,
				Scale = if st.BlitzEmpowered then 1.4 else 1.0,
				UserId = player.UserId,
			})
			CombatService.SyncCombatState(player)
			return
		elseif phase == "HitCheck" then
			if now > st.BlitzActiveUntil then
				return
			end
			local alpha = math.clamp(tonumber(payload.ChargeAlpha) or 0.85, 0, 1)
			local minD = cfg.MinDamage or dmg * 0.65
			local maxD = cfg.MaxDamage or dmg
			local pDmg = (minD + (maxD - minD) * alpha) * (if st.BlitzEmpowered then 1.3 else 1.0)
			local pMult = (0.65 + 0.35 * alpha) * (if st.BlitzEmpowered then 1.35 else 1.0)
			if style == "BlackFlashCrit" then
				pMult *= 1.18
				pDmg *= 1.18
			end
			local checkOrigin = root.Position
			if typeof(payload.ImpactPosition) == "Vector3" and ((payload.ImpactPosition :: Vector3) - root.Position).Magnitude <= 14 then
				checkOrigin = payload.ImpactPosition :: Vector3
			end
			local checkCenter = checkOrigin + flatDir * 2.6
			local hitP, hitD = getTargetsInSphere(player, checkCenter, cfg.HitboxRadius or 8.0)
			local hitAny = false
			local impactPos: Vector3? = nil
			local multiListP: { Player } = {}
			local multiListD: { Model } = {}

			for _, victim in ipairs(hitP) do
				if not st.BlitzHitsDone[victim.UserId] then
					st.BlitzHitsDone[victim.UserId] = true
					hitAny = true
					local vr = getCharacterRoot(victim.Character)
					impactPos = impactPos or (if vr then vr.Position else checkCenter)
					if style == "MultiGrind" then
						table.insert(multiListP, victim)
						applyKnockbackToPlayer(player, victim, flatDir * 14 + Vector3.new(0, 6, 0), 0.35, pDmg * 0.30, false, st.BlitzEmpowered)
					else
						local kb = flatDir * (kbForce * pMult) + Vector3.new(0, upKB * pMult, 0)
						applyKnockbackToPlayer(player, victim, kb, 0.35, pDmg, true, st.BlitzEmpowered or style == "BlackFlashCrit")
					end
					st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_PUNCH, 0, Constants.ULT_MAX)
				end
			end
			for _, dummy in ipairs(hitD) do
				local dKey = -100 - (tonumber(dummy:GetAttribute("DummySlot")) or 0)
				if not st.BlitzHitsDone[dKey] then
					st.BlitzHitsDone[dKey] = true
					hitAny = true
					local dr = dummy.PrimaryPart
					impactPos = impactPos or (if dr then dr.Position else checkCenter)
					if style == "MultiGrind" then
						table.insert(multiListD, dummy)
						applyKnockbackToDummy(player, dummy, flatDir * 14 + Vector3.new(0, 6, 0), pDmg * 0.30, false, st.BlitzEmpowered)
					else
						local kb = flatDir * (kbForce * pMult) + Vector3.new(0, upKB * pMult, 0)
						applyKnockbackToDummy(player, dummy, kb, pDmg, true, st.BlitzEmpowered or style == "BlackFlashCrit")
					end
					st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_PUNCH, 0, Constants.ULT_MAX)
				end
			end

			if hitAny then
				st.BlitzActiveUntil = 0
				local bOrig = impactPos or checkCenter
				broadcastVFX({
					CharacterId = def.Id,
					EffectType = "PunchImpact",
					VfxTag = vfxTag,
					Origin = bOrig,
					Direction = flatDir,
					Scale = if st.BlitzEmpowered then 1.4 else 1.15,
					UserId = player.UserId,
				})
				if style == "FireBurst" then
					task.delay(0.18, function()
						if player.Parent then
							fireRadialPulse(player, def, bOrig, 14, 10, 52, 28, "FireBurstExplosion", vfxTag)
						end
					end)
				elseif style == "PiercingWave" then
					applySlotHitToLine(player, st, bOrig, flatDir, 26, 6.2, 12, 74, 24, true, 0)
					broadcastVFX({
						CharacterId = def.Id,
						EffectType = "PiercingWaveFX",
						VfxTag = vfxTag,
						Origin = bOrig,
						Direction = flatDir,
						TargetPosition = bOrig + flatDir * 26,
						UserId = player.UserId,
					})
				elseif style == "MultiGrind" then
					for tIdx = 1, 3 do
						task.delay(0.08 * tIdx, function()
							if not player.Parent then
								return
							end
							local fin = (tIdx == 3)
							local td = pDmg * (if fin then 0.40 else 0.22)
							local tkb = if fin then (flatDir * (kbForce * pMult) + Vector3.new(0, upKB * pMult, 0)) else (flatDir * 8 + Vector3.new(0, 6, 0))
							local fxP = bOrig
							for _, v in ipairs(multiListP) do
								if v.Parent and v.Character then
									local vr = getCharacterRoot(v.Character)
									fxP = if vr then vr.Position else fxP
									applyKnockbackToPlayer(player, v, tkb, 0.25, td, fin, st.BlitzEmpowered)
								end
							end
							for _, d in ipairs(multiListD) do
								if d.Parent then
									fxP = if d.PrimaryPart then d.PrimaryPart.Position else fxP
									applyKnockbackToDummy(player, d, tkb, td, fin, st.BlitzEmpowered)
								end
							end
							broadcastVFX({
								CharacterId = def.Id,
								EffectType = if fin then "GrindBurstFX" else "GrindTickFX",
								VfxTag = vfxTag,
								Origin = fxP,
								Direction = flatDir,
								UserId = player.UserId,
							})
						end)
					end
				elseif style == "LightningBlitz" then
					fireRadialPulse(player, def, bOrig, 13, 9, 55, 22, "LightningShockFX", vfxTag)
				elseif style == "BlackFlashCrit" then
					broadcastVFX({
						CharacterId = def.Id,
						EffectType = "BlackFlashBurst",
						VfxTag = vfxTag,
						Origin = bOrig,
						Direction = flatDir,
						Scale = 1.65,
						UserId = player.UserId,
					})
				end
			end
			CombatService.SyncCombatState(player)
			return
		end
	end

	-- ---------------------------------------------------------------------
	-- 2. ODM WIRE GRAPPLE (Levi & Mikasa — Zip along wires -> Spin Slash!)
	-- ---------------------------------------------------------------------
	if castType == "ODMGrapple" then
		if phase == "Start" then
			if not checkAndConsumeCooldown(st, slot, cfg, false) then
				return
			end
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "ODMGrappleWireFX",
				VfxTag = vfxTag,
				Origin = root.Position,
				TargetPosition = aimPoint,
				Direction = flatDir,
				UserId = player.UserId,
			})
			CombatService.SyncCombatState(player)
			return
		elseif phase == "Impact" then
			local impactPos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else root.Position
			fireRadialPulse(player, def, impactPos, 17, 20, 74, 38, "CrossSlashFX", vfxTag)
			CombatService.SyncCombatState(player)
			return
		end
	end

	-- ---------------------------------------------------------------------
	-- 2B. MELEE FLOW (Tanjiro Kagura Dance & Water Wheel, Sanji, Zenitsu Sixfold, Levi Spin, Gon Scissors, Kenpachi!)
	-- ---------------------------------------------------------------------
	if castType == "MeleeFlow" then
		if phase == "Start" then
			if not checkAndConsumeCooldown(st, slot, cfg, isUlt) then
				return
			end
			table.clear(st.BlitzHitsDone)
			st.BlitzActiveUntil = now + 2.2
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "MeleeFlowStartFX",
				VfxTag = vfxTag,
				ModelTag = modelTag,
				Origin = root.Position,
				Direction = flatDir,
				Duration = (cfg.FlowSteps or 4) * 0.22,
				UserId = player.UserId,
			})
			CombatService.SyncCombatState(player)
			return
		elseif phase == "FlowStep" then
			if now > st.BlitzActiveUntil then
				return
			end
			local stepIdx = math.clamp(tonumber(payload.StepIndex) or 1, 1, 8)
			local totalSteps = math.clamp(tonumber(payload.TotalSteps) or 4, 1, 8)
			local isLast = (stepIdx >= totalSteps)
			local sPos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else root.Position
			if (sPos - root.Position).Magnitude > 28 then
				sPos = root.Position
			end
			local cleaveCenter = sPos + flatDir * 4.5
			local stepDmg = if isLast then (dmg * 0.45) else (dmg * 0.28)
			local stepKB = if isLast then kbForce else 36
			local stepUp = if isLast then upKB else 16
			fireRadialPulse(player, def, cleaveCenter, if isLast then 15 else 13, stepDmg, stepKB, stepUp, "CrossSlashFX", vfxTag, nil)
			st.UltCharge = math.clamp(st.UltCharge + 4, 0, Constants.ULT_MAX)
			CombatService.SyncCombatState(player)
			return
		elseif phase == "Finish" then
			if isUlt then
				st.InUltimate = false
			end
			st.BlitzActiveUntil = 0
			CombatService.SyncCombatState(player)
			return
		end

	-- ---------------------------------------------------------------------
	-- 2C. DRAGON CHARGE (Tanjiro Dragon Sun Halo, Zenitsu Flaming Thunder God, Rengoku Purgatory, Goku Dragon Fist, Ichigo Mugetsu, Levi Cyclone!)
	-- ---------------------------------------------------------------------
	elseif castType == "DragonCharge" then
		if phase == "Start" then
			if not checkAndConsumeCooldown(st, slot, cfg, isUlt) then
				return
			end
			table.clear(st.BlitzHitsDone)
			local dur = math.clamp(tonumber(payload.Duration) or 0.65, 0.25, 1.4)
			st.BlitzActiveUntil = now + dur + 0.25
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "DragonChargeFX",
				VfxTag = vfxTag,
				ModelTag = modelTag,
				Origin = root.Position,
				TargetPosition = root.Position + flatDir * range,
				Direction = flatDir,
				Duration = dur,
				UserId = player.UserId,
			})
			CombatService.SyncCombatState(player)
			return
		elseif phase == "ChargeTick" then
			if now > st.BlitzActiveUntil then
				return
			end
			local tickPos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else root.Position
			if (tickPos - root.Position).Magnitude > 30 then
				tickPos = root.Position
			end
			local tickP, tickD = getTargetsInSphere(player, tickPos + flatDir * 3.0, 12.5)
			local tickDmg = if isUlt then 12 else 9
			local tickKB = flatDir * 52 + Vector3.new(0, 22, 0)
			for _, v in ipairs(tickP) do
				if not st.BlitzHitsDone[v.UserId] then
					st.BlitzHitsDone[v.UserId] = true
					applyKnockbackToPlayer(player, v, tickKB, 0.3, tickDmg, true, true)
					st.UltCharge = math.clamp(st.UltCharge + 6, 0, Constants.ULT_MAX)
				end
			end
			for _, d in ipairs(tickD) do
				local dKey = -100 - (tonumber(d:GetAttribute("DummySlot")) or 0)
				if not st.BlitzHitsDone[dKey] then
					st.BlitzHitsDone[dKey] = true
					applyKnockbackToDummy(player, d, tickKB, tickDmg, true, true)
					st.UltCharge = math.clamp(st.UltCharge + 6, 0, Constants.ULT_MAX)
				end
			end
			return
		elseif phase == "Finish" then
			if isUlt then
				st.InUltimate = false
			end
			st.BlitzActiveUntil = 0
			local finPos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else root.Position
			if (finPos - root.Position).Magnitude > 30 then
				finPos = root.Position
			end
			fireRadialPulse(player, def, finPos + flatDir * 4, if isUlt then 22 else 14, if isUlt then dmg * 0.7 else 12, kbForce, upKB, if isUlt then "UltImpact" else "FireBurstExplosion", vfxTag, nil)
			CombatService.SyncCombatState(player)
			return
		end
	end

	-- Gate cooldowns for all direct cast abilities
	if not checkAndConsumeCooldown(st, slot, cfg, isUlt) then
		return
	end

	-- ---------------------------------------------------------------------
	-- 3. ENERGY BEAM (Kamehameha, Galick Gun, Final Flash, Death Beam, Mugetsu, Hollow Purple, Zero Hand!)
	-- ---------------------------------------------------------------------
	if castType == "EnergyBeam" then
		if isUlt then
			st.UltAimDir = flatDir
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "UltBeamCharge",
				VfxTag = vfxTag,
				ModelTag = modelTag,
				Origin = root.Position,
				Direction = flatDir,
				UserId = player.UserId,
			})
			for tickIdx = 0, 8 do
				task.delay(0.58 + tickIdx * 0.145, function()
					if not player.Parent then
						return
					end
					local pRoot = getCharacterRoot(player.Character)
					if not pRoot then
						return
					end
					local aDir = st.UltAimDir
					local orig = pRoot.Position + aDir * 2.0
					applySlotHitToLine(player, st, orig, aDir, range, 7.8, 5, 72, 16, false, 0)
					broadcastVFX({
						CharacterId = def.Id,
						EffectType = "UltBeamFire",
						VfxTag = vfxTag,
						Origin = orig,
						Direction = aDir,
						TargetPosition = orig + aDir * range,
						UserId = player.UserId,
					})
				end)
			end
			task.delay(1.96, function()
				st.InUltimate = false
				if not player.Parent then
					return
				end
				local pRoot = getCharacterRoot(player.Character)
				if not pRoot then
					return
				end
				local aDir = st.UltAimDir
				local orig = pRoot.Position + aDir * 2.0
				applySlotHitToLine(player, st, orig, aDir, range, 9.6, dmg, kbForce, upKB, true, 0)
				broadcastVFX({
					CharacterId = def.Id,
					EffectType = "UltBeamEnd",
					VfxTag = vfxTag,
					Origin = orig + aDir * (range * 0.58),
					Direction = aDir,
					TargetPosition = orig + aDir * range,
					UserId = player.UserId,
				})
				CombatService.SyncCombatState(player)
			end)
		else
			local bOrigin = root.Position + flatDir * 2.0
			local bWidth = if vfxTag == "DeathBeam" then 3.8 else 6.4
			applySlotHitToLine(player, st, bOrigin, flatDir, range, bWidth, dmg, kbForce, upKB, true, Constants.ULT_GAIN_PUNCH)
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "PiercingWaveFX",
				VfxTag = vfxTag,
				Origin = bOrigin,
				Direction = flatDir,
				TargetPosition = bOrigin + flatDir * range,
				Scale = 1.25,
				UserId = player.UserId,
			})
		end

	-- ---------------------------------------------------------------------
	-- 4. ENERGY ORB (Reversal Red, Big Bang, Eraser Cannon, Supernova, Rasenshuriken, Fireball!)
	-- ---------------------------------------------------------------------
	elseif castType == "EnergyOrb" then
		local lOrig = root.Position + Vector3.new(0, 2, 0) + flatDir * 2.0
		local _, _, lockPos = findNearestTargetToRay(player, lOrig, flatDir, range, 7.5)
		local targetPos = clampToArenaEnvelope(lockPos or aimPoint)
		if (targetPos - lOrig).Magnitude > range then
			targetPos = clampToArenaEnvelope(lOrig + flatDir * range)
		end

		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "UltThrowTravel",
			VfxTag = vfxTag,
			ModelTag = modelTag,
			Origin = lOrig,
			TargetPosition = targetPos,
			Direction = flatDir,
			UserId = player.UserId,
		})

		if isUlt then
			local rad = cfg.Radius or 34
			for shredIdx = 0, 5 do
				task.delay(0.24 + shredIdx * 0.19, function()
					if not player.Parent then
						return
					end
					local sP, sD = getTargetsInSphere(player, targetPos, rad)
					for _, victim in ipairs(sP) do
						local vr = getCharacterRoot(victim.Character)
						if vr then
							local inDir = Vector3.new(targetPos.X - vr.Position.X, 0, targetPos.Z - vr.Position.Z)
							local juggle = (if inDir.Magnitude > 1 then inDir.Unit * 18 else Vector3.zero) + Vector3.new(0, 22, 0)
							applyKnockbackToPlayer(player, victim, juggle, 0.2, 7, false, true)
						end
					end
					for _, dummy in ipairs(sD) do
						local dr = dummy.PrimaryPart
						if dr then
							local inDir = Vector3.new(targetPos.X - dr.Position.X, 0, targetPos.Z - dr.Position.Z)
							local juggle = (if inDir.Magnitude > 1 then inDir.Unit * 18 else Vector3.zero) + Vector3.new(0, 22, 0)
							applyKnockbackToDummy(player, dummy, juggle, 7, false, true)
						end
					end
					broadcastVFX({
						CharacterId = def.Id,
						EffectType = if shredIdx == 0 then "UltThrowDome" else "UltThrowTick",
						VfxTag = vfxTag,
						Origin = targetPos,
						Scale = rad / 24,
						UserId = player.UserId,
					})
				end)
			end
			task.delay(1.45, function()
				st.InUltimate = false
				if player.Parent then
					fireRadialPulse(player, def, targetPos, rad, dmg, kbForce, upKB, "UltImpact", vfxTag)
					CombatService.SyncCombatState(player)
				end
			end)
		else
			task.delay(0.28, function()
				if not player.Parent then
					return
				end
				local orbRad = cfg.SlamRadius or 18
				fireRadialPulse(player, def, targetPos, orbRad, dmg, kbForce, upKB, "FireBurstExplosion", vfxTag)
				st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)
				CombatService.SyncCombatState(player)
			end)
		end

	-- ---------------------------------------------------------------------
	-- 5. GRAVITY VORTEX (Gojo Lapse Blue, Frieza Psychokinesis, Kamui, Rikujokoro, Hisoka Slingshot!)
	-- ---------------------------------------------------------------------
	elseif castType == "GravityVortex" then
		local vCenter = clampToArenaEnvelope(root.Position + flatDir * math.min(range * 0.72, 30))
		if (aimPoint - root.Position).Magnitude <= range then
			vCenter = clampToArenaEnvelope(aimPoint)
		end
		local vRad = if isUlt then (cfg.Radius or 34) else 22

		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "VortexFieldFX",
			VfxTag = vfxTag,
			ModelTag = modelTag,
			Origin = vCenter,
			Scale = vRad / 18,
			UserId = player.UserId,
		})

		local pullTicks = if isUlt then 5 else 4
		for pIdx = 0, pullTicks - 1 do
			task.delay(pIdx * 0.24, function()
				if not player.Parent then
					return
				end
				local pL, dL = getTargetsInSphere(player, vCenter, vRad)
				for _, victim in ipairs(pL) do
					local vr = getCharacterRoot(victim.Character)
					if vr then
						local pullDir = vCenter - vr.Position
						local vel = (if pullDir.Magnitude > 1.5 then pullDir.Unit * 32 else Vector3.zero) + Vector3.new(0, 14, 0)
						applyKnockbackToPlayer(player, victim, vel, 0.2, 4, false, true)
					end
				end
				for _, dummy in ipairs(dL) do
					local dr = dummy.PrimaryPart
					if dr then
						local pullDir = vCenter - dr.Position
						local vel = (if pullDir.Magnitude > 1.5 then pullDir.Unit * 32 else Vector3.zero) + Vector3.new(0, 14, 0)
						applyKnockbackToDummy(player, dummy, vel, 4, false, true)
					end
				end
			end)
		end

		task.delay(pullTicks * 0.24 + 0.08, function()
			if isUlt then
				st.InUltimate = false
			end
			if player.Parent then
				fireRadialPulse(player, def, vCenter, vRad, dmg, kbForce, upKB, if isUlt then "UltImpact" else "VortexBlastFX", vfxTag)
				st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)
				CombatService.SyncCombatState(player)
			end
		end)

	-- ---------------------------------------------------------------------
	-- 6. FLYING SLASH (Sukuna Dismantle, Getsuga Tensho, Kamusari, Amputate, Phoenix, Air Type!)
	-- ---------------------------------------------------------------------
	elseif castType == "FlyingSlash" then
		local sOrigin = root.Position + flatDir * 2.0
		if vfxTag == "Amputate" then
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "RoomDomeFX",
				VfxTag = vfxTag,
				Origin = root.Position,
				Scale = 2.0,
				UserId = player.UserId,
			})
		end
		if vfxTag == "Dismantle" or vfxTag == "GetsugaJujisho" then
			-- Multi-slash wave fan
			for ang = -1, 1 do
				if vfxTag == "GetsugaJujisho" and ang == 0 then
					continue
				end
				local slashDir = (CFrame.lookAt(Vector3.zero, flatDir) * CFrame.Angles(0, math.rad(ang * 14), 0)).LookVector
				applySlotHitToLine(player, st, sOrigin, slashDir, range, 5.5, dmg * 0.65, kbForce * 0.85, upKB, true, Constants.ULT_GAIN_PUNCH)
				broadcastVFX({
					CharacterId = def.Id,
					EffectType = "FlyingSlashFX",
					VfxTag = vfxTag,
					Origin = sOrigin,
					Direction = slashDir,
					TargetPosition = sOrigin + slashDir * range,
					UserId = player.UserId,
				})
			end
		else
			applySlotHitToLine(player, st, sOrigin, flatDir, range, 6.8, dmg, kbForce, upKB, true, Constants.ULT_GAIN_PUNCH)
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "FlyingSlashFX",
				VfxTag = vfxTag,
				Origin = sOrigin,
				Direction = flatDir,
				TargetPosition = sOrigin + flatDir * range,
				UserId = player.UserId,
			})
		end

	-- ---------------------------------------------------------------------
	-- 7. RAPID BARRAGE (Luffy Jet Gatling, Sanji Boeuf Burst, Vegeta Ki Volley, 8x Black Flash, 99th Hand!)
	-- ---------------------------------------------------------------------
	elseif castType == "RapidBarrage" then
		if isUlt then
			st.UltAimDir = flatDir
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "UltBarrageCharge",
				VfxTag = vfxTag,
				Origin = root.Position,
				Direction = flatDir,
				UserId = player.UserId,
			})
			for tickIdx = 0, 7 do
				task.delay(0.36 + tickIdx * 0.135, function()
					if not player.Parent then
						return
					end
					local pRoot = getCharacterRoot(player.Character)
					if not pRoot then
						return
					end
					local aDir = st.UltAimDir
					applySlotHitToLine(player, st, pRoot.Position, aDir, 38, 8.2, 6, 42, 12, false, 0)
					broadcastVFX({
						CharacterId = def.Id,
						EffectType = "UltBarrageTick",
						VfxTag = vfxTag,
						Origin = pRoot.Position + aDir * 2.5,
						Direction = aDir,
						UserId = player.UserId,
					})
				end)
			end
			task.delay(1.52, function()
				st.InUltimate = false
				if not player.Parent then
					return
				end
				local pRoot = getCharacterRoot(player.Character)
				if not pRoot then
					return
				end
				local aDir = st.UltAimDir
				local fCenter = pRoot.Position + aDir * 14
				fireRadialPulse(player, def, fCenter, cfg.Radius or 28, dmg, kbForce, upKB, "UltBarrageFinish", vfxTag)
				CombatService.SyncCombatState(player)
			end)
		else
			for tickIdx = 0, 5 do
				task.delay(0.05 + tickIdx * 0.12, function()
					if not player.Parent then
						return
					end
					local pRoot = getCharacterRoot(player.Character)
					if not pRoot then
						return
					end
					local aDir = clampFlatDir(pRoot.CFrame.LookVector, pRoot)
					applySlotHitToLine(player, st, pRoot.Position, aDir, 28, 6.2, 4.5, 30, 12, tickIdx == 5, 2)
					broadcastVFX({
						CharacterId = def.Id,
						EffectType = "GatlingPunchFX",
						VfxTag = vfxTag,
						Origin = pRoot.Position + aDir * 2.2,
						Direction = aDir,
						UserId = player.UserId,
					})
				end)
			end
		end

	-- ---------------------------------------------------------------------
	-- 8. TELEPORT / POSITION SWAP (Shambles, Amenotejikara, Instant Transmission, Shunpo, Flash Step!)
	-- ---------------------------------------------------------------------
	elseif castType == "TeleportSwap" then
		local tgtP, tgtD, tgtPos = findNearestTargetToRay(player, root.Position, flatDir, range + 4, 14)
		local origPos = root.Position
		if cfg.SwapTarget == true and (tgtP or tgtD) and tgtPos then
			-- TRUE SERVER-AUTHORITATIVE POSITION SWAP!
			local casterCF = root.CFrame
			if tgtP and tgtP.Character then
				local vRoot = getCharacterRoot(tgtP.Character)
				if vRoot then
					local vCF = vRoot.CFrame
					tgtP.Character:PivotTo(casterCF)
					if player.Character then
						player.Character:PivotTo(vCF)
					end
					applyKnockbackToPlayer(player, tgtP, flatDir * 44 + Vector3.new(0, 26, 0), 0.3, dmg, true, false)
				end
			elseif tgtD and tgtD.PrimaryPart then
				local dCF = tgtD.PrimaryPart.CFrame
				tgtD:PivotTo(casterCF)
				if player.Character then
					player.Character:PivotTo(dCF)
				end
				applyKnockbackToDummy(player, tgtD, flatDir * 44 + Vector3.new(0, 26, 0), dmg, true, false)
			end
			st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "RoomDomeFX",
				VfxTag = vfxTag,
				Origin = origPos,
				TargetPosition = tgtPos,
				Scale = 1.6,
				UserId = player.UserId,
			})
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "TeleportStrikeFX",
				VfxTag = vfxTag,
				Origin = origPos,
				TargetPosition = tgtPos,
				Direction = flatDir,
				UserId = player.UserId,
			})
		else
			local strikePos = if typeof(payload.TargetPosition) == "Vector3" then (payload.TargetPosition :: Vector3) else (tgtPos or root.Position + Vector3.new(0, 24, 0))
			if (strikePos - root.Position).Magnitude <= 58 then
				fireRadialPulse(player, def, strikePos, 10.5, dmg, kbForce, upKB, "TeleportStrikeFX", vfxTag)
				st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)
			else
				broadcastVFX({
					CharacterId = def.Id,
					EffectType = "TeleportStrikeFX",
					VfxTag = vfxTag,
					Origin = origPos,
					TargetPosition = root.Position,
					Direction = flatDir,
					UserId = player.UserId,
				})
			end
		end

	-- ---------------------------------------------------------------------
	-- 9. HOMING DISC (Frieza Death Saucer, Byakuya Senbonzakura, Kakashi Hound, Hisoka Card Fan!)
	-- ---------------------------------------------------------------------
	elseif castType == "HomingDisc" then
		local hOrigin = root.Position + flatDir * 2.5
		local outTarget = clampToArenaEnvelope(hOrigin + flatDir * range)
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "HomingDiscFX",
			VfxTag = vfxTag,
			Origin = hOrigin,
			TargetPosition = outTarget,
			Direction = flatDir,
			UserId = player.UserId,
		})
		applySlotHitToLine(player, st, hOrigin, flatDir, range, 7.2, dmg * 0.6, kbForce * 0.6, 22, false, 6)
		task.delay(0.36, function()
			if not player.Parent then
				return
			end
			local pRoot = getCharacterRoot(player.Character)
			local backPos = if pRoot then pRoot.Position else root.Position
			local retDir = clampFlatDir(backPos - outTarget, nil)
			applySlotHitToLine(player, st, outTarget, retDir, range, 7.8, dmg * 0.65, kbForce * 0.8, 32, true, 6)
			broadcastVFX({
				CharacterId = def.Id,
				EffectType = "HomingDiscFX",
				VfxTag = vfxTag,
				Origin = outTarget,
				TargetPosition = backPos,
				Direction = retDir,
				UserId = player.UserId,
			})
		end)

	-- ---------------------------------------------------------------------
	-- 10. TETHER YANK (Hisoka Bungee Gum, Megumi Toad, Toji Chain!)
	-- ---------------------------------------------------------------------
	elseif castType == "TetherYank" then
		local tgtP, tgtD, tgtPos = findNearestTargetToRay(player, root.Position, flatDir, range, 9.5)
		local endPos = tgtPos or (root.Position + flatDir * range)
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "BungeeTetherFX",
			VfxTag = vfxTag,
			ModelTag = modelTag,
			Origin = root.Position,
			TargetPosition = endPos,
			Direction = flatDir,
			UserId = player.UserId,
		})
		if tgtP and tgtPos then
			local pullDir = clampFlatDir(root.Position - tgtPos, nil)
			applyKnockbackToPlayer(player, tgtP, pullDir * 78 + Vector3.new(0, 38, 0), 0.4, dmg, true, true)
			st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_PUNCH, 0, Constants.ULT_MAX)
		elseif tgtD and tgtPos then
			local pullDir = clampFlatDir(root.Position - tgtPos, nil)
			applyKnockbackToDummy(player, tgtD, pullDir * 78 + Vector3.new(0, 38, 0), dmg, true, true)
			st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_PUNCH, 0, Constants.ULT_MAX)
		end

	-- ---------------------------------------------------------------------
	-- 11. SUMMON ENTITY (Naruto Clones, Megumi Wolf & Nue, Netero Palm, Itachi Crows, Madara Limbo, Aizen Illusion!)
	-- ---------------------------------------------------------------------
	elseif castType == "SummonEntity" then
		local sOrig = root.Position + flatDir * 3.0
		local sTarget = clampToArenaEnvelope(sOrig + flatDir * math.min(range * 0.65, 28))
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "SummonEntityFX",
			VfxTag = vfxTag,
			ModelTag = modelTag,
			Origin = sOrig,
			TargetPosition = sTarget,
			Direction = flatDir,
			UserId = player.UserId,
		})
		task.delay(0.18, function()
			if player.Parent then
				applySlotHitToLine(player, st, sOrig, flatDir, range * 0.72, 8.5, dmg * 0.55, 42, 22, false, 6)
			end
		end)
		task.delay(0.36, function()
			if player.Parent then
				fireRadialPulse(player, def, sTarget, 17, dmg * 0.65, kbForce, upKB, "SlamImpact", vfxTag)
			end
		end)

	-- ---------------------------------------------------------------------
	-- 12. FLAME ARROW / WARHAMMER SPIKES / AMATERASU / THUNDER SPEAR!
	-- ---------------------------------------------------------------------
	elseif castType == "FlameArrow" then
		local _, _, lockPos = findNearestTargetToRay(player, root.Position, flatDir, range, 8.5)
		local targetPos = clampToArenaEnvelope(lockPos or (root.Position + flatDir * math.min(range, 38)))
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "FlameArrowFX",
			VfxTag = vfxTag,
			Origin = root.Position + flatDir * 2,
			TargetPosition = targetPos,
			Direction = flatDir,
			UserId = player.UserId,
		})
		if vfxTag == "WarhammerSpikes" then
			applySlotHitToLine(player, st, root.Position, flatDir, range, 8.2, dmg, kbForce, upKB * 1.35, true, Constants.ULT_GAIN_SLAM)
		elseif vfxTag == "Amaterasu" then
			for burnTick = 0, 3 do
				task.delay(burnTick * 0.32, function()
					if player.Parent then
						fireRadialPulse(player, def, targetPos, 13, 6, 22, 18, "FireBurstExplosion", vfxTag)
					end
				end)
			end
		else
			task.delay(0.28, function()
				if player.Parent then
					fireRadialPulse(player, def, targetPos, 20, dmg, kbForce, upKB, "FireBurstExplosion", vfxTag)
					st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)
					CombatService.SyncCombatState(player)
				end
			end)
		end

	-- ---------------------------------------------------------------------
	-- 13. SPIN AOE (Zoro Tatsumaki, Sanji Hell Memories, Law Counter Shock, Tanjiro Water Wheel, Levi Spin!)
	-- ---------------------------------------------------------------------
	elseif castType == "SpinAoE" then
		fireRadialPulse(player, def, root.Position, 20, dmg, kbForce, upKB, "TailSweepFX", vfxTag)
		st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)

	-- ---------------------------------------------------------------------
	-- 14. AIR LAUNCH (Sanji Sky Walk, Levi & Mikasa ODM Gas Boost!)
	-- ---------------------------------------------------------------------
	elseif castType == "AirLaunch" then
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "SlamLaunch",
			VfxTag = vfxTag,
			Origin = root.Position,
			Direction = flatDir,
			UserId = player.UserId,
		})
		fireRadialPulse(player, def, root.Position, 13, 10, 48, 22, "Bounce", vfxTag)

	-- ---------------------------------------------------------------------
	-- 15. INFINITY SHIELD (Gojo 3.0s True Mugen Repulsion Field!)
	-- ---------------------------------------------------------------------
	elseif castType == "InfinityShield" then
		st.IsGuarding = true
		st.GuardUntil = now + (cfg.Duration or 3.0)
		st.GuardReduction = cfg.KnockbackReduction or 0.92
		st.InfinityUntil = now + (cfg.Duration or 3.0)
		st.GuardAbsorbed = 0
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "InfinityShieldFX",
			VfxTag = vfxTag,
			Origin = root.Position,
			Duration = cfg.Duration or 3.0,
			UserId = player.UserId,
		})

	-- ---------------------------------------------------------------------
	-- 16. COUNTER STANCE (Madara Uchiha Reflection, Aizen Danku, Rengoku Guard, Yuji Manji!)
	-- ---------------------------------------------------------------------
	elseif castType == "CounterStance" then
		st.IsGuarding = true
		st.GuardUntil = now + (cfg.Duration or 1.5)
		st.GuardReduction = cfg.KnockbackReduction or 0.84
		st.GuardAbsorbed = 0
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "GuardStart",
			VfxTag = vfxTag,
			ModelTag = modelTag,
			Origin = root.Position,
			Direction = flatDir,
			Duration = cfg.Duration or 1.5,
			UserId = player.UserId,
		})
		fireRadialPulse(player, def, root.Position + flatDir * 4, 17, 14, 78, 30, "ConquerorPulse", vfxTag)

	-- ---------------------------------------------------------------------
	-- 17. CONQUEROR PULSE (Luffy, Shanks, Gohan, Broly, Kenpachi!)
	-- ---------------------------------------------------------------------
	elseif castType == "ConquerorPulse" then
		st.IsGuarding = true
		st.GuardUntil = now + (cfg.Duration or 1.2)
		st.GuardReduction = cfg.KnockbackReduction or 0.78
		st.EmpoweredUntil = now + (cfg.EmpowerDuration or 6.5)
		if player.Character and weaponService then
			weaponService.SetEmpoweredVisual(player.Character, def.Id, true)
		end
		fireRadialPulse(player, def, root.Position, 24, 16, 82, 30, "ConquerorPulse", vfxTag)

	-- ---------------------------------------------------------------------
	-- 18. HEAL ROAR (ONLY Canon Regenerators: Naruto, Yuji, Akaza, Eren!)
	-- ---------------------------------------------------------------------
	elseif castType == "HealRoar" then
		local healAmt = cfg.HealAmount or 18
		st.HP = math.min(st.MaxHP, st.HP + healAmt)
		if player.Character then
			player.Character:SetAttribute("HP", st.HP)
			player.Character:SetAttribute("SpeedBoostUntil", now + 3.0)
			local hum = player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.Health = st.HP
			end
		end
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "HealAuraFX",
			VfxTag = vfxTag,
			ModelTag = modelTag,
			Origin = root.Position,
			Direction = flatDir,
			UserId = player.UserId,
		})
		fireRadialPulse(player, def, root.Position, 19, 14, 74, 32, "ConquerorPulse", vfxTag, nil)

	-- ---------------------------------------------------------------------
	-- 19. DOMAIN EXPANSION (Malevolent Shrine, Kurohitsugi, Ashura, Shadow Garden, Hakuteiken, Levi!)
	-- ---------------------------------------------------------------------
	elseif castType == "DomainExpansion" then
		local dCenter = clampToArenaEnvelope(root.Position + flatDir * 10)
		local rad = cfg.Radius or 34
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "UltDomainOpen",
			VfxTag = vfxTag,
			ModelTag = modelTag,
			Origin = dCenter,
			Direction = flatDir,
			Scale = rad / 24,
			UserId = player.UserId,
		})
		for tickIdx = 0, 6 do
			task.delay(0.30 + tickIdx * 0.19, function()
				if not player.Parent then
					return
				end
				local dP, dD = getTargetsInSphere(player, dCenter, rad)
				for _, victim in ipairs(dP) do
					local vr = getCharacterRoot(victim.Character)
					if vr then
						local inDir = Vector3.new(dCenter.X - vr.Position.X, 0, dCenter.Z - vr.Position.Z)
						local sKB = (if inDir.Magnitude > 2 then inDir.Unit * 12 else Vector3.zero) + Vector3.new(0, 14, 0)
						applyKnockbackToPlayer(player, victim, sKB, 0.2, 6, false, true)
					end
				end
				for _, dummy in ipairs(dD) do
					local dr = dummy.PrimaryPart
					if dr then
						local inDir = Vector3.new(dCenter.X - dr.Position.X, 0, dCenter.Z - dr.Position.Z)
						local sKB = (if inDir.Magnitude > 2 then inDir.Unit * 12 else Vector3.zero) + Vector3.new(0, 14, 0)
						applyKnockbackToDummy(player, dummy, sKB, 6, false, true)
					end
				end
				broadcastVFX({
					CharacterId = def.Id,
					EffectType = "UltDomainSlashTick",
					VfxTag = vfxTag,
					Origin = dCenter,
					Scale = rad / 24,
					UserId = player.UserId,
				})
			end)
		end
		task.delay(1.80, function()
			st.InUltimate = false
			if player.Parent then
				fireRadialPulse(player, def, dCenter, rad, dmg, kbForce, upKB, "UltImpact", vfxTag)
				CombatService.SyncCombatState(player)
			end
		end)

	-- ---------------------------------------------------------------------
	-- 20. SKY METEOR (Bajrang Gun, Super Spirit Bomb, Kirin, Tengai Shinsei, Narukami, Bankai, Rumbling!)
	-- ---------------------------------------------------------------------
	elseif castType == "SkyMeteor" then
		local tPoint = clampToArenaEnvelope(if (aimPoint - root.Position).Magnitude <= 58 then aimPoint else (root.Position + flatDir * 34))
		local rad = if isUlt then (cfg.Radius or 36) else (cfg.SlamRadius or 24)
		broadcastVFX({
			CharacterId = def.Id,
			EffectType = "UltMeteorCall",
			VfxTag = vfxTag,
			ModelTag = modelTag,
			Origin = root.Position,
			TargetPosition = tPoint,
			Direction = flatDir,
			Scale = rad / 24,
			UserId = player.UserId,
		})
		if isUlt then
			task.delay(0.68, function()
				if player.Parent then
					fireRadialPulse(player, def, tPoint, rad * 0.85, 16, 62, 48, "UltMeteorQuake", vfxTag)
				end
			end)
			task.delay(1.38, function()
				st.InUltimate = false
				if player.Parent then
					fireRadialPulse(player, def, tPoint, rad, dmg, kbForce, upKB, "UltImpact", vfxTag)
					CombatService.SyncCombatState(player)
				end
			end)
		else
			task.delay(0.45, function()
				if player.Parent then
					fireRadialPulse(player, def, tPoint, rad, dmg, kbForce, upKB, "UltMeteorQuake", vfxTag)
					st.UltCharge = math.clamp(st.UltCharge + Constants.ULT_GAIN_SLAM, 0, Constants.ULT_MAX)
					CombatService.SyncCombatState(player)
				end
			end)
		end
	end

	CombatService.SyncCombatState(player)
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
		if st.SpawnShield then
			CombatService.BreakSpawnShield(player)
		end

		if slot == "Basic" then
			local aimDir = if typeof(payload.Direction) == "Vector3" then payload.Direction else Vector3.new(0, 0, -1)
			handleBasicSkill(player, def, st, aimDir)
		else
			executeCanonSkill(player, def, st, slot, payload)
		end
	end)

	remotes.UltMove.OnServerEvent:Connect(function(player: Player, aimDir: any)
		if typeof(aimDir) ~= "Vector3" then
			return
		end
		local st = getOrCreateState(player)
		if st.InUltimate then
			local flat = Vector3.new((aimDir :: Vector3).X, 0, (aimDir :: Vector3).Z)
			if flat.Magnitude > 0.05 then
				st.UltAimDir = flat.Unit
			end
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

	local syncAccum = 0
	local infinityAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		syncAccum += dt
		infinityAccum += dt
		local shouldSync = syncAccum >= 0.35
		if shouldSync then
			syncAccum = 0
		end
		local shouldInfinityPush = infinityAccum >= 0.14
		if shouldInfinityPush then
			infinityAccum = 0
		end

		for _, player in ipairs(Players:GetPlayers()) do
			local st = playerStates[player.UserId]
			if not st then
				continue
			end

			local profile = playerDataService.GetProfile(player)
			local def = CharacterConfig.Get(profile.EquippedCharacter)

			if st.BasicCharges < def.Skills.Basic.MaxCharges then
				st.BasicRechargeProgress += dt
				if st.BasicRechargeProgress >= def.Skills.Basic.RechargeTime then
					st.BasicRechargeProgress -= def.Skills.Basic.RechargeTime
					st.BasicCharges += 1
				end
			else
				st.BasicRechargeProgress = 0
			end

			if not st.InUltimate and st.UltCharge < Constants.ULT_MAX then
				st.UltCharge = math.min(Constants.ULT_MAX, st.UltCharge + Constants.ULT_PASSIVE_PER_SEC * dt)
			end

			-- Gojo True Infinity Barrier repulsion field!
			if shouldInfinityPush and st.InfinityUntil > now then
				local pRoot = getCharacterRoot(player.Character)
				if pRoot then
					local iP, iD = getTargetsInSphere(player, pRoot.Position, 11.5)
					for _, victim in ipairs(iP) do
						local vr = getCharacterRoot(victim.Character)
						if vr then
							local outDir = clampFlatDir(vr.Position - pRoot.Position, pRoot)
							applyKnockbackToPlayer(player, victim, outDir * 36 + Vector3.new(0, 12, 0), 0.15, 2, false, false)
						end
					end
					for _, dummy in ipairs(iD) do
						local dr = dummy.PrimaryPart
						if dr then
							local outDir = clampFlatDir(dr.Position - pRoot.Position, pRoot)
							applyKnockbackToDummy(player, dummy, outDir * 36 + Vector3.new(0, 12, 0), 2, false, false)
						end
					end
				end
			end

			if st.IsGuarding and now >= st.GuardUntil then
				st.IsGuarding = false
				CombatService.SyncCombatState(player)
			end

			if st.EmpoweredUntil > 0 and now >= st.EmpoweredUntil then
				st.EmpoweredUntil = 0
				if player.Character and weaponService then
					weaponService.SetEmpoweredVisual(player.Character, profile.EquippedCharacter, false)
				end
			end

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
