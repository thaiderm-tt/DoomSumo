--!strict
-- Anime VFX & Hit-Feel Renderer for all 35 Anime Fighters across 8 Series.
-- Uses CharacterConfig palettes + VfxTag signatures so every fighter's moves pop unmistakably.
-- IMPORTANT: Uses Enum.EasingStyle.Exponential (never Expo) and zero unverified assets.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local SkillModelBuilder = require(script.Parent.SkillModelBuilder)

local VFXController = {}

local vfxFolder: Folder? = nil
local animationController: any = nil

local function getVFXFolder(): Folder
	if vfxFolder and vfxFolder.Parent then
		return vfxFolder
	end
	local f = Instance.new("Folder")
	f.Name = "ClientVFX"
	f.Parent = Workspace
	vfxFolder = f
	return f
end

local function makeVFXPart(props: {
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Shape: Enum.PartType?,
	Transparency: number?,
	Material: Enum.Material?,
	Lifetime: number,
}): Part
	local p = Instance.new("Part")
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Shape = props.Shape or Enum.PartType.Block
	p.Transparency = props.Transparency or 0.15
	p.Material = props.Material or Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = getVFXFolder()
	Debris:AddItem(p, props.Lifetime + 0.05)
	return p
end

local function safeFlatDir(dir: Vector3?): Vector3
	local d = dir or Vector3.new(0, 0, -1)
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.05 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

local function getCasterModel(userId: number?): Model?
	if not userId then
		return nil
	end
	local plr = Players:GetPlayerByUserId(userId)
	return if plr then plr.Character else nil
end

local function dispatchSculptedModel(payload: Types.VFXPayload, def: Types.CharacterDefinition)
	local mTag = payload.ModelTag
	if not mTag or mTag == "" then
		return
	end
	local pos = payload.Origin
	local dir = safeFlatDir(payload.Direction)
	local target = payload.TargetPosition or (pos + dir * 32)
	local scale = payload.Scale or 1.0
	local dur = payload.Duration or 1.2
	local caster = getCasterModel(payload.UserId)

	if mTag == "Kirin" then
		SkillModelBuilder.SpawnDragon("Kirin", pos, target, 1.35, nil)
	elseif mTag == "SunFlame" or mTag == "Thunder" or mTag == "Shenron" then
		SkillModelBuilder.SpawnDragon(mTag, pos, target, math.max(0.75, dur), caster)
	elseif mTag == "BajrangFist" then
		SkillModelBuilder.SpawnBajrangFist(target, scale)
	elseif mTag == "MalevolentShrine" then
		SkillModelBuilder.SpawnMalevolentShrine(pos, dir, 1.85)
	elseif mTag == "Kurama" then
		SkillModelBuilder.SpawnKuramaAvatar(pos, dir, 1.45)
	elseif mTag == "ShadowClones" then
		SkillModelBuilder.SpawnShadowClones(pos, target, def.PrimaryColor, def.AccentColor, 3)
	elseif mTag == "Rasenshuriken" then
		SkillModelBuilder.SpawnRasenshuriken(pos, target, 0.85)
	elseif mTag == "GuanyinSlap" or mTag == "GuanyinClap" or mTag == "GuanyinZero" then
		local mode = if mTag == "GuanyinClap" then "Clap" elseif mTag == "GuanyinZero" then "ZeroHand" else "Slap"
		SkillModelBuilder.SpawnGuanyinBodhisattva(pos, target, mode, if mode == "ZeroHand" then 1.6 else 0.9)
	elseif mTag == "DivineDog" or mTag == "Nue" or mTag == "Toad" then
		SkillModelBuilder.SpawnTenShadows(mTag, pos, target)
	elseif mTag == "ColossalTitan" then
		SkillModelBuilder.SpawnColossalTitan(target, 1.35)
	elseif mTag == "Susanoo" then
		SkillModelBuilder.SpawnSusanoo(pos, def.PrimaryColor, 1.35)
	elseif mTag == "Kurohitsugi" then
		SkillModelBuilder.SpawnKurohitsugi(pos, scale, 1.7)
	elseif mTag == "Hakuteiken" then
		SkillModelBuilder.SpawnHakuteikenWings(pos, dir, 1.7)
	elseif mTag == "Ashura" then
		SkillModelBuilder.SpawnAshuraAvatar(pos, dir, 1.4)
	elseif mTag == "WaterWheel" then
		SkillModelBuilder.SpawnWaterWheel(caster, pos, dir, math.max(0.75, dur))
	elseif mTag == "CompassFloor" then
		SkillModelBuilder.SpawnCompassFloor(pos, 1.55)
	elseif mTag == "SpiritBomb" then
		SkillModelBuilder.SpawnSpiritBomb(pos, target, scale)
	elseif mTag == "TwinMeteors" then
		SkillModelBuilder.SpawnTwinMeteors(target, scale)
	end
end

local function spawnRingWave(pos: Vector3, color: Color3, startSize: Vector3, endSize: Vector3, duration: number, tiltCF: CFrame?)
	local cf = if tiltCF then (CFrame.new(pos) * tiltCF) else (CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)))
	local ring = makeVFXPart({
		Size = startSize,
		CFrame = cf,
		Color = color,
		Shape = Enum.PartType.Cylinder,
		Transparency = 0.22,
		Lifetime = duration,
	})
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = endSize,
		Transparency = 1,
	}):Play()
end

local function spawnImpactSphere(pos: Vector3, color: Color3, startRadius: number, endRadius: number, duration: number)
	local sphere = makeVFXPart({
		Size = Vector3.new(startRadius, startRadius, startRadius),
		CFrame = CFrame.new(pos),
		Color = color,
		Shape = Enum.PartType.Ball,
		Transparency = 0.18,
		Lifetime = duration,
	})
	TweenService:Create(sphere, TweenInfo.new(duration, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = Vector3.new(endRadius, endRadius, endRadius),
		Transparency = 1,
	}):Play()
end

local function spawnBeam(origin: Vector3, target: Vector3, color: Color3, width: number, duration: number)
	local dist = (target - origin).Magnitude
	if dist < 0.2 then
		return
	end
	local mid = (origin + target) * 0.5
	local beam = makeVFXPart({
		Size = Vector3.new(width, width, dist),
		CFrame = CFrame.lookAt(mid, target),
		Color = color,
		Transparency = 0.1,
		Lifetime = duration,
	})
	TweenService:Create(beam, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, 0.08, dist),
		Transparency = 1,
	}):Play()
end

local function spawnLightningBolts(origin: Vector3, color: Color3, accent: Color3, count: number, reach: number)
	for _ = 1, count do
		local dir = Vector3.new(math.random() * 2 - 1, math.random() * 1.2 - 0.2, math.random() * 2 - 1)
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(0, 1, 0)
		end
		dir = dir.Unit
		local p1 = origin + dir * (reach * 0.45) + Vector3.new(math.random(-2, 2), math.random(-1, 2), math.random(-2, 2))
		local p2 = origin + dir * reach
		spawnBeam(origin, p1, color, 0.34, 0.48)
		spawnBeam(p1, p2, accent, 0.26, 0.48)
	end
