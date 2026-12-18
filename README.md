# Anime Doom Sumo (Roblox)

โปรเจกต์เกม **Roblox Arena Knockout** ที่ผสานกลไกการเคลื่อนไหวระดับโปรของโหมด **Doom Sumo** (จาก Overwatch Custom Game) เข้ากับ **อาวุธและชุดสกิลตัวละครอนิเมะ 35 ตัว จาก 8 แฟรนไชส์** (One Piece, Dragon Ball, Naruto, Jujutsu Kaisen, Demon Slayer, Hunter x Hunter, Bleach, Attack on Titan) โดยสวมใส่อุปกรณ์และออร่าบน Avatar ของผู้เล่นเองโดยตรง (รองรับทั้ง **R15** และ **R6** ไม่เปลี่ยน Morph)

> เอกสารออกแบบเกมฉบับเต็ม: [docs/GDD.md](docs/GDD.md) | รายการโมเดล 3D: [assets_fbx/MODEL_MANIFEST.md](assets_fbx/MODEL_MANIFEST.md)

---

## Key Features

- **Doom Sumo Movement & Physics** (`Gravity = 150`)
  - **Air Steering**: บังคับทิศทางและหมุนกล้องประคองตัวกลางอากาศ
  - **Jump-Cancel**: กด `Space` ระหว่างพุ่ง Punch Dash เพื่อยกเลิกการล็อกทิศ เพิ่มความเร็วแนวราบ และเปิดหน้าต่าง Bounce
  - **Slope Bounce**: พุ่งหรือกระโดดเข้าใส่หินลาดเอียงในช่วง Bounce Window เพื่อดีดตัวขึ้นฟ้าสูง
  - **6 Cliff Stall Spots**: จุดเกาะ/ไถลประคองตัวตามขอบผา 6 จุดประจำแมป (**Low Stall**, **Mid Stall**, **Tall Stall**, **Sunset**, **4th Line**, **Spine Stall**) พร้อมระบบ **Stall Hop** และโบนัส Coins เมื่อยื้อขอบสำเร็จ
- **Combat & Knockback Scaling**
  - ระบบแรงกระเด็นแบบ Smash/Sumo (`Constants.ComputeKnockbackMult`) ยิ่ง HP เหลือน้อย ยิ่งกระเด็นไกล
  - ชุดสกิลครบ 5 ช่อง: Basic Attack (`M1` Combo), Charged Punch Dash (`Q / M2`), Recovery Slam (`E`), Guard & Empowered State (`F`), และ Ultimate (`R`)
- **35 Playable Anime Fighters & Shop Progression**
  - ตัวละครอนิเมะให้ปลดล็อกและสลับเล่นครบ **35 ตัว** จาก **8 แฟรนไชส์** (One Piece, Dragon Ball, Naruto, Jujutsu Kaisen, Demon Slayer, Hunter x Hunter, Bleach, Attack on Titan) พร้อมโมเดลอาวุธติด Avatar (`WeaponService.luau`) และ VFX เฉพาะตัว
  - ร้านค้าในเกม (`ShopUI.luau` / `ShopService.luau`) รองรับการปลดล็อกด้วย Coins และ Robux GamePass พร้อมบันทึกข้อมูลด้วย DataStore (`PlayerDataService.luau`)
- **Title Menu & Audio System**
  - หน้าเมนูเริ่มต้น (`TitleMenuUI.luau`) และระบบเสียงประกอบ/เอฟเฟกต์ (`SoundController.luau`)
- **3D Skill Models & Blender Sculpt Pipeline**
  - สร้างโมเดลสกิล 3D แบบ Procedural (`SkillModelBuilder.luau`) พร้อมตัวเชื่อมอัปเกรดเป็น MeshPart (`MeshAssetRegistry.luau`)
  - ไฟล์โมเดล 3D `.fbx` ที่ปั้นด้วย Blender รวม **30 ไฟล์** (อาวุธ 16 + สกิล 14) ใน `assets_fbx/` ([assets_fbx/MODEL_MANIFEST.md](assets_fbx/MODEL_MANIFEST.md)) และสคริปต์ Python สำหรับปั้นโมเดลใน `tools/`
- **Solo Practice & Multiplayer Round Loop**
  - เข้าเล่นคนเดียวได้ทันทีด้วย **Solo Practice Mode** พร้อม **Training Dummies** (`DummyService.luau`)
  - เมื่อมีผู้เล่นตั้งแต่ 2 คนขึ้นไป ระบบจะสลับเข้าสู่ลูปการแข่งขัน Sumo Round เต็มรูปแบบ (`RoundService.luau`)
- **Procedural Arena & 3D Tournament Kit**
  - สนามประลองโคลอสเซียมลอยฟ้าสร้างด้วยโค้ด (`ArenaBuilder.luau`) พร้อมโมเดล 3D จาก Blender (`assets/blender/`)

---

## Tech Stack

- **Language**: Luau (`--!strict` type checking)
- **Sync / Build Tool**: Rojo (`default.project.json`)
- **Engine**: Roblox Studio
- **3D Assets & Pipeline**: Blender (`.blend` / `.fbx`) + Python (Blender scripting)
- **Architecture**: Client-Server Authoritative Architecture (`src/shared`, `src/server`, `src/client`)

