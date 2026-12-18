--!strict
-- Canon-Accurate Sculpted 3D Anime Skill Model Builder for Anime Doom Sumo (v15.0)
-- Spawns multi-part sculpted 3D anime models using WedgeParts, tapered fangs/horns/antlers,
-- curved temple eaves, 9-tailed fox silhouettes, Tengu Susanoo armor, 12-point snowflake compasses,
-- 16-feather Hakuteiken sakura wings, 3-head/6-arm Ashura, Gear 5 Hagoromo cloud fists, etc.
-- Automatically upgrades to Blender FBX MeshParts if MeshAssetRegistry IDs are populated.
-- All parts are Anchored, CanCollide=false, CanQuery=false, CanTouch=false, CastShadow=false.
-- Always uses Enum.EasingStyle.Exponential / Quad / Cubic / Linear (never deprecated styles).

local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MeshAssetRegistry = require(ReplicatedStorage.Shared.MeshAssetRegistry)

local SkillModelBuilder = {}

local modelsFolder: Folder? = nil

local function getModelsFolder(): Folder
	if modelsFolder and modelsFolder.Parent then
		return modelsFolder
	end
	local existing = Workspace:FindFirstChild("ClientSkillModels")
	if existing and existing:IsA("Folder") then
		modelsFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "ClientSkillModels"
	f.Parent = Workspace
	modelsFolder = f
	return f
end

local function createModelContainer(name: string, lifetime: number): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = getModelsFolder()
	Debris:AddItem(m, lifetime + 0.15)
	return m
end

local function configureFXPart(p: BasePart, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, transparency: number?, parent: Instance)
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Neon
	p.Transparency = transparency or 0.08
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
end

local function addPart(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	if shape then
		p.Shape = shape
	end
	configureFXPart(p, size, cf, color, material, transparency, parent)
	return p
end

local function addWedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, transparency: number?): WedgePart
	local w = Instance.new("WedgePart")
	configureFXPart(w, size, cf, color, material, transparency, parent)
	return w
end

local function safeFlatDir(dir: Vector3?): Vector3
	local d = dir or Vector3.new(0, 0, -1)
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.05 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

local function getCharRoot(char: Model?): BasePart?
	if not char or not char.Parent then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function fadeAndShrinkModel(model: Model, fadeDur: number)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			TweenService:Create(d, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
			}):Play()
		end
	end
end

local function trySpawnCustomSkillMesh(
	key: string,
	model: Model,
	startCF: CFrame,
	endCF: CFrame?,
	duration: number,
	scaleMultiplier: number?
): boolean
	local entry = MeshAssetRegistry.Skills[key]
	if not MeshAssetRegistry.HasMeshId(entry) then
		return false
	end
	local sz = entry.DefaultScale * (scaleMultiplier or 1)
	local meshPart = MeshAssetRegistry.TryCreateMeshPart(entry, startCF, model, sz, nil, nil, 0.04)
	if not meshPart then
		return false
	end
	if endCF then
		TweenService:Create(meshPart, TweenInfo.new(duration * 0.8, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			CFrame = endCF * (entry.OffsetCFrame or CFrame.identity),
			Transparency = 0.85,
		}):Play()
	else
		TweenService:Create(meshPart, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 0.9,
		}):Play()
	end
	return true
end