end

local function spawnAnimeStarburst(pos: Vector3, primaryColor: Color3, accentColor: Color3, scale: number, isHeavy: boolean)
	local dur = if isHeavy then 0.72 else 0.48
	local s = scale * (if isHeavy then 1.35 else 1.0)

	spawnImpactSphere(pos, Color3.fromRGB(255, 255, 255), 1.4 * s, 5.8 * s, dur * 0.7)
	spawnRingWave(pos, primaryColor, Vector3.new(0.35, 2 * s, 2 * s), Vector3.new(0.35, 13 * s, 13 * s), dur)

	local baseAngle = math.random() * math.pi
	for i = 0, 1 do
		local ang = baseAngle + i * (math.pi * 0.5)
		local star = makeVFXPart({
			Size = Vector3.new(0.35 * s, 0.35 * s, 2.2 * s),
			CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(math.random(-25, 25)), ang, math.rad(math.random(-25, 25))),
			Color = if i == 0 then Color3.fromRGB(255, 250, 230) else primaryColor,
			Transparency = 0.05,
			Lifetime = dur,
		})
		TweenService:Create(star, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.06, 0.06, 13.5 * s),
			Transparency = 1,
		}):Play()
	end

	local shardCount = if isHeavy then 9 else 5
	for _ = 1, shardCount do
		local dir = Vector3.new(math.random() * 2 - 1, math.random() * 1.4 - 0.2, math.random() * 2 - 1)
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(0, 1, 0)
		end
		dir = dir.Unit
		local dist = (6 + math.random() * 7) * s
		local shard = makeVFXPart({
			Size = Vector3.new(0.22 * s, 0.22 * s, 1.4 * s),
			CFrame = CFrame.lookAt(pos, pos + dir),
			Color = if math.random() < 0.5 then primaryColor else accentColor,
			Transparency = 0.05,
			Lifetime = dur * 1.1,
		})
		TweenService:Create(shard, TweenInfo.new(dur * 1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(pos + dir * dist, pos + dir * (dist + 1)),
			Size = Vector3.new(0.05, 0.05, 0.3),
			Transparency = 1,
		}):Play()
	end
end

function VFXController.FlashModel(model: Model?, accentColor: Color3, duration: number?)
	if not model or not model.Parent then
		return
	end
	local old = model:FindFirstChild("HitFlashHighlight")
	if old then
		old:Destroy()
	end

	local hl = Instance.new("Highlight")
	hl.Name = "HitFlashHighlight"
	hl.FillColor = Color3.fromRGB(255, 255, 255)
	hl.OutlineColor = accentColor
	hl.FillTransparency = 0.12
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = model
	hl.Parent = model

	local dur = duration or 0.18
	TweenService:Create(hl, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillColor = accentColor,
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(hl, dur + 0.04)
end

function VFXController.SpawnDamageNumber(pos: Vector3, damage: number, isHeavy: boolean, accentColor: Color3, kbMult: number)
	local anchor = makeVFXPart({
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.new(pos + Vector3.new(math.random(-15, 15) * 0.1, 2.2, math.random(-15, 15) * 0.1)),
		Color = accentColor,
		Transparency = 1,
		Lifetime = 0.95,
	})

	local bb = Instance.new("BillboardGui")
	bb.Size = if isHeavy then UDim2.fromOffset(145, 58) else UDim2.fromOffset(110, 44)
	bb.AlwaysOnTop = true
	bb.Adornee = anchor
	bb.Parent = anchor

	local textLbl = Instance.new("TextLabel")
	textLbl.Size = UDim2.fromScale(1, 0.68)
	textLbl.Position = UDim2.fromScale(0, 0)
	textLbl.BackgroundTransparency = 1
	textLbl.Font = Enum.Font.GothamBlack
	textLbl.Text = if isHeavy then ("-" .. tostring(damage) .. "!!") else ("-" .. tostring(damage))
	textLbl.TextColor3 = if isHeavy then Color3.fromRGB(255, 224, 75) else Color3.fromRGB(255, 255, 255)
	textLbl.TextStrokeColor3 = accentColor
	textLbl.TextStrokeTransparency = 0
	textLbl.TextScaled = true
	textLbl.Parent = bb

	if kbMult >= 1.45 then
		local kbLbl = Instance.new("TextLabel")
		kbLbl.Size = UDim2.fromScale(1, 0.34)
		kbLbl.Position = UDim2.fromScale(0, 0.66)
		kbLbl.BackgroundTransparency = 1
		kbLbl.Font = Enum.Font.GothamBlack
		kbLbl.Text = string.format("KB x%.1f!", kbMult)
		kbLbl.TextColor3 = if kbMult >= 1.9 then Color3.fromRGB(255, 85, 85) else Color3.fromRGB(255, 175, 70)
		kbLbl.TextStrokeTransparency = 0.15
		kbLbl.TextScaled = true
		kbLbl.Parent = bb
		TweenService:Create(kbLbl, TweenInfo.new(0.85), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end

	local drift = Vector3.new(math.random(-25, 25) * 0.12, if isHeavy then 5.2 else 3.8, math.random(-25, 25) * 0.12)
	TweenService:Create(anchor, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = anchor.CFrame + drift,
	}):Play()
	TweenService:Create(textLbl, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
end

function VFXController.SpawnKnockbackTrail(rootPart: BasePart, charId: Types.CharacterId, duration: number)
	local def = CharacterConfig.Get(charId)
	local endTime = os.clock() + duration
	task.spawn(function()
		while os.clock() < endTime and rootPart and rootPart.Parent do
			local vel = rootPart.AssemblyLinearVelocity
			if vel.Magnitude < 22 then
				break
			end
			spawnImpactSphere(rootPart.Position, def.PrimaryColor, 1.3, 3.6, 0.2)
			task.wait(0.06)
		end
	end)
end

function VFXController.SpawnSprintDust(pos: Vector3, charId: Types.CharacterId)
	local def = CharacterConfig.Get(charId)
	spawnImpactSphere(pos - Vector3.new(0, 2.3, 0), def.PrimaryColor, 0.55, 2.4, 0.22)
end

function VFXController.PlayLocalM1Swing(character: Model, charId: Types.CharacterId, comboStep: number, aimDir: Vector3)
	local def = CharacterConfig.Get(charId)
	local root = (character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart) :: BasePart?
	if not root then
		return
	end

	local limb: BasePart? = nil
	if comboStep == 2 then
		limb = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	elseif comboStep == 3 then
		limb = (character:FindFirstChild("RightFoot") or character:FindFirstChild("Right Leg")) :: BasePart?
	else
		limb = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	end
	local startPos = if limb then limb.Position else (root.Position + Vector3.new(0, 0.5, 0))
	local flat = safeFlatDir(aimDir)
	local isFinisher = (comboStep == 4)
	local baseCF = CFrame.lookAt(root.Position + Vector3.new(0, 0.6, 0), root.Position + Vector3.new(0, 0.6, 0) + flat)
	local rollTilt = if comboStep == 1 then -18 elseif comboStep == 2 then 18 elseif comboStep == 3 then 28 else 0
	local dirSign = if comboStep == 2 then -1 else 1
	local radius = if isFinisher then 6.4 else 4.6
	local bladeCol = def.BladeColor or def.PrimaryColor
	local aStyle = def.AnimStyle

	if aStyle == "Brawler" or aStyle == "CursedMartial" then
		local fistSz = if isFinisher then 2.8 else 1.7
		local fist = makeVFXPart({
			Size = Vector3.new(fistSz, fistSz, fistSz * 1.25),
			CFrame = CFrame.lookAt(startPos + flat * 1.5, startPos + flat * 5),
			Color = def.PrimaryColor,
			Shape = Enum.PartType.Ball,
			Transparency = 0.08,
			Lifetime = 0.44,
		})
		TweenService:Create(fist, TweenInfo.new(0.40, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(startPos + flat * (if isFinisher then 8.5 else 5.5), startPos + flat * 12),
			Transparency = 0.9,
		}):Play()
		if isFinisher then
			spawnLightningBolts(startPos + flat * 5, def.PrimaryColor, def.AccentColor, 3, 5)
		end
	elseif aStyle == "MartialStaff" then
		local poleLen = if isFinisher then 11.5 else 7.5
		local pole = makeVFXPart({
			Size = Vector3.new(poleLen, 0.42, 0.42),
			CFrame = baseCF * CFrame.new(0, 0, -poleLen * 0.5) * CFrame.Angles(0, math.rad(if isFinisher then 90 else (50 * dirSign)), 0),
			Color = Color3.fromRGB(210, 32, 32),
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.04,
			Lifetime = 0.44,
		})
		TweenService:Create(pole, TweenInfo.new(0.40, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = baseCF * CFrame.new(0, 0, -poleLen * 0.58) * CFrame.Angles(0, math.rad(if isFinisher then 90 else (-55 * dirSign)), 0),
			Transparency = 0.9,
		}):Play()
	else
		local streak = makeVFXPart({
			Size = Vector3.new(0.28, 0.48, if isFinisher then 5.2 else 3.4),
			CFrame = baseCF * CFrame.new(dirSign * 1.4, 0, -3.5),
			Color = bladeCol,
			Transparency = 0.05,
			Lifetime = 0.38,
		})
		TweenService:Create(streak, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = baseCF * CFrame.new(-dirSign * 1.8, 0, -5.5),
			Transparency = 1,
		}):Play()
	end

	for seg = -2, 2 do
		local yawDeg = seg * 22 * dirSign
		local segCF = baseCF * CFrame.Angles(0, math.rad(yawDeg), math.rad(rollTilt)) * CFrame.new(0, 0, -radius)
		local arcPiece = makeVFXPart({
			Size = Vector3.new(if isFinisher then 2.6 else 1.85, if isFinisher then 0.45 else 0.30, 0.9),
			CFrame = segCF,
			Color = if math.abs(seg) <= 1 then bladeCol else def.PrimaryColor,
			Transparency = 0.08,
			Lifetime = 0.42,
		})
		TweenService:Create(arcPiece, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = segCF * CFrame.new(0, 0, if isFinisher then -3.0 else -1.6),
			Size = Vector3.new(0.4, 0.08, 0.25),
			Transparency = 1,
		}):Play()
	end
