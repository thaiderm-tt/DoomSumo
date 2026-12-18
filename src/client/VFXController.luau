--!strict
-- Upgraded Anime VFX & Hit-Feel Renderer (Luffy, Goku, Naruto + Dopamine Hit Effects).
-- Includes Hit-Flash Highlights, 3D Floating Damage Numbers, Anime Starbursts,
-- Haki Lightning, Rasengan Vortexes, Knockback Trails, and Danger Sparks.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)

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
	TweenService:Create(sphere, TweenInfo.new(duration, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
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

-- Anime crossed slash-star + flying neon spark shards
local function spawnAnimeStarburst(pos: Vector3, primaryColor: Color3, accentColor: Color3, scale: number, isHeavy: boolean)
	local dur = if isHeavy then 0.34 else 0.22
	local s = scale * (if isHeavy then 1.35 else 1.0)

	-- Bright white core flash
	spawnImpactSphere(pos, Color3.fromRGB(255, 255, 255), 1.4 * s, 5.8 * s, dur * 0.7)
	spawnRingWave(pos, primaryColor, Vector3.new(0.35, 2 * s, 2 * s), Vector3.new(0.35, 13 * s, 13 * s), dur)

	-- Two crossed anime hit-star blades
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
		TweenService:Create(star, TweenInfo.new(dur, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.06, 0.06, 13.5 * s),
			Transparency = 1,
		}):Play()
	end

	-- Flying spark shards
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

-- Jagged Haki Lightning arcs
local function spawnLightningBolts(origin: Vector3, color: Color3, count: number, reach: number)
	for _ = 1, count do
		local dir = Vector3.new(math.random() * 2 - 1, math.random() * 1.2 - 0.2, math.random() * 2 - 1).Unit
		local p1 = origin + dir * (reach * 0.45) + Vector3.new(math.random(-2, 2), math.random(-1, 2), math.random(-2, 2))
		local p2 = origin + dir * reach
		spawnBeam(origin, p1, color, 0.32, 0.24)
		spawnBeam(p1, p2, Color3.fromRGB(25, 14, 24), 0.26, 0.24)
	end
end

-- Hit-Flash Highlight on struck character/dummy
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

-- Floating 3D Anime Damage Number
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

	-- Pop upward + sideways drift
	local drift = Vector3.new(math.random(-25, 25) * 0.12, if isHeavy then 5.2 else 3.8, math.random(-25, 25) * 0.12)
	TweenService:Create(anchor, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = anchor.CFrame + drift,
	}):Play()
	TweenService:Create(textLbl, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
end

-- Rapid wind rings + trail when launched hard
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

-- Instant 0ms local M1 close-range melee punch/weapon swing right off the limb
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

	local flat = Vector3.new(aimDir.X, 0, aimDir.Z)
	if flat.Magnitude < 0.05 then
		flat = root.CFrame.LookVector
	end
	flat = flat.Unit

	local isFinisher = (comboStep == 4)
	local baseCF = CFrame.lookAt(root.Position + Vector3.new(0, 0.6, 0), root.Position + Vector3.new(0, 0.6, 0) + flat)
	local rollTilt = if comboStep == 1 then -18 elseif comboStep == 2 then 18 elseif comboStep == 3 then 28 else 0
	local dirSign = if comboStep == 2 then -1 else 1
	local radius = if isFinisher then 6.2 else 4.5

	-- Character-specific close-range physical 3D weapon/fist melee visual!
	if charId == "Luffy" then
		-- 3D Obsidian-Crimson Haki Fist surging forward
		local fistSz = if isFinisher then 2.8 else 1.7
		local fist = makeVFXPart({
			Size = Vector3.new(fistSz, fistSz, fistSz * 1.25),
			CFrame = CFrame.lookAt(startPos + flat * 1.5, startPos + flat * 5),
			Color = Color3.fromRGB(28, 18, 30),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Ball,
			Transparency = 0.05,
			Lifetime = 0.22,
		})
		TweenService:Create(fist, TweenInfo.new(0.18, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(startPos + flat * (if isFinisher then 8.5 else 5.5), startPos + flat * 12),
			Transparency = 0.9,
		}):Play()
		if isFinisher then
			spawnLightningBolts(startPos + flat * 5, def.PrimaryColor, 3, 5)
		end
	elseif charId == "Goku" then
		-- 3D Extending Crimson Power Pole (Nyoibo) sweeping/thrusting in melee
		local poleLen = if isFinisher then 11.5 else 7.5
		local pole = makeVFXPart({
			Size = Vector3.new(poleLen, 0.42, 0.42),
			CFrame = baseCF * CFrame.new(0, 0, -poleLen * 0.5) * CFrame.Angles(0, math.rad(if isFinisher then 90 else (50 * dirSign)), 0),
			Color = Color3.fromRGB(210, 32, 32),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.04,
			Lifetime = 0.22,
		})
		TweenService:Create(pole, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = baseCF * CFrame.new(0, 0, -poleLen * 0.58) * CFrame.Angles(0, math.rad(if isFinisher then 90 else (-55 * dirSign)), 0),
			Transparency = 0.9,
		}):Play()
	elseif charId == "Naruto" then
		if isFinisher then
			-- 3D Swirling Cyan Rasengan Palm Slam
			local ras = makeVFXPart({
				Size = Vector3.new(2.6, 2.6, 2.6),
				CFrame = CFrame.new(startPos + flat * 1.8),
				Color = Color3.fromRGB(70, 215, 255),
				Shape = Enum.PartType.Ball,
				Transparency = 0.15,
				Lifetime = 0.25,
			})
			TweenService:Create(ras, TweenInfo.new(0.22, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(startPos + flat * 7.5),
				Size = Vector3.new(5.2, 5.2, 5.2),
				Transparency = 1,
			}):Play()
		else
			-- 3D Silver Kunai Slash Streak
			local blade = makeVFXPart({
				Size = Vector3.new(0.25, 0.45, 3.2),
				CFrame = baseCF * CFrame.new(dirSign * 1.4, 0, -3.5),
				Color = Color3.fromRGB(220, 235, 250),
				Material = Enum.Material.Metal,
				Transparency = 0.05,
				Lifetime = 0.18,
			})
			TweenService:Create(blade, TweenInfo.new(0.16), {
				CFrame = baseCF * CFrame.new(-dirSign * 1.8, 0, -5.2),
				Transparency = 1,
			}):Play()
		end
	end

	-- Curved 5-segment anime melee slash crescent sweeping across in front of the avatar
	for seg = -2, 2 do
		local yawDeg = seg * 22 * dirSign
		local segCF = baseCF
			* CFrame.Angles(0, math.rad(yawDeg), math.rad(rollTilt))
			* CFrame.new(0, 0, -radius)
		local arcPiece = makeVFXPart({
			Size = Vector3.new(if isFinisher then 2.5 else 1.85, if isFinisher then 0.45 else 0.30, 0.9),
			CFrame = segCF,
			Color = if math.abs(seg) <= 1 then Color3.fromRGB(255, 250, 235) else def.PrimaryColor,
			Transparency = 0.08,
			Lifetime = 0.20,
		})
		TweenService:Create(arcPiece, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = segCF * CFrame.new(0, 0, if isFinisher then -3.0 else -1.6),
			Size = Vector3.new(0.4, 0.08, 0.25),
			Transparency = 1,
		}):Play()
	end