-- =========================================================================
-- 1. ARTICULATED 3D ANIME DRAGON (Kirin, SunFlame, Thunder, Shenron)
-- =========================================================================
function SkillModelBuilder.SpawnDragon(
	style: string,
	startPos: Vector3,
	endPos: Vector3,
	duration: number,
	followChar: Model?
)
	local primary = Color3.fromRGB(255, 110, 35)
	local accent = Color3.fromRGB(255, 225, 85)
	local eyeCol = Color3.fromRGB(255, 255, 220)
	local mat = Enum.Material.Neon
	local isKirin = (style == "Kirin")

	if isKirin then
		primary = Color3.fromRGB(70, 210, 255)
		accent = Color3.fromRGB(215, 248, 255)
		eyeCol = Color3.fromRGB(255, 255, 255)
	elseif style == "Thunder" then
		primary = Color3.fromRGB(255, 225, 45)
		accent = Color3.fromRGB(255, 145, 25)
		eyeCol = Color3.fromRGB(255, 255, 255)
	elseif style == "Shenron" then
		primary = Color3.fromRGB(255, 200, 40)
		accent = Color3.fromRGB(255, 115, 25)
		eyeCol = Color3.fromRGB(255, 40, 40)
	end

	local model = createModelContainer("AnimeDragon_" .. style, duration + 0.5)
	local dragLook = CFrame.lookAt(startPos, endPos)
	if trySpawnCustomSkillMesh(style, model, dragLook, CFrame.lookAt(endPos, endPos + safeFlatDir(endPos - startPos)), duration, if isKirin then 1.2 else 1.0) then
		return
	end

	-- Kirin dark storm thundercloud high overhead
	if isKirin then
		local cloudCenter = Vector3.new(endPos.X, startPos.Y + 72, endPos.Z)
		for c = 1, 8 do
			local ang = (c / 8) * math.pi * 2
			local rad = if c == 1 then 0 else 18
			addPart(
				model,
				Vector3.new(28, 12, 28),
				CFrame.new(cloudCenter + Vector3.new(math.cos(ang) * rad, math.random(-3, 3), math.sin(ang) * rad)),
				Color3.fromRGB(22, 26, 40),
				Enum.Material.SmoothPlastic,
				Enum.PartType.Ball,
				0.1
			)
		end
	end

	-- Sculpted Eastern Dragon Head (tapered Wedge snout, roaring jaw, fangs, branched antlers, whiskers)
	local scale = if isKirin then 1.48 elseif followChar then 1.08 else 1.28
	local headParts: { { Part: BasePart, Offset: CFrame } } = {}
	local function addHeadPart(p: BasePart, off: CFrame)
		table.insert(headParts, { Part = p, Offset = off })
	end

	-- Cranium + Tapered Wedge Snout + Roaring Lower Jaw
	addHeadPart(addPart(model, Vector3.new(3.6, 2.4, 3.8) * scale, CFrame.new(startPos), primary, mat, Enum.PartType.Ball, 0.06), CFrame.new(0, 0.5, 0.4))
	addHeadPart(addWedge(model, Vector3.new(2.8, 1.8, 4.6) * scale, CFrame.new(startPos), primary, mat, 0.06), CFrame.new(0, 0.55, -2.5) * CFrame.Angles(0, 0, math.rad(180)))
	addHeadPart(addWedge(model, Vector3.new(2.4, 1.2, 4.2) * scale, CFrame.new(startPos), accent, mat, 0.08), CFrame.new(0, -1.15, -2.2) * CFrame.Angles(math.rad(18), 0, 0))

	for side = -1, 1, 2 do
		-- Fierce glowing eyes + brow crest
		addHeadPart(addPart(model, Vector3.new(0.8, 0.65, 1.15) * scale, CFrame.new(startPos), eyeCol, mat, Enum.PartType.Ball, 0), CFrame.new(side * 1.4, 0.95, -1.5))
		-- Upper & Lower Wedge Fangs
		addHeadPart(addWedge(model, Vector3.new(0.32, 1.1, 0.42) * scale, CFrame.new(startPos), Color3.fromRGB(255, 255, 255), mat, 0.02), CFrame.new(side * 0.95, -0.35, -3.6) * CFrame.Angles(math.rad(180), 0, 0))
		addHeadPart(addWedge(model, Vector3.new(0.28, 0.85, 0.36) * scale, CFrame.new(startPos), Color3.fromRGB(255, 255, 255), mat, 0.02), CFrame.new(side * 0.82, -1.1, -3.4))
		-- Swept Branched Antler Horns (main tine + branch)
		addHeadPart(addWedge(model, Vector3.new(0.55, 0.6, 6.2) * scale, CFrame.new(startPos), accent, mat, 0.04), CFrame.new(side * 1.65, 2.35, 2.4) * CFrame.Angles(math.rad(32), side * math.rad(-22), 0))
		addHeadPart(addWedge(model, Vector3.new(0.38, 0.42, 3.0) * scale, CFrame.new(startPos), eyeCol, mat, 0.06), CFrame.new(side * 2.15, 3.55, 2.9) * CFrame.Angles(math.rad(55), side * math.rad(-12), 0))
		-- Flowing Lightning / Flame Whiskers
		addHeadPart(addWedge(model, Vector3.new(0.32, 0.32, 4.4) * scale, CFrame.new(startPos), eyeCol, mat, 0.08), CFrame.new(side * 2.35, -0.35, -2.5) * CFrame.Angles(math.rad(-12), side * math.rad(-42), 0))
	end

	-- 16 Articulated Sinuous Body Segments + Sharp Wedge Dorsal Fins
	local segCount = 16
	local segments: { { Body: Part, Spike: WedgePart } } = {}
	for i = 1, segCount do
		local frac = (i - 1) / (segCount - 1)
		local radius = (3.5 * (1 - frac * 0.74)) * scale
		local segBody = addPart(
			model,
			Vector3.new(radius, radius * 0.92, radius * 1.5),
			CFrame.new(startPos),
			if i % 2 == 0 then primary else accent,
			mat,
			Enum.PartType.Ball,
			0.1 + frac * 0.24
		)
		local spike = addWedge(
			model,
			Vector3.new(0.42 * scale, 2.4 * (1 - frac * 0.5) * scale, 1.8 * scale),
			CFrame.new(startPos),
			accent,
			mat,
			0.12
		)
		table.insert(segments, { Body = segBody, Spike = spike })
	end

	local effectiveStart = if isKirin then Vector3.new(endPos.X, startPos.Y + 68, endPos.Z) else startPos
	local startTime = os.clock()
	local faded = false
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local elapsed = os.clock() - startTime
		if not model.Parent or elapsed >= duration + 0.35 then
			conn:Disconnect()
			return
		end
		if elapsed >= duration and not faded then
			faded = true
			fadeAndShrinkModel(model, 0.32)
		end

		local t = math.clamp(elapsed / duration, 0, 1)
		local headPos: Vector3
		local forwardDir: Vector3

		if followChar then
			local hrp = getCharRoot(followChar)
			if hrp then
				local lv = hrp.CFrame.LookVector
				forwardDir = lv
				local right = lv:Cross(Vector3.new(0, 1, 0))
				local sideOff = if right.Magnitude > 0.05 then right.Unit * math.sin(elapsed * 11) * 2.5 else Vector3.zero
				headPos = hrp.Position + lv * 3.8 + sideOff
			else
				headPos = effectiveStart:Lerp(endPos, t)
				forwardDir = (endPos - effectiveStart).Unit
			end
		else
			local travel = math.min(1, t * 1.18)
			local basePos = effectiveStart:Lerp(endPos, travel)
			local pathDir = (endPos - effectiveStart)
			forwardDir = if pathDir.Magnitude > 0.1 then pathDir.Unit else Vector3.new(0, -1, 0)
			local sideAxis = forwardDir:Cross(Vector3.new(0, 1, 0))
			if sideAxis.Magnitude < 0.05 then
				sideAxis = Vector3.new(1, 0, 0)
			else
				sideAxis = sideAxis.Unit
			end
			local coil = sideAxis * (math.sin(t * math.pi * 3) * (if isKirin then 5.5 else 4.0) * (1 - travel * 0.4))
			headPos = basePos + coil
		end

		local headCF = CFrame.lookAt(headPos, headPos + forwardDir)
		for _, hp in ipairs(headParts) do
			local pScaled = hp.Offset.Position * scale
			hp.Part.CFrame = headCF * CFrame.new(pScaled) * hp.Offset.Rotation
		end

		local rightVec = headCF.RightVector
		local upVec = headCF.UpVector
		for idx, seg in ipairs(segments) do
			local backDist = idx * 2.6 * scale
			local wave = math.sin(elapsed * 14 - idx * 0.62) * (1.8 + idx * 0.12) * scale
			local waveY = math.cos(elapsed * 12 - idx * 0.52) * 1.1 * scale
			local sPos = headPos - forwardDir * backDist + rightVec * wave + upVec * waveY
			local lookNext = if idx == 1 then headPos else segments[idx - 1].Body.Position
			local segCF = CFrame.lookAt(sPos, lookNext)
			seg.Body.CFrame = segCF
			seg.Spike.CFrame = segCF * CFrame.new(0, 1.55 * scale, 0) * CFrame.Angles(math.rad(-20), 0, 0)
		end
	end)
end

