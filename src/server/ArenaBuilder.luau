--!strict
-- Grand Anime Sky Tournament Colosseum Builder (Spacious 184-stud Diameter!)
-- Features:
-- • Wide-open central Dohyo combat floor + distinct Obsidian Danger Rim + Golden Tawara border
-- • 4 Colossal Floating Crimson-Gold Grand Torii Gates framing N/S/E/W vistas
-- • 8 Floating Flaming Dojo Braziers with live fire ParticleEmitters & warm PointLights
-- • 4 Sleek Perimeter Bounce Stones (at Radius 66 so center floor is 100% open!)
-- • All 6 Iconic Doom Sumo Cliff Stall Spots (Low, Mid, Tall, Sunset, 4th Line, Spine Stall)
-- • Imperial Pagoda Spectator Pavilion & Cinematic Anime Sunset Atmosphere/Bloom

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)

local ArenaBuilder = {}

local function createPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.Basalt
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Transparency = props.Transparency or 0
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	if props.CastShadow ~= nil then
		part.CastShadow = props.CastShadow
	end
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.Parent
	return part
end

local function setupCinematicLighting()
	if Lighting:FindFirstChild("AnimeTournamentPostFX") then
		return
	end
	local marker = Instance.new("Folder")
	marker.Name = "AnimeTournamentPostFX"
	marker.Parent = Lighting

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.28
	atmo.Offset = 0.15
	atmo.Color = Color3.fromRGB(255, 188, 135)
	atmo.Decay = Color3.fromRGB(115, 68, 98)
	atmo.Glare = 0.35
	atmo.Haze = 1.4
	atmo.Parent = Lighting

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.65
	bloom.Size = 24
	bloom.Threshold = 1.15
	bloom.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Brightness = 0.03
	cc.Contrast = 0.12
	cc.Saturation = 0.18
	cc.TintColor = Color3.fromRGB(255, 244, 232)
	cc.Parent = Lighting

	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	rays.Intensity = 0.12
	rays.Spread = 0.65
	rays.Parent = Lighting
end

local function attachSpotLabel(parentPart: BasePart, spotName: string, accentColor: Color3, yOffset: number?)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "SpotLabel"
	billboard.Size = UDim2.fromOffset(185, 42)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, yOffset or 9, 0)
	billboard.MaxDistance = 210
	billboard.AlwaysOnTop = false
	billboard.Adornee = parentPart
	billboard.Parent = parentPart

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	bg.BackgroundTransparency = 0.25
	bg.BorderSizePixel = 0
	bg.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 2
	stroke.Parent = bg

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Text = spotName
	label.TextColor3 = Color3.fromRGB(255, 248, 235)
	label.TextScaled = true
	label.Parent = bg

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = label
end

local function createRadialSlab(config: {
	Name: string,
	AngleDeg: number,
	Radius: number,
	Y: number,
	Size: Vector3,
	TiltOutwardDeg: number,
	RollDeg: number?,
	Color: Color3,
	Material: Enum.Material?,
	IsStall: boolean?,
	IsBounce: boolean?,
	StallName: string?,
	GlowColor: Color3?,
	Parent: Instance,
}): Part
	local center = Constants.ARENA_CENTER
	local rad = math.rad(config.AngleDeg)
	local outDir = Vector3.new(math.cos(rad), 0, math.sin(rad))
	local pos = Vector3.new(center.X + outDir.X * config.Radius, config.Y, center.Z + outDir.Z * config.Radius)

	local baseCF = CFrame.lookAt(pos, pos + outDir)
	local cf = baseCF * CFrame.Angles(math.rad(-config.TiltOutwardDeg), 0, math.rad(config.RollDeg or 0))

	local part = createPart({
		Name = config.Name,
		Size = config.Size,
		CFrame = cf,
		Color = config.Color,
		Material = config.Material or Enum.Material.Basalt,
		Parent = config.Parent,
	})

	if config.IsStall then
		part:SetAttribute("IsStallSurface", true)
		if config.StallName then
			part:SetAttribute("StallName", config.StallName)
		end
	end
	if config.IsBounce then
		part:SetAttribute("IsBounceRamp", true)
	end

	if config.GlowColor then
		local trim = Instance.new("Part")
		trim.Name = config.Name .. "_Trim"
		trim.Size = Vector3.new(config.Size.X * 0.96, 0.4, 0.65)
		trim.CFrame = cf * CFrame.new(0, config.Size.Y * 0.5 + 0.14, -config.Size.Z * 0.45)
		trim.Color = config.GlowColor
		trim.Material = Enum.Material.Neon
		trim.CanCollide = false
		trim.Anchored = true
		trim.Parent = config.Parent
	end

	return part