end

local function renderFlankClones(pos: Vector3, dir: Vector3, primary: Color3, accent: Color3, count: number)
	spawnImpactSphere(pos, Color3.fromRGB(235, 240, 248), 2.0, 8.5, 0.68)
	for i = 1, count do
		local side = if count == 1 then 2.2 else ((i - 1.5) * 4.2)
		local basis = CFrame.lookAt(pos, pos + safeFlatDir(dir)) * CFrame.new(side, 0, -1.5)
		local sil = makeVFXPart({
			Size = Vector3.new(2.0, 4.6, 1.2),
			CFrame = basis,
			Color = if i % 2 == 1 then primary else accent,
			Transparency = 0.28,
			Lifetime = 0.68,
		})
		TweenService:Create(sil, TweenInfo.new(0.64, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = basis * CFrame.new(0, 1.4, -4.0),
			Transparency = 1,
		}):Play()
	end
end

local function renderBarrageFists(pos: Vector3, dir: Vector3, primary: Color3, accent: Color3, isUlt: boolean)
	local basis = CFrame.lookAt(pos, pos + safeFlatDir(dir))
	local count = if isUlt then 6 else 5
	local sz = if isUlt then Vector3.new(4.0, 4.0, 5.8) else Vector3.new(1.5, 1.5, 2.8)
	local reach = if isUlt then -34 else -10.5
	for _ = 1, count do
		local ox = (math.random() * 2 - 1) * (if isUlt then 4.5 else 2.2)
		local oy = (math.random() * 2 - 1) * (if isUlt then 3.0 else 1.6) + 0.4
		local fist = makeVFXPart({
			Size = sz,
			CFrame = basis * CFrame.new(ox, oy, -1.8),
			Color = if math.random() < 0.5 then primary else accent,
			Shape = Enum.PartType.Ball,
			Transparency = 0.12,
			Lifetime = 0.48,
		})
		TweenService:Create(fist, TweenInfo.new(0.44, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			CFrame = basis * CFrame.new(ox * 1.15, oy, reach),
			Size = sz * 1.35,
			Transparency = 1,
		}):Play()
	end
end

