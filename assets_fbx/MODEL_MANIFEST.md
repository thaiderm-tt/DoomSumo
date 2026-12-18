# Anime Doom Sumo — Blender 5.3.1 Sculpted 3D Asset Manifest

All **26 custom 3D Anime Weapons & Skill Models** were sculpted live in Blender 5.3.1, arranged in a 3-Row Showcase Gallery (`AnimeDoomSumo_AllModels.blend`), kept strictly below Roblox's 10,000-triangle `MeshPart` limit, and exported cleanly as individual `.fbx` files.

## Row 1: Sculpted Anime Weapons (`assets_fbx/weapons/`)
| # | File | Triangles | Used By |
|---|------|----------:|---------|
| 1 | `Weapon_HakiFistGauntlet.fbx` | 2,020 | Luffy, Yuji, Gon, Sukuna |
| 2 | `Weapon_CrystalTitanFist.fbx` | 516 | Eren Yeager |
| 3 | `Weapon_Katana_Enma.fbx` | 1,704 | Zoro, Law, Sasuke |
| 4 | `Weapon_Nichirin_Sun.fbx` | 1,400 | Tanjiro, Rengoku |
| 5 | `Weapon_Nichirin_Thunder.fbx` | 1,284 | Zenitsu |
| 6 | `Weapon_Zangetsu_Greatblade.fbx` | 544 | Ichigo |
| 7 | `Weapon_Kenpachi_Cleaver.fbx` | 1,208 | Kenpachi |
| 8 | `Weapon_Madara_Gunbai.fbx` | 3,064 | Madara |
| 9 | `Weapon_Toji_InvertedSpear.fbx` | 830 | Toji |
| 10 | `Weapon_ODM_GearSet.fbx` | 912 | Levi, Mikasa |
| 11 | `Weapon_Naruto_Kunai.fbx` | 1,630 | Naruto, Kakashi |
| 12 | `Weapon_Killua_YoYo.fbx` | 1,424 | Killua |

## Row 2 & 3: Sculpted Anime Skill Models (`assets_fbx/skills/`)
| # | File | Triangles | Iconic Move / Fighter |
|---|------|----------:|-----------------------|
| 13 | `Skill_KirinDragon.fbx` | 1,776 | Sasuke — *Kirin* |
| 14 | `Skill_SunFlameDragon.fbx` | 1,776 | Tanjiro — *Dragon Sun Halo* / Goku — *Dragon Fist* |
| 15 | `Skill_BajrangFist.fbx` | 2,532 | Luffy — *Gear 5 Bajrang Gun* |
| 16 | `Skill_MalevolentShrine.fbx` | 1,556 | Sukuna — *Malevolent Shrine* |
| 17 | `Skill_KuramaFox.fbx` | 1,676 | Naruto — *Kurama Nine-Tails* |
| 18 | `Skill_SusanooAvatar.fbx` | 1,326 | Sasuke / Madara — *Susanoo* |
| 19 | `Skill_GuanyinBodhisattva.fbx` | 4,108 | Netero — *100-Type Guanyin Bodhisattva* |
| 20 | `Skill_Rasenshuriken.fbx` | 1,724 | Naruto — *Wind Style: Rasenshuriken* |
| 21 | `Skill_ColossalTitan.fbx` | 2,876 | Eren — *Colossal Transformation* |
| 22 | `Skill_Kurohitsugi.fbx` | 520 | Aizen — *Hado #90: Kurohitsugi* |
| 23 | `Skill_HakuteikenWings.fbx` | 1,196 | Byakuya — *Senbonzakura Hakuteiken* |
| 24 | `Skill_AshuraAvatar.fbx` | 1,672 | Zoro — *Nine-Sword Style: Ashura* |
| 25 | `Skill_AkazaCompass.fbx` | 476 | Akaza — *Destructive Death: Compass Needle* |
| 26 | `Skill_TengaiMeteor.fbx` | 2,148 | Madara — *Tengai Shinsei* |

## Importing into Roblox Studio (Optional MeshPart Upgrade)
The game already renders full procedural 3D models by default. To upgrade any weapon or skill to its high-detail sculpted Blender `.fbx` mesh:
1. In **Roblox Studio**, open **View → Asset Manager** (make sure your place is saved/published to Roblox).
2. Click **Bulk Import**, select all `.fbx` files inside `e:\RobloxGame\DoomSumo\assets_fbx\weapons\` and `e:\RobloxGame\DoomSumo\assets_fbx\skills\`.
3. Copy each imported Mesh's `rbxassetid://...` ID into `src/shared/MeshAssetRegistry.luau` (`MeshId = "rbxassetid://..."`) and rebuild with Rojo — `WeaponService` & `SkillModelBuilder` automatically switch to the sculpted `MeshPart`!
