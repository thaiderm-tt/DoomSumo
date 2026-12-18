# Game Design Document (GDD): Anime Doom Sumo

เอกสารออกแบบเกมฉบับสมบูรณ์สำหรับ **Anime Doom Sumo** บนแพลตฟอร์ม Roblox — เกมแนว Arena Knockout ที่ผสมผสานกติกาและเทคนิคเคลื่อนไหวระดับตำนานของโหมด **Doom Sumo** (จาก Overwatch Custom Game) เข้ากับ **อาวุธและสกิลของตัวละครอนิเมะ** บน Avatar ของผู้เล่นเอง

---

## 1. Core Concept & 10-Second Hook

- **Core Fantasy**: ใช้ Avatar Roblox ของตัวคุณเอง สวมใส่อาวุธประจำตัวของฮีโร่อนิเมะระดับตำนาน (**Luffy**, **Goku**, **Naruto**) แล้วเข้าปะทะบนลานซูโม่ลอยฟ้า ผลักคู่ต่อสู้ตกเหวให้เหลือรอดเป็นคนสุดท้าย พร้อมโชว์เทคนิค **Jump-Cancel**, **Bounce** และ **Cliff Stall** ระดับโปรเพื่อโกงความตาย
- **10-Second Hook**:
  - ผู้เล่นเกิดบนลานประลองทันทีโดยไม่มีกำแพง Tutorial ขวางหน้า
  - หากเล่นคนเดียว (Solo) หรือช่วงรอรอบ ระบบจะเข้าสู่ **Solo Practice Mode** พร้อม **Sumo Training Dummies** 3 ตัวให้ซ้อมผลักตกขอบรับ Coins ได้ทันที
  - แถบคำใบ้ปุ่มกดแบบ 1 บรรทัดด้านล่างช่วยให้ผู้เล่นกดสกิลแรกได้ภายใน 3 วินาทีแรก

---

## 2. Camera & Controls (Third-Person Shift-Lock + First-Person Zoom)

- **มุมกล้องหลัก**: Third-Person แบบเกมอนิเมะ Roblox รองรับ **Shift-Lock** (`Shift` / `Ctrl`) เพื่อให้เล็งทิศทางการพุ่งและหมุนมุมกล้องกลางอากาศได้แม่นยำ และสามารถหมุนลูกกลิ้งเมาส์ซูมเข้าเป็น **First-Person** (`CameraMinZoomDistance = 0.5`) ได้ตลอดเวลาสำหรับสาย Overwatch Doom Sumo
- **ระบบควบคุม (PC / Gamepad / Mobile)**:

| ช่องสกิล | PC Key | Gamepad | บทบาทในเกม (เทียบเท่า Doomfist) |
| :--- | :--- | :--- | :--- |
| **Basic Attack** | `M1` | `R2` | เทียบเท่า **Hand Cannon** (เก็บได้ 4 นัด รีชาร์จอัตโนมัติ) |
| **Punch (Dash)** | กดค้าง `Q` หรือ `M2` แล้วปล่อย | `L2` | เทียบเท่า **Rocket Punch** (ชาร์จเพิ่มระยะและความแรงผลัก) |
| **Jump-Cancel** | กด `Space` ระหว่างพุ่ง Punch | `A / Cross` | ยกเลิกพุ่งเพื่อพุ่งลอยข้ามขอบหรือเปิดหน้าต่าง **Bounce** |
| **Slam (Recovery)** | `E` | `L1` | เทียบเท่า **Seismic Slam** (ดีดตัวขึ้นฟ้า/พุ่งกลับจากขอบเหว) |
| **Guard** | `F` | `R1` | เทียบเท่า **Power Block** (ลดแรงกระแทก 75%+ และชาร์จ Empowered) |
| **Ultimate** | `R` (เมื่อเกจครบ 100%) | `Y / Triangle` | เทียบเท่า **Meteor Strike** (ลอยเหนือแมป เล็งวงกลมแล้วทุ่มกระแทก) |
| **Shop** | `B` หรือปุ่มบนจอ | `D-Pad Up` | เปิดร้านค้าซื้อและเปลี่ยนอาวุธตัวละครอนิเมะ |

---

## 3. Doom Sumo Movement & Physics Spec

ระบบฟิสิกส์ถูกปรับแต่งใน `Constants.luau` (`Gravity = 150`) และ `MovementController.luau` เพื่อถอดแบบความรู้สึกของ Doom Sumo:

