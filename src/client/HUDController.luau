--!strict
-- Sleek Dark-Anime HUD for Anime Doom Sumo:
-- • Self Health Bar (Gradient Fill, White Ghost Trail, Damage Shake, KB Mult Badge, Critical Warning)
-- • Full-Screen Non-Blocking Danger Red Heartbeat Edge Vignette
-- • Target Enemy Lock-On HP Bar + Center Anime Hit Marker + Escalating Hit Combo Counter
-- • Smooth Overhead Enemy & Dummy HP Billboard Bars
-- • Top Status/Coins/Shop Bar, Bottom 5-Skill Bar, Charge Bar, Tech Popups, Kill Feed, & Mobile Buttons

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)

local HUDController = {}

local localPlayer = Players.LocalPlayer
local screenGui: ScreenGui? = nil

-- Top / Skill / Tech UI elements
local roundLabel: TextLabel? = nil
local coinsLabel: TextLabel? = nil
local koDeathLabel: TextLabel? = nil
local fighterLabel: TextLabel? = nil
local empowerBanner: TextLabel? = nil
local sprintBadge: TextLabel? = nil
local spawnShieldBanner: TextLabel? = nil
local crosshairDot: Frame? = nil
local respawnOverlay: Frame? = nil
local respawnTitleLbl: TextLabel? = nil
local respawnSubLbl: TextLabel? = nil
local stallLabel: TextLabel? = nil
local stallStaminaFill: Frame? = nil
local techPopupLabel: TextLabel? = nil
local ultTargetBanner: TextLabel? = nil
local oobBanner: TextLabel? = nil
local soundControllerRef: any = nil
local lastOOBCeil = 0
local controlsStrip: TextLabel? = nil
local feedContainer: Frame? = nil
local chargeFrame: Frame? = nil
local chargeFill: Frame? = nil

-- Self Health Bar & Danger Vignette elements
local selfHpContainer: Frame? = nil
local selfHpStroke: UIStroke? = nil
local selfHpFill: Frame? = nil
local selfHpGhost: Frame? = nil
local selfHpGradient: UIGradient? = nil
local selfHpText: TextLabel? = nil
local selfKbBadge: TextLabel? = nil
local selfDangerLabel: TextLabel? = nil
local vignetteEdges: { Frame } = {}

local currentSelfHP = Constants.MAX_HP
local currentSelfMaxHP = Constants.MAX_HP
local selfBarBasePos = UDim2.new(0.5, 0, 1, -142)
local selfShakeUntil = 0

-- Target Lock-On HP Bar, Hit Marker & Combo Counter
local targetCard: Frame? = nil
local targetNameLbl: TextLabel? = nil
local targetHpFill: Frame? = nil
local targetHpGhost: Frame? = nil
local targetHpText: TextLabel? = nil
local targetKbTag: TextLabel? = nil
local targetHideAt = 0

local hitMarkerContainer: Frame? = nil
local hitMarkerTicks: { Frame } = {}
local hitMarkerToken = 0

local comboContainer: Frame? = nil
local comboCountLbl: TextLabel? = nil
local comboSubLbl: TextLabel? = nil
local hitComboCount = 0
local hitComboExpiresAt = 0

-- Overhead HP Bar tracking
type OverheadRef = {
	Gui: BillboardGui,
	Fill: Frame,
	Ghost: Frame,
	Gradient: UIGradient,
	KbLabel: TextLabel,
	LastHP: number,
}
local overheadBars: { [Model]: OverheadRef } = {}

local skillCards: {
	[string]: {
		Frame: Frame,
		NameLabel: TextLabel,
		CooldownOverlay: Frame,
		CooldownText: TextLabel,
		Stroke: UIStroke,
	},
} = {}

local m1SubLabel: TextLabel? = nil
local ultFillBar: Frame? = nil
local currentAccent = Color3.fromRGB(220, 45, 45)
local controlsVisible = true
local techPopupToken = 0

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
	return s
end

local function getHPColorSequence(frac: number): ColorSequence
	if frac > 0.62 then
		return ColorSequence.new(Color3.fromRGB(45, 225, 130), Color3.fromRGB(95, 248, 165))
	elseif frac > 0.35 then
		return ColorSequence.new(Color3.fromRGB(255, 185, 40), Color3.fromRGB(255, 125, 35))
	else
		return ColorSequence.new(Color3.fromRGB(235, 32, 48), Color3.fromRGB(255, 88, 72))
	end
end

local function createSkillCard(parent: Instance, order: number, keyBind: string, defaultName: string)
	local card = Instance.new("Frame")
	card.Name = "Skill_" .. keyBind
	card.LayoutOrder = order
	card.Size = UDim2.fromOffset(92, 86)
	card.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
	card.BackgroundTransparency = 0.12
	card.Parent = parent
	makeCorner(card, 10)
	local stroke = makeStroke(card, Color3.fromRGB(70, 75, 95), 2)

	local keyBadge = Instance.new("TextLabel")
	keyBadge.Size = UDim2.new(1, -10, 0, 20)
	keyBadge.Position = UDim2.fromOffset(5, 4)
	keyBadge.BackgroundTransparency = 1
	keyBadge.Font = Enum.Font.GothamBlack
	keyBadge.Text = keyBind
	keyBadge.TextColor3 = Color3.fromRGB(255, 215, 95)
	keyBadge.TextSize = 13
	keyBadge.TextXAlignment = Enum.TextXAlignment.Left
	keyBadge.Parent = card

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -10, 0, 38)
	nameLbl.Position = UDim2.fromOffset(5, 24)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.Text = defaultName
	nameLbl.TextColor3 = Color3.fromRGB(240, 244, 255)
	nameLbl.TextWrapped = true
	nameLbl.TextScaled = true
	nameLbl.Parent = card

	local cdOverlay = Instance.new("Frame")
	cdOverlay.Size = UDim2.fromScale(1, 1)
	cdOverlay.BackgroundColor3 = Color3.fromRGB(8, 10, 14)
	cdOverlay.BackgroundTransparency = 0.25
	cdOverlay.Visible = false
	cdOverlay.ZIndex = 3
	cdOverlay.Parent = card
	makeCorner(cdOverlay, 10)

	local cdText = Instance.new("TextLabel")
	cdText.Size = UDim2.fromScale(1, 1)
	cdText.BackgroundTransparency = 1
	cdText.Font = Enum.Font.GothamBlack
	cdText.Text = ""
	cdText.TextColor3 = Color3.fromRGB(255, 255, 255)
	cdText.TextSize = 22
	cdText.ZIndex = 4
	cdText.Parent = cdOverlay

	return {
		Frame = card,
		NameLabel = nameLbl,
		CooldownOverlay = cdOverlay,
		CooldownText = cdText,
		Stroke = stroke,
	}
end

local function updateSelfHealthVisual(newHP: number, maxHP: number, tookHit: boolean)
	local prevHP = currentSelfHP
	currentSelfHP = newHP
	currentSelfMaxHP = math.max(1, maxHP)
	local frac = math.clamp(newHP / currentSelfMaxHP, 0, 1)
	local kbMult = Constants.ComputeKnockbackMult(newHP, currentSelfMaxHP)

	if selfHpFill then
		TweenService:Create(selfHpFill, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(frac, 1),
		}):Play()
	end
	if selfHpGhost then
		if newHP < prevHP then
			task.delay(0.14, function()
				if selfHpGhost then
					TweenService:Create(selfHpGhost, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Size = UDim2.fromScale(math.clamp(currentSelfHP / currentSelfMaxHP, 0, 1), 1),
					}):Play()
				end
			end)
		else
			selfHpGhost.Size = UDim2.fromScale(frac, 1)
		end
	end
	if selfHpGradient then
		selfHpGradient.Color = getHPColorSequence(frac)
	end
	if selfHpText then
		selfHpText.Text = string.format("HP  %d / %d", math.floor(newHP + 0.5), currentSelfMaxHP)
	end
	if selfKbBadge then
		selfKbBadge.Text = string.format("KB x%.2f", kbMult)
		if kbMult >= 1.9 then
			selfKbBadge.BackgroundColor3 = Color3.fromRGB(195, 28, 42)
			selfKbBadge.TextColor3 = Color3.fromRGB(255, 240, 240)
		elseif kbMult >= 1.45 then
			selfKbBadge.BackgroundColor3 = Color3.fromRGB(195, 105, 22)
			selfKbBadge.TextColor3 = Color3.fromRGB(255, 246, 220)
		else
			selfKbBadge.BackgroundColor3 = Color3.fromRGB(32, 38, 52)
			selfKbBadge.TextColor3 = Color3.fromRGB(185, 215, 255)
		end
	end

	if selfHpStroke then
		if tookHit then
			selfHpStroke.Color = Color3.fromRGB(255, 80, 80)
			selfShakeUntil = os.clock() + 0.32
			TweenService:Create(selfHpStroke, TweenInfo.new(0.35), {
				Color = if frac <= 0.35 then Color3.fromRGB(255, 55, 65) else Color3.fromRGB(85, 95, 125),
			}):Play()
		else
			selfHpStroke.Color = if frac <= 0.35 then Color3.fromRGB(255, 55, 65) else Color3.fromRGB(85, 95, 125)
		end
	end
