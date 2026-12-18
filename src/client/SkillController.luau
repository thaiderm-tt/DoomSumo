--!strict
-- Client Canon Skill Input Controller (All 35 Anime Fighters)
-- Completely removes forced Doomfist basekit: every Q / E / F / R dispatches purely by cfg.CastType!

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local SkillController = {}

local localPlayer = Players.LocalPlayer
local cameraController: any = nil
local movementController: any = nil
local hudController: any = nil
local animationController: any = nil
local vfxController: any = nil
local soundController: any = nil
local isShopOpenFn: (() -> boolean)? = nil

local currentCharId: Types.CharacterId = "Luffy"
local currentCombatState: { [string]: any } = {
	BasicCharges = 4,
	ComboStep = 0,
	UltCharge = 0,
	PunchCooldown = 0,
	SlamCooldown = 0,
	GuardCooldown = 0,
	IsGuarding = false,
	InUltimate = false,
}

-- M1 Combo state
local holdingM1 = false
local localComboStep = 0
local lastM1Time = 0
local m1CooldownUntil = 0

-- Chargeable BlitzDash state (ONLY used when cfg.CastType == "BlitzDash" and cfg.Chargeable == true!)
local activeChargeSlot: string? = nil
local activeChargeStart = 0

-- Live aim steering for Continuous Beams / Rapid Barrages
local ultAimSteerUntil = 0
local lastUltSteerSend = 0

local function getRoot(): BasePart?
	local char = localPlayer.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
		or char.PrimaryPart
		or char:FindFirstChild("UpperTorso")
		or char:FindFirstChild("Torso")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function isPointerOverGuiButton(): boolean
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return false
	end
	local pos = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	local ok, objs = pcall(function()
		return playerGui:GetGuiObjectsAtPosition(pos.X, pos.Y - inset.Y)
	end)
	if not ok or type(objs) ~= "table" then
		return false
	end
	for _, obj in ipairs(objs) do
		if obj:IsA("GuiButton") and obj.Visible then
			return true
		end
	end
	return false
end

local function resolveSlotConfigAndCdKey(def: Types.CharacterDefinition, slot: string): (any, string?)
	if slot == "Punch" then
		return def.Skills.Punch, "PunchCooldown"
	elseif slot == "Slam" then
		return def.Skills.Slam, "SlamCooldown"
	elseif slot == "Guard" then
		return def.Skills.Guard, "GuardCooldown"
	elseif slot == "Ultimate" then
		return def.Skills.Ultimate, nil
	end
	return nil, nil
end

local function faceFlatDirection(root: BasePart, dir: Vector3): Vector3
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.05 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	flat = if flat.Magnitude < 0.05 then Vector3.new(0, 0, -1) else flat.Unit
	root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
	return flat
end

local function releaseChargeBlitz()
	local slot = activeChargeSlot
	if not slot then
		return
	end
	activeChargeSlot = nil
	if movementController then
		movementController.SetCharging(false)
	end
	if hudController then
		hudController.SetChargeBar(false)
	end
	if soundController then
		soundController.StopChargeLoop()
	end

	local def = CharacterConfig.Get(currentCharId)
	local cfg = resolveSlotConfigAndCdKey(def, slot)
	if not cfg then
		return
	end
	local held = os.clock() - activeChargeStart
	local alpha = math.clamp(held / (cfg.MaxChargeTime or 1.0), 0, 1)

	local aimDir = cameraController.GetAimDirection()
	local flatAim = Vector3.new(aimDir.X, aimDir.Y * 0.4, aimDir.Z)
	if flatAim.Magnitude < 0.05 then
		local root = getRoot()
		flatAim = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	end
	flatAim = flatAim.Unit

	local char = localPlayer.Character
	if animationController and char then
		animationController.SetLoop(char, nil, currentCharId)
		animationController.PlayAction(char, "PunchDash", currentCharId, cfg.DashTime or 0.33)
	end

	local minSpd = cfg.MinSpeed or 74
	local maxSpd = cfg.MaxSpeed or 128
	local speed = minSpd + (maxSpd - minSpd) * alpha
	local dashTime = cfg.DashTime or 0.33

	Remotes.Get().UseSkill:FireServer(slot, {
		Phase = "Start",
		Direction = flatAim,
		ChargeAlpha = alpha,
	})

	movementController.StartDash(flatAim, speed, dashTime, function(dir: Vector3, impactPos: Vector3?)
		Remotes.Get().UseSkill:FireServer(slot, {
			Phase = "HitCheck",
			Direction = dir,
			ChargeAlpha = alpha,
			ImpactPosition = impactPos,
		})
	end, cfg.HitboxRadius or 8.0)
