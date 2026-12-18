--!strict
-- Canon-Accurate Sculpted Anime Weapon Builder for Anime Doom Sumo (v15.0)
-- Every fighter's weapon is rebuilt from canon references (wiki/official art):
--   * Zoro: Enma (purple wrap, gold flower tsuba, lavender saya w/ gold rings),
--           Sandai Kitetsu (dark red wrap, gold 4-point cross tsuba, wavy notare hamon, red speckled saya),
--           Wado Ichimonji (all-white hilt & saya, round gold tsuba) held in the mouth.
--   * Law: Kikoku nodachi (white fur tsuba, black saya with white crosses on back) + ROOM orb.
--   * Shanks: Gryphon saber (gold knuckle-bow guard). Sasuke: Kusanagi straight chokuto (black hilt, no tsuba, Chidori arcs).
--   * Tanjiro: jet-black Nichirin + crimson edge, black wheel tsuba, black saya.
--   * Rengoku: flame-red Nichirin with flame tsuba + "悪鬼滅殺" engraving. Zenitsu: yellow blade with lightning pattern.
--   * Ichigo: Tensa Zangetsu (all-black daito, black manji tsuba, chain on pommel, red-black Getsuga edge).
--   * Aizen: Kyoka Suigetsu (teal wrap, gold hexagon tsuba). Byakuya: Senbonzakura (bronze 4-window tsuba, sakura petals).
--   * Kenpachi: Nozarashi Shikai cleaver (rag-wrapped hilt, chipped edge). Toji: Inverted Spear of Heaven + Chain of a Thousand Miles.
--   * Madara: gunbai (tan face, black rim, 3 tomoe, big top lobe) + chain & kama. Kakashi: White Light Chakra Sabre + Raikiri.
--   * Naruto: Minato's 3-pronged Hiraishin kunai with seal tag + Rasengan. Itachi: shuriken + crow on shoulder.
--   * Luffy: glossy black Armament Haki coating with red Conqueror sparks. Yuji: black-red Black Flash crackle.
--   * Eren: crystal hardening. Akaza: blue line markings + compass. Sanji: blue Ifrit Jambe fire. Killua: chrome 50kg yo-yos.
--   * Hisoka: playing cards with real suits + Bungee Gum. Levi: reverse-grip ODM blades.
-- All welded parts are Massless, non-colliding, so Doom Sumo physics remain pure.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local MeshAssetRegistry = require(ReplicatedStorage.Shared.MeshAssetRegistry)

local WeaponService = {}

local GOLD = Color3.fromRGB(232, 188, 64)
local STEEL = Color3.fromRGB(214, 222, 232)
local EDGE_WHITE = Color3.fromRGB(245, 248, 255)
local BLACK = Color3.fromRGB(16, 16, 20)

-- ============================================================================
-- CORE HELPERS
-- ============================================================================
local function getLimb(character: Model, r15Name: string, r6Name: string): BasePart?
	local part = character:FindFirstChild(r15Name)
	if part and part:IsA("BasePart") then
		return part
	end
	local fallback = character:FindFirstChild(r6Name)
	if fallback and fallback:IsA("BasePart") then
		return fallback
	end
	return nil
end

local function isR6(character: Model): boolean
	return character:FindFirstChild("RightHand") == nil
end

local function getHandOffsetY(character: Model): number
	return if isR6(character) then -0.78 else -0.1
end

