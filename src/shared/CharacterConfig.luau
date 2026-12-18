--!strict
-- Data-driven Character Configuration for Luffy, Goku, and Naruto

local Types = require(script.Parent.Types)

local CharacterConfig = {}

CharacterConfig.Order = { "Luffy", "Goku", "Naruto" } :: { Types.CharacterId }

CharacterConfig.Characters = {
	Luffy = {
		Id = "Luffy",
		DisplayName = "Monkey D. Luffy",
		Title = "Gear Armament Brawler",
		Price = 0,
		GamePassId = 0, -- Starter character (free)
		IsStarter = true,
		WeaponName = "Armament Haki Fists",
		PrimaryColor = Color3.fromRGB(220, 45, 45),
		AccentColor = Color3.fromRGB(30, 24, 32),
		Skills = {
			Basic = {
				Name = "Haki Fist Combo",
				Description = "คอมโบต่อยหมัดฮาคิประชิด 4 จังหวะ ปิดท้ายด้วยหมัดคู่กระแทกปลิว",
				MaxCharges = 4,
				RechargeTime = 0.25,
				Range = 16,
				HitRadius = 4.5,
				Knockback = 36,
				UpKnockback = 16,
			},
			Punch = {
				Name = "Kong Gun",
				Description = "ชาร์จพุ่งชกหนักหน่วง กด Space กลางทางเพื่อ Jump-Cancel & Bounce",
				Cooldown = 4.0,
				MaxChargeTime = 1.2,
				MinSpeed = 68,
				MaxSpeed = 118,
				DashTime = 0.34,
				Knockback = 95,
				UpKnockback = 34,
				HitboxRadius = 7.5,
			},
			Slam = {
				Name = "Gomu Rocket Slam",
				Description = "ดีดตัวพุ่งขึ้นฟ้าแล้วทุบพื้นกระแทกรอบทิศ (ใช้กลับขึ้นแมป)",
				Cooldown = 5.5,
				LaunchUp = 64,
				LaunchForward = 68,
				SlamRadius = 18,
				Knockback = 62,
				UpKnockback = 42,
			},
			Guard = {
				Name = "Busoshoku Guard",
				Description = "ตั้งการ์ดฮาคิเกราะ ลดแรงกระแทก 75% และสะสมพลัง Gear 2 Empowered",
				Cooldown = 6.5,
				Duration = 1.8,
				KnockbackReduction = 0.75,
				EmpowerThreshold = 35,
				EmpowerDuration = 6.0,
				EmpowerName = "Gear 2 Empowered",
			},
			Ultimate = {
				Name = "Bajrang Gun Drop",
				Description = "ลอยเหนืออารีนาแล้วปล่อยหมัดยักษ์กระแทกวงกว้าง ผลักตกเหวรุนแรง",
				AirDuration = 2.6,
				Radius = 24,
				Knockback = 135,
				UpKnockback = 65,
			},
		},
	},

	Goku = {
		Id = "Goku",
		DisplayName = "Son Goku",
		Title = "Power Pole Martial Master",
		Price = 1500,
		GamePassId = 0, -- Replace with real Creator Hub GamePass ID before publishing
		IsStarter = false,
		WeaponName = "Power Pole (Nyoibo)",
		PrimaryColor = Color3.fromRGB(255, 195, 35),
		AccentColor = Color3.fromRGB(215, 45, 45),
		Skills = {
			Basic = {
				Name = "Power Pole Combo",
				Description = "คอมโบหมัดกังฟูและฟาดกระบองวิเศษระยะประชิด 4 จังหวะ",
				MaxCharges = 4,
				RechargeTime = 0.25,
				Range = 18,
				HitRadius = 4.8,
				Knockback = 34,
				UpKnockback = 15,
			},
			Punch = {
				Name = "Dragon Fist Thrust",
				Description = "พุ่งแทงกระบองวิเศษความเร็วสูง เหมาะกับการ Bounce ข้ามขอบหิน",
				Cooldown = 3.8,
				MaxChargeTime = 1.1,
				MinSpeed = 74,
				MaxSpeed = 126,
				DashTime = 0.32,
				Knockback = 92,
				UpKnockback = 38,
				HitboxRadius = 7.0,
			},
			Slam = {
				Name = "Power Pole Vault Slam",
				Description = "ค้ำกระบองพุ่งสูงเป็นพิเศษ แล้วฟาดกระแทกพื้น (กู้คืนจาก Low Stall ดีเยี่ยม)",
				Cooldown = 5.2,
				LaunchUp = 72,
				LaunchForward = 62,
				SlamRadius = 17,
				Knockback = 58,
				UpKnockback = 46,
			},
			Guard = {
				Name = "Ki Barrier",
				Description = "กางม่านพลัง Ki ลดแรงกระแทก 78% และปลดล็อก Super Saiyan Empowered",
				Cooldown = 6.2,
				Duration = 1.8,
				KnockbackReduction = 0.78,
				EmpowerThreshold = 30,
				EmpowerDuration = 6.5,
				EmpowerName = "Super Saiyan Empowered",
			},
			Ultimate = {
				Name = "Spirit Bomb Drop",
				Description = "รวบรวมบอลเก็งกิแล้วทุ่มลงจุดเป้าหมาย ระเบิดผลักกว้างที่สุดในเกม",
				AirDuration = 2.8,
				Radius = 27,
				Knockback = 140,
				UpKnockback = 60,
			},
		},
	},

	Naruto = {
		Id = "Naruto",
		DisplayName = "Naruto Uzumaki",
		Title = "Hiraishin & Rasengan Shinobi",
		Price = 2500,
		GamePassId = 0, -- Replace with real Creator Hub GamePass ID before publishing
		IsStarter = false,
		WeaponName = "Hiraishin Kunai & Rasengan",
		PrimaryColor = Color3.fromRGB(55, 195, 255),
		AccentColor = Color3.fromRGB(255, 130, 30),
		Skills = {
			Basic = {
				Name = "Kunai Taijutsu",
				Description = "คอมโบฟันคุไนเทพอัสนีประชิด 4 จังหวะ ปิดท้ายด้วยฝ่ามือกระสุนวงจักร",
				MaxCharges = 4,
				RechargeTime = 0.25,
				Range = 17,
				HitRadius = 4.6,
				Knockback = 35,
				UpKnockback = 18,
			},
			Punch = {
				Name = "Rasengan Rush",
				Description = "พุ่งอัดกระสุนวงจักรวงฮิตบ็อกซ์กว้าง ยกศัตรูลอยสูงตกขอบแมปง่าย",
				Cooldown = 3.6,
				MaxChargeTime = 1.05,
				MinSpeed = 72,
				MaxSpeed = 122,
				DashTime = 0.33,
				Knockback = 98,
				UpKnockback = 45,
				HitboxRadius = 8.0,
			},
			Slam = {
				Name = "Shadow Clone Vault Slam",
				Description = "เรียกร่างแยกดีดตัวพุ่งไกลและทุบกระแทกพื้นรัศมีกว้าง",
				Cooldown = 5.0,
				LaunchUp = 68,
				LaunchForward = 70,
				SlamRadius = 19,
				Knockback = 60,
				UpKnockback = 48,
			},
			Guard = {
				Name = "Kurama Chakra Guard",
				Description = "ห่อหุ้มจักระเก้าหาง ลดแรงกระแทก 75% และเปิด Kurama Mode Empowered",
				Cooldown = 6.0,
				Duration = 1.8,
				KnockbackReduction = 0.75,
				EmpowerThreshold = 30,
				EmpowerDuration = 6.5,
				EmpowerName = "Kurama Mode Empowered",
			},
			Ultimate = {
				Name = "Rasenshuriken Meteor",
				Description = "กระโดดปล่อยดาวกระจายวงจักรลงอารีนา ดีดศัตรูขึ้นฟ้าและกระเด็นไกล",
				AirDuration = 2.6,
				Radius = 26,
				Knockback = 138,
				UpKnockback = 70,
			},
		},
	},
} :: { [Types.CharacterId]: Types.CharacterDefinition }

function CharacterConfig.Get(characterId: string): Types.CharacterDefinition
	local def = (CharacterConfig.Characters :: any)[characterId]
	if def then
		return def
	end
	return CharacterConfig.Characters.Luffy
end

function CharacterConfig.IsValid(characterId: string): boolean
	return (CharacterConfig.Characters :: any)[characterId] ~= nil
end

return CharacterConfig