end

local function renderBasic(charId: Types.CharacterId, payload: Types.VFXPayload)
	local def = CharacterConfig.Get(charId)
	local origin = payload.Origin
	local dir = payload.Direction or Vector3.new(0, 0, -1)
	local step = payload.ComboStep or 1
	local isFinisher = (step == 4)
	local swingPos = origin + dir * (if isFinisher then 5.2 else 3.2)
	local ringRadius = if isFinisher then 10.5 else 5.8

	-- Close-range melee shock ring (no long-range sniper beams!)
	spawnRingWave(
		swingPos,
		def.PrimaryColor,
		Vector3.new(0.28, 1.5, 1.5),
		Vector3.new(0.28, ringRadius, ringRadius),
		0.18
	)

	if charId == "Luffy" and isFinisher then
		spawnLightningBolts(swingPos, def.PrimaryColor, 4, 5.5)
		spawnImpactSphere(swingPos, Color3.fromRGB(28, 18, 30), 2.0, 6.8, 0.22)
	elseif charId == "Goku" and isFinisher then
		spawnImpactSphere(swingPos, def.PrimaryColor, 2.0, 7.0, 0.22)
	elseif charId == "Naruto" and isFinisher then
		spawnImpactSphere(swingPos, Color3.fromRGB(70, 215, 255), 2.2, 7.2, 0.22)
	end
end

