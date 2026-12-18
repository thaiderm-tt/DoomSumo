--!strict
-- Client Skill Input Controller (PC Mouse/Keyboard + Gamepad + Mobile Touch bridge).
-- Handles hold-to-charge Punch, Recovery Slam Leap, Guard, & Ultimate Meteor Targeting Ring.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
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

-- Charging Punch state
local isChargingPunch = false
local punchChargeStart = 0

-- Ultimate Targeting Ring state
local isUltTargeting = false
local ultEndTime = 0
local ultTargetPos = Vector3.new(0, 100, 0)
local ultRingPart: Part? = nil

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

local function destroyUltRing()
	if ultRingPart then
		ultRingPart:Destroy()
		ultRingPart = nil
	end
end

local function ensureUltRing(color: Color3, radius: number): Part
	if ultRingPart and ultRingPart.Parent then
		return ultRingPart
	end
	local p = Instance.new("Part")
	p.Name = "UltTargetRing"
	p.Size = Vector3.new(0.4, radius * 2, radius * 2)
	p.Shape = Enum.PartType.Cylinder
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Transparency = 0.52
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = Workspace
	ultRingPart = p
	return p
end

local function confirmUltimateDrop()
	if not isUltTargeting then
		return
	end
	isUltTargeting = false
	destroyUltRing()
	if hudController then
		hudController.SetUltTargeting(false)
	end
	local char = localPlayer.Character
	if animationController and char then
		animationController.SetLoop(char, nil, currentCharId)
		animationController.PlayAction(char, "UltImpact", currentCharId)
	end
	if movementController then
		movementController.ExitUltHover(ultTargetPos)
	end
	Remotes.Get().UseSkill:FireServer("Ultimate", {
		Phase = "Impact",
		Position = ultTargetPos,
	})
end

local function releasePunch()
	if not isChargingPunch then
		return
	end
	isChargingPunch = false
	if movementController then
		movementController.SetCharging(false)
	end
	if hudController then
		hudController.SetChargeBar(false)
	end

	local def = CharacterConfig.Get(currentCharId)
	local cfg = def.Skills.Punch
	local held = os.clock() - punchChargeStart
	local alpha = math.clamp(held / cfg.MaxChargeTime, 0, 1)

	local aimDir = cameraController.GetAimDirection()
	local flatAim = Vector3.new(aimDir.X, aimDir.Y * 0.45, aimDir.Z)
	if flatAim.Magnitude < 0.05 then
		local root = getRoot()
		flatAim = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	end
	flatAim = flatAim.Unit

	local char = localPlayer.Character
	if animationController and char then
		animationController.SetLoop(char, nil, currentCharId)
		animationController.PlayAction(char, "PunchDash", currentCharId, cfg.DashTime)
	end

	local speed = cfg.MinSpeed + (cfg.MaxSpeed - cfg.MinSpeed) * alpha
	Remotes.Get().UseSkill:FireServer("Punch", {
		Phase = "Start",
		Direction = flatAim,
		ChargeAlpha = alpha,
	})

	movementController.StartDash(flatAim, speed, cfg.DashTime, function(dir: Vector3, impactPos: Vector3?)
		Remotes.Get().UseSkill:FireServer("Punch", {
			Phase = "HitCheck",
			Direction = dir,
			ChargeAlpha = alpha,
			ImpactPosition = impactPos,
		})
	end, cfg.HitboxRadius)
end