-- =========================================================================
-- 2. LUFFY GEAR 5: COLOSSAL BAJRANG GUN FIST (+ Glossy Haki + Hagoromo Steam Clouds)
-- =========================================================================
function SkillModelBuilder.SpawnBajrangFist(targetPos: Vector3, scale: number)
	local dur = 1.25
	local model = createModelContainer("BajrangGunFist", dur + 0.3)
	if trySpawnCustomSkillMesh("BajrangFist", model, CFrame.new(targetPos + Vector3.new(0, 72, 0)), CFrame.new(targetPos + Vector3.new(0, 8, 0)), 0.72, scale) then
		return
	end
	local startY = 82
	local originPos = targetPos + Vector3.new(0, startY, 0)
	local darkHaki = Color3.fromRGB(16, 10, 20)
	local crimson = Color3.fromRGB(235, 34, 48)
	local steamWhite = Color3.fromRGB(246, 248, 255)

	local parts: { { Part: BasePart, Offset: Vector3 } } = {}
	local function addFistPart(sz: Vector3, off: Vector3, col: Color3, mat: Enum.Material, sh: Enum.PartType?, tr: number?, rot: CFrame?, refl: number?)
		local cf = CFrame.new(originPos + off * scale) * (rot or CFrame.identity)
		local p = addPart(model, sz * scale, cf, col, mat, sh, tr or 0.04)
		p.Reflectance = refl or 0
		table.insert(parts, { Part = p, Offset = off * scale })
	end

	-- Muscular Forearm + 3 Glowing Crimson Conqueror Haki Shockwave Rings
	addFistPart(Vector3.new(14, 26, 14), Vector3.new(0, 27, 0), darkHaki, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 0.02, CFrame.Angles(0, 0, math.rad(90)), 0.25)
	for r = 0, 2 do
		addFistPart(Vector3.new(2.2, 18 + r * 1.4, 18 + r * 1.4), Vector3.new(0, 17 + r * 7, 0), crimson, Enum.Material.Neon, Enum.PartType.Cylinder, 0.12, CFrame.Angles(0, 0, math.rad(90)))
	end
	-- Fluffy Gear 5 White Hagoromo Steam Clouds swirling around wrist
	for c = 1, 8 do
		local ang = (c / 8) * math.pi * 2
		addFistPart(Vector3.new(7.5, 5.5, 7.5), Vector3.new(math.cos(ang) * 12.5, 16.5 + math.sin(ang * 2) * 2.5, math.sin(ang) * 12.5), steamWhite, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.14)
	end
	-- Glossy Obsidian Armament Palm + 4 Individually Curled Fingers + Glowing Knuckles + Thumb
	addFistPart(Vector3.new(22, 18, 16), Vector3.new(0, 4, 0), darkHaki, Enum.Material.SmoothPlastic, nil, 0.02, nil, 0.3)
	for f = 1, 4 do
		local xOff = (f - 2.5) * 5.2
		addFistPart(Vector3.new(4.6, 10.5, 12.2), Vector3.new(xOff, -7.8, -2.5), darkHaki, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.02, nil, 0.3)
		addFistPart(Vector3.new(4.8, 3.6, 5.6), Vector3.new(xOff, -12.2, -5.6), crimson, Enum.Material.Neon, Enum.PartType.Ball, 0.04)
	end
	addFistPart(Vector3.new(6.4, 9.6, 9.0), Vector3.new(12.2, -3.2, -4.5), darkHaki, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.02, nil, 0.3)

	for _, entry in ipairs(parts) do
		TweenService:Create(entry.Part, TweenInfo.new(0.68, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
			CFrame = CFrame.new(targetPos + Vector3.new(0, 9, 0) + entry.Offset) * entry.Part.CFrame.Rotation,
		}):Play()
	end
	task.delay(0.85, function()
		if model.Parent then
			fadeAndShrinkModel(model, 0.35)
		end
	end)
end

-- =========================================================================
-- 3. SUKUNA: MALEVOLENT SHRINE TEMPLE (Sculpted Skull, Ribcage & Upturned Pagoda Eaves)
-- =========================================================================
function SkillModelBuilder.SpawnMalevolentShrine(centerPos: Vector3, forwardDir: Vector3, duration: number)
	local model = createModelContainer("MalevolentShrineTemple", duration + 0.5)
	local dir = safeFlatDir(forwardDir)
	local basis = CFrame.lookAt(centerPos - dir * 8, centerPos + dir * 10)
	if trySpawnCustomSkillMesh("MalevolentShrine", model, basis * CFrame.new(0, -16, 0), basis * CFrame.new(0, 2, 0), duration, 1) then
		return
	end
	local boneCol = Color3.fromRGB(228, 220, 206)
	local crimsonWood = Color3.fromRGB(138, 18, 26)
	local darkObsidian = Color3.fromRGB(18, 14, 20)
	local redGlow = Color3.fromRGB(255, 30, 42)

	local shrineParts: { { Part: BasePart, FinalCF: CFrame } } = {}
	local function addShrinePart(p: BasePart, relCF: CFrame)
		local finalCF = basis * relCF
		p.CFrame = finalCF * CFrame.new(0, -32, 0)
		table.insert(shrineParts, { Part = p, FinalCF = finalCF })
	end

	-- Stepped Temple Base
	addShrinePart(addPart(model, Vector3.new(26, 2.5, 22), basis, darkObsidian, Enum.Material.Slate, nil, 0.02), CFrame.new(0, 1.2, 0))
	addShrinePart(addPart(model, Vector3.new(20, 2.5, 16), basis, crimsonWood, Enum.Material.Wood, nil, 0.02), CFrame.new(0, 3.6, 0))
	-- 4 Crimson Pillars + Ribcage Arches on Sides
	for _, px in ipairs({ -7.8, 7.8 }) do
		for _, pz in ipairs({ -5.5, 5.5 }) do
			addShrinePart(addPart(model, Vector3.new(2.2, 18.5, 2.2), basis, crimsonWood, Enum.Material.Wood, Enum.PartType.Cylinder, 0.02), CFrame.new(px, 13, pz) * CFrame.Angles(0, 0, math.rad(90)))
		end
	end
	for side = -1, 1, 2 do
		for rib = 1, 3 do
			addShrinePart(
				addWedge(model, Vector3.new(1.2, 2.2, 8.5), basis, boneCol, Enum.Material.Marble, 0.04),
				CFrame.new(side * 10.5, 8 + rib * 3.4, -1.0) * CFrame.Angles(0, side * math.rad(28), side * math.rad(-18))
			)
		end
	end
	-- Central Horned Demonic Skull Crest + Glowing Crimson Eyes + Jagged Teeth
	addShrinePart(addPart(model, Vector3.new(7.4, 8.0, 6.4), basis, boneCol, Enum.Material.Marble, Enum.PartType.Ball, 0.02), CFrame.new(0, 15.2, -2.2))
	for side = -1, 1, 2 do
		addShrinePart(addPart(model, Vector3.new(1.6, 1.3, 1.5), basis, redGlow, Enum.Material.Neon, Enum.PartType.Ball, 0), CFrame.new(side * 1.9, 16.0, -5.0))
		addShrinePart(addWedge(model, Vector3.new(1.6, 6.2, 2.0), basis, boneCol, Enum.Material.Marble, 0.02), CFrame.new(side * 4.5, 20.2, -2.2) * CFrame.Angles(0, 0, side * math.rad(-32)))
	end
	for t = -2, 2 do
		addShrinePart(addWedge(model, Vector3.new(0.9, 2.0, 1.0), basis, boneCol, Enum.Material.Marble, 0.02), CFrame.new(t * 1.15, 11.2, -4.6) * CFrame.Angles(math.rad(180), 0, 0))
	end
	-- Double-Tiered Curved Pagoda Roofs with Upturned Crimson Wedge Eaves
	for tier, info in ipairs({ { W = 28, D = 18, Y = 22.2 }, { W = 21, D = 12, Y = 27.2 } }) do
		addShrinePart(addPart(model, Vector3.new(info.W, 2.2, info.D), basis, darkObsidian, Enum.Material.Slate, nil, 0.02), CFrame.new(0, info.Y, 0))
		for side = -1, 1, 2 do
			addShrinePart(
				addWedge(model, Vector3.new(info.D * 0.9, 3.6, 7.5), basis, crimsonWood, Enum.Material.Wood, 0.02),
				CFrame.new(side * (info.W * 0.5 + 3.0), info.Y + 1.4, 0) * CFrame.Angles(0, side * math.rad(90), 0)
			)
		end
	end

	for _, item in ipairs(shrineParts) do
		TweenService:Create(item.Part, TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			CFrame = item.FinalCF,
		}):Play()
	end
	task.delay(duration - 0.35, function()
		if model.Parent then
			fadeAndShrinkModel(model, 0.35)
		end
	end)