local function renderPunchStart(charId: Types.CharacterId, payload: Types.VFXPayload)
	local def = CharacterConfig.Get(charId)
	local scale = payload.Scale or 1
	local dir = payload.Direction or Vector3.new(0, 0, -1)
	local forwardPos = payload.Origin + dir * 4

	if charId == "Luffy" then
		spawnImpactSphere(forwardPos, Color3.fromRGB(210, 32, 42), 2 * scale, 10 * scale, 0.28)
		spawnRingWave(payload.Origin, Color3.fromRGB(30, 20, 30), Vector3.new(0.4, 3, 3), Vector3.new(0.4, 13 * scale, 13 * scale), 0.25)
		spawnLightningBolts(payload.Origin, Color3.fromRGB(255, 55, 65), 4, 8 * scale)
	elseif charId == "Goku" then
		spawnBeam(payload.Origin, payload.Origin + dir * (15 * scale), Color3.fromRGB(215, 35, 35), 0.7 * scale, 0.28)
		spawnImpactSphere(forwardPos, def.PrimaryColor, 2.4 * scale, 9.5 * scale, 0.25)
		spawnRingWave(forwardPos, Color3.fromRGB(255, 240, 140), Vector3.new(0.4, 2, 2), Vector3.new(0.4, 12 * scale, 12 * scale), 0.25)
	elseif charId == "Naruto" then
		spawnImpactSphere(forwardPos, Color3.fromRGB(70, 215, 255), 2.6 * scale, 11 * scale, 0.3)
		spawnRingWave(forwardPos, Color3.fromRGB(200, 248, 255), Vector3.new(0.4, 2, 2), Vector3.new(0.4, 13 * scale, 13 * scale), 0.26)
		spawnRingWave(forwardPos, Color3.fromRGB(255, 165, 60), Vector3.new(0.3, 1.5, 1.5), Vector3.new(0.3, 9 * scale, 9 * scale), 0.28, CFrame.Angles(math.rad(35), 0, math.rad(45)))
	end
end

local function renderPunchImpact(charId: Types.CharacterId, payload: Types.VFXPayload)
	local def = CharacterConfig.Get(charId)
	local scale = payload.Scale or 1.15
	local pos = payload.Origin
	local dir = payload.Direction or Vector3.new(0, 0, -1)
	if dir.Magnitude < 0.05 then
		dir = Vector3.new(0, 0, -1)
	end
	dir = dir.Unit

	spawnAnimeStarburst(pos, def.PrimaryColor, def.AccentColor, 1.35 * scale, true)

	local forwardTilt = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(90), 0)).Rotation
	spawnRingWave(
		pos,
		Color3.fromRGB(255, 245, 225),
		Vector3.new(0.45, 2.5 * scale, 2.5 * scale),
		Vector3.new(0.45, 18 * scale, 18 * scale),
		0.30,
		forwardTilt
	)

	if charId == "Luffy" then
		spawnImpactSphere(pos, Color3.fromRGB(28, 16, 26), 2.2 * scale, 9.5 * scale, 0.28)
		spawnLightningBolts(pos, Color3.fromRGB(255, 45, 58), 5, 10 * scale)
	elseif charId == "Goku" then
		spawnImpactSphere(pos, Color3.fromRGB(255, 210, 55), 2.4 * scale, 10.5 * scale, 0.28)
		spawnRingWave(pos, Color3.fromRGB(255, 245, 155), Vector3.new(0.4, 2, 2), Vector3.new(0.4, 15 * scale, 15 * scale), 0.28)
	elseif charId == "Naruto" then
		spawnImpactSphere(pos, Color3.fromRGB(70, 215, 255), 2.5 * scale, 11.5 * scale, 0.30)
		spawnRingWave(pos, Color3.fromRGB(205, 250, 255), Vector3.new(0.4, 2.2, 2.2), Vector3.new(0.4, 16 * scale, 16 * scale), 0.28)
	end
end