end

-- Builds a majestic floating Crimson-Gold Japanese Torii Gate outside the arena rim
local function buildGrandToriiGate(parent: Instance, index: number, angleDeg: number, dist: number, baseY: number)
	local center = Constants.ARENA_CENTER
	local rad = math.rad(angleDeg)
	local outDir = Vector3.new(math.cos(rad), 0, math.sin(rad))
	local gatePos = Vector3.new(center.X + outDir.X * dist, baseY, center.Z + outDir.Z * dist)
	local gateCF = CFrame.lookAt(gatePos, Vector3.new(center.X, baseY, center.Z))

	local folder = Instance.new("Folder")
	folder.Name = "GrandTorii_" .. tostring(index)
	folder.Parent = parent

	-- Floating rock island beneath the Torii gate
	createPart({
		Name = "ToriiIsland",
		Size = Vector3.new(54, 10, 22),
		CFrame = gateCF * CFrame.new(0, -5, 0),
		Color = Color3.fromRGB(52, 46, 62),
		Material = Enum.Material.Rock,
		CanCollide = false,
		Parent = folder,
	})
	createPart({
		Name = "ToriiIslandRoot",
		Size = Vector3.new(34, 16, 14),
		CFrame = gateCF * CFrame.new(0, -16, 0) * CFrame.Angles(0, math.rad(15), 0),
		Color = Color3.fromRGB(40, 36, 48),
		Material = Enum.Material.Basalt,
		CanCollide = false,
		Parent = folder,
	})

	-- Twin Pillars + Obsidian Pedestals
	for _, sideSign in ipairs({ -1, 1 }) do
		local xOff = sideSign * 17
		createPart({
			Name = "Pedestal",
			Size = Vector3.new(5.5, 4.5, 5.5),
			CFrame = gateCF * CFrame.new(xOff, 2.25, 0),
			Color = Color3.fromRGB(32, 30, 40),
			Material = Enum.Material.Basalt,
			CanCollide = false,
			Parent = folder,
		})
		createPart({
			Name = "CrimsonPillar",
			Size = Vector3.new(44, 3.8, 3.8),
			CFrame = gateCF * CFrame.new(xOff, 24, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(196, 36, 36),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = folder,
		})
		createPart({
			Name = "GoldCollar",
			Size = Vector3.new(1.2, 4.3, 4.3),
			CFrame = gateCF * CFrame.new(xOff, 37, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 198, 65),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = folder,
		})
	end

	-- Lower Tie Beam (Nuki)
	createPart({
		Name = "NukiBeam",
		Size = Vector3.new(46, 2.6, 2.6),
		CFrame = gateCF * CFrame.new(0, 37, 0),
		Color = Color3.fromRGB(196, 36, 36),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = folder,
	})

	-- Upper Shimaki & Curved Kasagi Roof Lintel
	createPart({
		Name = "ShimakiBeam",
		Size = Vector3.new(52, 2.4, 3.4),
		CFrame = gateCF * CFrame.new(0, 44.5, 0),
		Color = Color3.fromRGB(196, 36, 36),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = folder,
	})
	createPart({
		Name = "KasagiTop",
		Size = Vector3.new(56, 2.4, 4.8),
		CFrame = gateCF * CFrame.new(0, 46.8, 0),
		Color = Color3.fromRGB(28, 26, 36),
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = folder,
	})
	-- Upturned eaves on both ends of Kasagi
	for _, sideSign in ipairs({ -1, 1 }) do
		createPart({
			Name = "KasagiWing",
			Size = Vector3.new(8, 2.2, 5.0),
			CFrame = gateCF * CFrame.new(sideSign * 30, 47.7, 0) * CFrame.Angles(0, 0, sideSign * math.rad(14)),
			Color = Color3.fromRGB(28, 26, 36),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = folder,
		})
	end

	-- Golden Center Crest Plaque (Gaku) + Glowing Lanterns
	createPart({
		Name = "ImperialPlaque",
		Size = Vector3.new(5.2, 6.2, 3.2),
		CFrame = gateCF * CFrame.new(0, 40.8, 0),
		Color = Color3.fromRGB(255, 200, 62),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = folder,
	})
	for _, sideSign in ipairs({ -1, 1 }) do
		createPart({
			Name = "HangingLantern",
			Size = Vector3.new(2.2, 3.2, 2.2),
			CFrame = gateCF * CFrame.new(sideSign * 10, 34, 0),
			Color = Color3.fromRGB(255, 175, 65),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = folder,
		})
	end
end

-- Builds a floating Flaming Tournament Brazier outside the rim
local function buildFlamingBrazier(parent: Instance, index: number, angleDeg: number, dist: number, y: number)
	local center = Constants.ARENA_CENTER
	local rad = math.rad(angleDeg)
	local pos = Vector3.new(center.X + math.cos(rad) * dist, y, center.Z + math.sin(rad) * dist)

	local folder = Instance.new("Folder")
	folder.Name = "Brazier_" .. tostring(index)
	folder.Parent = parent

	createPart({
		Name = "StonePillar",
		Size = Vector3.new(13, 5.5, 5.5),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(48, 44, 58),
		Material = Enum.Material.Basalt,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = folder,
	})
	createPart({
		Name = "BronzeBowl",
		Size = Vector3.new(2.6, 7.2, 7.2),
		CFrame = CFrame.new(pos + Vector3.new(0, 7.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(165, 115, 52),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = folder,
	})
	local ember = createPart({
		Name = "EmberCore",
		Size = Vector3.new(4.8, 4.8, 4.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 9.0, 0)),
		Color = Color3.fromRGB(255, 135, 35),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = folder,
	})

	local fire = Instance.new("ParticleEmitter")
	fire.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 235, 110)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 115, 30)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 24, 24)),
	})
	fire.LightEmission = 1
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.4),
		NumberSequenceKeypoint.new(0.5, 3.4),
		NumberSequenceKeypoint.new(1, 0.3),
	})
	fire.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	fire.Lifetime = NumberRange.new(0.55, 1.0)
	fire.Rate = 28
	fire.Speed = NumberRange.new(8, 15)
	fire.EmissionDirection = Enum.NormalId.Top
	fire.SpreadAngle = Vector2.new(16, 16)
	fire.Parent = ember

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 165, 75)
	light.Brightness = 2.4
	light.Range = 46
	light.Parent = ember