end

local function tryBasicComboAttack()
	local root = getRoot()
	local char = localPlayer.Character
	if not root or not char or activeChargeSlot or os.clock() < ultAimSteerUntil then
		return
	end
	if movementController and movementController.IsInMovementLock() then
		return
	end

	local now = os.clock()
	if now < m1CooldownUntil then
		return
	end

	if (now - lastM1Time) > Constants.M1_COMBO_RESET_TIME then
		localComboStep = 0
	end
	localComboStep = (localComboStep % 4) + 1
	lastM1Time = now
	local isFinisher = (localComboStep == 4)
	local def = CharacterConfig.Get(currentCharId)
	local basicCfg = def.Skills.Basic
	m1CooldownUntil = now + (if isFinisher then basicCfg.FinisherCooldown else basicCfg.SwingCooldown)

	local aimDir = cameraController.GetAimDirection()
	faceFlatDirection(root, aimDir)

	if animationController then
		animationController.PlayAction(char, "M1_" .. tostring(localComboStep), currentCharId)
	end
	if vfxController then
		vfxController.PlayLocalM1Swing(char, currentCharId, localComboStep, aimDir)
	end
	if soundController then
		soundController.PlayM1Swing(currentCharId, localComboStep, root.Position, true)
	end
	if movementController then
		movementController.ApplyMicroLunge(aimDir, if isFinisher then 32 else 18)
	end
	if cameraController then
		cameraController.Shake(if isFinisher then 0.42 else 0.16, 0.1)
	end
	if hudController then
		hudController.PulseM1Card(localComboStep)
	end

	Remotes.Get().UseSkill:FireServer("Basic", {
		Direction = aimDir,
		ComboStep = localComboStep,
	})
end