local function renderSlamImpact(charId: Types.CharacterId, payload: Types.VFXPayload)
	local def = CharacterConfig.Get(charId)
	local scale = payload.Scale or 1
	local pos = payload.Origin

	spawnRingWave(pos, def.PrimaryColor, Vector3.new(0.6, 4, 4), Vector3.new(0.6, 38 * scale, 38 * scale), 0.42)
	spawnRingWave(pos + Vector3.new(0, 0.8, 0), Color3.fromRGB(255, 255, 255), Vector3.new(0.4, 3, 3), Vector3.new(0.4, 28 * scale, 28 * scale), 0.32)
	spawnImpactSphere(pos, def.AccentColor, 3, 19 * scale, 0.34)

	if charId == "Luffy" then
		spawnLightningBolts(pos + Vector3.new(0, 1.5, 0), def.PrimaryColor, 5, 12 * scale)
	elseif charId == "Naruto" then
		spawnImpactSphere(pos + Vector3.new(0, 2, 0), Color3.fromRGB(240, 245, 255), 4, 15 * scale, 0.35)
	end
end

local function renderUltImpact(charId: Types.CharacterId, payload: Types.VFXPayload)
	local def = CharacterConfig.Get(charId)
	local scale = payload.Scale or 1
	local pos = payload.Origin

	if charId == "Luffy" then
		local fist = makeVFXPart({
			Size = Vector3.new(16 * scale, 16 * scale, 16 * scale),
			CFrame = CFrame.new(pos + Vector3.new(0, 30, 0)),
			Color = Color3.fromRGB(25, 18, 28),
			Shape = Enum.PartType.Ball,
			Transparency = 0.05,
			Lifetime = 0.48,
		})
		TweenService:Create(fist, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(pos),
			Transparency = 0.85,
		}):Play()
		spawnImpactSphere(pos, def.PrimaryColor, 6, 52 * scale, 0.58)
		spawnRingWave(pos, Color3.fromRGB(255, 70, 70), Vector3.new(1, 8, 8), Vector3.new(1, 60 * scale, 60 * scale), 0.62)
		spawnLightningBolts(pos + Vector3.new(0, 3, 0), Color3.fromRGB(255, 55, 65), 8, 22 * scale)
	elseif charId == "Goku" then
		-- Spirit Bomb falling sphere + rising golden energy pillar
		local pillar = makeVFXPart({
			Size = Vector3.new(14 * scale, 60, 14 * scale),
			CFrame = CFrame.new(pos + Vector3.new(0, 25, 0)),
			Color = Color3.fromRGB(255, 225, 85),
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.3,
			Lifetime = 0.58,
		})
		pillar.CFrame = CFrame.new(pos + Vector3.new(0, 25, 0)) * CFrame.Angles(0, 0, math.rad(90))
		TweenService:Create(pillar, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(75, 2 * scale, 2 * scale),
			Transparency = 1,
		}):Play()
		spawnImpactSphere(pos, Color3.fromRGB(115, 235, 255), 8, 56 * scale, 0.62)
		spawnRingWave(pos, def.PrimaryColor, Vector3.new(1.2, 8, 8), Vector3.new(1.2, 64 * scale, 64 * scale), 0.65)
	elseif charId == "Naruto" then
		local disc = makeVFXPart({
			Size = Vector3.new(1.4, 54 * scale, 54 * scale),
			CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(80, 225, 255),
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.18,
			Lifetime = 0.62,
		})
		TweenService:Create(disc, TweenInfo.new(0.58, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.4, 66 * scale, 66 * scale),
			Transparency = 1,
		}):Play()
		-- 4 spinning shuriken blades
		for b = 0, 1 do
			local blade = makeVFXPart({
				Size = Vector3.new(2.2, 0.8, 56 * scale),
				CFrame = CFrame.new(pos + Vector3.new(0, 2, 0)) * CFrame.Angles(0, b * math.pi * 0.5, 0),
				Color = Color3.fromRGB(220, 250, 255),
				Transparency = 0.15,
				Lifetime = 0.5,
			})
			TweenService:Create(blade, TweenInfo.new(0.5), {
				CFrame = blade.CFrame * CFrame.Angles(0, math.rad(220), 0),
				Transparency = 1,
			}):Play()
		end
		spawnImpactSphere(pos, Color3.fromRGB(255, 145, 40), 5, 46 * scale, 0.52)
	end
end