1. **Air Steering (`AIR_ACCEL = 85`, `MAX_AIR_SPEED = 52`)**: ผู้เล่นสามารถบังคับทิศทางและหมุนกล้องคอยประคองตัวกลางอากาศไม่ให้ไถลหลุดขอบเหว
2. **Jump-Cancel (`Space` ระหว่าง Punch Dash)**:
   - หยุดสถานะล็อกทิศทางของ Dash ทันที
   - คูณความเร็วแนวราบ `1.15x` + ดีดขึ้นแนวดิ่ง `32 studs/s`
   - เปิด **Bounce Window (`0.45s`)** สำหรับเทคนิคกระเด้งหิน
3. **Slope Bounce (`Diag / Bounce`)**:
   - เมื่อพุ่ง Dash หรืออยู่ใน Bounce Window แล้วสัมผัสหินลาดเอียง (`IsBounceRamp = true` หรือความชัน Normal `0.22..0.85`) ด้วยความเร็วแนวราบ `>= 30`
   - ระบบจะดีดตัวผู้เล่นขึ้นฟ้าสูง (`48..88 studs/s`) พร้อมส่ง Event ให้เซิร์ฟเวอร์แสดง VFX วงแหวนลม
4. **Cliff Stalling (`Low / Mid / Tall / Sunset / 4th Line / Spine Stall`)**:
   - เมื่อกำลังร่วงกลางอากาศ (`vel.Y < 2`) และชิดกับพื้นผิวหน้าผาที่มีแท็ก `IsStallSurface = true`
   - ความเร็วในการตกจะถูกจำกัดไว้ที่ `-6.5 studs/s` เพื่อให้เกาะ/ไถลประคองตัวตามขอบผาได้
   - กด `Space` เพื่อ **Stall Hop** (คูลดาวน์ `0.9s`) กระโดดยื้อตำแหน่งหรือต่อคอมโบ Slam กลับขึ้นเวที
   - ยื้อเกาะขอบสำเร็จทุกๆ `2.5 วินาที` จะได้รับโบนัส **`+15 Coins`**

---

## 4. Arena Map Blueprint & 6 Iconic Stall Spots

อารีนาลอยฟ้า (`ArenaBuilder.luau`) ตั้งอยู่ที่ `Vector3.new(0, 100, 0)` รัศมีเวทีหลัก `58 studs` มีความสูง Kill Plane ที่ `Y < 10`:

- **Main Sumo Ring**: พื้นหินทรายประดับขอบเชือก `Tawara` สีทอง-แดงเรืองแสง และเส้นเริ่มต้น `Shikiri-sen`
- **4 Inner Bounce Rocks**: หินลาดเอียง 2 ด้านทั้ง 4 มุมทแยง ใช้ซ้อมและเล่นเทคนิค Bounce ข้ามหัวศัตรูหรือดีดตัวกลับเข้ากลางวง
- **6 จุด Stall ประจำแมป** (พร้อมป้ายชื่อ Billboard และแถบแสงบอกตำแหน่ง):
  1. **`Low Stall`** (หน้าผาตะวันตกเฉียงเหนือ, ระดับลึก): จุดเกาะกู้ชีวิตระยะต่ำสุดก่อนตกเหว
  2. **`Mid Stall`** (หน้าผาตะวันออก, ระดับกลาง): ชะง่อนหินมุม 44° สำหรับเกาะพักและดีดตัวกลับ
  3. **`Tall Stall`** (หน้าผาเหนือ, แท่งหินสูงชัน 60°): เสาผาสูงเลยขอบเวที ใช้เล่น Vertical Wall Stall และเซ็ตมุม Diagonal Bounce
  4. **`Sunset`** (หน้าผาตะวันตกฝั่งแสงอาทิตย์ตก): ระเบียงหิน 2 ชั้นมุมกว้าง เหมาะกับการไถลเลี้ยงตัว (Surf Stall)
  5. **`4th Line`** (หน้าผาตะวันออกเฉียงใต้): ขอบหน้าผา 4 ชั้นลดหลั่น ใช้ต่อสเต็ปเกาะไล่ระดับ
  6. **`Spine Stall`** (หน้าผาใต้): สันกระดูกหินแคบที่ยื่นออกไปนอกเกาะ สำหรับสายโปรทรงตัวบนสันหิน

---

## 5. Character Roster (Weapon-Only Avatar Gear)