local function renderDomainSignature(pos: Vector3, scale: number, def: Types.CharacterDefinition, vfxTag: string)
	if vfxTag == "Kurohitsugi" then
		-- Giant Towering Black-Purple Gravity Coffin Box!
		local box = makeVFXPart({
			Size = Vector3.new(32 * scale, 56 * scale, 32 * scale),
			CFrame = CFrame.new(pos + Vector3.new(0, 22, 0)),
			Color = Color3.fromRGB(16, 10, 26),
			Transparency = 0.25,
			Lifetime = 1.65,
		})
		TweenService:Create(box, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(36 * scale, 62 * scale, 36 * scale),
			Transparency = 0.9,
		}):Play()
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(1.2, 12, 12), Vector3.new(1.2, 68 * scale, 68 * scale), 1.6)
	elseif vfxTag == "Hakuteiken" then
		-- Swarm of glowing pink Senbonzakura blossom petals
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(1.0, 10, 10), Vector3.new(1.0, 68 * scale, 68 * scale), 1.65)
		for i = 1, 18 do
			local ang = (i / 18) * math.pi * 2
			local r = 12 + math.random() * 20
			local petal = makeVFXPart({
				Size = Vector3.new(1.4, 0.3, 2.2),
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * r, 2 + math.random() * 14, math.sin(ang) * r)) * CFrame.Angles(math.random(), ang, math.random()),
				Color = if i % 2 == 0 then Color3.fromRGB(255, 165, 215) else Color3.fromRGB(255, 235, 248),
				Transparency = 0.1,
				Lifetime = 1.5,
			})
			TweenService:Create(petal, TweenInfo.new(1.45, Enum.EasingStyle.Linear), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang + 2.4) * r, 10, math.sin(ang + 2.4) * r)) * CFrame.Angles(0, ang + 4, 0),
				Transparency = 1,
			}):Play()
		end
	else
		-- Malevolent Shrine / Ashura / Shadow Garden / Levi Cyclone: Glowing Slash Lattice Cage!
		spawnImpactSphere(pos, def.AccentColor, 12, 54 * scale, 1.65)
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(1.1, 10, 10), Vector3.new(1.1, 70 * scale, 70 * scale), 1.65)
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2
			local slash = makeVFXPart({
				Size = Vector3.new(0.45, 0.45, 48 * scale),
				CFrame = CFrame.new(pos + Vector3.new(0, 3 + math.random(-2, 8), 0)) * CFrame.Angles(math.rad(math.random(-35, 35)), ang, math.rad(math.random(-35, 35))),
				Color = if i % 2 == 0 then def.PrimaryColor else (def.BladeColor or Color3.fromRGB(255, 255, 255)),
				Transparency = 0.08,
				Lifetime = 1.35,
			})
			TweenService:Create(slash, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = slash.CFrame * CFrame.Angles(0, math.rad(160), 0),
				Transparency = 1,
			}):Play()
		end
	end
end

local function renderMeteorSignature(targetPos: Vector3, scale: number, def: Types.CharacterDefinition, vfxTag: string)
	if vfxTag == "TengaiShinsei" or vfxTag == "BungeeExecution" then
		-- Twin Falling Sky Meteors!
		for m = 0, 1 do
			local offset = Vector3.new((m - 0.5) * 14, 0, (0.5 - m) * 10)
			local startP = targetPos + offset + Vector3.new(0, 95 + m * 25, 0)
			local meteor = makeVFXPart({
				Size = Vector3.new(26 * scale, 26 * scale, 26 * scale),
				CFrame = CFrame.new(startP),
				Color = if m == 0 then Color3.fromRGB(45, 35, 42) else def.PrimaryColor,
				Material = Enum.Material.Rock,
				Shape = Enum.PartType.Ball,
				Transparency = 0.05,
				Lifetime = 1.45,
			})
			TweenService:Create(meteor, TweenInfo.new(0.75 + m * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(targetPos + offset * 0.4),
				Transparency = 0.7,
			}):Play()
		end
	elseif vfxTag == "BajrangGun" then
		-- Colossal Gear 5 descending Haki Fist!
		local fist = makeVFXPart({
			Size = Vector3.new(32 * scale, 32 * scale, 32 * scale),
			CFrame = CFrame.new(targetPos + Vector3.new(0, 88, 0)),
			Color = Color3.fromRGB(28, 16, 28),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Ball,
			Transparency = 0.04,
			Lifetime = 1.45,
		})
		TweenService:Create(fist, TweenInfo.new(0.72, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
			CFrame = CFrame.new(targetPos),
			Transparency = 0.75,
		}):Play()
		spawnLightningBolts(targetPos + Vector3.new(0, 8, 0), def.PrimaryColor, Color3.fromRGB(28, 16, 28), 10, 26 * scale)
	elseif vfxTag == "SpiritBomb" then
		-- Colossal Blue-Cyan Super Spirit Bomb (Genki Dama)!
		local bomb = makeVFXPart({
			Size = Vector3.new(38 * scale, 38 * scale, 38 * scale),
			CFrame = CFrame.new(targetPos + Vector3.new(0, 92, 0)),
			Color = Color3.fromRGB(85, 225, 255),
			Shape = Enum.PartType.Ball,
			Transparency = 0.12,
			Lifetime = 1.50,
		})
		TweenService:Create(bomb, TweenInfo.new(0.78, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(targetPos),
			Size = Vector3.new(46 * scale, 46 * scale, 46 * scale),
			Transparency = 0.65,
		}):Play()
	elseif vfxTag == "Narukami" or vfxTag == "Kirin" then
		-- Towering Vertical Sky Lightning Pillar!
		spawnBeam(targetPos + Vector3.new(0, 110, 0), targetPos, def.PrimaryColor, 7.5 * scale, 0.95)
		spawnBeam(targetPos + Vector3.new(0, 110, 0), targetPos, Color3.fromRGB(255, 255, 255), 3.2 * scale, 0.85)
		spawnLightningBolts(targetPos + Vector3.new(0, 6, 0), def.PrimaryColor, Color3.fromRGB(255, 255, 255), 10, 20 * scale)
	elseif vfxTag == "Rumbling" then
		-- Towering Crimson-Steam Rumbling Pillars
		for i = 1, 5 do
			local ang = (i / 5) * math.pi * 2
			local pPos = targetPos + Vector3.new(math.cos(ang) * 14, 0, math.sin(ang) * 14)
			local steam = makeVFXPart({
				Size = Vector3.new(10, 4, 10),
				CFrame = CFrame.new(pPos),
				Color = if i % 2 == 0 then def.PrimaryColor else Color3.fromRGB(235, 225, 220),
				Transparency = 0.25,
				Lifetime = 1.3,
			})
			TweenService:Create(steam, TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(14, 48, 14),
				CFrame = CFrame.new(pPos + Vector3.new(0, 22, 0)),
				Transparency = 1,
			}):Play()
		end
	else
		-- Supreme Kamusari / Kenpachi Bankai Colossal Descending Cleave
		local blade = makeVFXPart({
			Size = Vector3.new(4, 38, 22),
			CFrame = CFrame.new(targetPos + Vector3.new(0, 65, 0)),
			Color = def.PrimaryColor,
			Transparency = 0.1,
			Lifetime = 1.3,
		})
		TweenService:Create(blade, TweenInfo.new(0.68, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
			CFrame = CFrame.new(targetPos),
			Size = Vector3.new(1.5, 4, 44 * scale),
			Transparency = 0.85,
		}):Play()
	end
	spawnRingWave(targetPos, def.PrimaryColor, Vector3.new(1.0, 8, 8), Vector3.new(1.0, 68 * scale, 68 * scale), 1.4)
end