end

-- =========================================================================
-- 4. NARUTO: NINE-TAILS KURAMA FOX HEAD + 9 TAPERED LASHING TAILS
-- =========================================================================
function SkillModelBuilder.SpawnKuramaAvatar(origin: Vector3, forwardDir: Vector3, duration: number)
	local model = createModelContainer("KuramaNineTails", duration + 0.3)
	local dir = safeFlatDir(forwardDir)
	local basis = CFrame.lookAt(origin, origin + dir)
	if trySpawnCustomSkillMesh("Kurama", model, basis * CFrame.new(0, 2, 2), basis * CFrame.new(0, 3, -6), duration, 1) then
		return
	end
	local orange = Color3.fromRGB(255, 118, 22)
	local gold = Color3.fromRGB(255, 198, 55)
	local redEye = Color3.fromRGB(255, 25, 32)

	-- Sculpted Kurama Chakra Fox Head + Tapered Wedge Snout + Swept Pointed Ears
	local headCenter = basis * CFrame.new(0, 5.8, 1.4)
	addPart(model, Vector3.new(6.4, 5.2, 6.2), headCenter, orange, Enum.Material.Neon, Enum.PartType.Ball, 0.2)
	addWedge(model, Vector3.new(3.8, 2.8, 5.8), headCenter * CFrame.new(0, -0.6, -4.4) * CFrame.Angles(0, 0, math.rad(180)), gold, Enum.Material.Neon, 0.18)
	for side = -1, 1, 2 do
		addWedge(model, Vector3.new(1.8, 6.4, 2.4), headCenter * CFrame.new(side * 2.8, 4.4, 1.8) * CFrame.Angles(math.rad(-26), 0, side * math.rad(-24)), orange, Enum.Material.Neon, 0.16)
		addPart(model, Vector3.new(1.3, 0.55, 1.3), headCenter * CFrame.new(side * 1.6, 0.7, -3.1) * CFrame.Angles(0, 0, side * math.rad(18)), redEye, Enum.Material.Neon, nil, 0)
	end

	-- 9 Distinct Tapering Chakra Tails fanning out and lashing forward!
	for t = 1, 9 do
		local spread = ((t - 5) / 4) * math.rad(82)
		local tailBase = basis * CFrame.new(0, 1.4, 2.4) * CFrame.Angles(math.rad(18), spread, 0)
		local tail = addWedge(model, Vector3.new(1.8, 2.2, 17.5), tailBase * CFrame.new(0, 0, 8.2), if t % 2 == 0 then gold else orange, Enum.Material.Neon, 0.16)
		TweenService:Create(tail, TweenInfo.new(duration * 0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = basis * CFrame.Angles(0, spread * 0.35, 0) * CFrame.new(0, 1.8, -11.0),
			Transparency = 0.85,
		}):Play()
	end
end

-- =========================================================================
-- 5. NETERO: 100-TYPE GUANYIN BODHISATTVA STATUE, LOTUS, HALO & GOLDEN PALMS
-- =========================================================================
function SkillModelBuilder.SpawnGuanyinBodhisattva(origin: Vector3, targetPos: Vector3, mode: string, duration: number)
	local model = createModelContainer("GuanyinBodhisattva", duration + 0.3)
	local gold = Color3.fromRGB(255, 212, 62)
	local warmGold = Color3.fromRGB(255, 242, 150)
	local dir = safeFlatDir(targetPos - origin)
	local statueCF = CFrame.lookAt(origin - dir * 5.5 + Vector3.new(0, 9, 0), targetPos + Vector3.new(0, 6, 0))
	if trySpawnCustomSkillMesh("Guanyin", model, statueCF, CFrame.lookAt(targetPos + Vector3.new(0, 6, 0), targetPos + dir * 10 + Vector3.new(0, 6, 0)), duration, 1) then
		return
	end

	-- Golden Bodhisattva Bust + Lotus Crown + 8-Spoked Dharmachakra Halo + Radiating Background Arms
	addPart(model, Vector3.new(7.5, 11, 5.5), statueCF, gold, Enum.Material.Neon, Enum.PartType.Ball, 0.16)
	addPart(model, Vector3.new(4.4, 5.2, 4.4), statueCF * CFrame.new(0, 7.6, 0), warmGold, Enum.Material.Neon, Enum.PartType.Ball, 0.12)
	addWedge(model, Vector3.new(2.8, 3.6, 2.8), statueCF * CFrame.new(0, 11.4, 0), gold, Enum.Material.Neon, 0.1)
	addPart(model, Vector3.new(0.6, 17, 17), statueCF * CFrame.new(0, 7.6, 3.0) * CFrame.Angles(0, math.rad(90), 0), gold, Enum.Material.Neon, Enum.PartType.Cylinder, 0.25)
	for s = 0, 3 do
		addPart(model, Vector3.new(0.5, 16.5, 0.5), statueCF * CFrame.new(0, 7.6, 3.0) * CFrame.Angles(0, 0, math.rad(s * 45)), warmGold, Enum.Material.Neon, nil, 0.18)
	end
	for side = -1, 1, 2 do
		for a = 1, 5 do
			local ang = math.rad(-40 + a * 20)
			addPart(model, Vector3.new(8.5, 1.4, 1.4), statueCF * CFrame.new(side * 7.5, 2 + math.sin(ang) * 6.5, 1.5) * CFrame.Angles(0, 0, side * ang), gold, Enum.Material.Neon, nil, 0.2)
		end
	end

	if mode == "Clap" then
		for side = -1, 1, 2 do
			local palm = addPart(
				model,
				Vector3.new(3.2, 14, 10),
				CFrame.lookAt(targetPos + Vector3.new(side * 22, 6, 0), targetPos + Vector3.new(0, 6, 0)),
				gold,
				Enum.Material.Neon,
				nil,
				0.08
			)
			TweenService:Create(palm, TweenInfo.new(duration * 0.65, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
				CFrame = CFrame.lookAt(targetPos + Vector3.new(side * 2.2, 6, 0), targetPos + Vector3.new(0, 6, 0)),
				Transparency = 0.75,
			}):Play()
		end
	elseif mode == "Slap" then
		local palm = addPart(model, Vector3.new(13, 3.2, 15), CFrame.new(targetPos + Vector3.new(0, 44, 0)), gold, Enum.Material.Neon, nil, 0.06)
		for f = 1, 4 do
			local finger = addPart(model, Vector3.new(2.4, 2.8, 7.2), CFrame.new(targetPos + Vector3.new((f - 2.5) * 3.0, 44, -9.8)), warmGold, Enum.Material.Neon, nil, 0.08)
			TweenService:Create(finger, TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
				CFrame = CFrame.new(targetPos + Vector3.new((f - 2.5) * 3.0, 1.8, -9.8)),
				Transparency = 0.72,
			}):Play()
		end
		TweenService:Create(palm, TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
			CFrame = CFrame.new(targetPos + Vector3.new(0, 1.8, 0)),
			Transparency = 0.7,
		}):Play()
	else
		for side = -1, 1, 2 do
			addPart(model, Vector3.new(2.2, 11, 8), statueCF * CFrame.new(side * 5.2, 1.5, -6.5) * CFrame.Angles(0, side * math.rad(-15), 0), warmGold, Enum.Material.Neon, nil, 0.12)
		end
	end
	task.delay(duration * 0.78, function()
		if model.Parent then
			fadeAndShrinkModel(model, 0.3)
		end
	end)