end

local function ensureOverheadBar(model: Model, displayName: string): OverheadRef?
	local existing = overheadBars[model]
	if existing and existing.Gui.Parent then
		return existing
	end
	local adornee = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
	if not adornee or not adornee:IsA("BasePart") then
		return nil
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "AnimeOverheadHP"
	bb.Size = UDim2.fromOffset(152, 40)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	bb.MaxDistance = 95
	bb.AlwaysOnTop = false
	bb.Adornee = adornee
	bb.Parent = adornee

	local wrap = Instance.new("Frame")
	wrap.Size = UDim2.fromScale(1, 1)
	wrap.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	wrap.BackgroundTransparency = 0.2
	wrap.Parent = bb
	makeCorner(wrap, 8)
	makeStroke(wrap, Color3.fromRGB(75, 82, 108), 1.5)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(0.64, -6, 0, 16)
	nameLbl.Position = UDim2.fromOffset(6, 2)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.Text = displayName
	nameLbl.TextColor3 = Color3.fromRGB(240, 244, 255)
	nameLbl.TextSize = 11
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.Parent = wrap

	local kbLbl = Instance.new("TextLabel")
	kbLbl.Size = UDim2.new(0.36, -4, 0, 16)
	kbLbl.Position = UDim2.new(0.64, 0, 0, 2)
	kbLbl.BackgroundTransparency = 1
	kbLbl.Font = Enum.Font.GothamBlack
	kbLbl.Text = "KB x1.0"
	kbLbl.TextColor3 = Color3.fromRGB(185, 220, 255)
	kbLbl.TextSize = 10
	kbLbl.TextXAlignment = Enum.TextXAlignment.Right
	kbLbl.Parent = wrap

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, -12, 0, 12)
	barBg.Position = UDim2.new(0, 6, 1, -17)
	barBg.BackgroundColor3 = Color3.fromRGB(26, 28, 38)
	barBg.ClipsDescendants = true
	barBg.Parent = wrap
	makeCorner(barBg, 5)

	local ghost = Instance.new("Frame")
	ghost.Size = UDim2.fromScale(1, 1)
	ghost.BackgroundColor3 = Color3.fromRGB(255, 245, 210)
	ghost.ZIndex = 1
	ghost.Parent = barBg
	makeCorner(ghost, 5)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	fill.ZIndex = 2
	fill.Parent = barBg
	makeCorner(fill, 5)

	local grad = Instance.new("UIGradient")
	grad.Color = getHPColorSequence(1)
	grad.Parent = fill

	local ref: OverheadRef = {
		Gui = bb,
		Fill = fill,
		Ghost = ghost,
		Gradient = grad,
		KbLabel = kbLbl,
		LastHP = Constants.MAX_HP,
	}
	overheadBars[model] = ref
	return ref
end

local function updateOverheadBar(model: Model, displayName: string)
	local hp = tonumber(model:GetAttribute("HP")) or Constants.MAX_HP
	local maxHp = tonumber(model:GetAttribute("MaxHP")) or Constants.MAX_HP
	local ref = ensureOverheadBar(model, displayName)
	if not ref then
		return
	end

	local frac = math.clamp(hp / math.max(1, maxHp), 0, 1)
	if math.abs(hp - ref.LastHP) > 0.25 then
		local dropped = hp < ref.LastHP
		ref.LastHP = hp
		TweenService:Create(ref.Fill, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(frac, 1),
		}):Play()
		if dropped then
			task.delay(0.15, function()
				if ref.Ghost.Parent then
					TweenService:Create(ref.Ghost, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Size = UDim2.fromScale(frac, 1),
					}):Play()
				end
			end)
		else
			ref.Ghost.Size = UDim2.fromScale(frac, 1)
		end
	end

	ref.Gradient.Color = getHPColorSequence(frac)
	local kbMult = Constants.ComputeKnockbackMult(hp, maxHp)
	ref.KbLabel.Text = string.format("KB x%.1f", kbMult)
	if kbMult >= 1.85 then
		ref.KbLabel.TextColor3 = Color3.fromRGB(255, 85, 85)
	elseif kbMult >= 1.45 then
		ref.KbLabel.TextColor3 = Color3.fromRGB(255, 195, 75)
	else
		ref.KbLabel.TextColor3 = Color3.fromRGB(185, 220, 255)
	end
end

function HUDController.OnDealtDamage(payload: Types.HitFeedbackPayload)
	-- 1. Center Anime Hit Marker pop
	if hitMarkerContainer then
		hitMarkerToken += 1
		local myToken = hitMarkerToken
		local isHeavy = payload.IsHeavy
		local startSz = if isHeavy then 44 else 30
		local endSz = if isHeavy then 64 else 42
		hitMarkerContainer.Visible = true
		hitMarkerContainer.Size = UDim2.fromOffset(startSz, startSz)
		hitMarkerContainer.Rotation = if isHeavy then 12 else 0

		local col = if isHeavy then Color3.fromRGB(255, 210, 65) else Color3.fromRGB(255, 255, 255)
		for _, tick in ipairs(hitMarkerTicks) do
			tick.BackgroundColor3 = col
			tick.BackgroundTransparency = 0
		end

		TweenService:Create(hitMarkerContainer, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(endSz, endSz),
		}):Play()
		for _, tick in ipairs(hitMarkerTicks) do
			TweenService:Create(tick, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
		end
		task.delay(0.2, function()
			if hitMarkerContainer and hitMarkerToken == myToken then
				hitMarkerContainer.Visible = false
			end
		end)
	end

	-- 2. Escalating Hit Combo Counter
	local now = os.clock()
	if now <= hitComboExpiresAt then
		hitComboCount += 1
	else
		hitComboCount = 1
	end
	hitComboExpiresAt = now + 2.8

	if comboContainer and comboCountLbl and comboSubLbl then
		comboContainer.Visible = true
		comboCountLbl.Text = tostring(hitComboCount) .. " HIT" .. (if hitComboCount > 1 then "S!" else "!")
		if hitComboCount >= 8 then
			comboCountLbl.TextColor3 = Color3.fromRGB(255, 75, 95)
			comboSubLbl.Text = "UNSTOPPABLE!!"
		elseif hitComboCount >= 4 then
			comboCountLbl.TextColor3 = Color3.fromRGB(255, 205, 65)
			comboSubLbl.Text = "AWESOME COMBO!"
		else
			comboCountLbl.TextColor3 = Color3.fromRGB(115, 235, 255)
			comboSubLbl.Text = "KEEP PUNCHING!"
		end
		comboContainer.Size = UDim2.fromOffset(185, 58)
		TweenService:Create(comboContainer, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(165, 50),
		}):Play()
	end

	-- 3. Target Lock-On HP Bar (top-center)
	targetHideAt = now + 4.5
	if targetCard and targetNameLbl and targetHpFill and targetHpGhost and targetHpText and targetKbTag then
		targetCard.Visible = true
		local frac = math.clamp(payload.NewHP / math.max(1, payload.MaxHP), 0, 1)
		targetNameLbl.Text = payload.TargetName
		targetHpText.Text = string.format("%d / %d HP", payload.NewHP, payload.MaxHP)

		if payload.KBMult >= 1.85 then
			targetKbTag.Text = string.format("READY TO KO! KB x%.1f", payload.KBMult)
			targetKbTag.TextColor3 = Color3.fromRGB(255, 220, 70)
		else
			targetKbTag.Text = string.format("KB VULN x%.2f", payload.KBMult)
			targetKbTag.TextColor3 = Color3.fromRGB(255, 165, 95)
		end

		TweenService:Create(targetHpFill, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(frac, 1),
		}):Play()
		task.delay(0.14, function()
			if targetHpGhost then
				TweenService:Create(targetHpGhost, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = UDim2.fromScale(frac, 1),
				}):Play()
			end
		end)
	end