function SkillController.TriggerSkill(slot: string, isDown: boolean)
	local root = getRoot()
	if not root then
		return
	end
	local char = localPlayer.Character
	local def = CharacterConfig.Get(currentCharId)

	if slot == "Basic" then
		holdingM1 = isDown
		if isDown then
			tryBasicComboAttack()
		end
		return
	end

	local cfg, cdKey = resolveSlotConfigAndCdKey(def, slot)
	if not cfg then
		return
	end
	local isUlt = (slot == "Ultimate")
	local castType: string = cfg.CastType or "BlitzDash"

	-- Release Chargeable BlitzDash
	if not isDown then
		if activeChargeSlot == slot then
			releaseChargeBlitz()
		end
		return
	end

	-- Cooldown / Ult Charge check
	if isUlt then
		if (tonumber(currentCombatState.UltCharge) or 0) < 100 then
			return
		end
		activeChargeSlot = nil
		if soundController then
			soundController.StopChargeLoop()
		end
		if movementController then
			movementController.SetCharging(false)
		end
		if hudController then
			hudController.SetChargeBar(false)
		end
	else
		if cdKey and (tonumber(currentCombatState[cdKey]) or 0) > 0.1 then
			return
		end
	end

	local aimDir = cameraController.GetAimDirection()
	local flatAim = faceFlatDirection(root, aimDir)
	local aimPoint = cameraController.GetAimRaycast(cfg.Range or 58)
	local now = os.clock()

	-- ---------------------------------------------------------------------
	-- Dispatch purely by Canon CastType!
	-- ---------------------------------------------------------------------
	if castType == "BlitzDash" then
		if isUlt and cfg.Style == "LightningDragon" then
			if animationController and char then
				animationController.SetLoop(char, nil, currentCharId)
				animationController.PlayAction(char, "UltLightningBlitz", currentCharId, 1.35)
			end
			if movementController then
				movementController.SetUltCastSlow(0.35, 14)
			end
			ultAimSteerUntil = now + 1.25
			Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
			return
		end

		if cfg.Chargeable == true and not isUlt then
			if not activeChargeSlot then
				activeChargeSlot = slot
				activeChargeStart = now
				if movementController then
					movementController.SetCharging(true)
				end
				if animationController and char then
					animationController.SetLoop(char, "PunchCharge", currentCharId, 0)
				end
				if hudController then
					hudController.SetChargeBar(true, 0)
				end
				if soundController then
					soundController.StartChargeLoop(currentCharId)
				end
				Remotes.Get().UseSkill:FireServer(slot, { Phase = "ChargeStart" })
			end
			return
		end

		-- Instant non-chargeable BlitzDash (Zenitsu Thunderclap, Zoro Oni Giri, Sukuna Cleave, etc.)
		if animationController and char then
			animationController.PlayAction(char, "PunchDash", currentCharId, cfg.DashTime or 0.30)
		end
		local speed = cfg.MaxSpeed or 136
		local dashTime = cfg.DashTime or 0.30
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Start", Direction = flatAim, ChargeAlpha = 1.0 })
		movementController.StartDash(flatAim, speed, dashTime, function(dir: Vector3, impactPos: Vector3?)
			Remotes.Get().UseSkill:FireServer(slot, {
				Phase = "HitCheck",
				Direction = dir,
				ChargeAlpha = 1.0,
				ImpactPosition = impactPos,
			})
		end, cfg.HitboxRadius or 8.0)
	elseif castType == "MeleeFlow" then
		local steps = cfg.FlowSteps or 4
		local stepSpd = cfg.FlowSpeed or 50
		local stepInterval = 0.21
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Start", Direction = flatAim, AimPoint = aimPoint })
		movementController.StartMeleeFlow(steps, stepSpd, stepInterval, function(stepIdx: number, dir: Vector3, pos: Vector3)
			Remotes.Get().UseSkill:FireServer(slot, {
				Phase = "FlowStep",
				StepIndex = stepIdx,
				TotalSteps = steps,
				Direction = dir,
				Position = pos,
			})
		end, function(dir: Vector3, pos: Vector3)
			Remotes.Get().UseSkill:FireServer(slot, { Phase = "Finish", Direction = dir, Position = pos })
		end)
	elseif castType == "DragonCharge" then
		local dist = cfg.Range or 54
		local speed = if isUlt then 86 else 98
		local dur = math.clamp(dist / speed, 0.34, 0.92)
		local weave = cfg.WeaveAmp or 0
		if animationController and char then
			animationController.SetLoop(char, nil, currentCharId)
			animationController.PlayAction(char, "PunchDash", currentCharId, dur)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Start", Direction = flatAim, Duration = dur })
		movementController.StartDragonCharge(flatAim, speed, dur, weave, function(dir: Vector3, pos: Vector3)
			Remotes.Get().UseSkill:FireServer(slot, { Phase = "ChargeTick", Direction = dir, Position = pos })
		end, function(dir: Vector3, pos: Vector3)
			if animationController and char then
				animationController.PlayAction(char, "M1_4", currentCharId)
			end
			Remotes.Get().UseSkill:FireServer(slot, { Phase = "Finish", Direction = dir, Position = pos })
		end)
	elseif castType == "ODMGrapple" then
		local okG, anchorPt = movementController.StartODMGrapple(aimDir, function(arrivePos: Vector3)
			if animationController and char then
				animationController.PlayAction(char, "GuardSweep", currentCharId)
			end
			Remotes.Get().UseSkill:FireServer(slot, { Phase = "Impact", Position = arrivePos })
		end)
		if okG then
			if animationController and char then
				animationController.PlayAction(char, "CastGrapple", currentCharId, 0.38)
			end
			Remotes.Get().UseSkill:FireServer(slot, {
				Phase = "Start",
				Direction = flatAim,
				AimPoint = anchorPt or aimPoint,
			})
		end
	elseif castType == "AirLaunch" then
		movementController.ApplyAirBoost(aimDir, cfg.LaunchUp or 66, cfg.LaunchForward or 52)
		if animationController and char then
			animationController.PlayAction(char, "CastAirBoost", currentCharId, 0.52)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim })
	elseif castType == "TeleportSwap" then
		local swap = cfg.SwapTarget == true
		local okTP, targetPos, tpDir = movementController.TryTeleportBehindTarget(aimDir, cfg.Range or 52, swap)
		if animationController and char then
			animationController.SetLoop(char, nil, currentCharId)
			animationController.PlayAction(char, "TeleportKick", currentCharId)
		end
		Remotes.Get().UseSkill:FireServer(slot, {
			Phase = "Cast",
			TargetPosition = targetPos,
			Direction = tpDir or flatAim,
			FoundTarget = okTP,
		})
	elseif castType == "EnergyBeam" then
		if isUlt then
			if animationController and char then
				animationController.SetLoop(char, nil, currentCharId)
				animationController.PlayAction(char, "UltBeamCharge", currentCharId, 0.60)
				task.delay(0.58, function()
					local curChar = localPlayer.Character
					if animationController and curChar then
						animationController.PlayAction(curChar, "UltBeamFire", currentCharId, 1.40)
					end
				end)
			end
			if movementController then
				movementController.SetUltCastSlow(2.0, 4)
			end
			ultAimSteerUntil = now + 1.92
		else
			if animationController and char then
				animationController.PlayAction(char, "CastBeam", currentCharId, 0.55)
			end
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
	elseif castType == "RapidBarrage" then
		if animationController and char then
			animationController.SetLoop(char, nil, currentCharId)
			animationController.PlayAction(char, if isUlt then "UltBarrage" else "GuardVolley", currentCharId, if isUlt then 1.95 else 0.85)
		end
		if isUlt then
			if movementController then
				movementController.SetUltCastSlow(1.85, 10)
			end
			ultAimSteerUntil = now + 1.55
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
	elseif castType == "EnergyOrb" or castType == "FlameArrow" or castType == "HomingDisc" then
		if animationController and char then
			animationController.PlayAction(char, if isUlt then "UltThrow" else "CastOrb", currentCharId, if isUlt then 0.90 else 0.55)
		end
		if isUlt and movementController then
			movementController.SetUltCastSlow(0.65, 12)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
	elseif castType == "GravityVortex" or castType == "SummonEntity" or castType == "TetherYank" then
		if animationController and char then
			animationController.PlayAction(char, "CastSummon", currentCharId, 0.65)
		end
		if isUlt and movementController then
			movementController.SetUltCastSlow(1.2, 8)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
	elseif castType == "FlyingSlash" or castType == "SpinAoE" then
		if animationController and char then
			animationController.PlayAction(char, if castType == "SpinAoE" then "GuardSweep" else "CastSlash", currentCharId, 0.58)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
	elseif castType == "InfinityShield" or castType == "CounterStance" then
		if movementController then
			movementController.SetGuarding(true)
		end
		local dur = cfg.Duration or 1.5
		if animationController and char then
			animationController.PlayAction(char, "CastInfinity", currentCharId, 0.55)
			animationController.SetLoop(char, "Guard", currentCharId, 0, dur)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim })
		task.delay(dur, function()
			if movementController then
				movementController.SetGuarding(false)
			end
		end)
	elseif castType == "ConquerorPulse" or castType == "HealRoar" then
		if animationController and char then
			animationController.PlayAction(char, "GuardBurst", currentCharId, 0.65)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim })
	elseif castType == "DomainExpansion" then
		if animationController and char then
			animationController.SetLoop(char, nil, currentCharId)
			animationController.PlayAction(char, "UltDomain", currentCharId, 1.80)
		end
		if movementController then
			movementController.SetUltCastSlow(1.70, 6)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
	elseif castType == "SkyMeteor" then
		if animationController and char then
			animationController.SetLoop(char, nil, currentCharId)
			animationController.PlayAction(char, "UltMeteor", currentCharId, if isUlt then 1.35 else 0.70)
		end
		if isUlt and movementController then
			movementController.SetUltCastSlow(1.20, 8)
		end
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
	else
		Remotes.Get().UseSkill:FireServer(slot, { Phase = "Cast", Direction = flatAim, AimPoint = aimPoint })
	end