end

-- =========================================================================
-- 6. MEGUMI / NARUTO: 3D CANON SUMMONS (Divine Dog, Nue, Toad, Shadow Clones)
-- =========================================================================
function SkillModelBuilder.SpawnTenShadows(kind: string, origin: Vector3, targetPos: Vector3)
	local dur = 0.65
	local model = createModelContainer("TenShadows_" .. kind, dur + 0.3)
	local basis = CFrame.lookAt(origin, targetPos)
	local shadowCol = Color3.fromRGB(16, 16, 28)

	if kind == "DivineDog" then
		local wolfParts: { { P: BasePart, Off: CFrame } } = {}
		local function wp(p: BasePart, off: CFrame)
			p.CFrame = basis * off
			table.insert(wolfParts, { P = p, Off = off })
		end
		wp(addPart(model, Vector3.new(3.2, 2.8, 6.2), basis, shadowCol, Enum.Material.Neon, Enum.PartType.Ball, 0.06), CFrame.new(0, 2.0, 0))
		wp(addWedge(model, Vector3.new(2.4, 2.2, 3.6), basis, shadowCol, Enum.Material.Neon, 0.06), CFrame.new(0, 3.2, -3.6) * CFrame.Angles(0, 0, math.rad(180)))
		wp(addPart(model, Vector3.new(1.2, 1.1, 2.2), basis, Color3.fromRGB(235, 240, 250), Enum.Material.Neon, nil, 0.04), CFrame.new(0, 2.8, -5.2))
		for side = -1, 1, 2 do
			wp(addPart(model, Vector3.new(0.6, 0.6, 0.6), basis, Color3.fromRGB(255, 50, 65), Enum.Material.Neon, Enum.PartType.Ball, 0), CFrame.new(side * 0.85, 3.8, -4.4))
			wp(addWedge(model, Vector3.new(0.7, 2.6, 1.1), basis, shadowCol, Enum.Material.Neon, 0.06), CFrame.new(side * 0.95, 4.9, -2.5))
		end
		wp(addWedge(model, Vector3.new(1.0, 1.2, 4.2), basis, shadowCol, Enum.Material.Neon, 0.08), CFrame.new(0, 2.4, 4.2) * CFrame.Angles(math.rad(15), math.rad(180), 0))
		local destBasis = CFrame.lookAt(targetPos, targetPos + basis.LookVector)
		for _, item in ipairs(wolfParts) do
			TweenService:Create(item.P, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = destBasis * item.Off,
				Transparency = 0.85,
			}):Play()
		end
	elseif kind == "Nue" then
		local skyStart = CFrame.lookAt(origin + Vector3.new(0, 18, 0), targetPos)
		local body = addPart(model, Vector3.new(4.2, 3.6, 6.8), skyStart, shadowCol, Enum.Material.Neon, Enum.PartType.Ball, 0.08)
		local mask = addWedge(model, Vector3.new(2.8, 2.6, 1.8), skyStart * CFrame.new(0, 0.8, -3.6), Color3.fromRGB(245, 245, 255), Enum.Material.SmoothPlastic, 0.04)
		local wingL = addWedge(model, Vector3.new(0.8, 4.8, 12.5), skyStart * CFrame.new(-7.0, 0.8, 0) * CFrame.Angles(0, math.rad(90), math.rad(22)), Color3.fromRGB(95, 195, 255), Enum.Material.Neon, 0.08)
		local wingR = addWedge(model, Vector3.new(0.8, 4.8, 12.5), skyStart * CFrame.new(7.0, 0.8, 0) * CFrame.Angles(0, math.rad(-90), math.rad(-22)), Color3.fromRGB(95, 195, 255), Enum.Material.Neon, 0.08)
		local destCF = CFrame.lookAt(targetPos + Vector3.new(0, 2, 0), targetPos + basis.LookVector)
		TweenService:Create(body, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = destCF, Transparency = 0.8 }):Play()
		TweenService:Create(mask, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = destCF * CFrame.new(0, 0.8, -3.6), Transparency = 0.8 }):Play()
		TweenService:Create(wingL, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = destCF * CFrame.new(-7.0, 0.8, 0) * CFrame.Angles(0, math.rad(90), math.rad(22)), Transparency = 0.85 }):Play()
		TweenService:Create(wingR, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = destCF * CFrame.new(7.0, 0.8, 0) * CFrame.Angles(0, math.rad(-90), math.rad(-22)), Transparency = 0.85 }):Play()
	else
		addPart(model, Vector3.new(5.5, 4.0, 5.5), basis * CFrame.new(0, 1.5, 2), Color3.fromRGB(45, 75, 115), Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.1)
		local dist = (targetPos - origin).Magnitude
		local mid = (origin + targetPos) * 0.5
		local tongue = addPart(model, Vector3.new(0.85, 0.85, math.max(1, dist)), CFrame.lookAt(mid, targetPos), Color3.fromRGB(255, 110, 165), Enum.Material.Neon, nil, 0.1)
		TweenService:Create(tongue, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
	end
end

function SkillModelBuilder.SpawnShadowClones(origin: Vector3, targetPos: Vector3, primary: Color3, accent: Color3, count: number)
	local model = createModelContainer("ShadowClones", 0.72)
	local dir = safeFlatDir(targetPos - origin)
	for i = 1, count do
		local side = (i - (count + 1) * 0.5) * 4.0
		local cStart = CFrame.lookAt(origin + Vector3.new(0, 0.5, 0), origin + dir * 20) * CFrame.new(side, 0, -1.5)
		local cEnd = CFrame.lookAt(targetPos + Vector3.new(0, 0.5, 0), targetPos + dir * 20) * CFrame.new(side * 0.5, 0, 0)
		local body = addPart(model, Vector3.new(2.0, 2.2, 1.1), cStart, accent, Enum.Material.Neon, nil, 0.18)
		local head = addPart(model, Vector3.new(1.3, 1.3, 1.3), cStart * CFrame.new(0, 1.8, 0), primary, Enum.Material.Neon, Enum.PartType.Ball, 0.15)
		local rArm = addPart(model, Vector3.new(0.8, 1.9, 0.8), cStart * CFrame.new(1.4, 0.4, -0.8) * CFrame.Angles(math.rad(-65), 0, 0), accent, Enum.Material.Neon, nil, 0.18)
		local lArm = addPart(model, Vector3.new(0.8, 1.9, 0.8), cStart * CFrame.new(-1.4, 0.4, -0.8) * CFrame.Angles(math.rad(-65), 0, 0), accent, Enum.Material.Neon, nil, 0.18)
		TweenService:Create(body, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = cEnd, Transparency = 0.9 }):Play()
		TweenService:Create(head, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = cEnd * CFrame.new(0, 1.8, 0), Transparency = 0.9 }):Play()
		TweenService:Create(rArm, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = cEnd * CFrame.new(1.4, 0.4, -0.8) * CFrame.Angles(math.rad(-65), 0, 0), Transparency = 0.9 }):Play()
		TweenService:Create(lArm, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = cEnd * CFrame.new(-1.4, 0.4, -0.8) * CFrame.Angles(math.rad(-65), 0, 0), Transparency = 0.9 }):Play()
	end
