--!strict
-- Registry mapping WeaponPresets & Skill ModelTags to sculpted Blender FBX assets (assets_fbx/).
-- Leave MeshId = "" until imported via Roblox Studio Asset Manager (Bulk Import).
-- When MeshId ~= "", WeaponService and SkillModelBuilder automatically upgrade to sculpted Blender MeshParts!
-- When MeshId == "", both systems seamlessly run their full articulated procedural 3D models.

local InsertService = game:GetService("InsertService")

export type MeshAssetEntry = {
	File: string,
	MeshId: string,
	DefaultScale: Vector3,
	OffsetCFrame: CFrame?,
}

local MeshAssetRegistry = {}

MeshAssetRegistry.Weapons = {
	HakiFists = {
		File = "weapons/Weapon_HakiFistGauntlet.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(1.25, 1.25, 1.25),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	BlackFlashFists = {
		File = "weapons/Weapon_HakiFistGauntlet.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(1.22, 1.22, 1.22),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	NenRockFists = {
		File = "weapons/Weapon_HakiFistGauntlet.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(1.28, 1.28, 1.28),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	TitanCrystalFists = {
		File = "weapons/Weapon_CrystalTitanFist.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(1.3, 1.3, 1.3),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	ThreeSwords = {
		File = "weapons/Weapon_Katana_Enma.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.2, 2.2, 2.2),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	NichirinFlame = {
		File = "weapons/Weapon_Nichirin_Sun.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.2, 2.2, 2.2),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	NichirinThunder = {
		File = "weapons/Weapon_Nichirin_Thunder.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.2, 2.2, 2.2),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	ZangetsuBlade = {
		File = "weapons/Weapon_Zangetsu_Greatblade.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.4, 2.4, 2.4),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	GiantCleaver = {
		File = "weapons/Weapon_Kenpachi_Cleaver.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.5, 2.5, 2.5),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	GunbaiFan = {
		File = "weapons/Weapon_Madara_Gunbai.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.1, 2.1, 2.1),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	InvertedSpear = {
		File = "weapons/Weapon_Toji_InvertedSpear.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.1, 2.1, 2.1),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	ODMBlades = {
		File = "weapons/Weapon_ODM_GearSet.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.1, 2.1, 2.1),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	ODMThunderSpears = {
		File = "weapons/Weapon_ODM_GearSet.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(2.2, 2.2, 2.2),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	KunaiRasengan = {
		File = "weapons/Weapon_Naruto_Kunai.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(1.8, 1.8, 1.8),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
	GodspeedYoYo = {
		File = "weapons/Weapon_Killua_YoYo.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(1.4, 1.4, 1.4),
		OffsetCFrame = CFrame.Angles(math.rad(-90), 0, 0),
	},
} :: { [string]: MeshAssetEntry }

MeshAssetRegistry.Skills = {
	Kirin = {
		File = "skills/Skill_KirinDragon.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(12, 12, 12),
	},
	SunFlame = {
		File = "skills/Skill_SunFlameDragon.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(10, 10, 10),
	},
	Thunder = {
		File = "skills/Skill_KirinDragon.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(9.5, 9.5, 9.5),
	},
	Shenron = {
		File = "skills/Skill_SunFlameDragon.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(11, 11, 11),
	},
	BajrangFist = {
		File = "skills/Skill_BajrangFist.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(14, 14, 14),
	},
	MalevolentShrine = {
		File = "skills/Skill_MalevolentShrine.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(16, 16, 16),
	},
	Kurama = {
		File = "skills/Skill_KuramaFox.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(12, 12, 12),
	},
	Susanoo = {
		File = "skills/Skill_SusanooAvatar.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(12, 12, 12),
	},
	Guanyin = {
		File = "skills/Skill_GuanyinBodhisattva.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(13, 13, 13),
	},
	Rasenshuriken = {
		File = "skills/Skill_Rasenshuriken.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(10, 10, 10),
	},
	ColossalTitan = {
		File = "skills/Skill_ColossalTitan.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(14, 14, 14),
	},
	Kurohitsugi = {
		File = "skills/Skill_Kurohitsugi.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(14, 14, 14),
	},
	HakuteikenWings = {
		File = "skills/Skill_HakuteikenWings.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(11, 11, 11),
	},
	AshuraAvatar = {
		File = "skills/Skill_AshuraAvatar.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(11, 11, 11),
	},
	CompassFloor = {
		File = "skills/Skill_AkazaCompass.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(12, 12, 12),
	},
	TwinMeteors = {
		File = "skills/Skill_TengaiMeteor.fbx",
		MeshId = "",
		DefaultScale = Vector3.new(18, 18, 18),
	},
} :: { [string]: MeshAssetEntry }

function MeshAssetRegistry.HasMeshId(entry: MeshAssetEntry?): boolean
	return entry ~= nil and type(entry.MeshId) == "string" and entry.MeshId ~= ""
end

function MeshAssetRegistry.TryCreateMeshPart(
	entry: MeshAssetEntry?,
	cf: CFrame,
	parent: Instance,
	sizeOverride: Vector3?,
	colorOverride: Color3?,
	materialOverride: Enum.Material?,
	transparency: number?
): MeshPart?
	if not entry or not MeshAssetRegistry.HasMeshId(entry) then
		return nil
	end

	local ok, part = pcall(function()
		return InsertService:CreateMeshPartAsync(entry.MeshId, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
	end)
	if not ok or not part then
		return nil
	end

	part.Name = "BlenderSculptMesh"
	part.Size = sizeOverride or entry.DefaultScale
	part.CFrame = cf * (entry.OffsetCFrame or CFrame.identity)
	if colorOverride then
		part.Color = colorOverride
	end
	if materialOverride then
		part.Material = materialOverride
	end
	part.Transparency = transparency or 0.04
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

return MeshAssetRegistry
