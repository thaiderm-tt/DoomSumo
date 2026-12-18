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
local PhysicsService = game:GetService("PhysicsService")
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
	CanQuery: boolean?,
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
	local collidable = if props.CanCollide ~= nil then props.CanCollide else true
	part.CanCollide = collidable
	part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else collidable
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
	CanCollide: boolean?,
	CanQuery: boolean?,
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
	local collidable = if config.CanCollide ~= nil then config.CanCollide else true

	local part = createPart({
		Name = config.Name,
		Size = config.Size,
		CFrame = cf,
		Color = config.Color,
		Material = config.Material or Enum.Material.Basalt,
		CanCollide = collidable,
		CanQuery = if config.CanQuery ~= nil then config.CanQuery else collidable,
		Parent = config.Parent,
	})

	if collidable and config.IsStall then
		part:SetAttribute("IsStallSurface", true)
		if config.StallName then
			part:SetAttribute("StallName", config.StallName)
		end
	end
	if collidable and config.IsBounce then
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
		trim.CanQuery = false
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

	pcall(function()
		PhysicsService:RegisterCollisionGroup("ArenaCliffWall")
		PhysicsService:RegisterCollisionGroup("SumoDummy")
		PhysicsService:CollisionGroupSetCollidable("SumoDummy", "ArenaCliffWall", false)
	end)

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
	local radius = Constants.ARENA_RADIUS -- 132 studs (264-stud massive tournament ring!)
	local safeRadius = radius - 22 -- 110 studs inner safe sandstone zone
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
	outerDangerDeck:SetAttribute("IsStallSurface", true)
	outerDangerDeck:SetAttribute("IsClimbWall", true)
	outerDangerDeck:SetAttribute("StallName", "Arena Rim")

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

	-- Single 100% SMOOTH & FLUSH 118-stud Deep Climbable Vertical Cliff Wall (ZERO steps, ZERO overhang lip!)
	-- Exact same radius as OuterDangerDeck so climbing straight up glides smoothly over the rim!
	local cliffHeight = 118
	local cliffCenterY = center.Y - deckThickness - (cliffHeight * 0.5)
	local smoothCliff = createPart({
		Name = "SmoothArenaCliff",
		Size = Vector3.new(cliffHeight, radius * 2, radius * 2),
		CFrame = CFrame.new(center.X, cliffCenterY, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(48, 44, 58),
		Material = Enum.Material.Basalt,
		Shape = Enum.PartType.Cylinder,
		Parent = arena,
	})
	smoothCliff.CollisionGroup = "ArenaCliffWall"
	smoothCliff:SetAttribute("IsStallSurface", true)
	smoothCliff:SetAttribute("IsClimbWall", true)
	smoothCliff:SetAttribute("StallName", "Arena Cliff Wall")

	-- Purely visual non-collidable neon altitude rings along the smooth cliff (CanCollide=false, CanQuery=false)
	for i, depthOffset in ipairs({ 30, 62, 92, 114 }) do
		local ringY = center.Y - deckThickness - depthOffset
		createPart({
			Name = "CliffDepthRing_" .. tostring(i),
			Size = Vector3.new(0.55, (radius + 0.35) * 2, (radius + 0.35) * 2),
			CFrame = CFrame.new(center.X, ringY, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if i == 1 then Color3.fromRGB(85, 225, 255) elseif i == 2 then Color3.fromRGB(255, 195, 65) elseif i == 3 then Color3.fromRGB(255, 115, 55) else Color3.fromRGB(255, 42, 65),
			Material = Enum.Material.Neon,
			Transparency = 0.38,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			Parent = arena,
		})
	end

	-- Tapered bottom island root spike below kill plane (purely decorative, non-collidable)
	createPart({
		Name = "CliffBaseSpike",
		Size = Vector3.new(26, 90, 90),
		CFrame = CFrame.new(center.X, center.Y - deckThickness - cliffHeight - 13, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(24, 22, 32),
		Material = Enum.Material.Rock,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = arena,
	})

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

	-- 3. Four Sleek Perimeter Bounce Stones (scaled to expanded arena perimeter so center floor stays wide open!)
	local bounceFolder = Instance.new("Folder")
	bounceFolder.Name = "BounceRocks"
	bounceFolder.Parent = arena

	for i, angleDeg in ipairs({ 45, 135, 225, 315 }) do
		local rampIn = createRadialSlab({
			Name = "BounceRock_In_" .. tostring(i),
			AngleDeg = angleDeg,
			Radius = radius - 34,
			Y = center.Y + 2.2,
			Size = Vector3.new(16, 2.4, 11.5),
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
			Radius = radius - 26,
			Y = center.Y + 2.2,
			Size = Vector3.new(16, 2.4, 11.5),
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

	-- 4. Purely Scenic Outer Sky Rocks (STRICTLY non-collidable & non-queryable: going onto them drops straight through!)
	local outerRocksFolder = Instance.new("Folder")
	outerRocksFolder.Name = "OuterScenicRocks"
	outerRocksFolder.Parent = arena

	createRadialSlab({
		Name = "ScenicRock_1",
		AngleDeg = 225,
		Radius = radius + 14,
		Y = center.Y - 34,
		Size = Vector3.new(30, 4.5, 16),
		TiltOutwardDeg = 42,
		Color = Color3.fromRGB(56, 62, 82),
		Material = Enum.Material.Rock,
		CanCollide = false,
		CanQuery = false,
		Parent = outerRocksFolder,
	})
	createRadialSlab({
		Name = "ScenicRock_2",
		AngleDeg = 20,
		Radius = radius + 14,
		Y = center.Y - 22,
		Size = Vector3.new(28, 4.5, 15),
		TiltOutwardDeg = 44,
		Color = Color3.fromRGB(68, 60, 80),
		Material = Enum.Material.Rock,
		CanCollide = false,
		CanQuery = false,
		Parent = outerRocksFolder,
	})
	createRadialSlab({
		Name = "ScenicRock_3",
		AngleDeg = 292,
		Radius = radius + 12,
		Y = center.Y - 4,
		Size = Vector3.new(20, 6.0, 32),
		TiltOutwardDeg = 60,
		Color = Color3.fromRGB(76, 66, 78),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = outerRocksFolder,
	})
	createRadialSlab({
		Name = "ScenicRock_4",
		AngleDeg = 160,
		Radius = radius + 16,
		Y = center.Y - 16,
		Size = Vector3.new(34, 4.5, 16),
		TiltOutwardDeg = 38,
		Color = Color3.fromRGB(108, 72, 62),
		Material = Enum.Material.Sandstone,
		CanCollide = false,
		CanQuery = false,
		Parent = outerRocksFolder,
	})
	for step = 1, 4 do
		createRadialSlab({
			Name = "ScenicSteppingRock_" .. tostring(step),
			AngleDeg = 55 + (step - 2.5) * 5.5,
			Radius = radius + 12 + step * 5.5,
			Y = center.Y - 10 - step * 8.0,
			Size = Vector3.new(20, 3.6, 10),
			TiltOutwardDeg = 44 + step * 2,
			Color = Color3.fromRGB(62 + step * 5, 56 + step * 5, 80),
			Material = Enum.Material.Basalt,
			CanCollide = false,
			CanQuery = false,
			Parent = outerRocksFolder,
		})
	end
	for seg = 1, 4 do
		createRadialSlab({
			Name = "ScenicSpineRock_" .. tostring(seg),
			AngleDeg = 112 + (seg - 2.5) * 4.2,
			Radius = radius + 12 + seg * 6.5,
			Y = center.Y - 14 - seg * 5.0,
			Size = Vector3.new(8.0, 4.0, 13),
			TiltOutwardDeg = 35,
			RollDeg = if seg % 2 == 0 then 14 else -14,
			Color = Color3.fromRGB(76, 66, 88),
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
			Parent = outerRocksFolder,
		})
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
		Size = Vector3.new(1120, 2, 1120),
		CFrame = CFrame.new(center.X, Constants.KILL_MIST_Y, center.Z),
		Color = Color3.fromRGB(48, 22, 58),
		Material = Enum.Material.Neon,
		Transparency = 0.72,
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
		CanCollide = true,
		Parent = arena,
	})

	-- Fully Sealed Lobby / Spectator Safety Barriers (4 full-height invisible walls + sleek glass railings)
	-- Prevents lobby players from falling off AND prevents arena fighters from ever getting knocked inside!
	local lobbyWalls = {
		{ Name = "LobbyBarrier_N", Size = Vector3.new(38, 17, 1.4), Off = Vector3.new(0, 8.5, -13.5), RailSize = Vector3.new(36, 4.2, 0.35) },
		{ Name = "LobbyBarrier_S", Size = Vector3.new(38, 17, 1.4), Off = Vector3.new(0, 8.5, 13.5), RailSize = Vector3.new(36, 4.2, 0.35) },
		{ Name = "LobbyBarrier_W", Size = Vector3.new(1.4, 17, 28), Off = Vector3.new(-18.5, 8.5, 0), RailSize = Vector3.new(0.35, 4.2, 26) },
		{ Name = "LobbyBarrier_E", Size = Vector3.new(1.4, 17, 28), Off = Vector3.new(18.5, 8.5, 0), RailSize = Vector3.new(0.35, 4.2, 26) },
	}
	for _, w in ipairs(lobbyWalls) do
		createPart({
			Name = w.Name,
			Size = w.Size,
			CFrame = CFrame.new(specBase + w.Off),
			Color = Color3.fromRGB(120, 215, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 1,
			CanCollide = true,
			CastShadow = false,
			Parent = arena,
		})
		createPart({
			Name = w.Name .. "_GlassRail",
			Size = w.RailSize,
			CFrame = CFrame.new(specBase + Vector3.new(w.Off.X, 3.2, w.Off.Z)),
			Color = Color3.fromRGB(110, 215, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.62,
			CanCollide = false,
			CastShadow = false,
			Parent = arena,
		})
	end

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
	defaultSpawn.Size = Vector3.new(14, 1, 14)
	defaultSpawn.CFrame = CFrame.new(Constants.SPECTATOR_POS + Vector3.new(0, 1.5, 0))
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
