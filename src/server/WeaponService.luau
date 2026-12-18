--!strict
-- Attaches weapon-only anime gear onto the player's own Roblox Avatar (R15 & R6 compatible).
-- All welded weapon parts are Massless = true, CanCollide = false so Doom Sumo physics remain pure.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)

local WeaponService = {}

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

local function makeWeaponPart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Transparency = props.Transparency or 0
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	part.CastShadow = false
	part.Parent = props.Parent
	return part
end

local function weldPart(part: BasePart, host: BasePart, offset: CFrame)
	part.CFrame = host.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = host
	weld.Part1 = part
	weld.Parent = part
end

local function addSparkEmitter(parent: BasePart, color: Color3, rate: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "WeaponAura"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.85
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.25, 0.5)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(1.5, 4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parent
	return emitter
end

-- 1. LUFFY: Armament Haki Fists
local function buildLuffyWeapon(character: Model, folder: Folder)
	local rightHand = getLimb(character, "RightHand", "Right Arm")
	local leftHand = getLimb(character, "LeftHand", "Left Arm")
	local isR6 = character:FindFirstChild("RightHand") == nil
	local handOffsetY = if isR6 then -0.75 else 0

	for side, limb in pairs({ Right = rightHand, Left = leftHand }) do
		if not limb then
			continue
		end
		local gauntlet = makeWeaponPart({
			Name = side .. "HakiGauntlet",
			Size = Vector3.new(1.18, 1.05, 1.18),
			Color = Color3.fromRGB(24, 18, 28),
			Material = Enum.Material.Metal,
			Parent = folder,
		})
		weldPart(gauntlet, limb, CFrame.new(0, handOffsetY, 0))

		local ring = makeWeaponPart({
			Name = side .. "HakiRing",
			Size = Vector3.new(0.22, 1.38, 1.38),
			Color = Color3.fromRGB(230, 42, 52),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = folder,
		})
		weldPart(ring, limb, CFrame.new(0, handOffsetY + 0.35, 0) * CFrame.Angles(0, 0, math.rad(90)))
		addSparkEmitter(ring, Color3.fromRGB(255, 55, 65), 10)
	end
end

-- 2. GOKU: Power Pole (Nyoibo) on back + Golden Ki hand rings
local function buildGokuWeapon(character: Model, folder: Folder)
	local torso = getLimb(character, "UpperTorso", "Torso")
	local rightHand = getLimb(character, "RightHand", "Right Arm")
	local leftHand = getLimb(character, "LeftHand", "Left Arm")
	local isR6 = character:FindFirstChild("RightHand") == nil
	local handOffsetY = if isR6 then -0.75 else 0

	if torso then
		local pole = makeWeaponPart({
			Name = "PowerPoleShaft",
			Size = Vector3.new(5.6, 0.36, 0.36),
			Color = Color3.fromRGB(205, 32, 32),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			Parent = folder,
		})
		local poleCF = CFrame.new(0, 0.1, 0.72) * CFrame.Angles(0, 0, math.rad(52))
		weldPart(pole, torso, poleCF)

		for _, tipSign in ipairs({ -1, 1 }) do
			local cap = makeWeaponPart({
				Name = if tipSign > 0 then "PowerPoleTipTop" else "PowerPoleTipBottom",
				Size = Vector3.new(0.32, 0.42, 0.42),
				Color = Color3.fromRGB(255, 205, 48),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				Parent = folder,
			})
			weldPart(cap, torso, poleCF * CFrame.new(tipSign * 2.8, 0, 0))
		end
	end

	for side, limb in pairs({ Right = rightHand, Left = leftHand }) do
		if not limb then
			continue
		end
		local kiRing = makeWeaponPart({
			Name = side .. "KiRing",
			Size = Vector3.new(0.2, 1.28, 1.28),
			Color = Color3.fromRGB(255, 210, 55),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.15,
			Parent = folder,
		})
		weldPart(kiRing, limb, CFrame.new(0, handOffsetY + 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)))
		addSparkEmitter(kiRing, Color3.fromRGB(255, 215, 70), 10)
	end
end