**กฎสำคัญด้านภาพลักษณ์**: ไม่เปลี่ยนร่างผู้เล่นเป็น Morph — ใช้ Avatar ของผู้เล่นเองและสวมใส่อาวุธ/ออร่าประจำตัวละครเท่านั้น (`WeaponService.luau` รองรับทั้ง R15 และ R6 โดยชิ้นส่วนทั้งหมด `Massless = true` และ `CanCollide = false`)

### 5.1 Monkey D. Luffy — *Starter ฟรี (`0 Coins`)*
- **อาวุธบน Avatar**: `Armament Haki Fists` — สนับมือฮาคิเกราะสีดำโลหะ + วงแหวนฮาคิสีแดงเรืองแสงรอบข้อมือทั้งสองข้าง
- **ชุดสกิล**:
  - `M1` **Gomu Gomu Pistol**: ยืดหมัดฮาคิผลักศัตรูระยะกลาง (4 ชาร์จ)
  - `Q/M2` **Kong Gun**: ชาร์จหมัดกระแทกหนัก แรงผลักแนวราบสูงมาก
  - `E` **Gomu Rocket Slam**: ดีดตัวพุ่งขึ้นแล้วทุบพื้นรอบตัว
  - `F` **Busoshoku Guard**: ตั้งการ์ดฮาคิเกราะ ลดแรงกระแทก 75% สะสมพลัง **Gear 2 Empowered**
  - `R` **Bajrang Gun Drop**: ลอยตัวเล็งแล้วปล่อยหมัดยักษ์สีดำแดงกระแทกวงกว้าง

### 5.2 Son Goku — *ปลดล็อก `1,500 Coins` หรือ Robux GamePass*
- **อาวุธบน Avatar**: `Power Pole (Nyoibo)` — กระบองสีแดงคาดปลอกทองพาดกลางหลัง + วงแหวนพลัง Ki สีทองที่มือทั้งสองข้าง
- **ชุดสกิล**:
  - `M1` **Ki Blast Volley**: ยิงลูกพลัง Ki ระยะไกล สกัดศัตรูกลางอากาศ
  - `Q/M2` **Dragon Fist Thrust**: พุ่งแทงกระบองความเร็วสูง เหมาะกับการ Bounce ข้ามสนาม
  - `E` **Power Pole Vault Slam**: ค้ำกระบองดีดตัวสูงที่สุดในเกม (`LaunchUp = 72`) ช่วยกู้ตัวจาก `Low Stall`
  - `F` **Ki Barrier**: ม่านพลังลดแรงกระแทก 78% ปลดล็อก **Super Saiyan Empowered**
  - `R` **Spirit Bomb Drop**: ทุ่มบอลเก็งกิรัศมีระเบิดกว้างที่สุด (`Radius = 27`)

### 5.3 Naruto Uzumaki — *ปลดล็อก `2,500 Coins` หรือ Robux GamePass*
- **อาวุธบน Avatar**: `Hiraishin Kunai & Rasengan` — คุไนสามแฉกในมือขวา + ลูกบอลกระสุนวงจักรสีฟ้าหมุนวนในมือซ้าย
- **ชุดสกิล**:
  - `M1` **Hiraishin Kunai**: ปาคุไนระยะไกลที่สุด (`Range = 42`) พร้อมแรงดีดงัดขึ้น
  - `Q/M2` **Rasengan Rush**: พุ่งอัดกระสุนวงจักรฮิตบ็อกซ์กว้าง ยกศัตรูลอยสูงตกขอบแมปง่าย
  - `E` **Shadow Clone Vault Slam**: ร่างแยกดีดตัวพุ่งไกลและทุบพื้นรัศมีกว้าง (`SlamRadius = 19`)
  - `F` **Kurama Chakra Guard**: จักระเก้าหางลดแรงกระแทก 75% เปิด **Kurama Mode Empowered**
  - `R` **Rasenshuriken Meteor**: ดาวกระจายวงจักรหมุนวน ดีดศัตรูขึ้นฟ้าสูงที่สุด (`UpKnockback = 70`)

---

## 6. Economy, Monetization & Payout Strategy