end

function HUDController.OnTookDamage(payload: Types.HitFeedbackPayload)
	updateSelfHealthVisual(payload.NewHP, payload.MaxHP, true)
end

function HUDController.ToggleControlsHint()
	controlsVisible = not controlsVisible
	if controlsStrip then
		controlsStrip.Visible = controlsVisible
	end
end

function HUDController.SetSoundController(sndCtrl: any)
	soundControllerRef = sndCtrl
end

function HUDController.UpdateState(profile: Types.PlayerProfile?, combat: { [string]: any }?)
	if profile then
		if coinsLabel then
			coinsLabel.Text = "Coins: " .. tostring(profile.Coins)
		end
		if koDeathLabel then
			koDeathLabel.Text = string.format("KO: %d  |  ตาย: %d", profile.RingOuts or 0, profile.Deaths or 0)
		end
		local def = CharacterConfig.Get(profile.EquippedCharacter)
		currentAccent = def.PrimaryColor

		if fighterLabel then
			fighterLabel.Text = "v17.0  |  [" .. def.Series .. "]  " .. def.DisplayName .. "  |  " .. def.WeaponName
			fighterLabel.TextColor3 = def.PrimaryColor
		end

		if skillCards.Basic then
			skillCards.Basic.NameLabel.Text = def.Skills.Basic.Name
			skillCards.Basic.Stroke.Color = def.PrimaryColor
		end
		if skillCards.Punch then
			skillCards.Punch.NameLabel.Text = def.Skills.Punch.Name
			skillCards.Punch.Stroke.Color = def.PrimaryColor
		end
		if skillCards.Slam then
			skillCards.Slam.NameLabel.Text = def.Skills.Slam.Name
			skillCards.Slam.Stroke.Color = def.PrimaryColor
		end
		if skillCards.Guard then
			skillCards.Guard.NameLabel.Text = def.Skills.Guard.Name
			skillCards.Guard.Stroke.Color = def.PrimaryColor
		end
		if skillCards.Ultimate then
			skillCards.Ultimate.NameLabel.Text = def.Skills.Ultimate.Name
		end
	end

	if combat then
		if combat.HP ~= nil and combat.MaxHP ~= nil then
			local hp = tonumber(combat.HP) or Constants.MAX_HP
			local maxHp = tonumber(combat.MaxHP) or Constants.MAX_HP
			updateSelfHealthVisual(hp, maxHp, false)
		end

		local function updateCdCard(key: string, cdVal: number)
			local card = skillCards[key]
			if not card then
				return
			end
			if cdVal > 0.05 then
				card.CooldownOverlay.Visible = true
				card.CooldownText.Text = string.format("%.1f", cdVal)
			else
				card.CooldownOverlay.Visible = false
			end
		end

		updateCdCard("Punch", tonumber(combat.PunchCooldown) or 0)
		updateCdCard("Slam", tonumber(combat.SlamCooldown) or 0)
		updateCdCard("Guard", tonumber(combat.GuardCooldown) or 0)

		local ultPct = math.clamp(tonumber(combat.UltCharge) or 0, 0, 100)
		if ultFillBar then
			ultFillBar.Size = UDim2.fromScale(ultPct / 100, 1)
			ultFillBar.BackgroundColor3 = if ultPct >= 100 then Color3.fromRGB(255, 215, 65) else currentAccent
		end
		if skillCards.Ultimate then
			skillCards.Ultimate.CooldownOverlay.Visible = ultPct < 100
			skillCards.Ultimate.CooldownText.Text = tostring(math.floor(ultPct)) .. "%"
			skillCards.Ultimate.Stroke.Color = if ultPct >= 100 then Color3.fromRGB(255, 215, 65) else Color3.fromRGB(70, 75, 95)
		end

		local empLeft = tonumber(combat.EmpoweredLeft) or 0
		if empowerBanner then
			empowerBanner.Visible = empLeft > 0.1
			if empLeft > 0.1 then
				empowerBanner.Text = string.format("EMPOWERED! +38%% KNOCKBACK (%.1fs)", empLeft)
			end
		end
	end
end

function HUDController.UpdateRound(roundState: Types.RoundState)
	if not roundLabel then
		return
	end
	if roundState.Phase == "Active" then
		roundLabel.Text = string.format("%s  |  %ds", roundState.Message, roundState.TimeLeft)
		roundLabel.TextColor3 = Color3.fromRGB(255, 225, 115)
	elseif roundState.Phase == "Intermission" then
		roundLabel.Text = roundState.Message
		roundLabel.TextColor3 = Color3.fromRGB(140, 225, 255)
	elseif roundState.Phase == "RoundEnd" then
		roundLabel.Text = roundState.Message
		roundLabel.TextColor3 = Color3.fromRGB(130, 255, 155)
	else
		roundLabel.Text = roundState.Message
		roundLabel.TextColor3 = Color3.fromRGB(235, 240, 255)
	end
end

function HUDController.AddFeed(text: string, color: Color3?)
	if not feedContainer then
		return
	end
	local item = Instance.new("TextLabel")
	item.Size = UDim2.new(1, 0, 0, 24)
	item.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	item.BackgroundTransparency = 0.28
	item.Font = Enum.Font.GothamBold
	item.Text = "  " .. text
	item.TextColor3 = color or Color3.fromRGB(255, 235, 160)
	item.TextSize = 13
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.Parent = feedContainer
	makeCorner(item, 6)

	local items = feedContainer:GetChildren()
	if #items > 5 then
		for _, child in ipairs(items) do
			if child:IsA("TextLabel") then
				child:Destroy()
				break
			end
		end
	end

	task.delay(5.5, function()
		if item and item.Parent then
			TweenService:Create(item, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			task.wait(0.45)
			if item.Parent then
				item:Destroy()
			end
		end
	end)
end

function HUDController.ShowTechPopup(text: string, color: Color3?)
	if not techPopupLabel then
		return
	end
	techPopupToken += 1
	local myToken = techPopupToken
	techPopupLabel.Text = text
	techPopupLabel.TextColor3 = color or Color3.fromRGB(95, 235, 255)
	techPopupLabel.Visible = true
	techPopupLabel.TextTransparency = 0

	task.delay(1.15, function()
		if techPopupLabel and techPopupToken == myToken then
			techPopupLabel.Visible = false
		end
	end)
end

function HUDController.SetSprintIndicator(active: boolean)
	if not sprintBadge then
		return
	end
	sprintBadge.Visible = active
end

function HUDController.PulseM1Card(step: number)
	local card = skillCards.Basic
	if not card then
		return
	end
	local isFinisher = (step == 4)
	card.Stroke.Color = if isFinisher then Color3.fromRGB(255, 220, 70) else Color3.fromRGB(255, 255, 255)
	card.Frame.BackgroundColor3 = if isFinisher then Color3.fromRGB(58, 34, 24) else Color3.fromRGB(36, 40, 56)
	if m1SubLabel then
		local tags = { "HIT 1", "HIT 2", "SPIN KICK", "SMASH!" }
		m1SubLabel.Text = tags[math.clamp(step, 1, 4)]
		m1SubLabel.TextColor3 = if isFinisher then Color3.fromRGB(255, 220, 75) else Color3.fromRGB(165, 225, 255)
	end
	TweenService:Create(card.Frame, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundColor3 = Color3.fromRGB(18, 20, 28),
	}):Play()
	TweenService:Create(card.Stroke, TweenInfo.new(0.22), {
		Color = currentAccent,
	}):Play()
end

function HUDController.SetStallIndicator(active: boolean, spotName: string?, duration: number?, staminaFrac: number?)
	if not stallLabel then
		return
	end
	stallLabel.Visible = active
	if active then
		local frac = math.clamp(staminaFrac or 1, 0, 1)
		stallLabel.Text = string.format("CLIMBING: %s  [W = Climb | Space = Wall Hop]", spotName or "Cliff Wall")
		if stallStaminaFill then
			stallStaminaFill.Size = UDim2.fromScale(frac, 1)
			if frac > 0.5 then
				stallStaminaFill.BackgroundColor3 = Color3.fromRGB(95, 255, 165)
			elseif frac > 0.25 then
				stallStaminaFill.BackgroundColor3 = Color3.fromRGB(255, 195, 55)
			else
				stallStaminaFill.BackgroundColor3 = Color3.fromRGB(255, 65, 80)
			end
		end
	end