-- 3. NARUTO: Flying Raijin 3-Prong Kunai + Cyan Rasengan
local function buildNarutoWeapon(character: Model, folder: Folder)
	local rightHand = getLimb(character, "RightHand", "Right Arm")
	local leftHand = getLimb(character, "LeftHand", "Left Arm")
	local isR6 = character:FindFirstChild("RightHand") == nil
	local handOffsetY = if isR6 then -0.82 else -0.15

	if rightHand then
		local gripCF = CFrame.new(0, handOffsetY, -0.55) * CFrame.Angles(math.rad(-15), 0, 0)

		local handle = makeWeaponPart({
			Name = "KunaiHandle",
			Size = Vector3.new(0.2, 0.2, 0.95),
			Color = Color3.fromRGB(235, 235, 240),
			Material = Enum.Material.Fabric,
			Parent = folder,
		})
		weldPart(handle, rightHand, gripCF)

		local sealRing = makeWeaponPart({
			Name = "KunaiSealBand",
			Size = Vector3.new(0.24, 0.24, 0.28),
			Color = Color3.fromRGB(220, 55, 45),
			Material = Enum.Material.Neon,
			Parent = folder,
		})
		weldPart(sealRing, rightHand, gripCF * CFrame.new(0, 0, 0.15))

		local blade = makeWeaponPart({
			Name = "KunaiBladeCenter",
			Size = Vector3.new(0.14, 0.34, 1.35),
			Color = Color3.fromRGB(195, 205, 215),
			Material = Enum.Material.Metal,
			Parent = folder,
		})
		weldPart(blade, rightHand, gripCF * CFrame.new(0, 0, -1.05))

		for _, sideSign in ipairs({ -1, 1 }) do
			local prong = makeWeaponPart({
				Name = if sideSign > 0 then "KunaiProngR" else "KunaiProngL",
				Size = Vector3.new(0.12, 0.22, 0.72),
				Color = Color3.fromRGB(185, 198, 210),
				Material = Enum.Material.Metal,
				Parent = folder,
			})
			weldPart(
				prong,
				rightHand,
				gripCF * CFrame.new(sideSign * 0.24, 0, -0.68) * CFrame.Angles(0, sideSign * math.rad(-26), 0)
			)
		end

		local pommel = makeWeaponPart({
			Name = "KunaiPommel",
			Size = Vector3.new(0.12, 0.34, 0.34),
			Color = Color3.fromRGB(165, 175, 185),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = folder,
		})
		weldPart(pommel, rightHand, gripCF * CFrame.new(0, 0, 0.62))
	end

	if leftHand then
		local orbOffset = CFrame.new(0, handOffsetY - 0.15, -0.45)

		local core = makeWeaponPart({
			Name = "RasenganCore",
			Size = Vector3.new(0.62, 0.62, 0.62),
			Color = Color3.fromRGB(220, 248, 255),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = folder,
		})
		weldPart(core, leftHand, orbOffset)

		local shell = makeWeaponPart({
			Name = "RasenganShell",
			Size = Vector3.new(1.12, 1.12, 1.12),
			Color = Color3.fromRGB(55, 200, 255),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Transparency = 0.45,
			Parent = folder,
		})
		weldPart(shell, leftHand, orbOffset)
		addSparkEmitter(shell, Color3.fromRGB(90, 225, 255), 18)
	end
end

function WeaponService.EquipWeapon(character: Model, characterId: Types.CharacterId)
	if not character or not character.Parent then
		return
	end

	local old = character:FindFirstChild("AnimeWeapon")
	if old then
		old:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "AnimeWeapon"
	folder:SetAttribute("CharacterId", characterId)
	folder.Parent = character

	if characterId == "Luffy" then
		buildLuffyWeapon(character, folder)
	elseif characterId == "Goku" then
		buildGokuWeapon(character, folder)
	elseif characterId == "Naruto" then
		buildNarutoWeapon(character, folder)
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

	local auraColor = Color3.fromRGB(255, 65, 65)
	if characterId == "Goku" then
		auraColor = Color3.fromRGB(255, 220, 50)
	elseif characterId == "Naruto" then
		auraColor = Color3.fromRGB(255, 130, 30)
	end

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "EmpoweredAura"
	emitter.Color = ColorSequence.new(auraColor)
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