---

## Controls

| Action | Keybind (PC) | รายละเอียด |
| :--- | :--- | :--- |
| **Basic Attack** | `M1` | โจมตีต่อเนื่อง / ยิงระยะกลาง-ไกล (เก็บชาร์จได้) |
| **Punch (Dash)** | กดค้าง `Q` หรือ `M2` แล้วปล่อย | ชาร์จพลังแล้วพุ่งกระแทกผลักคู่ต่อสู้ |
| **Jump-Cancel** | `Space` (ระหว่างพุ่ง Punch) | ยกเลิกพุ่งเพื่อลอยข้ามขอบหรือเปิด Bounce Window |
| **Slam (Recovery)** | `E` | ดีดตัวขึ้นฟ้า/พุ่งกลับขึ้นเวทีและทุบกระแทกรอบตัว |
| **Guard** | `F` | ตั้งการ์ดลดแรงกระแทกและชาร์จสถานะ Empowered |
| **Ultimate** | `R` (เมื่อเกจครบ 100%) | ลอยตัวเล็งพื้นที่บนแมปแล้วปล่อยท่าไม้ตายกระแทกวงกว้าง |
| **Shop** | `B` หรือปุ่ม `[B] Shop` | เปิดร้านค้าปลดล็อกและสลับอาวุธตัวละคร |

---

## Project Structure

```text
DoomSumo/
├── default.project.json               # Rojo project configuration (Gravity, Lighting, StarterPlayer)
├── DoomSumo.rbxl                      # Main Roblox Studio place file
├── README.md
├── docs/
│   └── GDD.md                         # Game Design Document (ฉบับสมบูรณ์)
├── assets/
│   └── blender/
│       ├── DoomSumo_TournamentKit.blend
│       └── DoomSumo_TournamentKit.fbx
├── assets_fbx/
│   ├── AnimeDoomSumo_AllModels.blend
│   ├── MODEL_MANIFEST.md              # รายการโมเดล 3D และวิธี Import เข้า Studio
│   ├── weapons/                       # 16 sculpted weapon .fbx files
│   └── skills/                        # 14 sculpted skill .fbx files
├── tools/                             # Blender Python sculpt scripts
│   ├── blender_sculpt_lib.py
│   ├── blender_sculpt_weapons.py
│   ├── blender_sculpt_skills.py
│   ├── blender_sculpt_skills_p1.py
│   └── blender_sculpt_skills_p2.py
└── src/
    ├── shared/                        # ReplicatedStorage.Shared
    │   ├── Types.luau
    │   ├── Constants.luau
    │   ├── CharacterConfig.luau
    │   ├── MeshAssetRegistry.luau
    │   └── Remotes.luau
    ├── server/                        # ServerScriptService.Server
    │   ├── ArenaBuilder.luau
    │   ├── PlayerDataService.luau
    │   ├── WeaponService.luau
    │   ├── DummyService.luau
    │   ├── CombatService.luau
    │   ├── ShopService.luau
    │   ├── RoundService.luau
    │   └── Main.server.luau
    └── client/                        # StarterPlayerScripts.Client
        ├── AnimationController.luau
        ├── CameraController.luau
        ├── MovementController.luau
        ├── SkillController.luau
        ├── SkillModelBuilder.luau
        ├── SoundController.luau
        ├── TitleMenuUI.luau
        ├── VFXController.luau
        ├── HUDController.luau
        ├── ShopUI.luau
        └── Main.client.luau
```

---

## Getting Started

### Option A: Open directly in Roblox Studio
1. เปิดไฟล์ `DoomSumo.rbxl` ด้วย **Roblox Studio**
2. กด **Play (F5)** เพื่อเข้าทดสอบใน **Solo Practice Mode** ทันที
3. **ทดสอบระบบร้านค้าใน Studio**: กด `B` (หรือปุ่ม `[B] Shop`) เพื่อทดลองปลดล็อกและสลับเล่นตัวละครทั้ง 35 ตัว (ใช้ปุ่ม Studio เฉพาะตอนรันใน Roblox Studio)
4. **ทดสอบ Multiplayer Round**: ไปที่แท็บ **Test -> Clients and Servers** เลือก `2 Players` แล้วกด **Start**

### Option B: Live Sync with Rojo
1. เปิด Terminal ในโฟลเดอร์โปรเจกต์แล้วรัน:
   ```powershell
   rojo serve
   ```
2. เปิดปลั๊กอิน **Rojo** ใน Roblox Studio แล้วกด **Connect** เพื่อซิงก์ไฟล์จาก `src/` แบบเรียลไทม์

### Publishing Notes
- ตั้งค่า GamePass ID สำหรับตัวละครที่ต้องการขายใน [src/shared/CharacterConfig.luau](src/shared/CharacterConfig.luau) (`GamePassId`)
- เปิด **Game Settings -> Security -> Enable Studio Access to API Services** หากต้องการทดสอบการบันทึกข้อมูล DataStore ใน Studio