local function configureNonPhysical(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	part.CastShadow = false
end

local function makePart(
	folder: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	if shape then
		part.Shape = shape
	end
	part.Transparency = transparency or 0
	configureNonPhysical(part)
	part.Parent = folder
	return part
end

local function makeWedge(folder: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material?, transparency: number?): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	wedge.Size = size
	wedge.Color = color
	wedge.Material = material or Enum.Material.Metal
	wedge.Transparency = transparency or 0
	configureNonPhysical(wedge)
	wedge.Parent = folder
	return wedge
end

local function weldPart(part: BasePart, host: BasePart, offset: CFrame)
	part.CFrame = host.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = host
	weld.Part1 = part
	weld.Parent = part
end

local function addSparks(parent: BasePart, color: Color3, rate: number, lightEmission: number?, size: number?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "WeaponAura"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = lightEmission or 0.85
	local s = size or 0.35
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, s * 0.5),
		NumberSequenceKeypoint.new(0.5, s),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.22, 0.48)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(1.2, 3.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parent
	return emitter
end

local function addTrail(basePart: BasePart, tipPart: BasePart, color: Color3, lifetime: number?)
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailBase"
	a0.Parent = basePart
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailTip"
	a1.Parent = tipPart
	local trail = Instance.new("Trail")
	trail.Name = "SlashTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.6, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.LightEmission = 0.85
	trail.Lifetime = lifetime or 0.2
	trail.MinLength = 0.08
	trail.Parent = tipPart
end

local function addEngraving(part: BasePart, text: string, color: Color3)
	for _, face in ipairs({ Enum.NormalId.Right, Enum.NormalId.Left }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "Engraving"
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 120
		sg.LightInfluence = 0.4
		sg.Parent = part
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = text
		label.TextScaled = true
		label.TextColor3 = color
		label.Font = Enum.Font.GothamBold
		label.Parent = sg
	end
end

local function addChain(folder: Folder, host: BasePart, startCF: CFrame, links: number, dir: Vector3, color: Color3, linkSize: number?)
	local ls = linkSize or 0.26
	for i = 1, links do
		local link = makePart(folder, "ChainLink" .. tostring(i), Vector3.new(0.06, ls, ls), color, Enum.Material.Metal, Enum.PartType.Cylinder)
		local rot = if i % 2 == 0 then CFrame.Angles(0, math.rad(90), 0) else CFrame.Angles(0, 0, math.rad(90))
		weldPart(link, host, startCF * CFrame.new(dir * (i * ls * 0.78)) * rot)
	end
end

-- ============================================================================
-- TSUBA (HANDGUARD) LIBRARY — each canon shape
-- ============================================================================
local function buildTsuba(folder: Folder, host: BasePart, cf: CFrame, style: string, color: Color3, accent: Color3)
	local faceZ = CFrame.Angles(0, math.rad(90), 0) -- Cylinder X axis -> along blade (Z)

	if style == "Round" then
		local disc = makePart(folder, "TsubaRound", Vector3.new(0.07, 0.6, 0.6), color, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(disc, host, cf * faceZ)
		local rim = makePart(folder, "TsubaRoundRim", Vector3.new(0.085, 0.44, 0.44), accent, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(rim, host, cf * faceZ)
	elseif style == "Flower4" then
		-- Enma: gold 4-petal (mokko) flower guard
		local core = makePart(folder, "TsubaFlowerCore", Vector3.new(0.08, 0.38, 0.38), color, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(core, host, cf * faceZ)
		for k = 0, 3 do
			local ang = math.rad(45) + k * math.pi * 0.5
			local petal = makePart(folder, "TsubaPetal" .. tostring(k), Vector3.new(0.07, 0.3, 0.3), color, Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(petal, host, cf * CFrame.new(math.cos(ang) * 0.2, math.sin(ang) * 0.2, 0) * faceZ)
		end
		local seed = makePart(folder, "TsubaFlowerSeed", Vector3.new(0.09, 0.2, 0.2), accent, Enum.Material.Neon, Enum.PartType.Cylinder)
		weldPart(seed, host, cf * faceZ)
	elseif style == "Cross4" then
		-- Sandai Kitetsu: gold 4-pointed cross guard
		for k = 0, 1 do
			local bar = makePart(folder, "TsubaCrossBar" .. tostring(k), Vector3.new(0.72, 0.24, 0.07), color, Enum.Material.Metal)
			weldPart(bar, host, cf * CFrame.Angles(0, 0, math.rad(k * 90)))
		end
		for k = 0, 3 do
			local ang = k * math.pi * 0.5
			local tipBall = makePart(folder, "TsubaCrossTip" .. tostring(k), Vector3.new(0.08, 0.2, 0.2), color, Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(tipBall, host, cf * CFrame.new(math.cos(ang) * 0.36, math.sin(ang) * 0.36, 0) * faceZ)
		end
		local center = makePart(folder, "TsubaCrossCenter", Vector3.new(0.085, 0.34, 0.34), accent, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(center, host, cf * faceZ)
	elseif style == "Wheel" then
		-- Tanjiro: black wheel tsuba with 4 cut windows
		local disc = makePart(folder, "TsubaWheel", Vector3.new(0.07, 0.62, 0.62), Color3.fromRGB(38, 38, 44), Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(disc, host, cf * faceZ)
		for k = 0, 3 do
			local ang = math.rad(45) + k * math.pi * 0.5
			for _, zs in ipairs({ -1, 1 }) do
				local hole = makePart(folder, "TsubaWheelHole" .. tostring(k), Vector3.new(0.1, 0.1, 0.012), BLACK, Enum.Material.SmoothPlastic)
				weldPart(hole, host, cf * CFrame.new(math.cos(ang) * 0.19, math.sin(ang) * 0.19, zs * 0.037) * CFrame.Angles(0, 0, ang))
			end
		end
		local rim = makePart(folder, "TsubaWheelRim", Vector3.new(0.075, 0.66, 0.66), accent, Enum.Material.Metal, Enum.PartType.Cylinder, 0.55)
		weldPart(rim, host, cf * faceZ)
	elseif style == "Flame" then
		-- Rengoku: blazing flame guard (red/orange tongues, gold core)
		local core = makePart(folder, "TsubaFlameCore", Vector3.new(0.08, 0.36, 0.36), Color3.fromRGB(255, 196, 60), Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(core, host, cf * faceZ)
		for k = 0, 7 do
			local ang = k * math.pi / 4
			local col = if k % 2 == 0 then Color3.fromRGB(230, 50, 25) else Color3.fromRGB(255, 130, 30)
			local flame = makeWedge(folder, "TsubaFlameTongue" .. tostring(k), Vector3.new(0.06, 0.18, 0.3), col, Enum.Material.Neon)
			weldPart(flame, host, cf * CFrame.Angles(0, 0, ang) * CFrame.new(0.3, 0, 0) * CFrame.Angles(0, math.rad(-90), 0))
		end
	elseif style == "RoundSquare" then
		-- Zenitsu: rounded-square white-gold guard
		local plate = makePart(folder, "TsubaSquare", Vector3.new(0.48, 0.48, 0.07), color, Enum.Material.Metal)
		weldPart(plate, host, cf)
		for k = 0, 3 do
			local ang = math.rad(45) + k * math.pi * 0.5
			local corner = makePart(folder, "TsubaSquareCorner" .. tostring(k), Vector3.new(0.07, 0.2, 0.2), color, Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(corner, host, cf * CFrame.new(math.cos(ang) * 0.24, math.sin(ang) * 0.24, 0) * faceZ)
		end
		local inlay = makeWedge(folder, "TsubaSparkInlay", Vector3.new(0.02, 0.2, 0.2), accent, Enum.Material.Neon)
		weldPart(inlay, host, cf * CFrame.new(0, 0, -0.04) * CFrame.Angles(0, math.rad(90), 0))
	elseif style == "FurRing" then
		-- Law's Kikoku: big fluffy white fur collar + gold plate
		local fur = makePart(folder, "TsubaKikokuFur", Vector3.new(0.24, 0.8, 0.8), Color3.fromRGB(246, 246, 250), Enum.Material.Fabric, Enum.PartType.Cylinder)
		weldPart(fur, host, cf * faceZ)
		local plate = makePart(folder, "TsubaKikokuPlate", Vector3.new(0.06, 0.5, 0.5), color, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(plate, host, cf * CFrame.new(0, 0, -0.15) * faceZ)
	elseif style == "Hexagon" then
		-- Aizen's Kyoka Suigetsu: gold hexagon guard
		for k = 0, 2 do
			local plate = makePart(folder, "TsubaHex" .. tostring(k), Vector3.new(0.62, 0.358, 0.07), color, Enum.Material.Metal)
			weldPart(plate, host, cf * CFrame.Angles(0, 0, math.rad(k * 60)))
		end
		local inner = makePart(folder, "TsubaHexInner", Vector3.new(0.085, 0.3, 0.3), accent, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(inner, host, cf * faceZ)
	elseif style == "Frame4" then
		-- Byakuya's Senbonzakura: bronze square frame with 4 windows
		local s = 0.56
		local bar = 0.07
		for k = 0, 3 do
			local ang = k * math.pi * 0.5
			local edge = makePart(folder, "TsubaFrameEdge" .. tostring(k), Vector3.new(s, bar, 0.07), color, Enum.Material.Metal)
			weldPart(edge, host, cf * CFrame.Angles(0, 0, ang) * CFrame.new(0, s * 0.5 - bar * 0.5, 0))
		end
		for k = 0, 1 do
			local cross = makePart(folder, "TsubaFrameCross" .. tostring(k), Vector3.new(s, bar * 0.8, 0.07), color, Enum.Material.Metal)
			weldPart(cross, host, cf * CFrame.Angles(0, 0, math.rad(k * 90)))
		end
	elseif style == "Manji" then
		-- Tensa Zangetsu: black manji guard
		local center = makePart(folder, "TsubaManjiCenter", Vector3.new(0.18, 0.18, 0.08), color, Enum.Material.Metal)
		weldPart(center, host, cf)
		for k = 0, 3 do
			local ang = k * math.pi * 0.5
			local arm = makePart(folder, "TsubaManjiArm" .. tostring(k), Vector3.new(0.3, 0.1, 0.08), color, Enum.Material.Metal)
			weldPart(arm, host, cf * CFrame.Angles(0, 0, ang) * CFrame.new(0.15, 0, 0))
			local hook = makePart(folder, "TsubaManjiHook" .. tostring(k), Vector3.new(0.1, 0.22, 0.08), color, Enum.Material.Metal)
			weldPart(hook, host, cf * CFrame.Angles(0, 0, ang) * CFrame.new(0.26, 0.11, 0))
		end
	elseif style == "Gryphon" then
		-- Shanks' Gryphon: gold oval guard + knuckle bow sweeping to the pommel
		local disc = makePart(folder, "TsubaGryphon", Vector3.new(0.08, 0.66, 0.5), color, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(disc, host, cf * faceZ)
		for i = 0, 3 do
			local t = i / 3
			local bow = makePart(folder, "GryphonBow" .. tostring(i), Vector3.new(0.07, 0.07, 0.34), color, Enum.Material.Metal)
			local y = -0.3 - math.sin(t * math.pi) * 0.12
			weldPart(bow, host, cf * CFrame.new(0, y, 0.16 + t * 0.78) * CFrame.Angles(math.rad((0.5 - t) * 40), 0, 0))
		end
	elseif style == "Minimal" then
		local collar = makePart(folder, "TsubaMinimal", Vector3.new(0.05, 0.28, 0.28), color, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(collar, host, cf * faceZ)
	end
end

-- ============================================================================
-- CANON SWORD BUILDER (Tsuka + diamond wrap + tsuba + habaki + curved blade + hamon + tip)
-- ============================================================================
type SwordCfg = {
	Length: number,
	Curve: number,
	Width: number,
	Thick: number,
	BladeColor: Color3,
	BladeNeon: boolean?,
	EdgeColor: Color3,
	EdgeGlow: boolean,
	Hamon: string,
	HamonColor: Color3,
	Tsuba: string,
	TsubaColor: Color3,
	TsubaAccent: Color3,
	GripLen: number,
	WrapColor: Color3,
	SameColor: Color3?,
	KashiraColor: Color3,
	Chain: boolean?,
	Engrave: string?,
	ParticleColor: Color3?,
	ParticleRate: number?,
	ParticleGlow: number?,
	TrailColor: Color3,
}

local function addGripDiamonds(folder: Folder, host: BasePart, gripCF: CFrame, gripLen: number, gw: number, gh: number, sameCol: Color3)
	local count = math.max(3, math.floor(gripLen / 0.22))
	for i = 1, count do
		local z = -gripLen * 0.5 + (i - 0.5) * gripLen / count
		for _, sx in ipairs({ -1, 1 }) do
			local d = makePart(folder, "TsukaDiamondSide", Vector3.new(0.02, gh * 0.48, gh * 0.48), sameCol)
			weldPart(d, host, gripCF * CFrame.new(sx * (gw * 0.5 + 0.004), 0, z) * CFrame.Angles(math.rad(45), 0, 0))
			local d2 = makePart(folder, "TsukaDiamondTop", Vector3.new(gw * 0.48, 0.02, gw * 0.48), sameCol)
			weldPart(d2, host, gripCF * CFrame.new(0, sx * (gh * 0.5 + 0.004), z) * CFrame.Angles(0, math.rad(45), 0))
		end
	end
end

local function buildCanonSword(folder: Folder, host: BasePart, gripCF: CFrame, cfg: SwordCfg): BasePart
	local gl = cfg.GripLen
	local gw, gh = 0.15, 0.2

	-- Tsuka (handle)
	local grip = makePart(folder, "Tsuka", Vector3.new(gw, gh, gl), cfg.WrapColor, Enum.Material.Fabric)
	weldPart(grip, host, gripCF)
	if cfg.SameColor then
		addGripDiamonds(folder, host, gripCF, gl, gw, gh, cfg.SameColor)
	end

	-- Kashira (pommel cap) + Fuchi (collar)
	local kashira = makePart(folder, "Kashira", Vector3.new(gw + 0.035, gh + 0.035, 0.12), cfg.KashiraColor, Enum.Material.Metal)
	weldPart(kashira, host, gripCF * CFrame.new(0, 0, gl * 0.5 + 0.05))
	local fuchi = makePart(folder, "Fuchi", Vector3.new(gw + 0.03, gh + 0.03, 0.08), cfg.KashiraColor, Enum.Material.Metal)
	weldPart(fuchi, host, gripCF * CFrame.new(0, 0, -gl * 0.5 + 0.03))

	-- Tsuba
	buildTsuba(folder, host, gripCF * CFrame.new(0, 0, -gl * 0.5 - 0.05), cfg.Tsuba, cfg.TsubaColor, cfg.TsubaAccent)

	-- Habaki
	local habaki = makePart(folder, "Habaki", Vector3.new(cfg.Thick + 0.04, cfg.Width * 0.95, 0.13), GOLD, Enum.Material.Metal)
	weldPart(habaki, host, gripCF * CFrame.new(0, 0, -gl * 0.5 - 0.16))

	-- Curved blade body
	local z0 = -gl * 0.5 - 0.22
	local segCount = 6
	local bodyLen = cfg.Length * 0.86
	local tipLen = cfg.Length * 0.14
	local segLen = bodyLen / segCount
	local firstSeg: BasePart = habaki
	local w = cfg.Width
	local bladeMat = if cfg.BladeNeon then Enum.Material.Neon else Enum.Material.Metal

	for s = 1, segCount do
		local tMid = (s - 0.5) / segCount
		local y = cfg.Curve * tMid * tMid
		local slope = math.atan2(2 * cfg.Curve * tMid, bodyLen)
		local wt = w * (1 - 0.12 * tMid)
		local segCF = gripCF * CFrame.new(0, y, z0 - tMid * bodyLen) * CFrame.Angles(slope, 0, 0)

		local seg = makePart(folder, "BladeSeg" .. tostring(s), Vector3.new(cfg.Thick, wt, segLen + 0.03), cfg.BladeColor, bladeMat)
		seg.Reflectance = if cfg.BladeNeon then 0 else 0.12
		weldPart(seg, host, segCF)
		if s == 1 then
			firstSeg = seg
		end

		-- Cutting edge (ha)
		local edgeW = wt * (if cfg.EdgeGlow then 0.2 else 0.16)
		local edge = makePart(
			folder,
			"BladeEdge" .. tostring(s),
			Vector3.new(cfg.Thick + 0.006, edgeW, segLen + 0.03),
			cfg.EdgeColor,
			if cfg.EdgeGlow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		)
		weldPart(edge, host, segCF * CFrame.new(0, -wt * 0.5 + edgeW * 0.5, 0))

		-- Hamon / blade pattern
		local hamonY = -wt * 0.5 + wt * 0.32
		if cfg.Hamon == "Suguha" then
			local line = makePart(folder, "HamonSuguha" .. tostring(s), Vector3.new(cfg.Thick + 0.01, 0.02, segLen + 0.02), cfg.HamonColor)
			weldPart(line, host, segCF * CFrame.new(0, hamonY, 0))
		elseif cfg.Hamon == "Notare" then
			for h = 0, 1 do
				local sign = if h == 0 then 1 else -1
				local wave = makePart(folder, "HamonNotare" .. tostring(s) .. tostring(h), Vector3.new(cfg.Thick + 0.01, 0.026, segLen * 0.55), cfg.HamonColor)
				weldPart(wave, host, segCF * CFrame.new(0, hamonY + sign * 0.015, (h - 0.5) * segLen * 0.5) * CFrame.Angles(math.rad(sign * 9), 0, 0))
			end
		elseif cfg.Hamon == "Lightning" then
			for h = 0, 1 do
				local sign = if h == 0 then 1 else -1
				local bolt = makePart(folder, "HamonBolt" .. tostring(s) .. tostring(h), Vector3.new(cfg.Thick + 0.012, 0.035, segLen * 0.58), cfg.HamonColor, Enum.Material.Neon)
				weldPart(bolt, host, segCF * CFrame.new(0, 0, (h - 0.5) * segLen * 0.5) * CFrame.Angles(math.rad(sign * 22), 0, 0))
			end
		elseif cfg.Hamon == "Flame" then
			local col = if s % 2 == 0 then cfg.HamonColor else Color3.fromRGB(255, 220, 80)
			local flame = makeWedge(folder, "HamonFlame" .. tostring(s), Vector3.new(cfg.Thick + 0.012, wt * 0.55, segLen * 0.7), col, Enum.Material.Neon)
			weldPart(flame, host, segCF * CFrame.new(0, -wt * 0.5 + wt * 0.275, 0))
		end
	end

	-- Kissaki (tip): wedge with point on the spine side
	local endSlope = math.atan2(2 * cfg.Curve, bodyLen)
	local tip = makeWedge(folder, "Kissaki", Vector3.new(cfg.Thick, w * 0.86, tipLen), cfg.BladeColor, bladeMat)
	tip.Reflectance = if cfg.BladeNeon then 0 else 0.12
	weldPart(tip, host, gripCF * CFrame.new(0, cfg.Curve, z0 - bodyLen - tipLen * 0.5) * CFrame.Angles(endSlope, 0, 0) * CFrame.Angles(0, 0, math.pi))
	if cfg.EdgeGlow then
		local tipEdge = makeWedge(folder, "KissakiEdge", Vector3.new(cfg.Thick + 0.006, w * 0.3, tipLen * 0.9), cfg.EdgeColor, Enum.Material.Neon)
		weldPart(tipEdge, host, gripCF * CFrame.new(0, cfg.Curve - w * 0.25, z0 - bodyLen - tipLen * 0.45) * CFrame.Angles(endSlope, 0, 0))
	end

	if cfg.Engrave then
		addEngraving(firstSeg, cfg.Engrave, Color3.fromRGB(30, 20, 20))
	end
	if cfg.Chain then
		addChain(folder, host, gripCF * CFrame.new(0, 0, gl * 0.5 + 0.12), 6, Vector3.new(0, -0.55, 0.85).Unit, BLACK)
	end
	if cfg.ParticleColor then
		addSparks(tip, cfg.ParticleColor, cfg.ParticleRate or 10, cfg.ParticleGlow)
	end
	addTrail(firstSeg, tip, cfg.TrailColor, 0.2)
	return grip
end

-- ============================================================================
-- SAYA (SHEATH) BUILDER
-- ============================================================================
local function buildSaya(folder: Folder, host: BasePart, cf: CFrame, length: number, color: Color3, pattern: string, accent: Color3)
	local body = makePart(folder, "Saya", Vector3.new(0.19, 0.28, length), color, Enum.Material.SmoothPlastic)
	body.Reflectance = 0.08
	weldPart(body, host, cf)
	local koiguchi = makePart(folder, "SayaMouth", Vector3.new(0.22, 0.31, 0.14), accent, Enum.Material.Metal)
	weldPart(koiguchi, host, cf * CFrame.new(0, 0, -length * 0.5 + 0.07))
	local kojiri = makePart(folder, "SayaEndCap", Vector3.new(0.22, 0.31, 0.14), accent, Enum.Material.Metal)
	weldPart(kojiri, host, cf * CFrame.new(0, 0, length * 0.5 - 0.07))

	if pattern == "Crosses" then
		-- Kikoku: white crosses down the black saya
		local n = math.floor(length / 0.7)
		for i = 1, n do
			local z = -length * 0.5 + i * (length / (n + 1))
			for _, sx in ipairs({ -1, 1 }) do
				for k = 0, 1 do
					local bar = makePart(folder, "SayaCross", Vector3.new(0.02, 0.05, 0.22), Color3.fromRGB(245, 245, 250))
					weldPart(bar, host, cf * CFrame.new(sx * 0.1, 0, z) * CFrame.Angles(math.rad(45 + k * 90), 0, 0))
				end
			end
		end
	elseif pattern == "Speckle" then
		for i = 1, 10 do
			local z = -length * 0.5 + (i / 11) * length
			local fleck = makePart(folder, "SayaFleck", Vector3.new(0.2, 0.06, 0.06), accent, Enum.Material.SmoothPlastic)
			weldPart(fleck, host, cf * CFrame.new(0, ((i * 37) % 7 - 3) * 0.03, z))
		end
	elseif pattern == "Rings" then
		local n = 5
		for i = 1, n do
			local z = -length * 0.5 + i * (length / (n + 1))
			local ring = makePart(folder, "SayaRing", Vector3.new(0.05, 0.32, 0.32), accent, Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(ring, host, cf * CFrame.new(0, 0, z) * CFrame.Angles(0, math.rad(90), 0))
		end
	elseif pattern == "Rope" then
		for i = 0, 1 do
			local rope = makePart(folder, "SayaRope", Vector3.new(0.08, 0.36, 0.36), accent, Enum.Material.Fabric, Enum.PartType.Cylinder)
			weldPart(rope, host, cf * CFrame.new(0, 0, -length * 0.3 + i * 0.25) * CFrame.Angles(0, math.rad(90), 0))
		end
	end
end

local function hipSayaCF(character: Model, side: number, index: number): (BasePart?, CFrame)
	local hip = getLimb(character, "LowerTorso", "Torso")
	local yBase = if isR6(character) then -0.85 else 0.0
	local cf = CFrame.new(side * (0.95 + index * 0.14), yBase - 0.05 - index * 0.06, 0.55 + index * 0.05) * CFrame.Angles(math.rad(24), 0, 0)
	return hip, cf
end

local function backSayaCF(character: Model, angleDeg: number): (BasePart?, CFrame)
	local torso = getLimb(character, "UpperTorso", "Torso")
	local cf = CFrame.new(0, 0, 0.62) * CFrame.Angles(0, 0, math.rad(angleDeg)) * CFrame.Angles(0, math.rad(90), 0)
	return torso, cf
end

-- ============================================================================
-- CANON SWORD SPECS PER CHARACTER
-- ============================================================================
local SWORDS: { [string]: SwordCfg } = {
	Enma = {
		Length = 4.1, Curve = 0.22, Width = 0.22, Thick = 0.075,
		BladeColor = STEEL, EdgeColor = Color3.fromRGB(150, 60, 235), EdgeGlow = true,
		Hamon = "Suguha", HamonColor = Color3.fromRGB(110, 40, 170),
		Tsuba = "Flower4", TsubaColor = GOLD, TsubaAccent = Color3.fromRGB(165, 70, 255),
		GripLen = 1.05, WrapColor = Color3.fromRGB(112, 62, 165), SameColor = Color3.fromRGB(240, 238, 230),
		KashiraColor = GOLD, ParticleColor = Color3.fromRGB(140, 50, 220), ParticleRate = 10,
		TrailColor = Color3.fromRGB(165, 70, 255),
	},
	Kitetsu = {
		Length = 4.0, Curve = 0.24, Width = 0.22, Thick = 0.075,
		BladeColor = Color3.fromRGB(200, 205, 214), EdgeColor = EDGE_WHITE, EdgeGlow = false,
		Hamon = "Notare", HamonColor = Color3.fromRGB(95, 55, 65),
		Tsuba = "Cross4", TsubaColor = GOLD, TsubaAccent = Color3.fromRGB(190, 150, 50),
		GripLen = 1.0, WrapColor = Color3.fromRGB(120, 24, 30), SameColor = Color3.fromRGB(235, 230, 220),
		KashiraColor = GOLD, TrailColor = Color3.fromRGB(220, 50, 60),
	},
	Wado = {
		Length = 3.7, Curve = 0.18, Width = 0.21, Thick = 0.072,
		BladeColor = Color3.fromRGB(228, 234, 242), EdgeColor = EDGE_WHITE, EdgeGlow = false,
		Hamon = "Suguha", HamonColor = Color3.fromRGB(250, 252, 255),
		Tsuba = "Round", TsubaColor = GOLD, TsubaAccent = Color3.fromRGB(205, 165, 55),
		GripLen = 0.95, WrapColor = Color3.fromRGB(242, 242, 246), SameColor = Color3.fromRGB(198, 198, 208),
		KashiraColor = GOLD, TrailColor = Color3.fromRGB(230, 245, 255),
	},
	Law = {
		Length = 5.4, Curve = 0.26, Width = 0.21, Thick = 0.075,
		BladeColor = STEEL, EdgeColor = EDGE_WHITE, EdgeGlow = false,
		Hamon = "Suguha", HamonColor = Color3.fromRGB(250, 252, 255),
		Tsuba = "FurRing", TsubaColor = GOLD, TsubaAccent = GOLD,
		GripLen = 1.2, WrapColor = Color3.fromRGB(42, 32, 58), SameColor = Color3.fromRGB(240, 240, 246),
		KashiraColor = GOLD, ParticleColor = Color3.fromRGB(60, 225, 255), ParticleRate = 6,
		TrailColor = Color3.fromRGB(60, 225, 255),
	},
	Shanks = {
		Length = 4.4, Curve = 0.12, Width = 0.22, Thick = 0.07,
		BladeColor = Color3.fromRGB(205, 212, 222), EdgeColor = EDGE_WHITE, EdgeGlow = false,
		Hamon = "None", HamonColor = EDGE_WHITE,
		Tsuba = "Gryphon", TsubaColor = GOLD, TsubaAccent = GOLD,
		GripLen = 1.0, WrapColor = Color3.fromRGB(32, 108, 56),
		KashiraColor = GOLD, ParticleColor = Color3.fromRGB(215, 25, 45), ParticleRate = 8,
		TrailColor = Color3.fromRGB(215, 25, 45),
	},
	Sasuke = {
		Length = 4.0, Curve = 0.0, Width = 0.19, Thick = 0.07,
		BladeColor = Color3.fromRGB(210, 218, 230), EdgeColor = Color3.fromRGB(110, 200, 255), EdgeGlow = true,
		Hamon = "Lightning", HamonColor = Color3.fromRGB(140, 215, 255),
		Tsuba = "Minimal", TsubaColor = BLACK, TsubaAccent = BLACK,
		GripLen = 1.15, WrapColor = Color3.fromRGB(20, 20, 24),
		KashiraColor = Color3.fromRGB(30, 30, 36), ParticleColor = Color3.fromRGB(120, 210, 255), ParticleRate = 22,
		TrailColor = Color3.fromRGB(120, 210, 255),
	},
	Megumi = {
		Length = 3.6, Curve = 0.08, Width = 0.2, Thick = 0.07,
		BladeColor = Color3.fromRGB(70, 74, 86), EdgeColor = Color3.fromRGB(110, 120, 230), EdgeGlow = true,
		Hamon = "None", HamonColor = EDGE_WHITE,
		Tsuba = "Round", TsubaColor = BLACK, TsubaAccent = Color3.fromRGB(40, 40, 60),
		GripLen = 1.0, WrapColor = Color3.fromRGB(26, 28, 46), SameColor = Color3.fromRGB(90, 95, 130),
		KashiraColor = BLACK, ParticleColor = Color3.fromRGB(12, 12, 18), ParticleRate = 14, ParticleGlow = 0,
		TrailColor = Color3.fromRGB(85, 95, 225),
	},
	Tanjiro = {
		Length = 3.9, Curve = 0.2, Width = 0.21, Thick = 0.075,
		BladeColor = Color3.fromRGB(22, 22, 26), EdgeColor = Color3.fromRGB(255, 70, 35), EdgeGlow = true,
		Hamon = "None", HamonColor = EDGE_WHITE,
		Tsuba = "Wheel", TsubaColor = Color3.fromRGB(38, 38, 44), TsubaAccent = Color3.fromRGB(45, 185, 170),
		GripLen = 1.0, WrapColor = Color3.fromRGB(22, 22, 26), SameColor = Color3.fromRGB(235, 232, 222),
		KashiraColor = Color3.fromRGB(40, 40, 46), Engrave = "悪鬼滅殺",
		ParticleColor = Color3.fromRGB(255, 110, 35), ParticleRate = 8,
		TrailColor = Color3.fromRGB(255, 110, 35),
	},
	Rengoku = {
		Length = 4.0, Curve = 0.2, Width = 0.22, Thick = 0.075,
		BladeColor = Color3.fromRGB(232, 112, 62), EdgeColor = Color3.fromRGB(255, 225, 160), EdgeGlow = false,
		Hamon = "Flame", HamonColor = Color3.fromRGB(255, 70, 25),
		Tsuba = "Flame", TsubaColor = Color3.fromRGB(230, 50, 25), TsubaAccent = Color3.fromRGB(255, 196, 60),
		GripLen = 1.05, WrapColor = Color3.fromRGB(150, 30, 25), SameColor = Color3.fromRGB(245, 240, 228),
		KashiraColor = Color3.fromRGB(60, 30, 25), Engrave = "悪鬼滅殺",
		ParticleColor = Color3.fromRGB(255, 120, 30), ParticleRate = 14,
		TrailColor = Color3.fromRGB(255, 110, 30),
	},
	Zenitsu = {
		Length = 4.0, Curve = 0.2, Width = 0.21, Thick = 0.072,
		BladeColor = Color3.fromRGB(226, 208, 128), EdgeColor = EDGE_WHITE, EdgeGlow = false,
		Hamon = "Lightning", HamonColor = Color3.fromRGB(255, 225, 50),
		Tsuba = "RoundSquare", TsubaColor = Color3.fromRGB(240, 236, 220), TsubaAccent = Color3.fromRGB(255, 205, 50),
		GripLen = 1.0, WrapColor = Color3.fromRGB(240, 238, 232), SameColor = Color3.fromRGB(255, 200, 60),
		KashiraColor = Color3.fromRGB(215, 175, 70), Engrave = "悪鬼滅殺",
		ParticleColor = Color3.fromRGB(255, 225, 60), ParticleRate = 14,
		TrailColor = Color3.fromRGB(255, 225, 60),
	},
	Ichigo = {
		Length = 4.3, Curve = 0.12, Width = 0.21, Thick = 0.075,
		BladeColor = Color3.fromRGB(16, 16, 20), EdgeColor = Color3.fromRGB(255, 55, 40), EdgeGlow = true,
		Hamon = "None", HamonColor = EDGE_WHITE,
		Tsuba = "Manji", TsubaColor = BLACK, TsubaAccent = BLACK,
		GripLen = 1.05, WrapColor = Color3.fromRGB(18, 18, 22), SameColor = Color3.fromRGB(60, 60, 68),
		KashiraColor = BLACK, Chain = true,
		ParticleColor = Color3.fromRGB(255, 60, 45), ParticleRate = 10,
		TrailColor = Color3.fromRGB(255, 55, 40),
	},
	Aizen = {
		Length = 4.0, Curve = 0.18, Width = 0.21, Thick = 0.072,
		BladeColor = STEEL, EdgeColor = EDGE_WHITE, EdgeGlow = false,
		Hamon = "Suguha", HamonColor = Color3.fromRGB(250, 252, 255),
		Tsuba = "Hexagon", TsubaColor = GOLD, TsubaAccent = Color3.fromRGB(40, 34, 30),
		GripLen = 1.0, WrapColor = Color3.fromRGB(38, 138, 128), SameColor = Color3.fromRGB(240, 240, 236),
		KashiraColor = GOLD, ParticleColor = Color3.fromRGB(145, 70, 255), ParticleRate = 6,
		TrailColor = Color3.fromRGB(145, 70, 255),
	},
	Byakuya = {
		Length = 4.0, Curve = 0.18, Width = 0.21, Thick = 0.072,
		BladeColor = STEEL, EdgeColor = EDGE_WHITE, EdgeGlow = false,
		Hamon = "Suguha", HamonColor = Color3.fromRGB(255, 220, 235),
		Tsuba = "Frame4", TsubaColor = Color3.fromRGB(172, 122, 62), TsubaAccent = Color3.fromRGB(172, 122, 62),
		GripLen = 1.0, WrapColor = Color3.fromRGB(236, 236, 242), SameColor = Color3.fromRGB(196, 196, 206),
		KashiraColor = Color3.fromRGB(172, 122, 62), ParticleColor = Color3.fromRGB(255, 150, 200), ParticleRate = 18,
		TrailColor = Color3.fromRGB(255, 150, 205),
	},
	Kakashi = {
		Length = 2.1, Curve = 0.0, Width = 0.19, Thick = 0.07,
		BladeColor = Color3.fromRGB(225, 240, 255), BladeNeon = true, EdgeColor = Color3.fromRGB(150, 220, 255), EdgeGlow = true,
		Hamon = "None", HamonColor = EDGE_WHITE,
		Tsuba = "Round", TsubaColor = Color3.fromRGB(50, 52, 60), TsubaAccent = Color3.fromRGB(70, 72, 82),
		GripLen = 0.8, WrapColor = Color3.fromRGB(232, 232, 236), SameColor = Color3.fromRGB(80, 82, 92),
		KashiraColor = Color3.fromRGB(60, 62, 70), ParticleColor = Color3.fromRGB(200, 235, 255), ParticleRate = 18,
		TrailColor = Color3.fromRGB(210, 240, 255),
	},
}

local function handGripCF(offY: number, reverse: boolean?): CFrame
	if reverse then
		return CFrame.new(0, offY, 0.05) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(-12), 0, 0)
	end
	return CFrame.new(0, offY, -0.05) * CFrame.Angles(math.rad(6), 0, 0)
end

-- ============================================================================
-- FIST / BODY-POWER BUILDERS (canon look, no generic armor)
-- ============================================================================
local function coatLimb(folder: Folder, limb: BasePart, name: string, color: Color3, material: Enum.Material, scale: number, transparency: number?, reflect: number?): Part
	local coat = makePart(folder, name, limb.Size * scale, color, material, nil, transparency)
	coat.Reflectance = reflect or 0
	weldPart(coat, limb, CFrame.identity)
	return coat
end

local function forearmsAndHands(character: Model): { { Side: string, Hand: BasePart?, Fore: BasePart? } }
	return {
		{ Side = "Right", Hand = getLimb(character, "RightHand", "Right Arm"), Fore = getLimb(character, "RightLowerArm", "Right Arm") },
		{ Side = "Left", Hand = getLimb(character, "LeftHand", "Left Arm"), Fore = getLimb(character, "LeftLowerArm", "Left Arm") },
	}
end

local function addLightningBolts(folder: Folder, host: BasePart, color: Color3, count: number, radius: number)
	for i = 1, count do
		local ang = (i / count) * math.pi * 2
		local bolt = makePart(folder, "Bolt" .. tostring(i), Vector3.new(0.05, 0.42, 0.05), color, Enum.Material.Neon)
		weldPart(bolt, host, CFrame.new(math.cos(ang) * radius, ((i % 3) - 1) * 0.12, math.sin(ang) * radius) * CFrame.Angles(math.rad(30 * ((i % 2) * 2 - 1)), ang, math.rad(25)))
	end
end

local function buildLuffyHaki(character: Model, folder: Folder)
	-- Glossy black Armament Haki coating forearm + fist, red-black Conqueror sparks
	for _, e in ipairs(forearmsAndHands(character)) do
		if e.Hand and e.Fore and e.Hand ~= e.Fore then
			coatLimb(folder, e.Hand, e.Side .. "HakiFist", Color3.fromRGB(14, 10, 16), Enum.Material.SmoothPlastic, 1.14, 0, 0.35)
			coatLimb(folder, e.Fore, e.Side .. "HakiForearm", Color3.fromRGB(14, 10, 16), Enum.Material.SmoothPlastic, 1.1, 0, 0.35)
			addLightningBolts(folder, e.Fore, Color3.fromRGB(235, 40, 50), 4, e.Fore.Size.X * 0.6)
			addSparks(e.Hand, Color3.fromRGB(235, 35, 45), 14)
		elseif e.Hand then
			local coat = makePart(folder, e.Side .. "HakiArm", Vector3.new(1.06, 1.1, 1.06), Color3.fromRGB(14, 10, 16), Enum.Material.SmoothPlastic)
			coat.Reflectance = 0.35
			weldPart(coat, e.Hand, CFrame.new(0, -0.45, 0))
			addLightningBolts(folder, e.Hand, Color3.fromRGB(235, 40, 50), 4, 0.6)
			addSparks(coat, Color3.fromRGB(235, 35, 45), 14)
		end
	end
end

local function buildYujiBlackFlash(character: Model, folder: Folder)
	-- Black Flash: black lightning wrapped in crimson distortion around the fists
	for _, e in ipairs(forearmsAndHands(character)) do
		if e.Hand then
			local r = math.max(e.Hand.Size.X, 0.4) * 0.8
			for i = 1, 5 do
				local ang = (i / 5) * math.pi * 2
				local blk = makePart(folder, "BlackBolt" .. tostring(i), Vector3.new(0.06, 0.5, 0.06), Color3.fromRGB(8, 6, 8), Enum.Material.SmoothPlastic)
				weldPart(blk, e.Hand, CFrame.new(math.cos(ang) * r, 0, math.sin(ang) * r) * CFrame.Angles(math.rad(35), ang, math.rad(20)))
			end
			addLightningBolts(folder, e.Hand, Color3.fromRGB(225, 30, 50), 3, r * 1.15)
			addSparks(e.Hand, Color3.fromRGB(10, 6, 10), 18, 0, 0.4)
			addSparks(e.Hand, Color3.fromRGB(230, 30, 55), 10)
		end
	end
end

local function buildGonJajanken(character: Model, folder: Folder)
	local e = forearmsAndHands(character)[1]
	if e.Hand then
		local glow = makePart(folder, "JajankenRock", Vector3.new(1.0, 1.0, 1.0), Color3.fromRGB(255, 210, 60), Enum.Material.Neon, Enum.PartType.Ball, 0.55)
		weldPart(glow, e.Hand, CFrame.new(0, if isR6(character) then -0.8 else 0, 0))
		addSparks(glow, Color3.fromRGB(255, 220, 70), 22)
		addSparks(glow, Color3.fromRGB(80, 230, 110), 6)
	end
end

local function buildSukunaClaws(character: Model, folder: Folder)
	local offY = getHandOffsetY(character)
	for _, e in ipairs(forearmsAndHands(character)) do
		if e.Hand then
			-- Sukuna's black wrist bands
			for b = 0, 1 do
				local band = makePart(folder, e.Side .. "SukunaBand" .. tostring(b), Vector3.new(0.06, 1.0, 1.0), BLACK, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
				local host = e.Fore or e.Hand
				weldPart(band, host, CFrame.new(0, (if host == e.Hand and not isR6(character) then 0.1 else -0.2) - b * 0.18, 0) * CFrame.Angles(0, 0, math.rad(90)))
				band.Size = Vector3.new(0.06, host.Size.X * 1.08, host.Size.Z * 1.08)
			end
			for c = 1, 4 do
				local cx = (c - 2.5) * 0.13
				local claw = makeWedge(folder, e.Side .. "Claw" .. tostring(c), Vector3.new(0.05, 0.1, 0.5), Color3.fromRGB(30, 10, 14), Enum.Material.SmoothPlastic)
				weldPart(claw, e.Hand, CFrame.new(cx, offY - 0.12, -0.42) * CFrame.Angles(math.rad(12), 0, 0))
				local tipGlow = makeWedge(folder, e.Side .. "ClawTip" .. tostring(c), Vector3.new(0.055, 0.06, 0.2), Color3.fromRGB(220, 28, 48), Enum.Material.Neon)
				weldPart(tipGlow, e.Hand, CFrame.new(cx, offY - 0.14, -0.6) * CFrame.Angles(math.rad(12), 0, 0))
			end
			addSparks(e.Hand, Color3.fromRGB(220, 28, 48), 8)
		end
	end
end

local function buildErenCrystal(character: Model, folder: Folder)
	local crystal = Color3.fromRGB(175, 228, 255)
	local offY = getHandOffsetY(character)
	for _, e in ipairs(forearmsAndHands(character)) do
		if e.Hand then
			coatLimb(folder, e.Hand, e.Side .. "CrystalFist", crystal, Enum.Material.Glass, 1.2, 0.2, 0.2)
			if e.Fore and e.Fore ~= e.Hand then
				coatLimb(folder, e.Fore, e.Side .. "CrystalForearm", crystal, Enum.Material.Glass, 1.12, 0.25, 0.2)
			end
			for i = -1, 1 do
				local spike = makeWedge(folder, e.Side .. "CrystalSpike" .. tostring(i), Vector3.new(0.14, 0.5, 0.24), Color3.fromRGB(140, 215, 255), Enum.Material.Glass, 0.1)
				weldPart(spike, e.Hand, CFrame.new(i * 0.15, offY + 0.02, -0.3) * CFrame.Angles(math.rad(-70), 0, 0))
			end
			addSparks(e.Hand, Color3.fromRGB(200, 240, 255), 6)
		end
	end
end

local function buildAkazaMarks(character: Model, folder: Folder, def: Types.CharacterDefinition)
	-- Akaza's dark-blue line markings around the forearms + compass crest behind back
	for _, e in ipairs(forearmsAndHands(character)) do
		local host = e.Fore or e.Hand
		if host then
			for b = 0, 2 do
				local stripe = makePart(folder, e.Side .. "AkazaStripe" .. tostring(b), Vector3.new(0.05, host.Size.X * 1.06, host.Size.Z * 1.06), Color3.fromRGB(30, 45, 140), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
				weldPart(stripe, host, CFrame.new(0, -host.Size.Y * 0.3 + b * host.Size.Y * 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)))
			end
		end
		if e.Hand then
			addSparks(e.Hand, def.PrimaryColor, 8)
		end
	end
	local torso = getLimb(character, "UpperTorso", "Torso")
	if torso then
		local rim = makePart(folder, "AkazaCompassRim", Vector3.new(0.1, 3.4, 3.4), def.AccentColor, Enum.Material.Neon, Enum.PartType.Cylinder, 0.45)
		weldPart(rim, torso, CFrame.new(0, 0.3, 0.9) * CFrame.Angles(0, math.rad(90), 0))
		for k = 0, 5 do
			local needle = makeWedge(folder, "AkazaNeedle" .. tostring(k), Vector3.new(0.04, 0.22, 1.6), def.PrimaryColor, Enum.Material.Neon, 0.15)
			weldPart(needle, torso, CFrame.new(0, 0.3, 0.9) * CFrame.Angles(0, 0, math.rad(k * 60)) * CFrame.new(0, 0.85, 0) * CFrame.Angles(math.rad(-90), 0, 0))
		end
	end
end

-- ============================================================================
-- SPECIAL CANON WEAPONS
-- ============================================================================
local function buildKenpachiNozarashi(folder: Folder, limb: BasePart, offY: number)
	-- Shikai Nozarashi: giant cleaver-axe with rag-wrapped hilt and chipped edge
	local gripCF = CFrame.new(0, offY, 0.15) * CFrame.Angles(math.rad(6), 0, 0)
	local iron = Color3.fromRGB(96, 100, 108)
	local grip = makePart(folder, "NozarashiGrip", Vector3.new(0.2, 0.24, 1.9), Color3.fromRGB(226, 222, 210), Enum.Material.Fabric)
	weldPart(grip, limb, gripCF)
	for i = 0, 5 do
		local rag = makePart(folder, "NozarashiRag" .. tostring(i), Vector3.new(0.23, 0.27, 0.06), Color3.fromRGB(205, 200, 186), Enum.Material.Fabric)
		weldPart(rag, limb, gripCF * CFrame.new(0, 0, 0.8 - i * 0.32) * CFrame.Angles(math.rad(20), 0, 0))
	end
	local collar = makePart(folder, "NozarashiCollar", Vector3.new(0.26, 0.4, 0.2), Color3.fromRGB(50, 50, 56), Enum.Material.Metal)
	weldPart(collar, limb, gripCF * CFrame.new(0, 0.04, -1.02))

	local body = makePart(folder, "NozarashiBlade", Vector3.new(0.14, 1.05, 3.6), iron, Enum.Material.Metal)
	weldPart(body, limb, gripCF * CFrame.new(0, 0.35, -2.9))
	local tip = makeWedge(folder, "NozarashiHookTip", Vector3.new(0.14, 1.05, 0.95), iron, Enum.Material.Metal)
	weldPart(tip, limb, gripCF * CFrame.new(0, 0.35, -5.17) * CFrame.Angles(0, 0, math.pi))
	local edge = makePart(folder, "NozarashiEdge", Vector3.new(0.15, 0.14, 3.6), Color3.fromRGB(190, 196, 206), Enum.Material.Metal)
	weldPart(edge, limb, gripCF * CFrame.new(0, -0.11, -2.9))
	-- Battle chips along the edge
	for c = 1, 6 do
		local chip = makeWedge(folder, "NozarashiChip" .. tostring(c), Vector3.new(0.16, 0.16, 0.24), Color3.fromRGB(40, 42, 48), Enum.Material.Metal)
		weldPart(chip, limb, gripCF * CFrame.new(0, -0.12, -1.4 - c * 0.52) * CFrame.Angles(0, if c % 2 == 0 then math.pi else 0, 0))
	end
	addSparks(body, Color3.fromRGB(255, 200, 50), 10)
	addTrail(collar, tip, Color3.fromRGB(255, 205, 60), 0.24)
end

local function buildTojiSpear(folder: Folder, limb: BasePart, offY: number)
	local gripCF = handGripCF(offY)
	local steel = Color3.fromRGB(190, 198, 210)
	local ring = makePart(folder, "SpearRing", Vector3.new(0.06, 0.4, 0.4), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
	weldPart(ring, limb, gripCF * CFrame.new(0, 0, 0.62) * CFrame.Angles(0, 0, math.rad(90)))
	local handle = makePart(folder, "SpearHandle", Vector3.new(0.15, 0.2, 1.0), Color3.fromRGB(32, 30, 36), Enum.Material.Fabric)
	weldPart(handle, limb, gripCF)
	addGripDiamonds(folder, limb, gripCF, 1.0, 0.15, 0.2, Color3.fromRGB(150, 40, 60))
	local guard = makePart(folder, "SpearGuard", Vector3.new(0.2, 0.42, 0.18), GOLD, Enum.Material.Metal)
	weldPart(guard, limb, gripCF * CFrame.new(0, 0.05, -0.58))
	local blade = makePart(folder, "SpearBlade", Vector3.new(0.09, 0.3, 1.65), steel, Enum.Material.Metal)
	blade.Reflectance = 0.12
	weldPart(blade, limb, gripCF * CFrame.new(0, 0, -1.48))
	local tip = makeWedge(folder, "SpearTip", Vector3.new(0.09, 0.3, 0.6), steel, Enum.Material.Metal)
	weldPart(tip, limb, gripCF * CFrame.new(0, 0, -2.6) * CFrame.Angles(0, 0, math.pi))
	-- Signature inverted hook prong (curving back toward the handle)
	local stem = makePart(folder, "SpearProngStem", Vector3.new(0.09, 0.42, 0.14), steel, Enum.Material.Metal)
	weldPart(stem, limb, gripCF * CFrame.new(0, 0.32, -0.82) * CFrame.Angles(math.rad(-20), 0, 0))
	local hook = makeWedge(folder, "SpearProngHook", Vector3.new(0.09, 0.2, 0.6), steel, Enum.Material.Metal)
	weldPart(hook, limb, gripCF * CFrame.new(0, 0.52, -0.6) * CFrame.Angles(0, math.pi, 0))
	-- Chain of a Thousand Miles attached at the pommel ring
	addChain(folder, limb, gripCF * CFrame.new(0, 0, 0.75), 8, Vector3.new(0, -0.6, 0.8).Unit, Color3.fromRGB(150, 155, 165), 0.22)
	addSparks(tip, Color3.fromRGB(235, 70, 95), 6)
	addTrail(guard, tip, Color3.fromRGB(235, 70, 95), 0.2)
end

local function buildMadaraGunbai(folder: Folder, limb: BasePart, offY: number)
	local gripCF = CFrame.new(0, offY, -0.1) * CFrame.Angles(math.rad(6), 0, 0)
	local face = Color3.fromRGB(205, 172, 122)
	local rimCol = Color3.fromRGB(22, 20, 24)
	local tomoeCol = Color3.fromRGB(170, 22, 32)

	local handle = makePart(folder, "GunbaiHandle", Vector3.new(0.2, 0.2, 2.0), Color3.fromRGB(70, 42, 30), Enum.Material.Wood)
	weldPart(handle, limb, gripCF * CFrame.new(0, 0, -0.55))
	local wrap = makePart(folder, "GunbaiWrap", Vector3.new(0.23, 0.23, 0.7), Color3.fromRGB(28, 24, 30), Enum.Material.Fabric)
	weldPart(wrap, limb, gripCF)

	-- Small neck lobe near the handle, large rounded top lobe (canon silhouette)
	local function lobe(name: string, d: number, z: number)
		local rim = makePart(folder, name .. "Rim", Vector3.new(0.12, d + 0.2, d + 0.2), rimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		weldPart(rim, limb, gripCF * CFrame.new(0, 0, z))
		local f = makePart(folder, name .. "Face", Vector3.new(0.16, d, d), face, Enum.Material.Wood, Enum.PartType.Cylinder)
		weldPart(f, limb, gripCF * CFrame.new(0, 0, z))
		return f
	end
	lobe("GunbaiNeck", 1.25, -1.95)
	local top = lobe("GunbaiTop", 2.5, -3.35)

	-- 3 tomoe on both faces of the top lobe
	for ti = 0, 2 do
		local ang = ti * (math.pi * 2 / 3) + math.rad(90)
		local py = math.cos(ang) * 0.6
		local pz = -3.35 + math.sin(ang) * 0.6
		for _, sx in ipairs({ -1, 1 }) do
			local head = makePart(folder, "TomoeHead", Vector3.new(0.03, 0.4, 0.4), tomoeCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			weldPart(head, limb, gripCF * CFrame.new(sx * 0.09, py, pz))
			local tail = makeWedge(folder, "TomoeTail", Vector3.new(0.03, 0.18, 0.42), tomoeCol, Enum.Material.SmoothPlastic)
			weldPart(tail, limb, gripCF * CFrame.new(sx * 0.09, py + math.cos(ang + 1.4) * 0.22, pz + math.sin(ang + 1.4) * 0.22) * CFrame.Angles(-ang, 0, 0))
		end
	end
	local hub = makePart(folder, "GunbaiHub", Vector3.new(0.2, 0.3, 0.3), rimCol, Enum.Material.Metal, Enum.PartType.Cylinder)
	weldPart(hub, limb, gripCF * CFrame.new(0, 0, -3.35))

	-- Chain + kama hanging from the pommel
	local pommelCF = gripCF * CFrame.new(0, 0, 0.5)
	addChain(folder, limb, pommelCF, 6, Vector3.new(0, -1, 0.15).Unit, Color3.fromRGB(70, 72, 80), 0.24)
	local kamaCF = pommelCF * CFrame.new(0, -1.35, 0.25)
	local kamaHandle = makePart(folder, "KamaHandle", Vector3.new(0.12, 0.8, 0.12), Color3.fromRGB(70, 42, 30), Enum.Material.Wood)
	weldPart(kamaHandle, limb, kamaCF)
	local kamaBlade = makeWedge(folder, "KamaBlade", Vector3.new(0.05, 0.2, 0.75), STEEL, Enum.Material.Metal)
	weldPart(kamaBlade, limb, kamaCF * CFrame.new(0, -0.42, -0.32))
	addTrail(handle, top, Color3.fromRGB(215, 45, 75), 0.22)
end

local function buildODMSet(character: Model, folder: Folder, def: Types.CharacterDefinition, withThunderSpears: boolean, reverseGrip: boolean)
	local hip = getLimb(character, "LowerTorso", "Torso")
	local offY = getHandOffsetY(character)
	local steel = Color3.fromRGB(190, 200, 212)
	if hip then
		local yBase = if isR6(character) then -0.7 else 0
		for _, sx in ipairs({ -1, 1 }) do
			-- Blade box with gas tank on top (canon AoT layout)
			local box = makePart(folder, "ODMBladeBox" .. tostring(sx), Vector3.new(0.42, 0.55, 2.2), Color3.fromRGB(110, 115, 120), Enum.Material.Metal)
			weldPart(box, hip, CFrame.new(sx * 1.0, yBase - 0.15, 0.55) * CFrame.Angles(math.rad(10), 0, 0))
			local tank = makePart(folder, "ODMTank" .. tostring(sx), Vector3.new(2.0, 0.42, 0.42), steel, Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(tank, hip, CFrame.new(sx * 1.0, yBase + 0.25, 0.6) * CFrame.Angles(0, math.rad(90), math.rad(-10)))
			local valve = makePart(folder, "ODMValve" .. tostring(sx), Vector3.new(0.16, 0.22, 0.22), Color3.fromRGB(60, 62, 68), Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(valve, hip, CFrame.new(sx * 1.0, yBase + 0.25, -0.45) * CFrame.Angles(0, math.rad(90), 0))
		end
		local engine = makePart(folder, "ODMEngine", Vector3.new(0.9, 0.4, 0.4), Color3.fromRGB(85, 88, 95), Enum.Material.Metal)
		weldPart(engine, hip, CFrame.new(0, yBase, 0.55))
	end

	for _, e in ipairs(forearmsAndHands(character)) do
		local hand = e.Hand
		if not hand then
			continue
		end
		local gripCF = handGripCF(offY, reverseGrip)
		local grip = makePart(folder, e.Side .. "ODMHandle", Vector3.new(0.2, 0.34, 0.85), Color3.fromRGB(48, 52, 60), Enum.Material.Metal)
		weldPart(grip, hand, gripCF)
		local trigger = makePart(folder, e.Side .. "ODMTrigger", Vector3.new(0.08, 0.2, 0.12), Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
		weldPart(trigger, hand, gripCF * CFrame.new(0, -0.22, -0.15))
		local blade = makePart(folder, e.Side .. "ODMBlade", Vector3.new(0.06, 0.3, 3.0), steel, Enum.Material.Metal)
		blade.Reflectance = 0.18
		weldPart(blade, hand, gripCF * CFrame.new(0, 0.04, -1.95))
		local tip = makeWedge(folder, e.Side .. "ODMTip", Vector3.new(0.06, 0.3, 0.55), steel, Enum.Material.Metal)
		weldPart(tip, hand, gripCF * CFrame.new(0, 0.04, -3.72) * CFrame.Angles(0, 0, math.pi))
		for s = 1, 6 do
			local score = makePart(folder, e.Side .. "ODMScore" .. tostring(s), Vector3.new(0.07, 0.3, 0.025), Color3.fromRGB(80, 86, 96), Enum.Material.Metal)
			weldPart(score, hand, gripCF * CFrame.new(0, 0.04, -0.6 - s * 0.45) * CFrame.Angles(math.rad(28), 0, 0))
		end
		addTrail(grip, tip, def.PrimaryColor, 0.18)

		if withThunderSpears and e.Fore then
			local spear = makePart(folder, e.Side .. "ThunderSpear", Vector3.new(2.4, 0.26, 0.26), Color3.fromRGB(70, 74, 84), Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(spear, e.Fore, CFrame.new(e.Fore.Size.X * 0.6, 0, 0) * CFrame.Angles(0, 0, math.rad(90)))
			local warhead = makeWedge(folder, e.Side .. "ThunderWarhead", Vector3.new(0.26, 0.26, 0.5), Color3.fromRGB(220, 60, 45), Enum.Material.Metal)
			weldPart(warhead, e.Fore, CFrame.new(e.Fore.Size.X * 0.6, -1.4, 0) * CFrame.Angles(math.rad(90), 0, 0))
		end
	end
end

local function buildHiraishinKunai(folder: Folder, hand: BasePart, offY: number, sealColor: Color3)
	local gripCF = handGripCF(offY)
	local dark = Color3.fromRGB(52, 56, 64)
	local ring = makePart(folder, "KunaiRing", Vector3.new(0.06, 0.36, 0.36), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
	weldPart(ring, hand, gripCF * CFrame.new(0, 0, 0.55) * CFrame.Angles(0, 0, math.rad(90)))
	local handle = makePart(folder, "KunaiHandle", Vector3.new(0.14, 0.16, 0.8), Color3.fromRGB(236, 236, 240), Enum.Material.Fabric)
	weldPart(handle, hand, gripCF)
	-- Seal formula tag tied to the handle
	local tag = makePart(folder, "KunaiSealTag", Vector3.new(0.02, 0.3, 0.5), Color3.fromRGB(245, 240, 220), Enum.Material.SmoothPlastic)
	weldPart(tag, hand, gripCF * CFrame.new(0.09, -0.12, 0.1) * CFrame.Angles(math.rad(-20), 0, 0))
	addEngraving(tag, "式", Color3.fromRGB(20, 20, 20))
	-- 3 prongs: wide central leaf blade + two swept side prongs
	local main = makeWedge(folder, "KunaiMainBlade", Vector3.new(0.08, 0.36, 1.1), dark, Enum.Material.Metal)
	main.Reflectance = 0.15
	weldPart(main, hand, gripCF * CFrame.new(0, 0.0, -0.95))
	local main2 = makeWedge(folder, "KunaiMainBlade2", Vector3.new(0.08, 0.36, 1.1), dark, Enum.Material.Metal)
	main2.Reflectance = 0.15
	weldPart(main2, hand, gripCF * CFrame.new(0, 0.0, -0.95) * CFrame.Angles(0, 0, math.pi))
	for _, sx in ipairs({ -1, 1 }) do
		local prong = makeWedge(folder, "KunaiProng", Vector3.new(0.07, 0.16, 0.6), dark, Enum.Material.Metal)
		weldPart(prong, hand, gripCF * CFrame.new(sx * 0.24, 0, -0.62) * CFrame.Angles(0, sx * math.rad(-28), 0) * CFrame.Angles(0, 0, math.rad(90)))
	end
	local seal = makePart(folder, "KunaiSealGlow", Vector3.new(0.16, 0.18, 0.1), sealColor, Enum.Material.Neon)
	weldPart(seal, hand, gripCF * CFrame.new(0, 0, -0.42))
	addTrail(handle, main, sealColor, 0.16)
end

local function buildRasengan(folder: Folder, hand: BasePart, offY: number, color: Color3)
	local cf = CFrame.new(0, offY - 0.1, -0.5)
	local core = makePart(folder, "RasenganCore", Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(235, 252, 255), Enum.Material.Neon, Enum.PartType.Ball)
	weldPart(core, hand, cf)
	local shell = makePart(folder, "RasenganShell", Vector3.new(1.05, 1.05, 1.05), color, Enum.Material.Neon, Enum.PartType.Ball, 0.5)
	weldPart(shell, hand, cf)
	for r = 0, 2 do
		local ring = makePart(folder, "RasenganSwirl" .. tostring(r), Vector3.new(0.05, 1.2, 1.2), Color3.fromRGB(210, 245, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.35)
		weldPart(ring, hand, cf * CFrame.Angles(math.rad(r * 60), math.rad(r * 35), 0))
	end
	addSparks(shell, color, 18)
end

local function buildRaikiri(folder: Folder, hand: BasePart, offY: number)
	local cf = CFrame.new(0, offY - 0.05, -0.35)
	local core = makePart(folder, "RaikiriCore", Vector3.new(0.6, 0.6, 0.6), Color3.fromRGB(225, 245, 255), Enum.Material.Neon, Enum.PartType.Ball, 0.15)
	weldPart(core, hand, cf)
	for i = 1, 8 do
		local ang = (i / 8) * math.pi * 2
		local arc = makePart(folder, "RaikiriArc" .. tostring(i), Vector3.new(0.05, 0.05, 0.7), Color3.fromRGB(150, 215, 255), Enum.Material.Neon)
		weldPart(arc, hand, cf * CFrame.Angles(ang, ang * 0.7, 0) * CFrame.new(0, 0, -0.35))
	end
	addSparks(core, Color3.fromRGB(170, 225, 255), 30)
end

local function buildItachiGear(character: Model, folder: Folder)
	local offY = getHandOffsetY(character)
	local rightHand = getLimb(character, "RightHand", "Right Arm")
	if rightHand then
		for i = -1, 1 do
			local cf = CFrame.new(i * 0.22, offY - 0.05, -0.4) * CFrame.Angles(0, math.rad(i * 15), 0)
			local center = makePart(folder, "ShurikenHub" .. tostring(i), Vector3.new(0.06, 0.14, 0.14), Color3.fromRGB(40, 42, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(center, rightHand, cf * CFrame.Angles(0, 0, math.rad(90)))
			for p = 0, 3 do
				local ang = p * math.pi * 0.5 + math.rad(45)
				local point = makeWedge(folder, "ShurikenPoint", Vector3.new(0.03, 0.12, 0.26), Color3.fromRGB(70, 74, 84), Enum.Material.Metal)
				weldPart(point, rightHand, cf * CFrame.new(math.cos(ang) * 0.16, 0, math.sin(ang) * 0.16) * CFrame.Angles(0, -ang + math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(90)))
			end
		end
	end
	-- Crow perched on the left shoulder (Shisui's Sharingan eye)
	local torso = getLimb(character, "UpperTorso", "Torso")
	if torso then
		local perch = CFrame.new(-0.85, torso.Size.Y * 0.5 + 0.28, 0.05)
		local body = makePart(folder, "CrowBody", Vector3.new(0.38, 0.38, 0.62), Color3.fromRGB(12, 12, 16), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weldPart(body, torso, perch)
		local head = makePart(folder, "CrowHead", Vector3.new(0.28, 0.28, 0.28), Color3.fromRGB(12, 12, 16), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weldPart(head, torso, perch * CFrame.new(0, 0.2, -0.3))
		local beak = makeWedge(folder, "CrowBeak", Vector3.new(0.08, 0.08, 0.2), Color3.fromRGB(40, 40, 44), Enum.Material.SmoothPlastic)
		weldPart(beak, torso, perch * CFrame.new(0, 0.18, -0.5))
		local eye = makePart(folder, "CrowSharingan", Vector3.new(0.09, 0.09, 0.09), Color3.fromRGB(230, 20, 35), Enum.Material.Neon, Enum.PartType.Ball)
		weldPart(eye, torso, perch * CFrame.new(-0.11, 0.24, -0.36))
		local tail = makeWedge(folder, "CrowTail", Vector3.new(0.22, 0.06, 0.4), Color3.fromRGB(12, 12, 16), Enum.Material.SmoothPlastic)
		weldPart(tail, torso, perch * CFrame.new(0, -0.05, 0.45) * CFrame.Angles(0, math.pi, 0))
	end
end

local function buildKilluaYoYo(character: Model, folder: Folder, def: Types.CharacterDefinition)
	local offY = getHandOffsetY(character)
	local chrome = Color3.fromRGB(205, 210, 220)
	for _, e in ipairs(forearmsAndHands(character)) do
		local hand = e.Hand
		if not hand then
			continue
		end
		local cf = CFrame.new(0, offY - 0.55, -0.15)
		for _, sx in ipairs({ -1, 1 }) do
			local disc = makePart(folder, e.Side .. "YoYoDisc", Vector3.new(0.18, 0.95, 0.95), chrome, Enum.Material.Metal, Enum.PartType.Cylinder)
			disc.Reflectance = 0.35
			weldPart(disc, hand, cf * CFrame.new(sx * 0.12, 0, 0))
			local cap = makePart(folder, e.Side .. "YoYoCap", Vector3.new(0.04, 0.4, 0.4), Color3.fromRGB(150, 156, 168), Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(cap, hand, cf * CFrame.new(sx * 0.22, 0, 0))
		end
		local axle = makePart(folder, e.Side .. "YoYoAxle", Vector3.new(0.1, 0.22, 0.22), Color3.fromRGB(90, 95, 105), Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(axle, hand, cf)
		local wire = makePart(folder, e.Side .. "YoYoString", Vector3.new(0.02, 0.5, 0.02), Color3.fromRGB(230, 232, 240), Enum.Material.SmoothPlastic)
		weldPart(wire, hand, CFrame.new(0, offY - 0.25, -0.15))
		addSparks(axle, def.PrimaryColor, 16)
	end
end

local function addCardPip(folder: Folder, host: BasePart, cardCF: CFrame, suit: string)
	local red = Color3.fromRGB(215, 30, 45)
	local black = Color3.fromRGB(20, 20, 24)
	local top = cardCF * CFrame.new(0, 0.025, 0)
	if suit == "Diamond" then
		local d = makePart(folder, "PipDiamond", Vector3.new(0.13, 0.01, 0.13), red)
		weldPart(d, host, top * CFrame.Angles(0, math.rad(45), 0))
	elseif suit == "Heart" then
		for _, sx in ipairs({ -1, 1 }) do
			local lobe = makePart(folder, "PipHeartLobe", Vector3.new(0.01, 0.09, 0.09), red, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			weldPart(lobe, host, top * CFrame.new(sx * 0.04, 0, -0.03) * CFrame.Angles(0, 0, math.rad(90)))
		end
		local point = makePart(folder, "PipHeartPoint", Vector3.new(0.1, 0.01, 0.1), red)
		weldPart(point, host, top * CFrame.new(0, 0, 0.02) * CFrame.Angles(0, math.rad(45), 0))
	elseif suit == "Spade" then
		local point = makePart(folder, "PipSpadePoint", Vector3.new(0.1, 0.01, 0.1), black)
		weldPart(point, host, top * CFrame.new(0, 0, -0.02) * CFrame.Angles(0, math.rad(45), 0))
		for _, sx in ipairs({ -1, 1 }) do
			local lobe = makePart(folder, "PipSpadeLobe", Vector3.new(0.01, 0.09, 0.09), black, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			weldPart(lobe, host, top * CFrame.new(sx * 0.04, 0, 0.03) * CFrame.Angles(0, 0, math.rad(90)))
		end
	else
		for k = 0, 2 do
			local ang = k * math.pi * 2 / 3
			local lobe = makePart(folder, "PipClubLobe", Vector3.new(0.01, 0.08, 0.08), black, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			weldPart(lobe, host, top * CFrame.new(math.sin(ang) * 0.045, 0, -math.cos(ang) * 0.045) * CFrame.Angles(0, 0, math.rad(90)))
		end
	end
end

local function buildHisokaCards(character: Model, folder: Folder, def: Types.CharacterDefinition)
	local offY = getHandOffsetY(character)
	local rightHand = getLimb(character, "RightHand", "Right Arm")
	local leftHand = getLimb(character, "LeftHand", "Left Arm")
	if rightHand then
		local suits = { "Spade", "Heart", "Diamond", "Club" }
		for i = 1, 4 do
			local cardCF = CFrame.new((i - 2.5) * 0.16, offY - 0.05, -0.55) * CFrame.Angles(0, math.rad((i - 2.5) * -16), 0)
			local card = makePart(folder, "Card" .. suits[i], Vector3.new(0.42, 0.03, 0.62), Color3.fromRGB(250, 250, 252))
			weldPart(card, rightHand, cardCF)
			local border = makePart(folder, "CardBack", Vector3.new(0.38, 0.032, 0.58), Color3.fromRGB(200, 40, 70))
			weldPart(border, rightHand, cardCF * CFrame.new(0, -0.002, 0))
			addCardPip(folder, rightHand, cardCF, suits[i])
		end
	end
	if leftHand then
		-- Bungee Gum: stretchy pink strand from the fingertip
		for s = 0, 3 do
			local strand = makePart(folder, "BungeeGum" .. tostring(s), Vector3.new(0.06, 0.06, 0.4), def.PrimaryColor, Enum.Material.Neon, nil, 0.15)
			weldPart(strand, leftHand, CFrame.new(math.sin(s * 1.3) * 0.08, offY - 0.1 + s * 0.06, -0.4 - s * 0.36) * CFrame.Angles(math.rad(s * 6), math.rad(math.sin(s) * 18), 0))
		end
		addSparks(leftHand, def.PrimaryColor, 8)
	end
end

local function buildSanjiIfrit(character: Model, folder: Folder, def: Types.CharacterDefinition)
	for _, pair in ipairs({
		{ "Right", getLimb(character, "RightLowerLeg", "Right Leg"), getLimb(character, "RightFoot", "Right Leg") },
		{ "Left", getLimb(character, "LeftLowerLeg", "Left Leg"), getLimb(character, "LeftFoot", "Left Leg") },
	}) do
		local side = pair[1] :: string
		local shin = pair[2] :: BasePart?
		local foot = pair[3] :: BasePart?
		local host = shin or foot
		if host then
			local fire = Instance.new("Fire")
			fire.Color = Color3.fromRGB(40, 130, 255)
			fire.SecondaryColor = Color3.fromRGB(200, 240, 255)
			fire.Size = 3.2
			fire.Heat = 6
			fire.Parent = host
			for k = 0, 3 do
				local ang = k * math.pi * 0.5
				local tongue = makeWedge(folder, side .. "IfritFlame" .. tostring(k), Vector3.new(0.05, 0.6, 0.3), def.PrimaryColor, Enum.Material.Neon, 0.25)
				weldPart(tongue, host, CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -host.Size.Z * 0.55) * CFrame.Angles(0, math.rad(90), 0))
			end
			addSparks(host, Color3.fromRGB(120, 200, 255), 18)
		end
		if foot and foot ~= shin then
			local boot = makePart(folder, side .. "IfritBoot", foot.Size * 1.12, Color3.fromRGB(25, 25, 32), Enum.Material.SmoothPlastic)
			boot.Reflectance = 0.25
			weldPart(boot, foot, CFrame.identity)
		end
	end
end

local function buildAuraHands(character: Model, folder: Folder, primary: Color3, accent: Color3, orbSize: number?)
	local offY = getHandOffsetY(character)
	local torso = getLimb(character, "UpperTorso", "Torso")
	for _, e in ipairs(forearmsAndHands(character)) do
		local hand = e.Hand
		if not hand then
			continue
		end
		local col = if e.Side == "Right" then primary else accent
		local glow = makePart(folder, e.Side .. "KiGlow", Vector3.new(0.85, 0.85, 0.85), col, Enum.Material.Neon, Enum.PartType.Ball, 0.6)
		weldPart(glow, hand, CFrame.new(0, offY, 0))
		addSparks(glow, col, 14)
		if orbSize and orbSize > 0 then
			local orb = makePart(folder, e.Side .. "Orb", Vector3.new(orbSize, orbSize, orbSize), col, Enum.Material.Neon, Enum.PartType.Ball, 0.12)
			weldPart(orb, hand, CFrame.new(0, offY - 0.1, -0.55))
		end
	end
	if torso then
		addSparks(torso, primary, 10, 0.9, 0.6)
	end
end

local function buildPowerPole(character: Model, folder: Folder, def: Types.CharacterDefinition)
	local torso = getLimb(character, "UpperTorso", "Torso")
	if torso then
		local poleCF = CFrame.new(0, 0.1, 0.72) * CFrame.Angles(0, 0, math.rad(52))
		local pole = makePart(folder, "PowerPoleShaft", Vector3.new(5.6, 0.32, 0.32), Color3.fromRGB(200, 30, 30), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		pole.Reflectance = 0.1
		weldPart(pole, torso, poleCF)
		for _, sign in ipairs({ -1, 1 }) do
			local cap = makePart(folder, "PowerPoleCap", Vector3.new(0.4, 0.38, 0.38), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
			weldPart(cap, torso, poleCF * CFrame.new(sign * 2.8, 0, 0))
		end
	end
	buildAuraHands(character, folder, def.PrimaryColor, def.PrimaryColor, nil)
end

local function buildNeteroHalo(character: Model, folder: Folder, def: Types.CharacterDefinition)
	buildAuraHands(character, folder, def.PrimaryColor, def.AccentColor, nil)
	local torso = getLimb(character, "UpperTorso", "Torso")
	if torso then
		local cf = CFrame.new(0, 1.2, 0.95)
		local ring = makePart(folder, "BodhisattvaHalo", Vector3.new(0.18, 5.0, 5.0), def.PrimaryColor, Enum.Material.Neon, Enum.PartType.Cylinder, 0.3)
		weldPart(ring, torso, cf * CFrame.Angles(0, math.rad(90), 0))
		local inner = makePart(folder, "BodhisattvaHaloInner", Vector3.new(0.2, 1.4, 1.4), def.AccentColor, Enum.Material.Neon, Enum.PartType.Cylinder, 0.2)
		weldPart(inner, torso, cf * CFrame.Angles(0, math.rad(90), 0))
		for s = 0, 3 do
			local spoke = makePart(folder, "BodhisattvaSpoke" .. tostring(s), Vector3.new(0.14, 4.8, 0.12), def.AccentColor, Enum.Material.Neon, nil, 0.2)
			weldPart(spoke, torso, cf * CFrame.Angles(0, 0, math.rad(s * 45)))
		end
	end
end

-- ============================================================================
-- MAIN EQUIP ENTRYPOINT (by canon character Id, then by preset)
-- ============================================================================
function WeaponService.EquipWeapon(character: Model, characterId: Types.CharacterId)
	if not character or not character.Parent then
		return
	end

	local old = character:FindFirstChild("AnimeWeapon")
	if old then
		old:Destroy()
	end
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("Fire") then
			d:Destroy()
		end
	end

	local def = CharacterConfig.Get(characterId)
	local id = def.Id
	local preset = def.WeaponPreset
	local rightHand = getLimb(character, "RightHand", "Right Arm")
	local leftHand = getLimb(character, "LeftHand", "Left Arm")
	local head = character:FindFirstChild("Head")
	local torso = getLimb(character, "UpperTorso", "Torso")
	local offY = getHandOffsetY(character)

	local folder = Instance.new("Folder")
	folder.Name = "AnimeWeapon"
	folder:SetAttribute("CharacterId", id)
	folder.Parent = character

	-- Optional Blender FBX MeshPart override (MeshAssetRegistry)
	local meshEntry = MeshAssetRegistry.Weapons[preset]
	if rightHand and MeshAssetRegistry.HasMeshId(meshEntry) then
		local meshPart = MeshAssetRegistry.TryCreateMeshPart(meshEntry, rightHand.CFrame, folder, nil, nil, nil, 0)
		if meshPart then
			meshPart.Anchored = false
			meshPart.Massless = true
			weldPart(meshPart, rightHand, CFrame.new(0, offY, -0.35) * (meshEntry.OffsetCFrame or CFrame.identity))
			return
		end
	end

	-- ===== Sword wielders (canon specs) =====
	if id == "Zoro" then
		if rightHand then
			buildCanonSword(folder, rightHand, handGripCF(offY), SWORDS.Enma)
		end
		if leftHand then
			buildCanonSword(folder, leftHand, handGripCF(offY), SWORDS.Kitetsu)
		end
		if head and head:IsA("BasePart") then
			-- Wado Ichimonji clenched in the mouth, blade to his right
			buildCanonSword(folder, head, CFrame.new(-0.25, -0.28, -0.62) * CFrame.Angles(0, math.rad(-90), 0), SWORDS.Wado)
		end
		-- Three saya on the left hip: Wado (white), Kitetsu (red), Enma (lavender + gold rings)
		local hip, c0 = hipSayaCF(character, -1, 0)
		if hip then
			buildSaya(folder, hip, c0, 3.4, Color3.fromRGB(245, 245, 248), "Plain", GOLD)
			local _, c1 = hipSayaCF(character, -1, 1)
			buildSaya(folder, hip, c1, 3.6, Color3.fromRGB(150, 28, 32), "Speckle", Color3.fromRGB(60, 10, 14))
			local _, c2 = hipSayaCF(character, -1, 2)
			buildSaya(folder, hip, c2, 3.7, Color3.fromRGB(150, 110, 200), "Rings", GOLD)
		end
		return
	end

	local swordCfg = SWORDS[id]
	if swordCfg and id ~= "Kakashi" then
		if rightHand then
			buildCanonSword(folder, rightHand, handGripCF(offY), swordCfg)
		end
		if id == "Law" then
			local host, cf = backSayaCF(character, 40)
			if host then
				buildSaya(folder, host, cf, 4.8, BLACK, "Crosses", GOLD)
			end
			if leftHand then
				local room = makePart(folder, "OpeRoomOrb", Vector3.new(0.9, 0.9, 0.9), def.PrimaryColor, Enum.Material.Neon, Enum.PartType.Ball, 0.45)
				weldPart(room, leftHand, CFrame.new(0, offY - 0.1, -0.45))
				addSparks(room, def.PrimaryColor, 12)
			end
		elseif id == "Sasuke" then
			local host, cf = backSayaCF(character, 90)
			if host then
				buildSaya(folder, host, cf * CFrame.new(0, 0, 0), 3.8, BLACK, "Rope", Color3.fromRGB(110, 60, 160))
			end
		elseif id == "Shanks" then
			local hip, cf = hipSayaCF(character, 1, 0)
			if hip then
				buildSaya(folder, hip, cf, 3.9, Color3.fromRGB(35, 118, 225), "Plain", GOLD)
			end
		elseif id == "Tanjiro" then
			local hip, cf = hipSayaCF(character, -1, 0)
			if hip then
				buildSaya(folder, hip, cf, 3.5, Color3.fromRGB(24, 24, 28), "Plain", Color3.fromRGB(45, 45, 52))
			end
		elseif id == "Rengoku" then
			local hip, cf = hipSayaCF(character, -1, 0)
			if hip then
				buildSaya(folder, hip, cf, 3.6, Color3.fromRGB(244, 244, 248), "Rings", Color3.fromRGB(235, 70, 25))
			end
		elseif id == "Zenitsu" then
			local hip, cf = hipSayaCF(character, -1, 0)
			if hip then
				buildSaya(folder, hip, cf, 3.6, Color3.fromRGB(244, 244, 248), "Rings", GOLD)
			end
		elseif id == "Aizen" and torso then
			local hogyoku = makePart(folder, "HogyokuCore", Vector3.new(0.4, 0.4, 0.4), def.PrimaryColor, Enum.Material.Neon, Enum.PartType.Ball)
			weldPart(hogyoku, torso, CFrame.new(0, 0.2, -torso.Size.Z * 0.5 - 0.1))
		end
		return
	end

	if id == "Kakashi" then
		if rightHand then
			buildCanonSword(folder, rightHand, handGripCF(offY), SWORDS.Kakashi)
		end
		if leftHand then
			buildRaikiri(folder, leftHand, offY)
		end
		return
	end

	-- ===== Unique canon weapons =====
	if id == "Naruto" or preset == "KunaiRasengan" or preset == "AnbuKunai" then
		if rightHand then
			buildHiraishinKunai(folder, rightHand, offY, def.AccentColor)
		end
		if leftHand then
			buildRasengan(folder, leftHand, offY, def.PrimaryColor)
		end
	elseif id == "Itachi" or preset == "CrowShuriken" then
		buildItachiGear(character, folder)
	elseif id == "Madara" or preset == "GunbaiFan" then
		if rightHand then
			buildMadaraGunbai(folder, rightHand, offY)
		end
	elseif id == "Toji" or preset == "InvertedSpear" then
		if rightHand then
			buildTojiSpear(folder, rightHand, offY)
		end
	elseif id == "Kenpachi" or preset == "GiantCleaver" then
		if rightHand then
			buildKenpachiNozarashi(folder, rightHand, offY)
		end
	elseif preset == "ODMBlades" then
		buildODMSet(character, folder, def, false, id == "Levi")
	elseif preset == "ODMThunderSpears" then
		buildODMSet(character, folder, def, true, false)
	elseif id == "Luffy" or preset == "HakiFists" then
		buildLuffyHaki(character, folder)
	elseif id == "Yuji" or preset == "BlackFlashFists" then
		buildYujiBlackFlash(character, folder)
	elseif id == "Gon" or preset == "NenRockFists" then
		buildGonJajanken(character, folder)
	elseif id == "Sukuna" or preset == "CursedClaws" then
		buildSukunaClaws(character, folder)
	elseif id == "Eren" or preset == "TitanCrystalFists" then
		buildErenCrystal(character, folder)
	elseif id == "Akaza" or preset == "CompassFists" then
		buildAkazaMarks(character, folder, def)
	elseif preset == "FlamingLegs" then
		buildSanjiIfrit(character, folder, def)
	elseif preset == "GodspeedYoYo" then
		buildKilluaYoYo(character, folder, def)
	elseif preset == "BungeeCards" then
		buildHisokaCards(character, folder, def)
	elseif preset == "GuanyinHalo" then
		buildNeteroHalo(character, folder, def)
	elseif preset == "PowerPole" then
		buildPowerPole(character, folder, def)
	elseif preset == "LimitlessOrbs" then
		-- Gojo: Reversal Red (right) + Lapse Blue (left)
		buildAuraHands(character, folder, Color3.fromRGB(255, 45, 70), Color3.fromRGB(55, 165, 255), 0.6)
	elseif preset == "EmperorOrb" then
		buildAuraHands(character, folder, def.PrimaryColor, def.PrimaryColor, 0.35)
	else
		buildAuraHands(character, folder, def.PrimaryColor, def.AccentColor, nil)
	end
end

function WeaponService.SetEmpoweredVisual(character: Model, characterId: Types.CharacterId, isEmpowered: boolean)
	if not character or not character.Parent then
		return
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return
	end

	local existing = hrp:FindFirstChild("EmpoweredAura")
	if not isEmpowered then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end

	local def = CharacterConfig.Get(characterId)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "EmpoweredAura"
	emitter.Color = ColorSequence.new(def.PrimaryColor)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.6, 1.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.35, 0.65)
	emitter.Rate = 38
	emitter.Speed = NumberRange.new(6, 12)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.Parent = hrp
end

function WeaponService.Init()
end

return WeaponService