function VFXController.HandlePayload(payload: Types.VFXPayload)
	local charId = payload.CharacterId or "Luffy"
	local def = CharacterConfig.Get(charId)
	local et = payload.EffectType
	local isRemoteUser = payload.UserId ~= nil and payload.UserId ~= Players.LocalPlayer.UserId

	if isRemoteUser and animationController and payload.UserId then
		local uid = payload.UserId
		if et == "Basic" then
			local step = math.clamp(payload.ComboStep or 1, 1, 4)
			animationController.PlayForUserId(uid, "Action", "M1_" .. tostring(step), charId)
		elseif et == "PunchChargeStart" then
			animationController.PlayForUserId(uid, "Loop", "PunchCharge", charId, 2.0)
		elseif et == "PunchChargeEnd" then
			animationController.PlayForUserId(uid, "ClearLoop", "PunchCharge", charId)
		elseif et == "PunchStart" then
			animationController.PlayForUserId(uid, "ClearLoop", "PunchCharge", charId)
			animationController.PlayForUserId(uid, "Action", "PunchDash", charId, 0.34)
		elseif et == "PunchImpact" then
			animationController.PlayForUserId(uid, "Action", "PunchImpact", charId)
		elseif et == "SlamLaunch" then
			animationController.PlayForUserId(uid, "Loop", "SlamLeap", charId, 1.5)
		elseif et == "SlamImpact" then
			animationController.PlayForUserId(uid, "ClearLoop", "SlamLeap", charId)
			animationController.PlayForUserId(uid, "Action", "SlamImpact", charId)
		elseif et == "GuardStart" then
			animationController.PlayForUserId(uid, "Loop", "Guard", charId, payload.Duration or 1.8)
		elseif et == "UltStart" then
			animationController.PlayForUserId(uid, "Loop", "UltHover", charId, 3.0)
		elseif et == "UltImpact" then
			animationController.PlayForUserId(uid, "ClearLoop", "UltHover", charId)
			animationController.PlayForUserId(uid, "Action", "UltImpact", charId)
		elseif et == "Bounce" or et == "JumpCancel" then
			animationController.PlayForUserId(uid, "Action", "BounceFlip", charId)
		end
	end

	if et == "Basic" then
		renderBasic(charId, payload)
	elseif et == "PunchChargeStart" then
		spawnRingWave(payload.Origin, def.PrimaryColor, Vector3.new(0.3, 2, 2), Vector3.new(0.3, 7.5, 7.5), 0.25)
	elseif et == "PunchStart" then
		renderPunchStart(charId, payload)
	elseif et == "PunchImpact" then
		renderPunchImpact(charId, payload)
	elseif et == "SlamLaunch" then
		spawnRingWave(payload.Origin, def.PrimaryColor, Vector3.new(0.4, 3, 3), Vector3.new(0.4, 13, 13), 0.25)
	elseif et == "SlamImpact" then
		renderSlamImpact(charId, payload)
	elseif et == "GuardStart" then
		spawnImpactSphere(payload.Origin, def.PrimaryColor, 5, 9.2, 0.45)
	elseif et == "GuardBlock" then
		spawnImpactSphere(payload.Origin, Color3.fromRGB(255, 255, 255), 3, 11, 0.25)
	elseif et == "Empowered" then
		spawnRingWave(payload.Origin, def.PrimaryColor, Vector3.new(1, 4, 4), Vector3.new(1, 24, 24), 0.45)
		spawnImpactSphere(payload.Origin, def.PrimaryColor, 3, 14, 0.4)
	elseif et == "UltStart" then
		spawnRingWave(payload.Origin, def.PrimaryColor, Vector3.new(1, 4, 4), Vector3.new(1, 28, 28), 0.45)
	elseif et == "UltImpact" then
		renderUltImpact(charId, payload)
	elseif et == "HitImpact" then
		local s = payload.Scale or 1
		spawnAnimeStarburst(payload.Origin, def.PrimaryColor, def.AccentColor, s, s >= 1.35)
	elseif et == "Bounce" or et == "JumpCancel" then
		local ringColor = if et == "Bounce" then Color3.fromRGB(95, 235, 255) else Color3.fromRGB(255, 225, 95)
		spawnRingWave(payload.Origin - Vector3.new(0, 1.5, 0), ringColor, Vector3.new(0.35, 2.5, 2.5), Vector3.new(0.35, 12, 12), 0.26)
	elseif et == "Stall" then
		spawnImpactSphere(payload.Origin - Vector3.new(0, 2.2, 0), Color3.fromRGB(160, 255, 180), 0.8, 3.4, 0.22)
	end
end

function VFXController.HandleHitFeedback(payload: Types.HitFeedbackPayload)
	local def = CharacterConfig.Get(payload.CharacterId or "Luffy")

	-- Floating 3D Damage Number & Hit-Flash Highlight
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

		-- Play flinch/tumble animation on remote players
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