- **แหล่งรายได้หลัก (Dual Unlock Model)**:
  - สายฟรี (F2P) เล่น **Luffy** ได้ฟรีทันที และเก็บ Coins เพื่อปลดล็อก **Goku (1,500)** และ **Naruto (2,500)**:
    - ผลักผู้เล่นตกเหว (Ring-Out): `+75 Coins`
    - ชนะรอบ (Last Fighter Standing): `+200 Coins`
    - จบรอบ (Participation): `+30 Coins`
    - เกาะขอบ Stall เอาชีวิตรอด (ทุก 2.5 วิ): `+15 Coins`
    - ผลัก Dummy ในโหมด Practice: `+25 Coins`
  - สายเติม (Robux) สามารถกดปลดล็อกลัดผ่าน **Robux GamePass** ได้ทันทีจากหน้า Shop (`CharacterConfig.luau -> GamePassId`)
- **การวางแผนรายได้ (Roblox Creator Economics)**:
  - เมื่อผู้เล่นใช้จ่าย ~100 Robux (~$1) ผู้พัฒนาจะได้รายได้สุทธิราว **~$0.27** ผ่านระบบ DevEx
  - แนะนำพิจารณาเปรียบเทียบ **Traditional DevEx** กับ **Roblox Wallet** ตามความต้องการกระแสเงินสด (Cash-flow) เทียบกับความยืดหยุ่นในการหมุน Robux ยิงโฆษณา

---

## 7. Roblox Launch, Pre-Roll Ads & Growth Checklist

โครงสร้างโค้ดได้วางระบบรองรับมาตรฐานการเปิดตัวเกม Roblox ยุคใหม่ไว้เรียบร้อยแล้ว:

1. **Pre-Roll Video Ads Safety (`PlayerDataService.luau`)**:
   - ใช้การตรวจสอบ `Player.Presence == Connected` ก่อนนับผู้เล่นเข้าระบบพร้อมรบ/เริ่มรอบ เพื่อไม่ให้ผู้เล่นที่กำลังดูโฆษณา Pre-Roll พลาดรอบการแข่งขัน
   - ควรทดสอบด้วยตัวเลือก **Show Preroll Ad** ใน Roblox Studio ก่อน Publish จริง
2. **Creator Hub Analytics Funnels (`AnalyticsService`)**:
   - ส่ง Funnel 6 ขั้นแบบละเอียด: `1. Joined` -> `2. FirstSkillUsed` -> `3. FirstBounceOrStall` -> `4. FirstRingOut` -> `5. OpenedShop` -> `6. UnlockedCharacter`
   - ควรเปิดเช็ก Breakdown แยกตามแพลตฟอร์ม (**PC / Mobile / Console**) เพื่อดูจุด Drop-off ของแต่ละอุปกรณ์
3. **Thumbnail Optimization & A/B Testing**:
   - ออกแบบ Thumbnail ให้อ่านรู้เรื่องใน **0.5 วินาที**: ใช้รูปทรงใหญ่ชัดเจน 2–3 ชิ้น (เช่น Avatar ถือ Rasengan/Power Pole ปะทะกันขอบเหว), ข้อความไม่เกิน 3 คำ (เช่น `PUSH THEM OFF!`), และใช้ Screenshot จริงในเกมเป็น Reference
   - ทดสอบ A/B Test ด้วยงบโฆษณาเท่ากัน และรอดูผลหลังผ่านชั่วโมงที่ 2 ("Early numbers lie")
4. **การออกจาก 16+ Trial Phase & RFY Signals**:
   - เกมใหม่จะเริ่มต้นที่กลุ่มอายุ 16+ จนกว่าจะมีผู้เล่นจริงที่มีส่วนร่วมสูงราว **~250 คน** และผ่าน Safety Review (ระบบประเมินรายชั่วโมง)
   - การออกแบบรอบสั้น (`150s`), มีระบบ **Solo Practice** ทันที และเล่นกับเพื่อนสนุก จะช่วยดันสัญญาณ **Recommended for You (RFY)** ด้าน Qualified Play Sessions, Play Days และ Social Play ("Better Together")

---

## 8. Roadmap การเพิ่มตัวละครในอนาคต

สถาปัตยกรรมถูกออกแบบแบบ Data-Driven เพื่อเพิ่มตัวละครใหม่ได้ใน 3 ขั้นตอน:
1. เพิ่มข้อมูลสกิล ราคา และสีประจำตัวใน `src/shared/CharacterConfig.luau`
2. เพิ่มฟังก์ชันประกอบอาวุธใน `src/server/WeaponService.luau` (เช่น ผ้าปิดตา/บอลออร่าของ Gojo, ดาบ Zangetsu ของ Ichigo)
3. เพิ่มเอฟเฟกต์สีและทรงพลังใน `src/client/VFXController.luau`