end

-- =========================================================================
-- 7. EREN: COLOSSAL TITAN STOMP FOOT & STEAM CLOUD COLLAR
-- =========================================================================
function SkillModelBuilder.SpawnColossalTitan(targetPos: Vector3, duration: number)
	local model = createModelContainer("ColossalTitanStomp", duration + 0.4)
	if trySpawnCustomSkillMesh("ColossalTitan", model, CFrame.new(targetPos + Vector3.new(0, 32, 0)), CFrame.new(targetPos + Vector3.new(0, 4, 0)), duration, 1) then
		return
	end
	local flesh = Color3.fromRGB(185, 36, 36)
	local bone = Color3.fromRGB(238, 230, 218)
	local steam = Color3.fromRGB(235, 240, 248)
	local footStart = targetPos + Vector3.new(0, 74, 0)

	local foot = addPart(model, Vector3.new(18, 8, 26), CFrame.new(footStart), flesh, Enum.Material.Slate, nil, 0.04)
	local shin = addPart(model, Vector3.new(15, 42, 16), CFrame.new(footStart + Vector3.new(0, 22, 3)), flesh, Enum.Material.Slate, nil, 0.05)
	local boneRidge = addPart(model, Vector3.new(5, 38, 17.5), CFrame.new(footStart + Vector3.new(0, 20, 3)), bone, Enum.Material.Marble, nil, 0.05)

	TweenService:Create(foot, TweenInfo.new(0.68, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = CFrame.new(targetPos + Vector3.new(0, 4, 0)), Transparency = 0.55 }):Play()
	TweenService:Create(shin, TweenInfo.new(0.68, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = CFrame.new(targetPos + Vector3.new(0, 26, 3)), Transparency = 0.55 }):Play()
	TweenService:Create(boneRidge, TweenInfo.new(0.68, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = CFrame.new(targetPos + Vector3.new(0, 24, 3)), Transparency = 0.65 }):Play()

	for c = 1, 8 do
		local ang = (c / 8) * math.pi * 2
		local puff = addPart(model, Vector3.new(12, 7, 12), CFrame.new(targetPos + Vector3.new(math.cos(ang) * 14, 3, math.sin(ang) * 14)), steam, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.35)
		TweenService:Create(puff, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(22, 12, 22),
			CFrame = CFrame.new(targetPos + Vector3.new(math.cos(ang) * 26, 8, math.sin(ang) * 26)),
			Transparency = 1,
		}):Play()
	end
end

-- =========================================================================
-- 8. SUSANOO (Tengu Helm + Ribcage + Sword), KUROHITSUGI, HAKUTEIKEN, ASHURA, WATER WHEEL, COMPASS
-- =========================================================================
function SkillModelBuilder.SpawnSusanoo(origin: Vector3, color: Color3, duration: number)
	local model = createModelContainer("SusanooRibcage", duration + 0.3)
	if trySpawnCustomSkillMesh("Susanoo", model, CFrame.new(origin + Vector3.new(0, 2, 0)), nil, duration, 1) then
		return
	end
	local glowWhite = Color3.fromRGB(245, 248, 255)
	-- Ribcage + Spine
	for side = -1, 1, 2 do
		for r = 1, 4 do
			addPart(
				model,
				Vector3.new(1.2, 1.3, 9.8),
				CFrame.new(origin + Vector3.new(side * 4.6, r * 2.2 - 1, 0)) * CFrame.Angles(0, side * math.rad(-26), math.rad(side * 15)),
				color,
				Enum.Material.Neon,
				nil,
				0.2
			)
		end
		-- Samurai Pauldrons + Crescent Kabuto Horns
		addWedge(model, Vector3.new(3.4, 2.2, 6.2), CFrame.new(origin + Vector3.new(side * 6.8, 7.6, 0.5)) * CFrame.Angles(0, 0, side * math.rad(-22)), color, Enum.Material.Neon, 0.18)
		addWedge(model, Vector3.new(1.0, 5.2, 1.4), CFrame.new(origin + Vector3.new(side * 2.6, 13.8, -0.8)) * CFrame.Angles(math.rad(-14), 0, side * math.rad(-26)), glowWhite, Enum.Material.Neon, 0.08)
		addPart(model, Vector3.new(1.1, 0.55, 0.9), CFrame.new(origin + Vector3.new(side * 1.1, 11.2, -2.2)), glowWhite, Enum.Material.Neon, Enum.PartType.Ball, 0)
	end
	addPart(model, Vector3.new(2.2, 12, 2.2), CFrame.new(origin + Vector3.new(0, 3.5, 4.5)), color, Enum.Material.Neon, nil, 0.18)
	addPart(model, Vector3.new(4.2, 4.8, 4.4), CFrame.new(origin + Vector3.new(0, 11.0, 0)), color, Enum.Material.Neon, Enum.PartType.Ball, 0.16)
	-- Tengu Nose + Spectral Chakra Greatsword
	addWedge(model, Vector3.new(0.8, 0.9, 2.6), CFrame.new(origin + Vector3.new(0, 10.6, -3.1)), color, Enum.Material.Neon, 0.14)
	addWedge(model, Vector3.new(0.7, 16, 2.4), CFrame.new(origin + Vector3.new(8.2, 11.5, -3.5)), glowWhite, Enum.Material.Neon, 0.1)

	task.delay(duration * 0.65, function()
		if model.Parent then
			fadeAndShrinkModel(model, duration * 0.35)
		end
	end)
end