end

function HUDController.SetChargeBar(visible: boolean, alpha: number?)
	if not chargeFrame or not chargeFill then
		return
	end
	chargeFrame.Visible = visible
	if visible then
		local a = math.clamp(alpha or 0, 0, 1)
		chargeFill.Size = UDim2.fromScale(a, 1)
		chargeFill.BackgroundColor3 = if a >= 0.9 then Color3.fromRGB(255, 90, 60) else currentAccent
	end
end

function HUDController.SetUltTargeting(active: boolean, timeLeft: number?)
	if not ultTargetBanner then
		return
	end
	ultTargetBanner.Visible = active
	if active then
		ultTargetBanner.Text = string.format("METEOR AIM! Click M1 / Press R to Strike (%.1fs)", math.max(0, timeLeft or 0))
	end
end

function HUDController.SetCrosshairVisible(visible: boolean)
	if crosshairDot then
		crosshairDot.Visible = visible
	end
end

function HUDController.SetPlayerMode(data: { [string]: any })
	local mode = tostring(data.Mode or "Menu")
	if screenGui then
		screenGui.Enabled = (mode == "Playing" or mode == "Dead")
	end
	if koDeathLabel and (data.KOs ~= nil or data.Deaths ~= nil) then
		koDeathLabel.Text = string.format("KO: %d  |  ตาย: %d", tonumber(data.KOs) or 0, tonumber(data.Deaths) or 0)
	end
	if spawnShieldBanner then
		spawnShieldBanner.Visible = (mode == "Playing" and data.HasSpawnShield == true)
	end
	if respawnOverlay then
		respawnOverlay.Visible = (mode == "Dead")
		if mode == "Dead" then
			local paused = data.RespawnPaused == true
			local left = tonumber(data.RespawnLeft) or 0
			if respawnTitleLbl then
				if paused then
					respawnTitleLbl.Text = "⏸ หยุดเวลานับถอยหลังเกิด"
					respawnTitleLbl.TextColor3 = Color3.fromRGB(120, 225, 255)
				else
					respawnTitleLbl.Text = string.format("เกิดใหม่ใน %.1f วิ...", math.max(0, left))
					respawnTitleLbl.TextColor3 = Color3.fromRGB(255, 215, 85)
				end
			end
			if respawnSubLbl then
				respawnSubLbl.Text = if paused
					then "กำลังเลือกตัวละครในร้านค้า — ปิดร้านเมื่อเลือกเสร็จเพื่อเกิดทันที!"
					else "กด [B] หรือปุ่มด้านล่างเพื่อเปลี่ยนตัวละคร (จะหยุดเวลาเกิดให้อัตโนมัติ)"
			end
		end
	end
end