local function tryBasicComboAttack()
	local root = getRoot()
	local char = localPlayer.Character
	if not root or not char or isChargingPunch or isUltTargeting then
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
	m1CooldownUntil = now + (if isFinisher then Constants.M1_FINISHER_COOLDOWN else Constants.M1_SWING_COOLDOWN)

	local aimDir = cameraController.GetAimDirection()
	local flatAim = Vector3.new(aimDir.X, 0, aimDir.Z)
	if flatAim.Magnitude > 0.05 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flatAim.Unit)
	end

	if animationController then
		animationController.PlayAction(char, "M1_" .. tostring(localComboStep), currentCharId)
	end
	if vfxController then
		vfxController.PlayLocalM1Swing(char, currentCharId, localComboStep, aimDir)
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
	local def = CharacterConfig.Get(currentCharId)

	-- If hovering in Ultimate, M1 or R triggers the drop immediately
	if isUltTargeting then
		if isDown and (slot == "Basic" or slot == "Ultimate") then
			confirmUltimateDrop()
		end
		return
	end

	if slot == "Basic" then
		holdingM1 = isDown
		if isDown then
			tryBasicComboAttack()
		end
	elseif slot == "Punch" then
		if isDown then
			if (tonumber(currentCombatState.PunchCooldown) or 0) <= 0.1 and not isChargingPunch then
				isChargingPunch = true
				punchChargeStart = os.clock()
				if movementController then
					movementController.SetCharging(true)
				end
				local char = localPlayer.Character
				if animationController and char then
					animationController.SetLoop(char, "PunchCharge", currentCharId, 0)
				end
				if hudController then
					hudController.SetChargeBar(true, 0)
				end
				Remotes.Get().UseSkill:FireServer("Punch", { Phase = "ChargeStart" })
			end
		else
			releasePunch()
		end
	elseif slot == "Slam" then
		if isDown and (tonumber(currentCombatState.SlamCooldown) or 0) <= 0.1 then
			local aimDir = cameraController.GetAimDirection()
			local cfg = def.Skills.Slam
			local char = localPlayer.Character
			if animationController and char then
				animationController.SetLoop(char, "SlamLeap", currentCharId, 0, 1.6)
			end
			Remotes.Get().UseSkill:FireServer("Slam", {
				Phase = "Launch",
				Direction = aimDir,
			})
			movementController.StartSlamLeap(cfg.LaunchUp, cfg.LaunchForward, aimDir, function(impactPos: Vector3)
				Remotes.Get().UseSkill:FireServer("Slam", {
					Phase = "Impact",
					Position = impactPos,
				})
			end)
		end
	elseif slot == "Guard" then
		if isDown and (tonumber(currentCombatState.GuardCooldown) or 0) <= 0.1 then
			local cfg = def.Skills.Guard
			if movementController then
				movementController.SetGuarding(true)
			end
			local char = localPlayer.Character
			if animationController and char then
				animationController.SetLoop(char, "Guard", currentCharId, 0, cfg.Duration)
			end
			Remotes.Get().UseSkill:FireServer("Guard", {})
			task.delay(cfg.Duration, function()
				if movementController then
					movementController.SetGuarding(false)
				end
			end)
		end
	elseif slot == "Ultimate" then
		if isDown and (tonumber(currentCombatState.UltCharge) or 0) >= 100 then
			isChargingPunch = false
			if movementController then
				movementController.SetCharging(false)
			end
			if hudController then
				hudController.SetChargeBar(false)
			end
			isUltTargeting = true
			ultEndTime = os.clock() + def.Skills.Ultimate.AirDuration
			ultTargetPos = root.Position
			local char = localPlayer.Character
			if animationController and char then
				animationController.SetLoop(char, "UltHover", currentCharId, 0, def.Skills.Ultimate.AirDuration + 0.5)
			end
			movementController.EnterUltHover()
			Remotes.Get().UseSkill:FireServer("Ultimate", { Phase = "Start" })
		end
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
	checkShopOpen: (() -> boolean)?
)
	cameraController = camCtrl
	movementController = moveCtrl
	hudController = hudCtrl
	animationController = animCtrl
	vfxController = vfxCtrl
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

	-- Un-blockable M1 via both InputBegan (ignoring false ClickToMove gameProcessed!) and Mouse.Button1Down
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
		end
	end)

	UserInputService.WindowFocusReleased:Connect(function()
		holdingM1 = false
		if isChargingPunch then
			releasePunch()
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		-- Local smooth cooldown countdown between server sync ticks
		for _, cdKey in ipairs({ "PunchCooldown", "SlamCooldown", "GuardCooldown" }) do
			local cur = tonumber(currentCombatState[cdKey]) or 0
			if cur > 0 then
				currentCombatState[cdKey] = math.max(0, cur - dt)
			end
		end

		if holdingM1 then
			tryBasicComboAttack()
		end

		if isChargingPunch then
			local def = CharacterConfig.Get(currentCharId)
			local held = os.clock() - punchChargeStart
			local alpha = math.clamp(held / def.Skills.Punch.MaxChargeTime, 0, 1)
			local char = localPlayer.Character
			if animationController and char then
				animationController.SetLoop(char, "PunchCharge", currentCharId, alpha)
			end
			if hudController then
				hudController.SetChargeBar(true, alpha)
			end
		end

		if isUltTargeting then
			local now = os.clock()
			if now >= ultEndTime then
				confirmUltimateDrop()
				return
			end
			local def = CharacterConfig.Get(currentCharId)
			ultTargetPos = cameraController.GetAimRaycast(180)
			local ring = ensureUltRing(def.PrimaryColor, def.Skills.Ultimate.Radius)
			ring.CFrame = CFrame.new(ultTargetPos + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90))
			if hudController then
				hudController.SetUltTargeting(true, ultEndTime - now)
			end
		end
	end)
end

return SkillController