function SkillModelBuilder.SpawnKurohitsugi(centerPos: Vector3, scale: number, duration: number)
	local model = createModelContainer("KurohitsugiCoffin", duration + 0.3)
	if trySpawnCustomSkillMesh("Kurohitsugi", model, CFrame.new(centerPos + Vector3.new(0, 6, 0)), nil, duration, scale) then
		return
	end
	local black = Color3.fromRGB(12, 8, 20)
	local violet = Color3.fromRGB(165, 65, 255)
	local coffin = addPart(model, Vector3.new(30 * scale, 52 * scale, 30 * scale), CFrame.new(centerPos + Vector3.new(0, 24, 0)), black, Enum.Material.SmoothPlastic, nil, 0.16)
	TweenService:Create(coffin, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 0.85 }):Play()
	-- 4 Cross Crests + 8 Obsidian Spear-Pinnacles piercing from sides & crown
	for i = 0, 3 do
		local ang = i * math.pi * 0.5
		local faceCF = CFrame.new(centerPos + Vector3.new(0, 24, 0)) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -15.3 * scale)
		addPart(model, Vector3.new(12 * scale, 2.2 * scale, 0.8), faceCF, violet, Enum.Material.Neon, nil, 0.06)
		addPart(model, Vector3.new(2.2 * scale, 26 * scale, 0.8), faceCF, violet, Enum.Material.Neon, nil, 0.06)
		local crownAng = ang + math.rad(45)
		local dx, dz = math.cos(crownAng), math.sin(crownAng)
		addWedge(model, Vector3.new(2.4 * scale, 14 * scale, 2.4 * scale), CFrame.new(centerPos + Vector3.new(dx * 14 * scale, 54 * scale, dz * 14 * scale)), violet, Enum.Material.Neon, 0.08)
		addWedge(model, Vector3.new(2.2 * scale, 12 * scale, 2.2 * scale), CFrame.new(centerPos + Vector3.new(dx * 19 * scale, 24 * scale, dz * 19 * scale)) * CFrame.Angles(dz * math.rad(50), 0, -dx * math.rad(50)), black, Enum.Material.Metal, 0.08)
	end
	task.delay(duration * 0.72, function()
		if model.Parent then
			fadeAndShrinkModel(model, duration * 0.28)
		end
	end)
end

function SkillModelBuilder.SpawnHakuteikenWings(origin: Vector3, forwardDir: Vector3, duration: number)
	local model = createModelContainer("HakuteikenWings", duration + 0.3)
	local basis = CFrame.lookAt(origin + Vector3.new(0, 3.5, 0), origin + safeFlatDir(forwardDir) * 10 + Vector3.new(0, 3.5, 0))
	if trySpawnCustomSkillMesh("HakuteikenWings", model, basis * CFrame.new(0, 1, 2), basis * CFrame.new(0, 2, -6), duration, 1) then
		return
	end
	local white = Color3.fromRGB(248, 250, 255)
	local pink = Color3.fromRGB(255, 138, 200)
	-- Central glowing floral halo
	addPart(model, Vector3.new(0.5, 8.5, 8.5), basis * CFrame.new(0, 3.5, 2.8) * CFrame.Angles(0, math.rad(90), 0), white, Enum.Material.Neon, Enum.PartType.Cylinder, 0.22)
	-- 16 Layered Sculpted Sakura Feather-Blades (8 per wing)
	for side = -1, 1, 2 do
		for f = 1, 8 do
			local frac = (f - 1) / 7
			local ang = math.rad(-25 + frac * 100)
			local len = 11 + (1 - math.abs(frac - 0.5)) * 9
			local feather = addWedge(
				model,
				Vector3.new(0.5, 1.7, len),
				basis * CFrame.new(side * (5.5 + math.cos(ang) * 5.2), 2.5 + math.sin(ang) * 6.5, 2.5) * CFrame.Angles(0, side * math.rad(90), side * ang),
				if f % 2 == 0 then white else pink,
				Enum.Material.Neon,
				0.1
			)
			TweenService:Create(feather, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		end
	end
end

function SkillModelBuilder.SpawnAshuraAvatar(origin: Vector3, forwardDir: Vector3, duration: number)
	local model = createModelContainer("ZoroAshura", duration + 0.3)
	local basis = CFrame.lookAt(origin + Vector3.new(0, 3, 0), origin + safeFlatDir(forwardDir) * 10 + Vector3.new(0, 3, 0))
	if trySpawnCustomSkillMesh("AshuraAvatar", model, basis, basis * CFrame.new(0, 0, -8), duration, 1) then
		return
	end
	local demonGreen = Color3.fromRGB(60, 235, 140)
	local enmaPurple = Color3.fromRGB(165, 65, 255)
	addPart(model, Vector3.new(5.5, 8.5, 3.5), basis * CFrame.new(0, 1, 3.2), enmaPurple, Enum.Material.Neon, nil, 0.24)
	-- 3 Horned Demon Samurai Heads
	for _, hOff in ipairs({ CFrame.new(0, 6.8, 3.2), CFrame.new(-3.4, 6.2, 3.8), CFrame.new(3.4, 6.2, 3.8) }) do
		addPart(model, Vector3.new(2.8, 3.0, 2.8), basis * hOff, enmaPurple, Enum.Material.Neon, Enum.PartType.Ball, 0.18)
		for side = -1, 1, 2 do
			addWedge(model, Vector3.new(0.5, 2.4, 0.7), basis * hOff * CFrame.new(side * 1.1, 2.1, 0) * CFrame.Angles(0, 0, side * math.rad(-22)), demonGreen, Enum.Material.Neon, 0.08)
		end
	end
	-- 6 Outstretched Arms + 6 Spectral Katanas
	for side = -1, 1, 2 do
		for arm = 1, 3 do
			local aCF = basis * CFrame.new(side * 4.5, (arm - 2) * 2.6 + 1.5, 2.5) * CFrame.Angles(0, 0, side * math.rad((arm - 2) * 28))
			addPart(model, Vector3.new(7.5, 0.85, 0.85), aCF, enmaPurple, Enum.Material.Neon, nil, 0.18)
			addWedge(model, Vector3.new(0.45, 0.9, 13.5), aCF * CFrame.new(side * 3.8, 0, -5.5), demonGreen, Enum.Material.Neon, 0.08)
		end
	end
	task.delay(duration - 0.3, function()
		if model.Parent then
			fadeAndShrinkModel(model, 0.3)
		end
	end)
end

function SkillModelBuilder.SpawnWaterWheel(followChar: Model?, origin: Vector3, dir: Vector3, duration: number)
	local model = createModelContainer("TanjiroWaterWheel", duration + 0.2)
	local waterBlue = Color3.fromRGB(45, 185, 255)
	local foamWhite = Color3.fromRGB(220, 248, 255)
	local spokes: { { P: BasePart, Ang: number } } = {}
	for i = 1, 12 do
		local ang = (i / 12) * math.pi * 2
		local p = addWedge(
			model,
			Vector3.new(1.1, 1.5, 4.6),
			CFrame.new(origin),
			if i % 2 == 0 then waterBlue else foamWhite,
			Enum.Material.Neon,
			0.1
		)
		table.insert(spokes, { P = p, Ang = ang })
	end
	local startTime = os.clock()
	local flatDir = safeFlatDir(dir)
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local elapsed = os.clock() - startTime
		if not model.Parent or elapsed >= duration then
			conn:Disconnect()
			return
		end
		local hrp = getCharRoot(followChar)
		local center = if hrp then (hrp.Position + hrp.CFrame.LookVector * 2.5) else (origin + flatDir * elapsed * 35)
		local basis = if hrp then hrp.CFrame else CFrame.lookAt(center, center + flatDir)
		local spin = elapsed * 14
		for _, item in ipairs(spokes) do
			local a = item.Ang + spin
			local r = 5.2
			item.P.CFrame = basis * CFrame.new(0, math.sin(a) * r, math.cos(a) * r) * CFrame.Angles(a, 0, 0)
		end
	end)