end

function ArenaBuilder.Build(): Folder
	setupCinematicLighting()

	local existing = Workspace:FindFirstChild("Arena")
	if existing and existing:IsA("Folder") then
		return existing
	end

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	local arena = Instance.new("Folder")
	arena.Name = "Arena"
	arena.Parent = Workspace

	local center = Constants.ARENA_CENTER
	local radius = Constants.ARENA_RADIUS -- 92 studs (184-stud grand tournament ring!)
	local safeRadius = radius - 18 -- 74 studs inner safe stone zone
	local deckThickness = Constants.ARENA_DECK_THICKNESS

	-- 1. Grand Tournament Dohyo Platform: Outer Obsidian Danger Ring + Inner Warm Sandstone Floor
	local outerDangerDeck = createPart({
		Name = "OuterDangerDeck",
		Size = Vector3.new(deckThickness, radius * 2, radius * 2),
		CFrame = CFrame.new(center - Vector3.new(0, deckThickness * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(46, 42, 56),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		Parent = arena,
	})
	outerDangerDeck:SetAttribute("IsArenaFloor", true)

	local innerSafeDeck = createPart({
		Name = "InnerSafeDohyo",
		Size = Vector3.new(0.35, safeRadius * 2, safeRadius * 2),
		CFrame = CFrame.new(center + Vector3.new(0, -0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(214, 194, 158),
		Material = Enum.Material.Sandstone,
		Shape = Enum.PartType.Cylinder,
		Parent = arena,
	})
	innerSafeDeck:SetAttribute("IsArenaFloor", true)

	-- Sculpted Multi-Tiered Floating Island Cliff Base
	local underTiers = {
		{ Radius = radius - 4, Height = 14, Y = center.Y - deckThickness - 7, Color = Color3.fromRGB(58, 52, 66) },
		{ Radius = radius - 16, Height = 16, Y = center.Y - deckThickness - 22, Color = Color3.fromRGB(48, 42, 56) },
		{ Radius = radius - 32, Height = 18, Y = center.Y - deckThickness - 39, Color = Color3.fromRGB(38, 34, 46) },
		{ Radius = radius - 52, Height = 20, Y = center.Y - deckThickness - 58, Color = Color3.fromRGB(30, 26, 38) },
	}
	for i, tier in ipairs(underTiers) do
		local p = createPart({
			Name = "CliffCore_" .. tostring(i),
			Size = Vector3.new(tier.Height, tier.Radius * 2, tier.Radius * 2),
			CFrame = CFrame.new(center.X, tier.Y, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = tier.Color,
			Material = Enum.Material.Basalt,
			Shape = Enum.PartType.Cylinder,
			Parent = arena,
		})
		p:SetAttribute("IsStallSurface", true)
		p:SetAttribute("StallName", "Cliff Wall")
	end

	-- 2. Grand Tournament Floor Inlays, Danger Warning Ring & Golden Tawara Border
	local ringFolder = Instance.new("Folder")
	ringFolder.Name = "SumoMarkings"
	ringFolder.Parent = arena

	-- Outer Braided Gold-Crimson Tawara Rim
	local segments = 48
	local borderRadius = radius - 1.6
	for i = 0, segments - 1 do
		local a1 = (i / segments) * math.pi * 2
		local a2 = ((i + 1) / segments) * math.pi * 2
		local midA = (a1 + a2) * 0.5
		local chord = 2 * borderRadius * math.sin(math.pi / segments)
		local segPos = Vector3.new(
			center.X + math.cos(midA) * borderRadius,
			center.Y + 0.24,
			center.Z + math.sin(midA) * borderRadius
		)
		local segCF = CFrame.lookAt(segPos, Vector3.new(center.X, segPos.Y, center.Z))
		createPart({
			Name = "Tawara_" .. tostring(i + 1),
			Size = Vector3.new(chord + 0.4, 0.48, 2.4),
			CFrame = segCF,
			Color = if i % 2 == 0 then Color3.fromRGB(255, 202, 72) else Color3.fromRGB(215, 58, 48),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = ringFolder,
		})
	end

	-- Subtle Danger Zone Transition Line at safeRadius (74 studs)
	local innerSegs = 36
	for i = 0, innerSegs - 1 do
		local midA = ((i + 0.5) / innerSegs) * math.pi * 2
		local chord = 2 * safeRadius * math.sin(math.pi / innerSegs)
		local segPos = Vector3.new(
			center.X + math.cos(midA) * safeRadius,
			center.Y + 0.14,
			center.Z + math.sin(midA) * safeRadius
		)
		createPart({
			Name = "DangerLine_" .. tostring(i + 1),
			Size = Vector3.new(chord * 0.72, 0.16, 0.75),
			CFrame = CFrame.lookAt(segPos, Vector3.new(center.X, segPos.Y, center.Z)),
			Color = Color3.fromRGB(255, 145, 55),
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			Parent = ringFolder,
		})
	end

	-- Cardinal Tournament Floor Strips + Center Sumo Ring
	for _, rotY in ipairs({ 0, 90 }) do
		createPart({
			Name = "CardinalInlay",
			Size = Vector3.new(2.2, 0.14, safeRadius * 1.85),
			CFrame = CFrame.new(center + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, math.rad(rotY), 0),
			Color = Color3.fromRGB(185, 162, 128),
			Material = Enum.Material.Limestone,
			CanCollide = false,
			Parent = ringFolder,
		})
	end

	createPart({
		Name = "CenterCircleOuter",
		Size = Vector3.new(0.22, 34, 34),
		CFrame = CFrame.new(center + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(175, 48, 44),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = ringFolder,
	})
	createPart({
		Name = "CenterCircleInner",
		Size = Vector3.new(0.26, 29.5, 29.5),
		CFrame = CFrame.new(center + Vector3.new(0, 0.11, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(214, 194, 158),
		Material = Enum.Material.Sandstone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = ringFolder,
	})

	for _, xOffset in ipairs({ -7.5, 7.5 }) do
		createPart({
			Name = "ShikiriLine",
			Size = Vector3.new(1.5, 0.28, 15),
			CFrame = CFrame.new(center + Vector3.new(xOffset, 0.12, 0)),
			Color = Color3.fromRGB(250, 246, 236),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = ringFolder,
		})
	end

	-- 3. Four Sleek Perimeter Bounce Stones (set out at Radius 64 so central floor is 100% wide open!)
	local bounceFolder = Instance.new("Folder")
	bounceFolder.Name = "BounceRocks"
	bounceFolder.Parent = arena

	for i, angleDeg in ipairs({ 45, 135, 225, 315 }) do
		local rampIn = createRadialSlab({
			Name = "BounceRock_In_" .. tostring(i),
			AngleDeg = angleDeg,
			Radius = 61,
			Y = center.Y + 2.2,
			Size = Vector3.new(14, 2.4, 10.5),
			TiltOutwardDeg = -34,
			Color = Color3.fromRGB(82, 86, 108),
			Material = Enum.Material.Slate,
			IsBounce = true,
			GlowColor = Color3.fromRGB(90, 225, 255),
			Parent = bounceFolder,
		})
		createRadialSlab({
			Name = "BounceRock_Out_" .. tostring(i),
			AngleDeg = angleDeg,
			Radius = 68,
			Y = center.Y + 2.2,
			Size = Vector3.new(14, 2.4, 10.5),
			TiltOutwardDeg = 34,
			Color = Color3.fromRGB(70, 74, 96),
			Material = Enum.Material.Slate,
			IsBounce = true,
			IsStall = true,
			StallName = "Bounce Stone",
			Parent = bounceFolder,
		})
		if i == 1 then
			attachSpotLabel(rampIn, "BOUNCE STONE", Color3.fromRGB(90, 225, 255), 8)
		end
	end

	-- 4. Six Iconic Doom Sumo Stall Spots (scaled smoothly around the 92-stud cliffside!)
	local stallFolder = Instance.new("Folder")
	stallFolder.Name = "StallSpots"
	stallFolder.Parent = arena

	-- Spot 1: Low Stall
	local lowStall = createRadialSlab({
		Name = "LowStall_Main",
		AngleDeg = 225,
		Radius = radius + 8,
		Y = center.Y - 28,
		Size = Vector3.new(34, 4.5, 18),
		TiltOutwardDeg = 42,
		Color = Color3.fromRGB(64, 72, 94),
		Material = Enum.Material.Rock,
		IsStall = true,
		IsBounce = true,
		StallName = "Low Stall",
		GlowColor = Color3.fromRGB(80, 175, 255),
		Parent = stallFolder,
	})
	attachSpotLabel(lowStall, "LOW STALL", Color3.fromRGB(80, 175, 255), 10)

	-- Spot 2: Mid Stall
	local midStall = createRadialSlab({
		Name = "MidStall_Main",
		AngleDeg = 20,
		Radius = radius + 8,
		Y = center.Y - 15,
		Size = Vector3.new(30, 4.5, 16),
		TiltOutwardDeg = 44,
		Color = Color3.fromRGB(78, 70, 90),
		Material = Enum.Material.Rock,
		IsStall = true,
		IsBounce = true,
		StallName = "Mid Stall",
		GlowColor = Color3.fromRGB(145, 255, 155),
		Parent = stallFolder,
	})
	attachSpotLabel(midStall, "MID STALL", Color3.fromRGB(145, 255, 155), 10)

	-- Spot 3: Tall Stall
	local tallStall = createRadialSlab({
		Name = "TallStall_Spire",
		AngleDeg = 292,
		Radius = radius + 5,
		Y = center.Y + 5,
		Size = Vector3.new(22, 6.5, 36),
		TiltOutwardDeg = 60,
		Color = Color3.fromRGB(88, 76, 86),
		Material = Enum.Material.Slate,
		IsStall = true,
		IsBounce = true,
		StallName = "Tall Stall",
		GlowColor = Color3.fromRGB(255, 125, 95),
		Parent = stallFolder,
	})
	createRadialSlab({
		Name = "TallStall_Base",
		AngleDeg = 292,
		Radius = radius + 13,
		Y = center.Y - 13,
		Size = Vector3.new(24, 5, 16),
		TiltOutwardDeg = 46,
		Color = Color3.fromRGB(64, 58, 68),
		Material = Enum.Material.Rock,
		IsStall = true,
		IsBounce = true,
		StallName = "Tall Stall",
		Parent = stallFolder,
	})
	attachSpotLabel(tallStall, "TALL STALL", Color3.fromRGB(255, 125, 95), 18)

	-- Spot 4: Sunset
	local sunsetMain = createRadialSlab({
		Name = "Sunset_Upper",
		AngleDeg = 160,
		Radius = radius + 9,
		Y = center.Y - 10,
		Size = Vector3.new(38, 4.5, 17),
		TiltOutwardDeg = 38,
		Color = Color3.fromRGB(122, 82, 70),
		Material = Enum.Material.Sandstone,
		IsStall = true,
		IsBounce = true,
		StallName = "Sunset",
		GlowColor = Color3.fromRGB(255, 185, 70),
		Parent = stallFolder,
	})
	createRadialSlab({
		Name = "Sunset_Lower",
		AngleDeg = 152,
		Radius = radius + 17,
		Y = center.Y - 20,
		Size = Vector3.new(30, 4, 14),
		TiltOutwardDeg = 45,
		Color = Color3.fromRGB(98, 68, 62),
		Material = Enum.Material.Rock,
		IsStall = true,
		IsBounce = true,
		StallName = "Sunset",
		Parent = stallFolder,
	})
	attachSpotLabel(sunsetMain, "SUNSET", Color3.fromRGB(255, 185, 70), 11)

	-- Spot 5: 4th Line
	local fourthLineAnchor: Part? = nil
	for step = 1, 4 do
		local slab = createRadialSlab({
			Name = "FourthLine_Tier" .. tostring(step),
			AngleDeg = 55 + (step - 2.5) * 5.5,
			Radius = radius + 4 + step * 4.5,
			Y = center.Y - 4 - step * 7.0,
			Size = Vector3.new(22, 3.6, 11),
			TiltOutwardDeg = 44 + step * 2,
			Color = Color3.fromRGB(68 + step * 6, 62 + step * 5, 86),
			Material = Enum.Material.Basalt,
			IsStall = true,
			IsBounce = true,
			StallName = "4th Line",
			GlowColor = if step == 4 then Color3.fromRGB(190, 115, 255) else nil,
			Parent = stallFolder,
		})
		if step == 2 then
			fourthLineAnchor = slab
		end
	end
	if fourthLineAnchor then
		attachSpotLabel(fourthLineAnchor, "4TH LINE", Color3.fromRGB(190, 115, 255), 12)
	end

	-- Spot 6: Spine Stall
	local spineAnchor: Part? = nil
	for seg = 1, 4 do
		local spinePart = createRadialSlab({
			Name = "SpineStall_Seg" .. tostring(seg),
			AngleDeg = 112 + (seg - 2.5) * 4.2,
			Radius = radius + 5 + seg * 6.0,
			Y = center.Y - 8 - seg * 4.2,
			Size = Vector3.new(8.2, 4.0, 14),
			TiltOutwardDeg = 35,
			RollDeg = if seg % 2 == 0 then 14 else -14,
			Color = Color3.fromRGB(84, 72, 96),
			Material = Enum.Material.Slate,
			IsStall = true,
			IsBounce = true,
			StallName = "Spine Stall",
			GlowColor = Color3.fromRGB(255, 95, 175),
			Parent = stallFolder,
		})
		if seg == 2 then
			spineAnchor = spinePart
		end
	end
	if spineAnchor then
		attachSpotLabel(spineAnchor, "SPINE STALL", Color3.fromRGB(255, 95, 175), 12)
	end

	-- 5. Grand Tournament Landmarks: 4 Colossal Torii Gates, 8 Flaming Braziers & Floating Mountains
	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "TournamentColosseum"
	decorFolder.Parent = arena

	for i, angleDeg in ipairs({ 0, 90, 180, 270 }) do
		buildGrandToriiGate(decorFolder, i, angleDeg, radius + 52, center.Y - 6)
	end

	for i = 1, 8 do
		local angleDeg = (i - 1) * 45 + 22.5
		buildFlamingBrazier(decorFolder, i, angleDeg, radius + 24, center.Y - 3)
	end

	for i = 1, 10 do
		local a = math.rad(i * 36 + 14)
		local dist = radius + 86 + (i % 3) * 24
		local y = center.Y - 18 + (i % 4) * 16
		createPart({
			Name = "DistantPeak_" .. tostring(i),
			Size = Vector3.new(18 + (i % 3) * 8, 28 + (i % 2) * 14, 18 + (i % 4) * 6),
			CFrame = CFrame.new(center.X + math.cos(a) * dist, y, center.Z + math.sin(a) * dist)
				* CFrame.Angles(math.rad(i * 13), math.rad(i * 37), math.rad(i * 9)),
			Color = Color3.fromRGB(54, 48, 66),
			Material = Enum.Material.Rock,
			CanCollide = false,
			Parent = decorFolder,
		})
	end

	createPart({
		Name = "AbyssMist",
		Size = Vector3.new(820, 2, 820),
		CFrame = CFrame.new(center.X, Constants.KILL_MIST_Y, center.Z),
		Color = Color3.fromRGB(42, 24, 54),
		Material = Enum.Material.Neon,
		Transparency = 0.76,
		CanCollide = false,
		Parent = decorFolder,
	})

	-- Imperial Pagoda Spectator Pavilion (overlooking the Grand Arena)
	local specBase = Constants.SPECTATOR_POS - Vector3.new(0, 3, 0)
	local specDeck = createPart({
		Name = "SpectatorDeck",
		Size = Vector3.new(38, 2.5, 28),
		CFrame = CFrame.new(specBase),
		Color = Color3.fromRGB(92, 62, 46),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = arena,
	})
	specDeck:SetAttribute("IsSpectatorDeck", true)

	for _, corner in ipairs({
		Vector3.new(-16, 8, -11),
		Vector3.new(16, 8, -11),
		Vector3.new(-16, 8, 11),
		Vector3.new(16, 8, 11),
	}) do
		createPart({
			Name = "PavilionPillar",
			Size = Vector3.new(1.6, 15, 1.6),
			CFrame = CFrame.new(specBase + corner),
			Color = Color3.fromRGB(185, 36, 36),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = arena,
		})
	end
	createPart({
		Name = "PavilionRoof",
		Size = Vector3.new(44, 3, 34),
		CFrame = CFrame.new(specBase + Vector3.new(0, 16.5, 0)),
		Color = Color3.fromRGB(32, 30, 42),
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = arena,
	})

	-- 6. Spawn Points & Default SpawnLocation
	local spawnFolder = Instance.new("Folder")
	spawnFolder.Name = "SpawnPoints"
	spawnFolder.Parent = arena

	for i = 1, 12 do
		local a = ((i - 1) / 12) * math.pi * 2
		local spPos = Vector3.new(
			center.X + math.cos(a) * Constants.SPAWN_RING_RADIUS,
			center.Y + 4,
			center.Z + math.sin(a) * Constants.SPAWN_RING_RADIUS
		)
		local sp = Instance.new("Part")
		sp.Name = "Spawn_" .. tostring(i)
		sp.Size = Vector3.new(4, 1, 4)
		sp.CFrame = CFrame.lookAt(spPos, Vector3.new(center.X, spPos.Y, center.Z))
		sp.Transparency = 1
		sp.CanCollide = false
		sp.Anchored = true
		sp.Parent = spawnFolder
	end

	local defaultSpawn = Instance.new("SpawnLocation")
	defaultSpawn.Name = "DefaultSpawn"
	defaultSpawn.Size = Vector3.new(12, 1, 12)
	defaultSpawn.CFrame = CFrame.new(center + Vector3.new(0, 0.5, 0))
	defaultSpawn.Transparency = 1
	defaultSpawn.CanCollide = false
	defaultSpawn.Anchored = true
	defaultSpawn.Neutral = true
	defaultSpawn.Duration = 0
	defaultSpawn.Parent = arena

	return arena
end

function ArenaBuilder.GetSpawnCFrame(index: number): CFrame
	local arena = Workspace:FindFirstChild("Arena")
	if arena then
		local spawns = arena:FindFirstChild("SpawnPoints")
		if spawns then
			local children = spawns:GetChildren()
			if #children > 0 then
				local target = children[((index - 1) % #children) + 1]
				if target:IsA("BasePart") then
					return target.CFrame
				end
			end
		end
	end
	return CFrame.new(Constants.ARENA_CENTER + Vector3.new(0, 6, 0))
end

return ArenaBuilder