end

function SkillController.UpdateState(profile: Types.PlayerProfile?, combat: { [string]: any }?)
	if profile then
		currentCharId = profile.EquippedCharacter
	end
	if combat then
		for k, v in pairs(combat) do
			currentCombatState[k] = v
		end
	end
end

function SkillController.Init(
	camCtrl: any,
	moveCtrl: any,
	hudCtrl: any,
	animCtrl: any,
	vfxCtrl: any,
	onToggleShop: () -> (),
	checkShopOpen: (() -> boolean)?,
	sndCtrl: any?
)
	cameraController = camCtrl
	movementController = moveCtrl
	hudController = hudCtrl
	animationController = animCtrl
	vfxController = vfxCtrl
	soundController = sndCtrl
	isShopOpenFn = checkShopOpen

	local function canFireM1FromMouse(): boolean
		if UserInputService:GetFocusedTextBox() ~= nil then
			return false
		end
		if isShopOpenFn and isShopOpenFn() then
			return false
		end
		if isPointerOverGuiButton() then
			return false
		end
		return true
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if canFireM1FromMouse() then
				SkillController.TriggerSkill("Basic", true)
			end
			return
		end

		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end

		if input.KeyCode == Enum.KeyCode.ButtonR2 then
			SkillController.TriggerSkill("Basic", true)
		elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonL2 then
			SkillController.TriggerSkill("Punch", true)
		elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonL1 then
			SkillController.TriggerSkill("Slam", true)
		elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR1 then
			SkillController.TriggerSkill("Guard", true)
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonY then
			SkillController.TriggerSkill("Ultimate", true)
		elseif input.KeyCode == Enum.KeyCode.B or input.KeyCode == Enum.KeyCode.DPadUp then
			onToggleShop()
		elseif input.KeyCode == Enum.KeyCode.H then
			if hudController then
				hudController.ToggleControlsHint()
			end
		end
	end)

	local mouse = localPlayer:GetMouse()
	mouse.Button1Down:Connect(function()
		if canFireM1FromMouse() then
			SkillController.TriggerSkill("Basic", true)
		end
	end)
	mouse.Button1Up:Connect(function()
		SkillController.TriggerSkill("Basic", false)
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			SkillController.TriggerSkill("Basic", false)
		elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonL2 then
			SkillController.TriggerSkill("Punch", false)
		elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonL1 then
			SkillController.TriggerSkill("Slam", false)
		elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR1 then
			SkillController.TriggerSkill("Guard", false)
		end
	end)

	UserInputService.WindowFocusReleased:Connect(function()
		holdingM1 = false
		if activeChargeSlot then
			releaseChargeBlitz()
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		for _, cdKey in ipairs({ "PunchCooldown", "SlamCooldown", "GuardCooldown" }) do
			local cur = tonumber(currentCombatState[cdKey]) or 0
			if cur > 0 then
				currentCombatState[cdKey] = math.max(0, cur - dt)
			end
		end

		if holdingM1 then
			tryBasicComboAttack()
		end

		if activeChargeSlot then
			local def = CharacterConfig.Get(currentCharId)
			local cfg = resolveSlotConfigAndCdKey(def, activeChargeSlot)
			local maxT = (cfg and cfg.MaxChargeTime) or 1.0
			local alpha = math.clamp((os.clock() - activeChargeStart) / maxT, 0, 1)
			local char = localPlayer.Character
			if animationController and char then
				animationController.SetLoop(char, "PunchCharge", currentCharId, alpha)
			end
			if hudController then
				hudController.SetChargeBar(true, alpha)
			end
		end

		local now = os.clock()
		if now < ultAimSteerUntil then
			local root = getRoot()
			local aimDir = cameraController.GetAimDirection()
			local flat = Vector3.new(aimDir.X, 0, aimDir.Z)
			if flat.Magnitude > 0.05 then
				flat = flat.Unit
				if root then
					root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
				end
				if now - lastUltSteerSend >= 0.10 then
					lastUltSteerSend = now
					Remotes.Get().UltMove:FireServer(flat)
				end
			end
		end
	end)
end

return SkillController