function VFXController.HandlePayload(payload: Types.VFXPayload)
	local charId = payload.CharacterId or "Luffy"
	local def = CharacterConfig.Get(charId)
	local et = payload.EffectType
	local tag = payload.VfxTag or ""
	local isRemoteUser = payload.UserId ~= nil and payload.UserId ~= Players.LocalPlayer.UserId
	local pos = payload.Origin
	local dir = safeFlatDir(payload.Direction)
	local scale = payload.Scale or 1.0
	local bladeCol = def.BladeColor or def.PrimaryColor

	-- Remote player animations driven cleanly
	if isRemoteUser and animationController and payload.UserId then
		local uid = payload.UserId
		if et == "Basic" then
			animationController.PlayForUserId(uid, "Action", "M1_" .. tostring(math.clamp(payload.ComboStep or 1, 1, 4)), charId)
		elseif et == "PunchChargeStart" then
			animationController.PlayForUserId(uid, "Loop", "PunchCharge", charId, 2.0)
		elseif et == "PunchStart" or et == "DragonChargeFX" then
			animationController.PlayForUserId(uid, "ClearLoop", "PunchCharge", charId)
			animationController.PlayForUserId(uid, "Action", "PunchDash", charId, payload.Duration or 0.45)
		elseif et == "MeleeFlowStartFX" then
			animationController.PlayForUserId(uid, "Action", "M1_3", charId, payload.Duration or 0.85)
		elseif et == "PunchImpact" then
			animationController.PlayForUserId(uid, "Action", "PunchImpact", charId)
		elseif et == "TeleportStrikeFX" then
			animationController.PlayForUserId(uid, "Action", "TeleportKick", charId)
		elseif et == "ODMGrappleWireFX" then
			animationController.PlayForUserId(uid, "Action", "CastGrapple", charId, 0.42)
		elseif et == "FlyingSlashFX" or et == "HomingDiscFX" then
			animationController.PlayForUserId(uid, "Action", "CastSlash", charId, 0.52)
		elseif et == "SummonEntityFX" or et == "VortexFieldFX" or et == "RoomDomeFX" then
			animationController.PlayForUserId(uid, "Action", "CastSummon", charId, 0.64)
		elseif et == "InfinityShieldFX" then
			animationController.PlayForUserId(uid, "Loop", "Guard", charId, payload.Duration or 3.0)
		elseif et == "FlameArrowFX" then
			animationController.PlayForUserId(uid, "Action", "CastBeam", charId, 0.58)
		elseif et == "ConquerorPulse" then
			animationController.PlayForUserId(uid, "Action", "GuardBurst", charId)
		elseif et == "ProjectileShotFX" then
			animationController.PlayForUserId(uid, "Action", "GuardVolley", charId)
		elseif et == "TailSweepFX" then
			animationController.PlayForUserId(uid, "Action", "GuardSweep", charId)
		elseif et == "UltBarrageCharge" then
			animationController.PlayForUserId(uid, "Action", "UltBarrage", charId, 2.05)
		elseif et == "UltBeamCharge" then
			animationController.PlayForUserId(uid, "Action", "UltBeamCharge", charId, 0.65)
		elseif et == "UltBeamFire" then
			animationController.PlayForUserId(uid, "Action", "UltBeamFire", charId, 1.50)
		elseif et == "UltThrowCharge" then
			animationController.PlayForUserId(uid, "Action", "UltThrow", charId, 0.95)
		elseif et == "UltDomainOpen" then
			animationController.PlayForUserId(uid, "Action", "UltDomain", charId, 1.85)
		elseif et == "UltDragonCharge" then
			animationController.PlayForUserId(uid, "Action", "UltLightningBlitz", charId, 1.45)
		elseif et == "UltMeteorCall" then
			animationController.PlayForUserId(uid, "Action", "UltMeteor", charId, 1.35)
		elseif et == "SlamLaunch" then
			animationController.PlayForUserId(uid, "Loop", "SlamLeap", charId, 1.5)
		elseif et == "SlamImpact" then
			animationController.PlayForUserId(uid, "ClearLoop", "SlamLeap", charId)
			animationController.PlayForUserId(uid, "Action", "SlamImpact", charId)
		elseif et == "GuardStart" then
			animationController.PlayForUserId(uid, "Loop", "Guard", charId, payload.Duration or 1.4)
		elseif et == "UltImpact" then
			animationController.PlayForUserId(uid, "Action", "UltImpact", charId)
		elseif et == "Bounce" or et == "JumpCancel" then
			animationController.PlayForUserId(uid, "Action", "BounceFlip", charId)
		end
	end

	dispatchSculptedModel(payload, def)

	-- VFX Rendering
	if et == "Basic" then
		local step = payload.ComboStep or 1
		local isFinisher = (step == 4)
		local swingPos = pos + dir * (if isFinisher then 5.2 else 3.2)
		spawnRingWave(swingPos, def.PrimaryColor, Vector3.new(0.28, 1.5, 1.5), Vector3.new(0.28, if isFinisher then 11 else 6, if isFinisher then 11 else 6), 0.42)
		if isFinisher then
			spawnImpactSphere(swingPos, bladeCol, 2.0, 7.2, 0.46)
		end
	elseif et == "FlankFollowUp" then
		renderFlankClones(pos, dir, def.PrimaryColor, def.AccentColor, 1)
		spawnAnimeStarburst(pos, def.PrimaryColor, def.AccentColor, 0.95, false)
	elseif et == "BlackFlashBurst" then
		spawnImpactSphere(pos, Color3.fromRGB(16, 8, 16), 2.5 * scale, 18 * scale, 0.85)
		spawnRingWave(pos, Color3.fromRGB(235, 25, 45), Vector3.new(0.7, 3, 3), Vector3.new(0.7, 28 * scale, 28 * scale), 0.85)
		spawnLightningBolts(pos, Color3.fromRGB(255, 40, 60), Color3.fromRGB(14, 10, 18), 9, 15 * scale)
	elseif et == "PunchChargeStart" then
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.3, 2, 2), Vector3.new(0.3, 8, 8), 0.28)
	elseif et == "PunchStart" then
		spawnImpactSphere(pos + dir * 4, def.PrimaryColor, 2.2 * scale, 10 * scale, 0.54)
		spawnRingWave(pos, def.AccentColor, Vector3.new(0.4, 3, 3), Vector3.new(0.4, 13 * scale, 13 * scale), 0.50)
		spawnLightningBolts(pos, def.PrimaryColor, def.AccentColor, 4, 8 * scale)
	elseif et == "PunchImpact" then
		spawnAnimeStarburst(pos, def.PrimaryColor, def.AccentColor, 1.35 * scale, true)
		local forwardTilt = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(90), 0)).Rotation
		spawnRingWave(pos, Color3.fromRGB(255, 245, 225), Vector3.new(0.45, 2.5 * scale, 2.5 * scale), Vector3.new(0.45, 19 * scale, 19 * scale), 0.65, forwardTilt)
		spawnImpactSphere(pos, def.PrimaryColor, 2.4 * scale, 11.5 * scale, 0.64)
	elseif et == "FireBurstExplosion" then
		spawnImpactSphere(pos, def.PrimaryColor, 4 * scale, 24 * scale, 0.88)
		spawnRingWave(pos, def.AccentColor, Vector3.new(0.6, 4, 4), Vector3.new(0.6, 30 * scale, 30 * scale), 0.90)
		spawnLightningBolts(pos + Vector3.new(0, 1, 0), def.PrimaryColor, Color3.fromRGB(255, 175, 45), 7, 14 * scale)
	elseif et == "PiercingWaveFX" then
		local target = payload.TargetPosition or (pos + dir * 26)
		spawnBeam(pos, target, def.PrimaryColor, 3.0 * scale, 0.85)
		spawnBeam(pos, target, Color3.fromRGB(255, 252, 230), 1.3 * scale, 0.78)
		local forwardTilt = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(90), 0)).Rotation
		for i = 1, 4 do
			spawnRingWave(pos + dir * (i * 5.5), def.PrimaryColor, Vector3.new(0.4, 2, 2), Vector3.new(0.4, 11 * scale, 11 * scale), 0.78, forwardTilt)
		end
	elseif et == "GrindTickFX" then
		spawnImpactSphere(pos, def.PrimaryColor, 2.2 * scale, 9.5 * scale, 0.34)
		spawnRingWave(pos, bladeCol, Vector3.new(0.35, 12 * scale, 12 * scale), Vector3.new(0.35, 3 * scale, 3 * scale), 0.34)
	elseif et == "GrindBurstFX" or et == "LightningShockFX" or et == "GravityRepulseFX" then
		spawnImpactSphere(pos, def.PrimaryColor, 4 * scale, 28 * scale, 0.92)
		spawnRingWave(pos, bladeCol, Vector3.new(0.6, 4 * scale, 4 * scale), Vector3.new(0.6, 36 * scale, 36 * scale), 0.92)
		spawnLightningBolts(pos, def.PrimaryColor, def.AccentColor, 8, 16 * scale)
	elseif et == "CrossSlashFX" then
		for a = -1, 1, 2 do
			local c = makeVFXPart({
				Size = Vector3.new(0.4, 0.4, 18),
				CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(a * 45), math.rad(a * 35)),
				Color = bladeCol,
				Transparency = 0.08,
				Lifetime = 0.65,
			})
			TweenService:Create(c, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.1, 0.1, 24),
				Transparency = 1,
			}):Play()
		end
	elseif et == "BungeeTetherFX" then
		local tgt = payload.TargetPosition or (pos + dir * 10)
		spawnBeam(pos, tgt, def.PrimaryColor, 1.4, 0.75)
		spawnImpactSphere(tgt, def.PrimaryColor, 2, 16, 0.75)
	elseif et == "ODMGrappleWireFX" then
		local tgt = payload.TargetPosition or (pos + dir * 48)
		local rightOff = Vector3.new(-dir.Z, 0, dir.X) * 1.1
		spawnBeam(pos + rightOff, tgt, Color3.fromRGB(220, 230, 240), 0.28, 0.55)
		spawnBeam(pos - rightOff, tgt, Color3.fromRGB(220, 230, 240), 0.28, 0.55)
		spawnImpactSphere(pos, Color3.fromRGB(225, 240, 255), 1.5, 8, 0.4)
	elseif et == "RoomDomeFX" then
		spawnImpactSphere(pos, Color3.fromRGB(70, 225, 255), 6, 46 * scale, 1.15)
		spawnRingWave(pos, Color3.fromRGB(160, 248, 255), Vector3.new(0.6, 6, 6), Vector3.new(0.6, 52 * scale, 52 * scale), 1.15)
	elseif et == "InfinityShieldFX" then
		local dur = payload.Duration or 3.0
		local shield = makeVFXPart({
			Size = Vector3.new(11, 11, 11),
			CFrame = CFrame.new(pos),
			Color = def.AccentColor,
			Shape = Enum.PartType.Ball,
			Transparency = 0.62,
			Lifetime = dur,
		})
		TweenService:Create(shield, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(12.5, 12.5, 12.5),
			Transparency = 0.95,
		}):Play()
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.4, 4, 4), Vector3.new(0.4, 18, 18), 0.75)
	elseif et == "VortexFieldFX" then
		spawnImpactSphere(pos, def.PrimaryColor, 18 * scale, 4, 1.1)
		spawnRingWave(pos, def.AccentColor, Vector3.new(0.6, 26 * scale, 26 * scale), Vector3.new(0.6, 4, 4), 1.1)
		if tag == "Rikujokoro" then
			for b = 1, 6 do
				local ang = (b / 6) * math.pi * 2
				local barPos = pos + Vector3.new(math.cos(ang) * 7, 2, math.sin(ang) * 7)
				local bar = makeVFXPart({
					Size = Vector3.new(1.2, 1.2, 8),
					CFrame = CFrame.lookAt(barPos, pos + Vector3.new(0, 2, 0)),
					Color = Color3.fromRGB(255, 225, 85),
					Transparency = 0.1,
					Lifetime = 1.1,
				})
				TweenService:Create(bar, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = CFrame.lookAt(pos + Vector3.new(math.cos(ang) * 2.5, 2, math.sin(ang) * 2.5), pos + Vector3.new(0, 2, 0)),
				}):Play()
			end
		end
	elseif et == "FlyingSlashFX" then
		local target = payload.TargetPosition or (pos + dir * 48)
		local slash = makeVFXPart({
			Size = Vector3.new(7.5, 1.4, 2.2),
			CFrame = CFrame.lookAt(pos, target) * CFrame.Angles(0, 0, math.rad(if tag == "Dismantle" then math.random(-45, 45) else 15)),
			Color = bladeCol,
			Transparency = 0.08,
			Lifetime = 0.48,
		})
		TweenService:Create(slash, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(target, target + dir),
			Size = Vector3.new(12, 1.8, 3.0),
			Transparency = 0.85,
		}):Play()
	elseif et == "HomingDiscFX" then
		local target = payload.TargetPosition or (pos + dir * 48)
		local disc = makeVFXPart({
			Size = Vector3.new(0.6, 8.5, 8.5),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = def.PrimaryColor,
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.12,
			Lifetime = 0.42,
		})
		TweenService:Create(disc, TweenInfo.new(0.36, Enum.EasingStyle.Linear), {
			CFrame = CFrame.new(target) * CFrame.Angles(0, math.rad(540), math.rad(90)),
			Transparency = 0.65,
		}):Play()
	elseif et == "SummonEntityFX" then
		local target = payload.TargetPosition or (pos + dir * 24)
		if tag == "GuanyinPalm" then
			local palm = makeVFXPart({
				Size = Vector3.new(16, 4, 16),
				CFrame = CFrame.new(target + Vector3.new(0, 42, 0)),
				Color = def.PrimaryColor,
				Transparency = 0.08,
				Lifetime = 0.65,
			})
			TweenService:Create(palm, TweenInfo.new(0.34, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
				CFrame = CFrame.new(target),
				Transparency = 0.65,
			}):Play()
		else
			for s = 1, 3 do
				local off = Vector3.new((s - 2) * 3.5, 1.5, 0)
				local ent = makeVFXPart({
					Size = Vector3.new(2.4, 4.5, 3.2),
					CFrame = CFrame.lookAt(pos + off, target + off),
					Color = if s % 2 == 1 then def.PrimaryColor else def.AccentColor,
					Transparency = 0.18,
					Lifetime = 0.55,
				})
				TweenService:Create(ent, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = CFrame.lookAt(target + off, target + off + dir),
					Transparency = 0.9,
				}):Play()
			end
		end
	elseif et == "MeleeFlowStartFX" then
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.4, 3, 3), Vector3.new(0.4, 16, 16), 0.45)
		spawnAnimeStarburst(pos + dir * 2, def.PrimaryColor, def.AccentColor, 1.0, false)
	elseif et == "DragonChargeFX" then
		local target = payload.TargetPosition or (pos + dir * 48)
		spawnBeam(pos, target, def.PrimaryColor, 3.6, payload.Duration or 0.65)
		spawnRingWave(pos, def.AccentColor, Vector3.new(0.6, 4, 4), Vector3.new(0.6, 20, 20), 0.55)
		spawnLightningBolts(pos + dir * 4, def.PrimaryColor, def.AccentColor, 6, 14)
	elseif et == "FlameArrowFX" then
		local target = payload.TargetPosition or (pos + dir * 40)
		if tag == "WarhammerSpikes" then
			for sp = 1, 6 do
				local sPos = pos + dir * (sp * 7.0)
				local spike = makeVFXPart({
					Size = Vector3.new(3.2, 2.0, 3.2),
					CFrame = CFrame.new(sPos) * CFrame.Angles(math.rad(math.random(-12, 12)), 0, math.rad(math.random(-12, 12))),
					Color = Color3.fromRGB(235, 245, 255),
					Transparency = 0.08,
					Lifetime = 1.05,
				})
				TweenService:Create(spike, TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					Size = Vector3.new(4.2, 18 + sp * 2, 4.2),
					CFrame = CFrame.new(sPos + Vector3.new(0, 8 + sp, 0)),
				}):Play()
			end
		else
			local arrow = makeVFXPart({
				Size = Vector3.new(1.8, 1.8, 7.5),
				CFrame = CFrame.lookAt(pos, target),
				Color = if tag == "Amaterasu" then Color3.fromRGB(16, 12, 20) else def.PrimaryColor,
				Transparency = 0.06,
				Lifetime = 0.55,
			})
			TweenService:Create(arrow, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.lookAt(target, target + dir),
				Transparency = 0.7,
			}):Play()
		end
	elseif et == "TeleportStrikeFX" then
		local target = payload.TargetPosition or pos
		spawnBeam(pos, target, def.PrimaryColor, 1.6, 0.65)
		spawnAnimeStarburst(target, def.PrimaryColor, def.AccentColor, 1.5, true)
		spawnRingWave(target, def.PrimaryColor, Vector3.new(0.6, 4, 4), Vector3.new(0.6, 26, 26), 0.85)
	elseif et == "SlamLaunch" then
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.4, 3, 3), Vector3.new(0.4, 14, 14), 0.35)
		if def.Skills.Slam.Style == "TeleportKick" or def.Skills.Slam.Style == "CloneVortex" then
			renderFlankClones(pos, dir, def.PrimaryColor, def.AccentColor, 2)
		end
	elseif et == "SlamImpact" then
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.6, 4, 4), Vector3.new(0.6, 42 * scale, 42 * scale), 0.88)
		spawnRingWave(pos + Vector3.new(0, 0.8, 0), Color3.fromRGB(255, 255, 255), Vector3.new(0.4, 3, 3), Vector3.new(0.4, 32 * scale, 32 * scale), 0.70)
		spawnImpactSphere(pos, def.AccentColor, 3, 20 * scale, 0.74)
		spawnLightningBolts(pos + Vector3.new(0, 1.5, 0), def.PrimaryColor, def.AccentColor, 6, 13 * scale)
	elseif et == "GatlingPunchFX" then
		renderBarrageFists(pos, dir, def.PrimaryColor, def.AccentColor, false)
	elseif et == "VortexBlastFX" then
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.8, 5, 5), Vector3.new(0.8, 44 * scale, 44 * scale), 0.90)
		spawnRingWave(pos + Vector3.new(0, 3, 0), def.AccentColor, Vector3.new(0.6, 4, 4), Vector3.new(0.6, 32 * scale, 32 * scale), 0.85)
	elseif et == "GuardStart" then
		spawnImpactSphere(pos, def.PrimaryColor, 5, 9.2, 0.45)
	elseif et == "GuardBlock" then
		spawnImpactSphere(pos, Color3.fromRGB(255, 255, 255), 3, 11, 0.25)
	elseif et == "Empowered" or et == "ConquerorPulse" then
		spawnImpactSphere(pos, def.AccentColor, 4, 30 * scale, 1.05)
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.9, 4, 4), Vector3.new(0.9, 36 * scale, 36 * scale), 1.05)
		spawnLightningBolts(pos + Vector3.new(0, 1.5, 0), def.PrimaryColor, def.AccentColor, 10, 18 * scale)
	elseif et == "ProjectileShotFX" then
		local target = payload.TargetPosition or (pos + dir * 44)
		local orb = makeVFXPart({
			Size = Vector3.new(2.2, 2.2, 2.2),
			CFrame = CFrame.new(pos),
			Color = def.PrimaryColor,
			Shape = Enum.PartType.Ball,
			Transparency = 0.08,
			Lifetime = 0.55,
		})
		TweenService:Create(orb, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(target),
			Transparency = 0.85,
		}):Play()
		spawnBeam(pos, target, def.PrimaryColor, 0.95, 0.52)
		spawnImpactSphere(target, def.PrimaryColor, 1.5, 7.5, 0.55)
	elseif et == "HealAuraFX" then
		spawnImpactSphere(pos, def.PrimaryColor, 2.5, 12, 0.80)
		spawnRingWave(pos, Color3.fromRGB(115, 255, 165), Vector3.new(0.5, 3, 3), Vector3.new(0.5, 18, 18), 0.85)
	elseif et == "TailSweepFX" then
		local basis = CFrame.lookAt(pos, pos + dir)
		for tSide = -1, 1, 2 do
			local sweep = makeVFXPart({
				Size = Vector3.new(1.8, 1.8, 18),
				CFrame = basis * CFrame.Angles(0, math.rad(tSide * 75), 0) * CFrame.new(0, 0, -9),
				Color = def.PrimaryColor,
				Transparency = 0.12,
				Lifetime = 0.85,
			})
			TweenService:Create(sweep, TweenInfo.new(0.80, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = basis * CFrame.Angles(0, math.rad(-tSide * 25), 0) * CFrame.new(0, 1, -11),
				Transparency = 1,
			}):Play()
		end
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.7, 4, 4), Vector3.new(0.7, 36, 36), 0.85)
	elseif et == "UltBarrageCharge" or et == "UltBeamCharge" or et == "UltDragonCharge" then
		spawnImpactSphere(pos, def.PrimaryColor, 3, 16, 0.68)
		spawnRingWave(pos, def.AccentColor, Vector3.new(0.8, 28, 28), Vector3.new(0.8, 4, 4), 0.68)
		spawnLightningBolts(pos + Vector3.new(0, 1, 0), def.PrimaryColor, def.AccentColor, 8, 14)
	elseif et == "UltBarrageTick" then
		renderBarrageFists(pos, dir, def.PrimaryColor, def.AccentColor, true)
		spawnLightningBolts(pos + dir * 8, def.PrimaryColor, def.AccentColor, 3, 10)
	elseif et == "UltBarrageFinish" or et == "UltBeamEnd" or et == "UltImpact" then
		spawnImpactSphere(pos, def.PrimaryColor, 6, 52 * scale, 1.50)
		spawnImpactSphere(pos, def.AccentColor, 5, 36 * scale, 1.25)
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(1.2, 8, 8), Vector3.new(1.2, 64 * scale, 64 * scale), 1.55)
		spawnRingWave(pos + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 250, 235), Vector3.new(0.9, 6, 6), Vector3.new(0.9, 48 * scale, 48 * scale), 1.20)
		spawnLightningBolts(pos + Vector3.new(0, 2, 0), def.PrimaryColor, def.AccentColor, 12, 24 * scale)
	elseif et == "UltBeamFire" then
		local target = payload.TargetPosition or (pos + dir * 76)
		spawnBeam(pos, target, def.PrimaryColor, 9.6, 0.38)
		spawnBeam(pos, target, bladeCol, 4.6, 0.35)
		local forwardTilt = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(90), 0)).Rotation
		spawnRingWave(pos + dir * 2, def.PrimaryColor, Vector3.new(0.6, 5, 5), Vector3.new(0.6, 19, 19), 0.36, forwardTilt)
	elseif et == "UltThrowCharge" then
		spawnImpactSphere(pos, def.PrimaryColor, 3, 12, 0.65)
		for b = 0, 1 do
			local blade = makeVFXPart({
				Size = Vector3.new(1.5, 0.5, 20),
				CFrame = CFrame.new(pos) * CFrame.Angles(0, b * math.pi * 0.5, 0),
				Color = bladeCol,
				Transparency = 0.12,
				Lifetime = 0.65,
			})
			TweenService:Create(blade, TweenInfo.new(0.62, Enum.EasingStyle.Linear), {
				CFrame = blade.CFrame * CFrame.Angles(0, math.rad(420), 0),
				Transparency = 0.9,
			}):Play()
		end
	elseif et == "UltThrowTravel" then
		local target = payload.TargetPosition or pos
		local proj = makeVFXPart({
			Size = Vector3.new(14, 1.2, 14),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = def.PrimaryColor,
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.12,
			Lifetime = 0.42,
		})
		TweenService:Create(proj, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(target) * CFrame.Angles(0, math.rad(360), math.rad(90)),
			Size = Vector3.new(1.6, 22, 22),
			Transparency = 0.5,
		}):Play()
		spawnBeam(pos, target, def.PrimaryColor, 2.2, 0.50)
	elseif et == "UltThrowDome" then
		spawnImpactSphere(pos, def.PrimaryColor, 10, 48 * scale, 1.55)
		spawnRingWave(pos, bladeCol, Vector3.new(0.9, 10, 10), Vector3.new(0.9, 64 * scale, 64 * scale), 1.50)
	elseif et == "UltThrowTick" or et == "UltDomainSlashTick" then
		spawnRingWave(pos + Vector3.new(0, 1.5, 0), def.PrimaryColor, Vector3.new(0.5, 6, 6), Vector3.new(0.5, 54 * scale, 54 * scale), 0.46)
		spawnLightningBolts(pos + Vector3.new(0, 2, 0), def.PrimaryColor, bladeCol, 4, 18 * scale)
	elseif et == "UltDomainOpen" then
		renderDomainSignature(pos, scale, def, tag)
	elseif et == "UltDragonBlitz" then
		local target = payload.TargetPosition or (pos + dir * 24)
		spawnBeam(pos, target, def.PrimaryColor, 5.2, 0.72)
		spawnBeam(pos, target, Color3.fromRGB(255, 255, 255), 2.0, 0.65)
		spawnImpactSphere(target, def.PrimaryColor, 3, 18, 0.72)
		spawnLightningBolts(target, def.PrimaryColor, def.AccentColor, 5, 14)
	elseif et == "UltMeteorCall" then
		renderMeteorSignature(payload.TargetPosition or pos, scale, def, tag)
	elseif et == "UltMeteorQuake" then
		spawnImpactSphere(pos, def.PrimaryColor, 6, 40 * scale, 0.95)
		spawnRingWave(pos, def.AccentColor, Vector3.new(1.0, 8, 8), Vector3.new(1.0, 58 * scale, 58 * scale), 0.95)
	elseif et == "HitImpact" then
		spawnAnimeStarburst(pos, def.PrimaryColor, def.AccentColor, scale, scale >= 1.35)
	elseif et == "Bounce" or et == "JumpCancel" then
		local ringColor = if et == "Bounce" then Color3.fromRGB(95, 235, 255) else Color3.fromRGB(255, 225, 95)
		spawnRingWave(pos - Vector3.new(0, 1.5, 0), ringColor, Vector3.new(0.35, 2.5, 2.5), Vector3.new(0.35, 12, 12), 0.54)
	elseif et == "Stall" then
		spawnImpactSphere(pos - Vector3.new(0, 2.2, 0), Color3.fromRGB(160, 255, 180), 0.8, 3.8, 0.44)
	end
end

function VFXController.HandleHitFeedback(payload: Types.HitFeedbackPayload)
	local def = CharacterConfig.Get(payload.CharacterId or "Luffy")

	VFXController.SpawnDamageNumber(
		payload.Position,
		payload.Damage,
		payload.IsHeavy,
		def.PrimaryColor,
		payload.KBMult
	)

	local targetModel = payload.TargetModel
	if targetModel and targetModel.Parent then
		VFXController.FlashModel(targetModel, def.PrimaryColor, if payload.IsHeavy then 0.22 else 0.14)

		if animationController and payload.TargetUserId and payload.TargetUserId ~= Players.LocalPlayer.UserId then
			local animName = if payload.IsHeavy or payload.KBMult >= 1.8 then "KnockbackTumble" else "HurtFlinch"
			animationController.PlayAction(targetModel, animName, payload.CharacterId or "Luffy")
		end

		if payload.IsHeavy or payload.KBMult >= 1.75 then
			local root = targetModel:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				VFXController.SpawnKnockbackTrail(root, payload.CharacterId or "Luffy", 0.5)
			end
		end
	end
end

function VFXController.Init(animCtrl: any)
	animationController = animCtrl
	getVFXFolder()
end

return VFXController