end

function SkillModelBuilder.SpawnCompassFloor(centerPos: Vector3, duration: number)
	local model = createModelContainer("AkazaCompassNeedle", duration + 0.3)
	if trySpawnCustomSkillMesh("CompassFloor", model, CFrame.new(centerPos - Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.rad(-90), 0, 0), nil, duration, 1) then
		return
	end
	local cyan = Color3.fromRGB(70, 225, 255)
	local pink = Color3.fromRGB(255, 85, 165)
	local ring = addPart(model, Vector3.new(0.25, 30, 30), CFrame.new(centerPos - Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), cyan, Enum.Material.Neon, Enum.PartType.Cylinder, 0.42)
	local inner = addPart(model, Vector3.new(0.28, 15, 15), CFrame.new(centerPos - Vector3.new(0, 2.15, 0)) * CFrame.Angles(0, 0, math.rad(90)), pink, Enum.Material.Neon, Enum.PartType.Cylinder, 0.32)
	-- 12 Alternating Long/Short Crystalline Snowflake Compass Needles!
	for i = 0, 11 do
		local ang = (i / 12) * math.pi * 2
		local isMajor = (i % 2 == 0)
		local nLen = if isMajor then 17.5 else 11.5
		local needle = addWedge(
			model,
			Vector3.new(if isMajor then 1.2 else 0.8, 0.35, nLen),
			CFrame.new(centerPos - Vector3.new(0, 2.1, 0)) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -nLen * 0.5),
			if isMajor then cyan else pink,
			Enum.Material.Neon,
			0.1
		)
		TweenService:Create(needle, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
	end
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
	TweenService:Create(inner, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
end

function SkillModelBuilder.SpawnSpiritBomb(origin: Vector3, targetPos: Vector3, scale: number)
	local model = createModelContainer("SuperSpiritBomb", 1.55)
	local startP = origin + Vector3.new(0, 42, 0)
	local core = addPart(model, Vector3.new(26 * scale, 26 * scale, 26 * scale), CFrame.new(startP), Color3.fromRGB(225, 252, 255), Enum.Material.Neon, Enum.PartType.Ball, 0.08)
	local shell = addPart(model, Vector3.new(34 * scale, 34 * scale, 34 * scale), CFrame.new(startP), Color3.fromRGB(65, 215, 255), Enum.Material.Neon, Enum.PartType.Ball, 0.32)
	TweenService:Create(core, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(targetPos), Transparency = 0.7 }):Play()
	TweenService:Create(shell, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(targetPos), Size = Vector3.new(44 * scale, 44 * scale, 44 * scale), Transparency = 0.85 }):Play()
end

function SkillModelBuilder.SpawnRasenshuriken(origin: Vector3, targetPos: Vector3, duration: number)
	local model = createModelContainer("GiantRasenshuriken", duration + 0.2)
	if trySpawnCustomSkillMesh("Rasenshuriken", model, CFrame.new(origin), CFrame.new(targetPos), duration, 1) then
		return
	end
	local cyan = Color3.fromRGB(85, 225, 255)
	local white = Color3.fromRGB(235, 252, 255)
	local core = addPart(model, Vector3.new(7.5, 7.5, 7.5), CFrame.new(origin), white, Enum.Material.Neon, Enum.PartType.Ball, 0.06)
	TweenService:Create(core, TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(targetPos), Size = Vector3.new(17, 17, 17), Transparency = 0.85 }):Play()
	for b = 0, 3 do
		local ang = b * math.pi * 0.5
		local bl = addWedge(model, Vector3.new(3.6, 0.7, 16), CFrame.new(origin) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -9), cyan, Enum.Material.Neon, 0.08)
		TweenService:Create(bl, TweenInfo.new(0.34, Enum.EasingStyle.Linear), {
			CFrame = CFrame.new(targetPos) * CFrame.Angles(0, ang + math.rad(420), 0) * CFrame.new(0, 0, -14),
			Size = Vector3.new(5.2, 0.9, 26),
			Transparency = 0.75,
		}):Play()
	end
end

function SkillModelBuilder.SpawnTwinMeteors(targetPos: Vector3, scale: number)
	local model = createModelContainer("MadaraTengaiShinsei", 1.6)
	if trySpawnCustomSkillMesh("TwinMeteors", model, CFrame.new(targetPos + Vector3.new(0, 88, 0)), CFrame.new(targetPos + Vector3.new(0, 6, 0)), 0.9, scale) then
		return
	end
	for m = 0, 1 do
		local off = Vector3.new((m - 0.5) * 14, 0, (0.5 - m) * 10)
		local startP = targetPos + off + Vector3.new(0, 96 + m * 24, 0)
		local rock = addPart(model, Vector3.new(26 * scale, 26 * scale, 26 * scale), CFrame.new(startP), Color3.fromRGB(48, 36, 42), Enum.Material.Rock, Enum.PartType.Ball, 0.02)
		local magma = addPart(model, Vector3.new(27.4 * scale, 5.5 * scale, 27.4 * scale), CFrame.new(startP) * CFrame.Angles(math.rad(25), 0, math.rad(-18)), Color3.fromRGB(255, 85, 30), Enum.Material.Neon, Enum.PartType.Ball, 0.22)
		local crag = addWedge(model, Vector3.new(14 * scale, 16 * scale, 14 * scale), CFrame.new(startP + Vector3.new(0, 10 * scale, 0)), Color3.fromRGB(36, 28, 34), Enum.Material.Rock, 0.04)
		TweenService:Create(rock, TweenInfo.new(0.72 + m * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(targetPos + off * 0.3), Transparency = 0.7 }):Play()
		TweenService:Create(magma, TweenInfo.new(0.72 + m * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(targetPos + off * 0.3) * CFrame.Angles(math.rad(25), 0, math.rad(-18)), Transparency = 0.85 }):Play()
		TweenService:Create(crag, TweenInfo.new(0.72 + m * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(targetPos + off * 0.3 + Vector3.new(0, 8 * scale, 0)), Transparency = 0.8 }):Play()
	end
end

return SkillModelBuilder