function HUDController.Init(
	onTouchSkill: (string, boolean) -> (),
	onToggleShop: () -> (),
	onToggleSprint: (() -> ())?,
	onToggleAFK: (() -> ())?,
	onOpenMenu: (() -> ())?,
	onOpenSettings: (() -> ())?
)
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("DoomSumoHUD")
	if existing then
		existing:Destroy()
	end

	-- Full-screen Danger Vignette ScreenGui (non-blocking, IgnoreGuiInset = true)
	local oldVig = playerGui:FindFirstChild("DoomSumoVignette")
	if oldVig then
		oldVig:Destroy()
	end
	local vigGui = Instance.new("ScreenGui")
	vigGui.Name = "DoomSumoVignette"
	vigGui.ResetOnSpawn = false
	vigGui.IgnoreGuiInset = true
	vigGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	vigGui.DisplayOrder = 1
	vigGui.Parent = playerGui

	table.clear(vignetteEdges)
	local edgeConfigs = {
		{ Size = UDim2.new(1, 0, 0, 95), Pos = UDim2.fromScale(0, 0), Rot = 90 },
		{ Size = UDim2.new(1, 0, 0, 115), Pos = UDim2.new(0, 0, 1, -115), Rot = 270 },
		{ Size = UDim2.new(0, 95, 1, 0), Pos = UDim2.fromScale(0, 0), Rot = 0 },
		{ Size = UDim2.new(0, 95, 1, 0), Pos = UDim2.new(1, -95, 0, 0), Rot = 180 },
	}
	for _, cfg in ipairs(edgeConfigs) do
		local edge = Instance.new("Frame")
		edge.Size = cfg.Size
		edge.Position = cfg.Pos
		edge.BackgroundColor3 = Color3.fromRGB(220, 18, 36)
		edge.BackgroundTransparency = 1
		edge.BorderSizePixel = 0
		edge.Active = false
		edge.Parent = vigGui

		local grad = Instance.new("UIGradient")
		grad.Rotation = cfg.Rot
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		grad.Parent = edge
		table.insert(vignetteEdges, edge)
	end

	-- Main HUD ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "DoomSumoHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 2
	gui.Parent = playerGui
	screenGui = gui

	-- 1. Top Bar (fits cleanly on all viewport widths without clipping [B] Shop)
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(0.95, 0, 0, 48)
	topBar.Position = UDim2.new(0.5, 0, 0, 8)
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	topBar.BackgroundTransparency = 0.18
	topBar.Parent = gui
	makeCorner(topBar, 12)
	makeStroke(topBar, Color3.fromRGB(70, 76, 98), 1.5)

	local rLbl = Instance.new("TextLabel")
	rLbl.Size = UDim2.new(0.32, 0, 1, 0)
	rLbl.Position = UDim2.fromOffset(14, 0)
	rLbl.BackgroundTransparency = 1
	rLbl.Font = Enum.Font.GothamBold
	rLbl.Text = "Anime Doom Sumo — Grand Colosseum"
	rLbl.TextColor3 = Color3.fromRGB(240, 244, 255)
	rLbl.TextSize = 14
	rLbl.TextTruncate = Enum.TextTruncate.AtEnd
	rLbl.TextXAlignment = Enum.TextXAlignment.Left
	rLbl.Parent = topBar
	roundLabel = rLbl

	local kdLbl = Instance.new("TextLabel")
	kdLbl.Size = UDim2.fromOffset(132, 34)
	kdLbl.Position = UDim2.new(1, -566, 0.5, -17)
	kdLbl.BackgroundColor3 = Color3.fromRGB(26, 28, 42)
	kdLbl.Font = Enum.Font.GothamBlack
	kdLbl.Text = "KO: 0  |  ตาย: 0"
	kdLbl.TextColor3 = Color3.fromRGB(135, 240, 185)
	kdLbl.TextSize = 13
	kdLbl.Parent = topBar
	makeCorner(kdLbl, 8)
	koDeathLabel = kdLbl

	local cLbl = Instance.new("TextLabel")
	cLbl.Size = UDim2.fromOffset(136, 34)
	cLbl.Position = UDim2.new(1, -426, 0.5, -17)
	cLbl.BackgroundColor3 = Color3.fromRGB(32, 30, 22)
	cLbl.Font = Enum.Font.GothamBlack
	cLbl.Text = "Coins: 0"
	cLbl.TextColor3 = Color3.fromRGB(255, 214, 82)
	cLbl.TextSize = 14
	cLbl.Parent = topBar
	makeCorner(cLbl, 8)
	coinsLabel = cLbl

	local afkBtn = Instance.new("TextButton")
	afkBtn.Size = UDim2.fromOffset(72, 34)
	afkBtn.Position = UDim2.new(1, -282, 0.5, -17)
	afkBtn.BackgroundColor3 = Color3.fromRGB(95, 62, 138)
	afkBtn.Font = Enum.Font.GothamBlack
	afkBtn.Text = "💤 AFK"
	afkBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	afkBtn.TextSize = 12
	afkBtn.Parent = topBar
	makeCorner(afkBtn, 8)
	afkBtn.Activated:Connect(function()
		if onToggleAFK then
			onToggleAFK()
		end
	end)

	local menuBtn = Instance.new("TextButton")
	menuBtn.Size = UDim2.fromOffset(58, 34)
	menuBtn.Position = UDim2.new(1, -204, 0.5, -17)
	menuBtn.BackgroundColor3 = Color3.fromRGB(54, 62, 86)
	menuBtn.Font = Enum.Font.GothamBlack
	menuBtn.Text = "🏠"
	menuBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	menuBtn.TextSize = 15
	menuBtn.Parent = topBar
	makeCorner(menuBtn, 8)
	menuBtn.Activated:Connect(function()
		if onOpenMenu then
			onOpenMenu()
		end
	end)

	local setBtn = Instance.new("TextButton")
	setBtn.Size = UDim2.fromOffset(38, 34)
	setBtn.Position = UDim2.new(1, -140, 0.5, -17)
	setBtn.BackgroundColor3 = Color3.fromRGB(54, 62, 86)
	setBtn.Font = Enum.Font.GothamBlack
	setBtn.Text = "⚙"
	setBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	setBtn.TextSize = 16
	setBtn.Parent = topBar
	makeCorner(setBtn, 8)
	setBtn.Activated:Connect(function()
		if onOpenSettings then
			onOpenSettings()
		end
	end)

	local shopBtn = Instance.new("TextButton")
	shopBtn.Size = UDim2.fromOffset(92, 34)
	shopBtn.Position = UDim2.new(1, -98, 0.5, -17)
	shopBtn.BackgroundColor3 = Color3.fromRGB(220, 70, 55)
	shopBtn.Font = Enum.Font.GothamBlack
	shopBtn.Text = "[B] Shop"
	shopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	shopBtn.TextSize = 13
	shopBtn.Parent = topBar
	makeCorner(shopBtn, 8)
	shopBtn.Activated:Connect(onToggleShop)

	-- Center Shift-Lock Crosshair Dot
	local xhair = Instance.new("Frame")
	xhair.Name = "ShiftLockCrosshair"
	xhair.Size = UDim2.fromOffset(8, 8)
	xhair.Position = UDim2.fromScale(0.5, 0.5)
	xhair.AnchorPoint = Vector2.new(0.5, 0.5)
	xhair.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	xhair.BackgroundTransparency = 0.15
	xhair.BorderSizePixel = 0
	xhair.Visible = false
	xhair.Parent = gui
	makeCorner(xhair, 4)
	makeStroke(xhair, Color3.fromRGB(16, 18, 28), 1.5)
	crosshairDot = xhair

	-- Spawn Shield Indicator Banner
	local shBanner = Instance.new("TextLabel")
	shBanner.Name = "SpawnShieldBanner"
	shBanner.Size = UDim2.fromOffset(420, 32)
	shBanner.Position = UDim2.new(0.5, -210, 0, 146)
	shBanner.BackgroundColor3 = Color3.fromRGB(18, 46, 68)
	shBanner.BackgroundTransparency = 0.12
	shBanner.Font = Enum.Font.GothamBlack
	shBanner.Text = "🛡 SPAWN SHIELD ACTIVE — ขยับตัวหรือโจมตีเพื่อเริ่มสู้!"
	shBanner.TextColor3 = Color3.fromRGB(125, 238, 255)
	shBanner.TextSize = 14
	shBanner.Visible = false
	shBanner.Parent = gui
	makeCorner(shBanner, 10)
	makeStroke(shBanner, Color3.fromRGB(95, 225, 255), 2)
	spawnShieldBanner = shBanner

	-- Fast Respawn Countdown Overlay (Pause when Shop opens + quick Swap / AFK buttons!)
	local rOverlay = Instance.new("Frame")
	rOverlay.Name = "RespawnOverlay"
	rOverlay.Size = UDim2.fromOffset(460, 162)
	rOverlay.Position = UDim2.fromScale(0.5, 0.42)
	rOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
	rOverlay.BackgroundColor3 = Color3.fromRGB(14, 16, 26)
	rOverlay.BackgroundTransparency = 0.08
	rOverlay.Visible = false
	rOverlay.ZIndex = 8
	rOverlay.Parent = gui
	makeCorner(rOverlay, 14)
	makeStroke(rOverlay, Color3.fromRGB(255, 195, 65), 2)
	respawnOverlay = rOverlay

	local rtLbl = Instance.new("TextLabel")
	rtLbl.Size = UDim2.new(1, -24, 0, 42)
	rtLbl.Position = UDim2.fromOffset(12, 12)
	rtLbl.BackgroundTransparency = 1
	rtLbl.Font = Enum.Font.GothamBlack
	rtLbl.Text = "เกิดใหม่ใน 3.0 วิ..."
	rtLbl.TextColor3 = Color3.fromRGB(255, 215, 85)
	rtLbl.TextSize = 28
	rtLbl.Parent = rOverlay
	respawnTitleLbl = rtLbl

	local rsLbl = Instance.new("TextLabel")
	rsLbl.Size = UDim2.new(1, -24, 0, 34)
	rsLbl.Position = UDim2.fromOffset(12, 56)
	rsLbl.BackgroundTransparency = 1
	rsLbl.Font = Enum.Font.GothamBold
	rsLbl.TextWrapped = true
	rsLbl.Text = "กด [B] หรือปุ่มด้านล่างเพื่อเปลี่ยนตัวละคร (จะหยุดเวลาเกิดให้อัตโนมัติ)"
	rsLbl.TextColor3 = Color3.fromRGB(215, 222, 240)
	rsLbl.TextSize = 13
	rsLbl.Parent = rOverlay
	respawnSubLbl = rsLbl

	local swapDeadBtn = Instance.new("TextButton")
	swapDeadBtn.Size = UDim2.fromOffset(250, 42)
	swapDeadBtn.Position = UDim2.fromOffset(20, 104)
	swapDeadBtn.BackgroundColor3 = Color3.fromRGB(52, 115, 225)
	swapDeadBtn.Font = Enum.Font.GothamBlack
	swapDeadBtn.Text = "🛒 เปลี่ยนตัวละคร (หยุดเวลาเกิด)"
	swapDeadBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	swapDeadBtn.TextSize = 14
	swapDeadBtn.Parent = rOverlay
	makeCorner(swapDeadBtn, 10)
	swapDeadBtn.Activated:Connect(onToggleShop)

	local afkDeadBtn = Instance.new("TextButton")
	afkDeadBtn.Size = UDim2.fromOffset(156, 42)
	afkDeadBtn.Position = UDim2.new(1, -176, 0, 104)
	afkDeadBtn.BackgroundColor3 = Color3.fromRGB(102, 66, 148)
	afkDeadBtn.Font = Enum.Font.GothamBlack
	afkDeadBtn.Text = "💤 พักก่อน (AFK)"
	afkDeadBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	afkDeadBtn.TextSize = 14
	afkDeadBtn.Parent = rOverlay
	makeCorner(afkDeadBtn, 10)
	afkDeadBtn.Activated:Connect(function()
		if onToggleAFK then
			onToggleAFK()
		end
	end)

	-- Fighter & Weapon Sub-badge
	local fLbl = Instance.new("TextLabel")
	fLbl.Size = UDim2.fromOffset(480, 26)
	fLbl.Position = UDim2.new(0.5, -240, 0, 64)
	fLbl.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	fLbl.BackgroundTransparency = 0.25
	fLbl.Font = Enum.Font.GothamBold
	fLbl.Text = "v8.0  |  [One Piece]  Monkey D. Luffy  |  Armament Haki Fists"
	fLbl.TextColor3 = Color3.fromRGB(220, 45, 45)
	fLbl.TextSize = 13
	fLbl.Parent = gui
	makeCorner(fLbl, 8)
	fighterLabel = fLbl

	-- Target Lock-On HP Bar (appears when hitting an opponent/dummy)
	local tCard = Instance.new("Frame")
	tCard.Size = UDim2.fromOffset(340, 46)
	tCard.Position = UDim2.new(0.5, -170, 0, 94)
	tCard.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	tCard.BackgroundTransparency = 0.14
	tCard.Visible = false
	tCard.Parent = gui
	makeCorner(tCard, 10)
	makeStroke(tCard, Color3.fromRGB(255, 130, 75), 1.5)
	targetCard = tCard

	local tName = Instance.new("TextLabel")
	tName.Size = UDim2.new(0.56, -8, 0, 18)
	tName.Position = UDim2.fromOffset(10, 4)
	tName.BackgroundTransparency = 1
	tName.Font = Enum.Font.GothamBlack
	tName.Text = "Target"
	tName.TextColor3 = Color3.fromRGB(255, 245, 235)
	tName.TextSize = 13
	tName.TextXAlignment = Enum.TextXAlignment.Left
	tName.Parent = tCard
	targetNameLbl = tName

	local tKb = Instance.new("TextLabel")
	tKb.Size = UDim2.new(0.44, -10, 0, 18)
	tKb.Position = UDim2.new(0.56, 0, 0, 4)
	tKb.BackgroundTransparency = 1
	tKb.Font = Enum.Font.GothamBlack
	tKb.Text = "KB VULN x1.00"
	tKb.TextColor3 = Color3.fromRGB(255, 175, 85)
	tKb.TextSize = 12
	tKb.TextXAlignment = Enum.TextXAlignment.Right
	tKb.Parent = tCard
	targetKbTag = tKb

	local tBarBg = Instance.new("Frame")
	tBarBg.Size = UDim2.new(1, -20, 0, 16)
	tBarBg.Position = UDim2.new(0, 10, 1, -21)
	tBarBg.BackgroundColor3 = Color3.fromRGB(28, 30, 40)
	tBarBg.ClipsDescendants = true
	tBarBg.Parent = tCard
	makeCorner(tBarBg, 6)

	local tGhost = Instance.new("Frame")
	tGhost.Size = UDim2.fromScale(1, 1)
	tGhost.BackgroundColor3 = Color3.fromRGB(255, 245, 200)
	tGhost.ZIndex = 1
	tGhost.Parent = tBarBg
	makeCorner(tGhost, 6)
	targetHpGhost = tGhost

	local tFill = Instance.new("Frame")
	tFill.Size = UDim2.fromScale(1, 1)
	tFill.BackgroundColor3 = Color3.fromRGB(255, 82, 65)
	tFill.ZIndex = 2
	tFill.Parent = tBarBg
	makeCorner(tFill, 6)
	targetHpFill = tFill

	local tHpTxt = Instance.new("TextLabel")
	tHpTxt.Size = UDim2.fromScale(1, 1)
	tHpTxt.BackgroundTransparency = 1
	tHpTxt.Font = Enum.Font.GothamBlack
	tHpTxt.Text = "100 / 100 HP"
	tHpTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
	tHpTxt.TextStrokeTransparency = 0.3
	tHpTxt.TextSize = 11
	tHpTxt.ZIndex = 3
	tHpTxt.Parent = tBarBg
	targetHpText = tHpTxt

	-- Center Anime Hit Marker (✕)
	local hmFrame = Instance.new("Frame")
	hmFrame.Size = UDim2.fromOffset(36, 36)
	hmFrame.Position = UDim2.fromScale(0.5, 0.5)
	hmFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	hmFrame.BackgroundTransparency = 1
	hmFrame.Active = false
	hmFrame.Visible = false
	hmFrame.Parent = gui
	hitMarkerContainer = hmFrame

	table.clear(hitMarkerTicks)
	local tickDefs = {
		{ Pos = UDim2.fromScale(0.22, 0.22), Rot = 45 },
		{ Pos = UDim2.fromScale(0.78, 0.22), Rot = -45 },
		{ Pos = UDim2.fromScale(0.22, 0.78), Rot = -45 },
		{ Pos = UDim2.fromScale(0.78, 0.78), Rot = 45 },
	}
	for _, td in ipairs(tickDefs) do
		local t = Instance.new("Frame")
		t.Size = UDim2.fromOffset(14, 4)
		t.Position = td.Pos
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Rotation = td.Rot
		t.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		t.BorderSizePixel = 0
		t.Parent = hmFrame
		makeCorner(t, 2)
		table.insert(hitMarkerTicks, t)
	end

	-- Escalating Hit Combo Counter (mid-right)
	local cBox = Instance.new("Frame")
	cBox.Size = UDim2.fromOffset(165, 50)
	cBox.Position = UDim2.new(1, -24, 0.44, 0)
	cBox.AnchorPoint = Vector2.new(1, 0.5)
	cBox.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
	cBox.BackgroundTransparency = 0.22
	cBox.Visible = false
	cBox.Parent = gui
	makeCorner(cBox, 10)
	makeStroke(cBox, Color3.fromRGB(255, 200, 70), 1.5)
	comboContainer = cBox

	-- Out-of-Bounds Countdown Warning Banner
	local oob = Instance.new("TextLabel")
	oob.Name = "OOBWarning"
	oob.Size = UDim2.fromOffset(470, 52)
	oob.Position = UDim2.new(0.5, -235, 0, 146)
	oob.BackgroundColor3 = Color3.fromRGB(165, 22, 30)
	oob.BackgroundTransparency = 0.14
	oob.Font = Enum.Font.GothamBlack
	oob.Text = "OUT OF BOUNDS! RETURN TO ARENA (5.0s)"
	oob.TextColor3 = Color3.fromRGB(255, 240, 220)
	oob.TextStrokeTransparency = 0.2
	oob.TextSize = 18
	oob.Visible = false
	oob.Parent = gui
	makeCorner(oob, 12)
	makeStroke(oob, Color3.fromRGB(255, 195, 80), 2)
	oobBanner = oob

	local cMain = Instance.new("TextLabel")
	cMain.Size = UDim2.new(1, -12, 0, 28)
	cMain.Position = UDim2.fromOffset(6, 3)
	cMain.BackgroundTransparency = 1
	cMain.Font = Enum.Font.GothamBlack
	cMain.Text = "2 HITS!"
	cMain.TextColor3 = Color3.fromRGB(115, 235, 255)
	cMain.TextSize = 22
	cMain.Parent = cBox
	comboCountLbl = cMain

	local cSub = Instance.new("TextLabel")
	cSub.Size = UDim2.new(1, -12, 0, 16)
	cSub.Position = UDim2.fromOffset(6, 31)
	cSub.BackgroundTransparency = 1
	cSub.Font = Enum.Font.GothamBold
	cSub.Text = "KEEP PUNCHING!"
	cSub.TextColor3 = Color3.fromRGB(235, 240, 255)
	cSub.TextSize = 11
	cSub.Parent = cBox
	comboSubLbl = cSub

	-- 2. Kill Feed (Top Right)
	local feed = Instance.new("Frame")
	feed.Size = UDim2.fromOffset(300, 140)
	feed.Position = UDim2.new(1, -16, 0, 72)
	feed.AnchorPoint = Vector2.new(1, 0)
	feed.BackgroundTransparency = 1
	feed.Parent = gui
	feedContainer = feed

	local feedLayout = Instance.new("UIListLayout")
	feedLayout.Padding = UDim.new(0, 4)
	feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	feedLayout.Parent = feed

	-- 3. Bottom Ability Bar
	local skillBar = Instance.new("Frame")
	skillBar.Size = UDim2.fromOffset(500, 92)
	skillBar.Position = UDim2.new(0.5, -250, 1, -110)
	skillBar.BackgroundTransparency = 1
	skillBar.Parent = gui

	local barLayout = Instance.new("UIListLayout")
	barLayout.FillDirection = Enum.FillDirection.Horizontal
	barLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	barLayout.Padding = UDim.new(0, 10)
	barLayout.Parent = skillBar

	skillCards.Basic = createSkillCard(skillBar, 1, "M1", "Basic")
	skillCards.Punch = createSkillCard(skillBar, 2, "Q", "Punch")
	skillCards.Slam = createSkillCard(skillBar, 3, "E", "Slam")
	skillCards.Guard = createSkillCard(skillBar, 4, "F", "Guard")
	skillCards.Ultimate = createSkillCard(skillBar, 5, "R", "Ultimate")

	-- Clean MELEE tag on M1 card (no 4-dot ammo gauge!)
	local meleeSub = Instance.new("TextLabel")
	meleeSub.Size = UDim2.new(1, -10, 0, 14)
	meleeSub.Position = UDim2.new(0, 5, 1, -18)
	meleeSub.BackgroundTransparency = 1
	meleeSub.Font = Enum.Font.GothamBlack
	meleeSub.Text = "MELEE"
	meleeSub.TextColor3 = Color3.fromRGB(155, 175, 210)
	meleeSub.TextSize = 10
	meleeSub.Parent = skillCards.Basic.Frame
	m1SubLabel = meleeSub

	local ultBg = Instance.new("Frame")
	ultBg.Size = UDim2.new(1, -12, 0, 8)
	ultBg.Position = UDim2.new(0, 6, 1, -14)
	ultBg.BackgroundColor3 = Color3.fromRGB(36, 40, 52)
	ultBg.Parent = skillCards.Ultimate.Frame
	makeCorner(ultBg, 3)

	local uFill = Instance.new("Frame")
	uFill.Size = UDim2.fromScale(0, 1)
	uFill.BackgroundColor3 = Color3.fromRGB(220, 45, 45)
	uFill.Parent = ultBg
	makeCorner(uFill, 3)
	ultFillBar = uFill

	-- 4. Beautiful Self Health Bar (directly above Skill Bar)
	local hpBox = Instance.new("Frame")
	hpBox.Name = "SelfHealthBar"
	hpBox.Size = UDim2.fromOffset(396, 26)
	hpBox.Position = selfBarBasePos
	hpBox.AnchorPoint = Vector2.new(0.5, 0)
	hpBox.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	hpBox.Parent = gui
	makeCorner(hpBox, 9)
	selfHpStroke = makeStroke(hpBox, Color3.fromRGB(85, 95, 125), 2)
	selfHpContainer = hpBox

	local hpTrack = Instance.new("Frame")
	hpTrack.Size = UDim2.new(1, -98, 1, -6)
	hpTrack.Position = UDim2.fromOffset(4, 3)
	hpTrack.BackgroundColor3 = Color3.fromRGB(28, 30, 42)
	hpTrack.ClipsDescendants = true
	hpTrack.Parent = hpBox
	makeCorner(hpTrack, 6)

	local hpGhost = Instance.new("Frame")
	hpGhost.Size = UDim2.fromScale(1, 1)
	hpGhost.BackgroundColor3 = Color3.fromRGB(255, 245, 200)
	hpGhost.ZIndex = 1
	hpGhost.Parent = hpTrack
	makeCorner(hpGhost, 6)
	selfHpGhost = hpGhost

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	hpFill.ZIndex = 2
	hpFill.Parent = hpTrack
	makeCorner(hpFill, 6)
	selfHpFill = hpFill

	local hpGrad = Instance.new("UIGradient")
	hpGrad.Color = getHPColorSequence(1)
	hpGrad.Parent = hpFill
	selfHpGradient = hpGrad

	-- Glossy top sheen on HP bar
	local sheen = Instance.new("Frame")
	sheen.Size = UDim2.new(1, 0, 0.45, 0)
	sheen.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	sheen.BackgroundTransparency = 0.82
	sheen.BorderSizePixel = 0
	sheen.ZIndex = 3
	sheen.Parent = hpTrack

	local hpTxt = Instance.new("TextLabel")
	hpTxt.Size = UDim2.fromScale(1, 1)
	hpTxt.BackgroundTransparency = 1
	hpTxt.Font = Enum.Font.GothamBlack
	hpTxt.Text = "HP  100 / 100"
	hpTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpTxt.TextStrokeTransparency = 0.25
	hpTxt.TextSize = 13
	hpTxt.ZIndex = 4
	hpTxt.Parent = hpTrack
	selfHpText = hpTxt

	local kbPill = Instance.new("TextLabel")
	kbPill.Size = UDim2.fromOffset(86, 20)
	kbPill.Position = UDim2.new(1, -90, 0.5, -10)
	kbPill.BackgroundColor3 = Color3.fromRGB(32, 38, 52)
	kbPill.Font = Enum.Font.GothamBlack
	kbPill.Text = "KB x1.00"
	kbPill.TextColor3 = Color3.fromRGB(185, 215, 255)
	kbPill.TextSize = 12
	kbPill.Parent = hpBox
	makeCorner(kbPill, 6)
	selfKbBadge = kbPill

	local dangerLbl = Instance.new("TextLabel")
	dangerLbl.Size = UDim2.fromOffset(320, 20)
	dangerLbl.Position = UDim2.new(0.5, -160, 1, -164)
	dangerLbl.BackgroundTransparency = 1
	dangerLbl.Font = Enum.Font.GothamBlack
	dangerLbl.Text = "DANGER! LOW HP = HIGH KNOCKBACK!"
	dangerLbl.TextColor3 = Color3.fromRGB(255, 75, 85)
	dangerLbl.TextStrokeTransparency = 0.2
	dangerLbl.TextSize = 12
	dangerLbl.Visible = false
	dangerLbl.Parent = gui
	selfDangerLabel = dangerLbl

	-- 5. Charge Bar + Tech Popups + Stall Banner + Empowered Banner + Sprint Badge
	local cFrame = Instance.new("Frame")
	cFrame.Size = UDim2.fromOffset(270, 20)
	cFrame.Position = UDim2.new(0.5, -135, 1, -186)
	cFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	cFrame.Visible = false
	cFrame.Parent = gui
	makeCorner(cFrame, 8)
	makeStroke(cFrame, Color3.fromRGB(255, 255, 255), 1.5)
	chargeFrame = cFrame

	local cFill = Instance.new("Frame")
	cFill.Size = UDim2.fromScale(0, 1)
	cFill.BackgroundColor3 = Color3.fromRGB(255, 100, 60)
	cFill.Parent = cFrame
	makeCorner(cFill, 8)
	chargeFill = cFill

	local cHint = Instance.new("TextLabel")
	cHint.Size = UDim2.fromScale(1, 1)
	cHint.BackgroundTransparency = 1
	cHint.Font = Enum.Font.GothamBlack
	cHint.Text = "RELEASE TO PUNCH  |  SPACE = JUMP-CANCEL"
	cHint.TextColor3 = Color3.fromRGB(255, 255, 255)
	cHint.TextSize = 10
	cHint.ZIndex = 2
	cHint.Parent = cFrame

	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.fromOffset(390, 38)
	sLbl.Position = UDim2.new(0.5, -195, 1, -226)
	sLbl.BackgroundColor3 = Color3.fromRGB(16, 28, 24)
	sLbl.BackgroundTransparency = 0.12
	sLbl.Font = Enum.Font.GothamBlack
	sLbl.Text = "CLIMBING"
	sLbl.TextColor3 = Color3.fromRGB(145, 255, 175)
	sLbl.TextSize = 13
	sLbl.TextYAlignment = Enum.TextYAlignment.Top
	sLbl.Visible = false
	sLbl.Parent = gui
	makeCorner(sLbl, 8)
	makeStroke(sLbl, Color3.fromRGB(95, 225, 165), 1.5)
	local sPad = Instance.new("UIPadding")
	sPad.PaddingTop = UDim.new(0, 4)
	sPad.Parent = sLbl

	local sTrack = Instance.new("Frame")
	sTrack.Size = UDim2.new(1, -18, 0, 7)
	sTrack.Position = UDim2.new(0, 9, 1, -12)
	sTrack.BackgroundColor3 = Color3.fromRGB(26, 32, 38)
	sTrack.ClipsDescendants = true
	sTrack.Parent = sLbl
	makeCorner(sTrack, 4)

	local sFill = Instance.new("Frame")
	sFill.Size = UDim2.fromScale(1, 1)
	sFill.BackgroundColor3 = Color3.fromRGB(95, 255, 165)
	sFill.Parent = sTrack
	makeCorner(sFill, 4)
	stallStaminaFill = sFill
	stallLabel = sLbl

	local eLbl = Instance.new("TextLabel")
	eLbl.Size = UDim2.fromOffset(320, 24)
	eLbl.Position = UDim2.new(0.5, -160, 1, -248)
	eLbl.BackgroundColor3 = Color3.fromRGB(56, 22, 18)
	eLbl.Font = Enum.Font.GothamBlack
	eLbl.Text = "EMPOWERED!"
	eLbl.TextColor3 = Color3.fromRGB(255, 220, 80)
	eLbl.TextSize = 13
	eLbl.Visible = false
	eLbl.Parent = gui
	makeCorner(eLbl, 8)
	empowerBanner = eLbl

	local spBadge = Instance.new("TextLabel")
	spBadge.Size = UDim2.fromOffset(120, 24)
	spBadge.Position = UDim2.new(0.5, -384, 1, -104)
	spBadge.BackgroundColor3 = Color3.fromRGB(22, 42, 64)
	spBadge.Font = Enum.Font.GothamBlack
	spBadge.Text = "SPRINTING"
	spBadge.TextColor3 = Color3.fromRGB(95, 235, 255)
	spBadge.TextSize = 12
	spBadge.Visible = false
	spBadge.Parent = gui
	makeCorner(spBadge, 8)
	makeStroke(spBadge, Color3.fromRGB(95, 235, 255), 1.5)
	sprintBadge = spBadge

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.fromOffset(320, 36)
	tLbl.Position = UDim2.new(0.5, -160, 0.34, 0)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.GothamBlack
	tLbl.Text = "BOUNCE!"
	tLbl.TextColor3 = Color3.fromRGB(95, 235, 255)
	tLbl.TextSize = 26
	tLbl.TextStrokeTransparency = 0.2
	tLbl.Active = false
	tLbl.Visible = false
	tLbl.Parent = gui
	techPopupLabel = tLbl

	local uBanner = Instance.new("TextLabel")
	uBanner.Size = UDim2.fromOffset(420, 34)
	uBanner.Position = UDim2.new(0.5, -210, 0.25, 0)
	uBanner.BackgroundColor3 = Color3.fromRGB(30, 20, 46)
	uBanner.Font = Enum.Font.GothamBlack
	uBanner.Text = "METEOR AIM!"
	uBanner.TextColor3 = Color3.fromRGB(255, 215, 75)
	uBanner.TextSize = 16
	uBanner.Visible = false
	uBanner.Parent = gui
	makeCorner(uBanner, 10)
	ultTargetBanner = uBanner

	-- Quick 1-line controls hint (bottom-most, toggle with H)
	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(0.9, 0, 0, 18)
	hint.Position = UDim2.new(0.5, 0, 1, -18)
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.Gotham
	hint.Text = "LeftShift: วิ่ง | LeftAlt: ปลดล็อกเมาส์ | M1: ต่อย | Q / E / F / R: สกิลอนิเมะ | B: ร้านค้า | W+Space ข้างขอบ: ปีนขอบ | [H] ซ่อนแถบ"
	hint.TextColor3 = Color3.fromRGB(200, 208, 228)
	hint.TextSize = 11
	hint.Parent = gui
	controlsStrip = hint

	-- 6. Mobile Touch Controls
	if UserInputService.TouchEnabled then
		local touchHolder = Instance.new("Frame")
		touchHolder.Size = UDim2.fromOffset(220, 210)
		touchHolder.Position = UDim2.new(1, -236, 1, -240)
		touchHolder.BackgroundTransparency = 1
		touchHolder.Parent = gui

		local btns = {
			{ Slot = "Basic", Label = "ATK", Pos = UDim2.fromOffset(130, 125), Color = Color3.fromRGB(220, 65, 65) },
			{ Slot = "Punch", Label = "PUNCH", Pos = UDim2.fromOffset(45, 125), Color = Color3.fromRGB(255, 140, 45) },
			{ Slot = "Slam", Label = "SLAM", Pos = UDim2.fromOffset(130, 45), Color = Color3.fromRGB(65, 185, 255) },
			{ Slot = "Guard", Label = "GUARD", Pos = UDim2.fromOffset(45, 45), Color = Color3.fromRGB(115, 225, 130) },
			{ Slot = "Ultimate", Label = "ULT", Pos = UDim2.fromOffset(-40, 85), Color = Color3.fromRGB(255, 215, 65) },
		}

		if onToggleSprint then
			local runBtn = Instance.new("TextButton")
			runBtn.Size = UDim2.fromOffset(70, 46)
			runBtn.Position = UDim2.fromOffset(-40, 150)
			runBtn.BackgroundColor3 = Color3.fromRGB(45, 165, 225)
			runBtn.BackgroundTransparency = 0.25
			runBtn.Font = Enum.Font.GothamBlack
			runBtn.Text = "RUN"
			runBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			runBtn.TextSize = 14
			runBtn.Parent = touchHolder
			makeCorner(runBtn, 14)
			runBtn.Activated:Connect(onToggleSprint)
		end

		for _, info in ipairs(btns) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromOffset(70, 64)
			b.Position = info.Pos
			b.BackgroundColor3 = info.Color
			b.BackgroundTransparency = 0.25
			b.Font = Enum.Font.GothamBlack
			b.Text = info.Label
			b.TextColor3 = Color3.fromRGB(255, 255, 255)
			b.TextSize = 14
			b.Parent = touchHolder
			makeCorner(b, 16)
			b.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					onTouchSkill(info.Slot, true)
				end
			end)
			b.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					onTouchSkill(info.Slot, false)
				end
			end)
		end
	end

	-- 7. Live Danger Heartbeat Vignette, Self HP Shake, Target/Combo Expiry, & Overhead Bars
	local overheadTimer = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()

		-- Danger Red Vignette pulsing based on currentSelfHP
		local hpFrac = math.clamp(currentSelfHP / math.max(1, currentSelfMaxHP), 0, 1)
		local targetAlpha = 1
		if hpFrac <= 0.35 then
			local severity = 1 - (hpFrac / 0.35)
			local pulseSpeed = 5.5 + severity * 5.0
			local beat = (math.sin(now * pulseSpeed) * 0.5 + 0.5) ^ 1.5
			targetAlpha = 0.62 - severity * 0.25 - beat * 0.22
			if selfDangerLabel then
				selfDangerLabel.Visible = true
				selfDangerLabel.Text = string.format("DANGER! LOW HP = KB x%.2f (1 HIT = RING-OUT!)", Constants.ComputeKnockbackMult(currentSelfHP, currentSelfMaxHP))
				selfDangerLabel.TextTransparency = 0.1 + (1 - beat) * 0.45
			end
		elseif hpFrac <= 0.58 then
			local warn = (0.58 - hpFrac) / 0.23
			targetAlpha = 0.92 - warn * 0.22
			if selfDangerLabel then
				selfDangerLabel.Visible = false
			end
		else
			if selfDangerLabel then
				selfDangerLabel.Visible = false
			end
		end

		for _, edge in ipairs(vignetteEdges) do
			edge.BackgroundTransparency = edge.BackgroundTransparency + (targetAlpha - edge.BackgroundTransparency) * math.min(1, dt * 8)
		end

		-- Self HP Bar Shake when damaged
		if selfHpContainer then
			if now < selfShakeUntil then
				local mag = (selfShakeUntil - now) * 18
				local ox = (math.random() * 2 - 1) * mag
				local oy = (math.random() * 2 - 1) * mag * 0.6
				selfHpContainer.Position = selfBarBasePos + UDim2.fromOffset(ox, oy)
			else
				selfHpContainer.Position = selfBarBasePos
			end
		end

		-- Out-of-Bounds Countdown Display & Warning Beep
		if oobBanner then
			local char = localPlayer.Character
			local oobLeft = if char then tonumber(char:GetAttribute("OOBTimeLeft")) else nil
			if oobLeft and oobLeft > 0.01 then
				oobBanner.Visible = true
				oobBanner.Text = string.format("⚠ OUT OF BOUNDS! กลับขึ้นสนามภายใน %.1fs ไม่งั้นตาย!", oobLeft)
				local pulse = math.sin(now * 14) * 0.5 + 0.5
				oobBanner.BackgroundColor3 = Color3.fromRGB(math.floor(145 + pulse * 85), 20, 28)
				local ceilSec = math.ceil(oobLeft)
				if ceilSec ~= lastOOBCeil then
					lastOOBCeil = ceilSec
					if soundControllerRef then
						soundControllerRef.PlayOOBTick(ceilSec)
					end
				end
			else
				oobBanner.Visible = false
				lastOOBCeil = 0
			end
		end

		-- Auto-hide Target Lock-On & Hit Combo
		if targetCard and targetCard.Visible and now >= targetHideAt then
			targetCard.Visible = false
		end
		if comboContainer and comboContainer.Visible and now >= hitComboExpiresAt then
			comboContainer.Visible = false
			hitComboCount = 0
		end

		-- Overhead Enemy & Dummy HP Bars (polled every 0.12s)
		overheadTimer += dt
		if overheadTimer >= 0.12 then
			overheadTimer = 0
			for model, ref in pairs(overheadBars) do
				if not model.Parent then
					if ref.Gui.Parent then
						ref.Gui:Destroy()
					end
					overheadBars[model] = nil
				end
			end

			for _, player in ipairs(Players:GetPlayers()) do
				if player ~= localPlayer and player.Character then
					updateOverheadBar(player.Character, player.Name)
				end
			end

			local dummies = Workspace:FindFirstChild("TrainingDummies")
			if dummies then
				for _, dummy in ipairs(dummies:GetChildren()) do
					if dummy:IsA("Model") then
						local dName = dummy:GetAttribute("DisplayName")
						updateOverheadBar(dummy, if type(dName) == "string" then dName else dummy.Name)
					end
				end
			end
		end
	end)
end

return HUDController
