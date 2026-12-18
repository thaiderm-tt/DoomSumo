"""
Anime Doom Sumo - 7 Hero Anime Skill Sculptures (Row 2 Showcase + FBX Export)
Kirin Dragon, SunFlame Dragon, Bajrang Fist, Malevolent Shrine, Kurama, Susanoo, Guanyin Bodhisattva.
"""

import math
import sys

TOOLS_DIR = r"e:\RobloxGame\DoomSumo\tools"
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import blender_sculpt_lib as lib


def _x_pos(idx: int, total: int = 7, spacing: float = 7.6) -> float:
    return (idx - (total - 1) * 0.5) * spacing


def _build_eastern_dragon(prefix: str, body_mat, accent_mat, eye_mat, scale: float = 1.0, coil_mode: str = "Kirin"):
    parts = []
    # Sinuous 24-point 3D spline body
    n = 24
    pts = []
    rads = []
    for i in range(n):
        t = i / (n - 1)
        if coil_mode == "Kirin":
            # Dramatic S-wave descending from sky
            x = math.sin(t * math.pi * 2.5) * 1.1 * scale
            y = t * 5.2 * scale
            z = (1.0 - t) * 3.8 * scale + math.cos(t * math.pi * 2.2) * 0.65 * scale + 0.8 * scale
        else:
            # Coiled ascending solar dragon spiral
            ang = t * math.pi * 2.4
            rad = (1.4 - t * 0.55) * scale
            x = math.cos(ang) * rad
            y = math.sin(ang) * rad
            z = (0.4 + (1.0 - t) * 4.4) * scale
        pts.append((x, y, z))
        rads.append((0.68 * (1.0 - t * 0.72) + (0.08 if i == 0 else 0.0)) * scale)

    parts.append(lib.add_loft_tube(f"{prefix}_Body", pts, rads, body_mat, segments=12, flatten_x=0.92, flatten_y=1.08))

    # Jagged dorsal fin ridges along spline
    for i in range(1, n - 2, 1):
        p = pts[i]
        t = i / (n - 1)
        fh = (0.75 * (1.0 - t * 0.55)) * scale
        parts.append(
            lib.add_tapered_cyl(
                f"{prefix}_Fin_{i}",
                0.16 * scale,
                0.015 * scale,
                fh,
                (p[0], p[1], p[2] + rads[i] * 0.95),
                accent_mat,
                segments=4,
                rotation=(math.radians(32), 0, 0),
                smooth=False,
            )
        )

    # Tail flare tuft
    tail_p = pts[-1]
    for k in range(3):
        parts.append(
            lib.add_tapered_cyl(
                f"{prefix}_TailFlare_{k}",
                0.22 * scale,
                0.01 * scale,
                1.05 * scale,
                (tail_p[0] + (k - 1) * 0.18 * scale, tail_p[1] + 0.35 * scale, tail_p[2]),
                accent_mat,
                segments=5,
                rotation=(math.radians(-68), (k - 1) * math.radians(24), 0),
                smooth=False,
            )
        )

    # Fierce Sculpted Dragon Head anchored at pts[0]
    hp = pts[0]
    hx, hy, hz = hp[0], hp[1] - 0.35 * scale, hp[2] + 0.15 * scale
    # Upper cranium + elongated snout
    parts.append(lib.add_sphere_sculpt(f"{prefix}_Skull", 0.72 * scale, (0.95, 1.35, 0.82), (hx, hy, hz), body_mat, u_seg=14, v_seg=10))
    parts.append(lib.add_loft_tube(
        f"{prefix}_Snout",
        [(hx, hy - 0.35 * scale, hz), (hx, hy - 1.15 * scale, hz - 0.05 * scale), (hx, hy - 1.55 * scale, hz + 0.05 * scale)],
        [0.52 * scale, 0.40 * scale, 0.28 * scale],
        body_mat,
        segments=10,
        flatten_x=1.05,
        flatten_y=0.72,
    ))
    # Roaring lower jaw angled open
    parts.append(lib.add_loft_tube(
        f"{prefix}_LowerJaw",
        [(hx, hy - 0.15 * scale, hz - 0.22 * scale), (hx, hy - 0.95 * scale, hz - 0.62 * scale), (hx, hy - 1.40 * scale, hz - 0.76 * scale)],
        [0.42 * scale, 0.32 * scale, 0.22 * scale],
        accent_mat,
        segments=8,
        flatten_x=0.95,
        flatten_y=0.58,
    ))
    # Eyes, Fangs, Branched Antler Horns & Whiskers
    for side in (-1, 1):
        parts.append(lib.add_sphere_sculpt(f"{prefix}_Eye_{side}", 0.18 * scale, (0.85, 1.3, 0.75), (hx + side * 0.46 * scale, hy - 0.42 * scale, hz + 0.25 * scale), eye_mat, u_seg=10, v_seg=8))
        # Upper & Lower Fangs
        parts.append(lib.add_tapered_cyl(f"{prefix}_UFang_{side}", 0.065 * scale, 0.006 * scale, 0.32 * scale, (hx + side * 0.20 * scale, hy - 1.35 * scale, hz - 0.20 * scale), eye_mat, segments=6, rotation=(math.radians(170), 0, 0), smooth=False))
        parts.append(lib.add_tapered_cyl(f"{prefix}_LFang_{side}", 0.055 * scale, 0.006 * scale, 0.26 * scale, (hx + side * 0.17 * scale, hy - 1.25 * scale, hz - 0.60 * scale), eye_mat, segments=6, rotation=(math.radians(-15), 0, 0), smooth=False))
        # Swept Branched Antler Horns
        horn_pts = [
            (hx + side * 0.32 * scale, hy + 0.15 * scale, hz + 0.38 * scale),
            (hx + side * 0.72 * scale, hy + 0.85 * scale, hz + 1.05 * scale),
            (hx + side * 1.05 * scale, hy + 1.65 * scale, hz + 1.55 * scale),
        ]
        parts.append(lib.add_loft_tube(f"{prefix}_Horn_{side}", horn_pts, [0.16 * scale, 0.11 * scale, 0.03 * scale], accent_mat, segments=8))
        # Branch tine
        parts.append(lib.add_tapered_cyl(f"{prefix}_HornBranch_{side}", 0.08 * scale, 0.015 * scale, 0.62 * scale, (hx + side * 0.76 * scale, hy + 0.92 * scale, hz + 1.25 * scale), accent_mat, segments=6, rotation=(math.radians(25), side * math.radians(25), 0)))
        # Flowing Lightning / Flame Whiskers
        wpts = [
            (hx + side * 0.32 * scale, hy - 1.35 * scale, hz - 0.08 * scale),
            (hx + side * 0.95 * scale, hy - 1.10 * scale, hz + 0.20 * scale),
            (hx + side * 1.38 * scale, hy - 0.30 * scale, hz + 0.55 * scale),
        ]
        parts.append(lib.add_loft_tube(f"{prefix}_Whisker_{side}", wpts, [0.055 * scale, 0.04 * scale, 0.012 * scale], eye_mat, segments=6))

    return parts


def build_skills_p1():
    results = []
    y_row = 2.0

    # Rich anime skill materials
    m_kirin_blue = lib.make_mat("Sk_KirinBlue", (0.18, 0.78, 1.0), metallic=0.1, roughness=0.18, emission_color=(0.22, 0.82, 1.0), emission_strength=3.0)
    m_kirin_white = lib.make_mat("Sk_KirinWhite", (0.88, 0.97, 1.0), metallic=0.05, roughness=0.15, emission_color=(0.85, 0.96, 1.0), emission_strength=4.2)
    m_flame_orange = lib.make_mat("Sk_FlameOrange", (1.0, 0.36, 0.04), metallic=0.05, roughness=0.2, emission_color=(1.0, 0.40, 0.05), emission_strength=3.2)
    m_flame_gold = lib.make_mat("Sk_FlameGold", (1.0, 0.82, 0.14), metallic=0.1, roughness=0.18, emission_color=(1.0, 0.85, 0.18), emission_strength=3.8)
    m_haki_black = lib.make_mat("Sk_HakiBlack", (0.04, 0.03, 0.06), metallic=0.55, roughness=0.24)
    m_haki_red = lib.make_mat("Sk_HakiRed", (0.98, 0.08, 0.18), metallic=0.1, roughness=0.2, emission_color=(1.0, 0.08, 0.2), emission_strength=3.5)
    m_gear5_cloud = lib.make_mat("Sk_Gear5Cloud", (0.96, 0.96, 1.0), metallic=0.0, roughness=0.45, emission_color=(0.9, 0.94, 1.0), emission_strength=1.4)
    m_shrine_stone = lib.make_mat("Sk_ShrineStone", (0.14, 0.11, 0.13), metallic=0.12, roughness=0.72)
    m_shrine_crimson = lib.make_mat("Sk_ShrineCrimson", (0.72, 0.06, 0.10), metallic=0.2, roughness=0.38)
    m_bone = lib.make_mat("Sk_Bone", (0.86, 0.82, 0.74), metallic=0.05, roughness=0.42)
    m_kurama_orange = lib.make_mat("Sk_KuramaOrange", (1.0, 0.44, 0.04), metallic=0.05, roughness=0.22, emission_color=(1.0, 0.46, 0.04), emission_strength=2.8)
    m_kurama_gold = lib.make_mat("Sk_KuramaGold", (1.0, 0.78, 0.18), metallic=0.08, roughness=0.20, emission_color=(1.0, 0.78, 0.16), emission_strength=3.5)
    m_susanoo_violet = lib.make_mat("Sk_SusanooViolet", (0.58, 0.16, 1.0), metallic=0.15, roughness=0.18, emission_color=(0.62, 0.18, 1.0), emission_strength=3.0)
    m_susanoo_edge = lib.make_mat("Sk_SusanooEdge", (0.88, 0.65, 1.0), metallic=0.1, roughness=0.15, emission_color=(0.9, 0.7, 1.0), emission_strength=4.0)
    m_gold_statue = lib.make_mat("Sk_GuanyinGold", (0.98, 0.78, 0.20), metallic=0.92, roughness=0.22, emission_color=(0.95, 0.70, 0.15), emission_strength=0.65)
    m_eye_bright = lib.make_mat("Sk_EyeWhite", (1.0, 1.0, 0.96), metallic=0.0, roughness=0.1, emission_color=(1.0, 1.0, 0.95), emission_strength=4.8)

    # 1. Skill_KirinDragon (centered above pedestal)
    k_parts = _build_eastern_dragon("Kirin", m_kirin_blue, m_kirin_white, m_eye_bright, scale=1.05, coil_mode="Kirin")
    results.append(lib.finalize_and_export(k_parts, "Skill_KirinDragon", "skills", (_x_pos(0), y_row, 0.35), (0, 0, math.radians(-18)), 0.95, pedestal_radius=2.8))

    # 2. Skill_SunFlameDragon (Tanjiro Dragon Sun Halo / Goku Dragon Fist)
    sf_parts = _build_eastern_dragon("SunFlame", m_flame_orange, m_flame_gold, m_eye_bright, scale=1.05, coil_mode="Spiral")
    results.append(lib.finalize_and_export(sf_parts, "Skill_SunFlameDragon", "skills", (_x_pos(1), y_row, 0.35), (0, 0, math.radians(15)), 0.95, pedestal_radius=2.8))

    # 3. Skill_BajrangFist (Luffy Gear 5 Giant Fist + Cloud Ribbons)
    b_parts = []
    # Muscular armored forearm + 3 Haki shockwave rings
    b_parts.append(lib.add_tapered_cyl("Baj_Forearm", 0.95, 1.25, 2.4, (0, 0, 1.2), m_haki_black, segments=18))
    for ri, rz in enumerate((0.55, 1.35, 2.15)):
        b_parts.append(lib.add_torus_ring(f"Baj_Ring_{ri}", 1.22 + ri * 0.08, 0.14, (0, 0, rz), m_haki_red, major_seg=22, minor_seg=8))
    # Giant palm + wrist
    b_parts.append(lib.add_beveled_box("Baj_Palm", (2.35, 1.45, 1.95), (0, 0, 3.25), m_haki_black, bevel_width=0.26, segments=2))
    # 4 individually curled massive fingers + glowing crimson Haki knuckle crests
    for fi in range(4):
        fx = -0.82 + fi * 0.545
        fpts = [(fx, -0.25, 4.10), (fx, -0.92, 4.45), (fx, -1.08, 3.72), (fx, -0.58, 3.18)]
        b_parts.append(lib.add_loft_tube(f"Baj_Finger_{fi}", fpts, [0.30, 0.28, 0.26, 0.22], m_haki_black, segments=10))
        b_parts.append(lib.add_sphere_sculpt(f"Baj_Knuckle_{fi}", 0.25, (1.0, 1.0, 0.85), (fx, -0.95, 4.30), m_haki_red, u_seg=10, v_seg=8))
    # Massive Tucked Thumb
    tpts = [(1.22, -0.25, 2.95), (1.35, -1.05, 3.45), (0.62, -1.24, 3.62), (0.05, -1.08, 3.55)]
    b_parts.append(lib.add_loft_tube("Baj_Thumb", tpts, [0.34, 0.30, 0.27, 0.22], m_haki_black, segments=10))
    # Swirling white Gear 5 Hagoromo cloud ribbons looping around wrist
    for side in (-1, 1):
        cpts = []
        crads = []
        for i in range(13):
            a = (i / 12.0) * math.pi * 1.8 + (0 if side == 1 else math.pi)
            r = 1.65 + math.sin(i * 0.8) * 0.22
            cpts.append((math.cos(a) * r, math.sin(a) * r, 2.25 + (i / 12.0) * 1.15 * side * 0.4))
            crads.append(0.24 * math.sin((i + 1) / 13.0 * math.pi) + 0.08)
        b_parts.append(lib.add_loft_tube(f"Baj_CloudRibbon_{side}", cpts, crads, m_gear5_cloud, segments=8))
    results.append(lib.finalize_and_export(b_parts, "Skill_BajrangFist", "skills", (_x_pos(2), y_row, 0.28), (0, 0, math.radians(-10)), 1.0, pedestal_radius=2.8))

    # 4. Skill_MalevolentShrine (Sukuna Domain Shrine with Skull, Ribcage & Pagoda Roof)
    s_parts = []
    # 2-stepped dark stone shrine pedestal
    s_parts.append(lib.add_beveled_box("Shr_Base1", (5.6, 4.6, 0.45), (0, 0, 0.22), m_shrine_stone, bevel_width=0.06, smooth=False))
    s_parts.append(lib.add_beveled_box("Shr_Base2", (4.6, 3.6, 0.40), (0, 0, 0.62), m_shrine_crimson, bevel_width=0.05, smooth=False))
    # 4 shrine pillars
    for px in (-1.75, 1.75):
        for py in (-1.25, 1.25):
            s_parts.append(lib.add_tapered_cyl(f"Shr_Pillar_{px}_{py}", 0.24, 0.20, 3.2, (px, py, 2.35), m_shrine_crimson, segments=12))
    # Centerpiece giant horned demonic skull + hollow glowing eyes + jaw fangs
    s_parts.append(lib.add_sphere_sculpt("Shr_Skull", 1.15, (0.98, 0.92, 1.15), (0, -0.45, 2.55), m_bone, u_seg=16, v_seg=12))
    for side in (-1, 1):
        s_parts.append(lib.add_sphere_sculpt(f"Shr_Eye_{side}", 0.24, (1.1, 0.65, 0.72), (side * 0.46, -1.25, 2.68), m_haki_red, u_seg=10, v_seg=8))
        # Curved bull demon horns
        sh_pts = [(side * 0.68, -0.45, 3.18), (side * 1.38, -0.62, 3.72), (side * 1.62, -0.82, 4.35)]
        s_parts.append(lib.add_loft_tube(f"Shr_Horn_{side}", sh_pts, [0.24, 0.16, 0.03], m_bone, segments=8))
        # Bone ribcage arches flanking shrine sides
        for ri in range(3):
            rz = 1.65 + ri * 0.52
            rpts = [(side * 1.15, 0.35, rz), (side * 2.25, 0.05, rz + 0.15), (side * 2.55, -0.65, rz - 0.1)]
            s_parts.append(lib.add_loft_tube(f"Shr_Rib_{side}_{ri}", rpts, [0.14, 0.12, 0.04], m_bone, segments=6))
    # Teeth row
    for ti in range(-2, 3):
        s_parts.append(lib.add_tapered_cyl(f"Shr_Tooth_{ti}", 0.08, 0.02, 0.32, (ti * 0.22, -1.22, 1.75), m_bone, segments=6, rotation=(math.radians(180), 0, 0), smooth=False))
    # Upturned Curved Pagoda Roofs (Lower + Upper Eaves)
    for tier, (rw, rd, rz, h) in enumerate(((6.2, 4.4, 4.05, 0.36), (4.8, 3.3, 4.85, 0.34))):
        s_parts.append(lib.add_beveled_box(f"Shr_Roof_{tier}", (rw, rd, h), (0, 0, rz), m_shrine_stone, bevel_width=0.08, smooth=False))
        for side in (-1, 1):
            epts = [(side * rw * 0.44, 0, rz), (side * (rw * 0.58), 0, rz + 0.35), (side * (rw * 0.68), 0, rz + 0.85)]
            s_parts.append(lib.add_loft_tube(f"Shr_Eave_{tier}_{side}", epts, [0.32, 0.24, 0.06], m_shrine_crimson, segments=6, flatten_y=2.2))
    results.append(lib.finalize_and_export(s_parts, "Skill_MalevolentShrine", "skills", (_x_pos(3), y_row, 0.28), (0, 0, 0), 1.0, pedestal_radius=3.0))

    # 5. Skill_KuramaFox (Nine-Tails Chakra Avatar + 9 Fanned Curved Tails)
    ku_parts = []
    # Hunched muscular chakra torso + shoulders
    ku_parts.append(lib.add_sphere_sculpt("Kur_Torso", 1.15, (1.15, 0.95, 1.25), (0, 0.15, 1.95), m_kurama_orange, u_seg=14, v_seg=10))
    # Fierce Angular Fox Head + Snout + Tall Pointed Ears (bold forward projection)
    ku_parts.append(lib.add_sphere_sculpt("Kur_Head", 0.92, (1.05, 1.22, 0.90), (0, -0.88, 3.45), m_kurama_orange, u_seg=14, v_seg=10))
    ku_parts.append(lib.add_loft_tube("Kur_Snout", [(0, -1.25, 3.35), (0, -1.95, 3.22), (0, -2.30, 3.16)], [0.50, 0.30, 0.14], m_kurama_gold, segments=8, flatten_x=0.95, flatten_y=0.72))
    for side in (-1, 1):
        ku_parts.append(lib.add_sphere_sculpt(f"Kur_Eye_{side}", 0.18, (1.35, 0.8, 0.52), (side * 0.42, -1.52, 3.62), m_eye_bright, u_seg=10, v_seg=8))
        # Tall swept-back pointed fox ears
        epts = [(side * 0.48, -0.65, 4.00), (side * 0.86, 0.05, 4.92), (side * 1.15, 0.68, 5.72)]
        ku_parts.append(lib.add_loft_tube(f"Kur_Ear_{side}", epts, [0.34, 0.20, 0.03], m_kurama_orange, segments=7, flatten_y=0.65))
        # Massive Forelimbs planted forward
        apts = [(side * 1.05, -0.1, 2.35), (side * 1.35, -0.75, 1.45), (side * 1.18, -1.15, 0.45)]
        ku_parts.append(lib.add_loft_tube(f"Kur_Arm_{side}", apts, [0.44, 0.36, 0.34], m_kurama_orange, segments=8))
    # All 9 Distinct Flowing Fanned Chakra Tails!
    for ti in range(9):
        frac = (ti - 4) / 4.0  # -1.0 to +1.0 fan arc
        yaw = frac * math.radians(64)
        lift = (1.0 - abs(frac) * 0.45) * 1.4
        dx = math.sin(yaw)
        dy = math.cos(yaw)
        tpts = [
            (0, 0.65, 1.25),
            (dx * 1.35, 0.95 + dy * 0.85, 1.85 + lift * 0.45),
            (dx * 2.45, 1.45 + dy * 1.45, 2.85 + lift * 1.1),
            (dx * 3.10, 1.75 + dy * 1.75, 4.25 + lift * 1.35),
            (dx * 2.85, 1.35 + dy * 1.55, 5.15 + lift * 1.15),
        ]
        trads = [0.22, 0.36, 0.42, 0.26, 0.04]
        ku_parts.append(lib.add_loft_tube(f"Kur_Tail_{ti}", tpts, trads, m_kurama_gold if ti % 2 == 0 else m_kurama_orange, segments=8))
    results.append(lib.finalize_and_export(ku_parts, "Skill_KuramaFox", "skills", (_x_pos(4), y_row, 0.28), (0, 0, math.radians(-12)), 0.92, pedestal_radius=2.9))

    # 6. Skill_SusanooAvatar (Towering Armored Samurai Spirit + Horned Kabuto + Ribcage + Spectral Greatsword)
    su_parts = []
    # Lower armored samurai waist/skirt base + towering ribcage torso
    su_parts.append(lib.add_tapered_cyl("Sus_WaistArmor", 1.55, 1.15, 1.65, (0, 0, 0.90), m_susanoo_violet, segments=12))
    su_parts.append(lib.add_beveled_box("Sus_Chest", (2.25, 1.45, 2.15), (0, 0, 2.85), m_susanoo_violet, bevel_width=0.26))
    for ri in range(4):
        rz = 2.05 + ri * 0.46
        for side in (-1, 1):
            rpts = [(side * 0.25, -0.75, rz), (side * 1.24, -0.45, rz + 0.08), (side * 1.10, 0.58, rz + 0.16)]
            su_parts.append(lib.add_loft_tube(f"Sus_Rib_{side}_{ri}", rpts, [0.16, 0.14, 0.10], m_susanoo_edge, segments=7))
    # Tengu Samurai Kabuto Helmet + Glowing Eyes + Twin Crescent Horns
    su_parts.append(lib.add_sphere_sculpt("Sus_Head", 0.78, (0.95, 1.05, 1.12), (0, -0.15, 4.65), m_susanoo_violet, u_seg=14, v_seg=10))
    su_parts.append(lib.add_tapered_cyl("Sus_TenguNose", 0.11, 0.035, 0.58, (0, -1.00, 4.58), m_susanoo_violet, segments=8, rotation=(math.radians(82), 0, 0)))
    su_parts.append(lib.add_beveled_box("Sus_HelmCrest", (2.35, 0.95, 0.36), (0, -0.05, 5.20), m_susanoo_violet, bevel_width=0.06))
    for side in (-1, 1):
        su_parts.append(lib.add_sphere_sculpt(f"Sus_Eye_{side}", 0.16, (1.2, 0.7, 0.65), (side * 0.34, -0.82, 4.74), m_eye_bright, u_seg=8, v_seg=6))
        hpts = [(side * 0.45, -0.55, 5.30), (side * 1.22, -0.38, 6.02), (side * 1.54, 0.12, 6.52)]
        su_parts.append(lib.add_loft_tube(f"Sus_Horn_{side}", hpts, [0.17, 0.12, 0.03], m_susanoo_edge, segments=7))
        # Layered Samurai Pauldrons + Arms
        su_parts.append(lib.add_beveled_box(f"Sus_Pauldron_{side}", (1.10, 1.60, 0.44), (side * 1.72, 0, 3.85), m_susanoo_violet, bevel_width=0.08, rotation=(0, side * math.radians(24), 0)))
        apts = [(side * 1.62, 0, 3.60), (side * 2.12, -0.48, 2.45), (side * 1.72, -1.12, 1.85)]
        su_parts.append(lib.add_loft_tube(f"Sus_Arm_{side}", apts, [0.40, 0.32, 0.28], m_susanoo_violet, segments=8))
    # Giant Spectral Chakra Greatsword held upright in right hand
    sw_blade = lib.add_curved_blade("Sus_ChakraSword", length=4.8, width=0.58, thickness=0.14, curve_back=0.18, slices=16, mat=m_susanoo_edge, double_edge=True)
    sw_blade.location = (1.72, -1.12, 1.55)
    su_parts.append(sw_blade)
    results.append(lib.finalize_and_export(su_parts, "Skill_SusanooAvatar", "skills", (_x_pos(5), y_row, 0.28), (0, 0, math.radians(12)), 0.92, pedestal_radius=2.9))

    # 7. Skill_GuanyinBodhisattva (Netero 100-Type Golden Buddha + Lotus Pedestal + Halo + 12 Arms)
    gu_parts = []
    # Carved Lotus Petal Pedestal
    gu_parts.append(lib.add_tapered_cyl("Gua_Pedestal", 1.65, 1.35, 0.65, (0, 0, 0.35), m_gold_statue, segments=20))
    for pi in range(12):
        ang = (pi / 12.0) * 2.0 * math.pi
        gu_parts.append(lib.add_sphere_sculpt(f"Gua_Petal_{pi}", 0.42, (0.7, 1.3, 0.45), (math.cos(ang) * 1.45, math.sin(ang) * 1.45, 0.68), m_gold_statue, u_seg=10, v_seg=8, rotation=(math.radians(24), 0, ang - math.pi * 0.5)))
    # Serene Bodhisattva Torso + Head + Lotus Crown
    gu_parts.append(lib.add_tapered_cyl("Gua_Torso", 0.95, 1.25, 2.15, (0, 0, 1.75), m_gold_statue, segments=18))
    gu_parts.append(lib.add_sphere_sculpt("Gua_Head", 0.72, (0.95, 0.98, 1.15), (0, 0, 3.45), m_gold_statue, u_seg=14, v_seg=10))
    gu_parts.append(lib.add_tapered_cyl("Gua_Crown", 0.55, 0.28, 0.85, (0, 0, 4.35), m_gold_statue, segments=10))
    gu_parts.append(lib.add_sphere_sculpt("Gua_Gem", 0.16, (1, 1, 1), (0, -0.68, 3.65), m_eye_bright, u_seg=10, v_seg=8))
    # Grand Spoked Dharmachakra Halo behind head
    gu_parts.append(lib.add_torus_ring("Gua_HaloOuter", 2.35, 0.14, (0, 0.55, 3.45), m_flame_gold, major_seg=28, minor_seg=8, rotation=(math.radians(90), 0, 0)))
    for si in range(8):
        ang = (si / 8.0) * math.pi
        gu_parts.append(lib.add_tapered_cyl(f"Gua_HaloSpoke_{si}", 0.06, 0.06, 4.6, (0, 0.55, 3.45), m_gold_statue, segments=6, rotation=(0, ang, 0)))
    # 12 Radiating Articulated Golden Arms & Open Strike Palms!
    for ai in range(12):
        side = -1 if ai < 6 else 1
        idx = ai % 6
        fan_ang = math.radians(-55 + idx * 24)
        ax_root = side * 1.05
        az_root = 2.0 + idx * 0.25
        elbow_x = side * (1.85 + math.cos(fan_ang) * 0.95)
        elbow_z = 2.2 + math.sin(fan_ang) * 1.55
        hand_x = side * (2.35 + math.cos(fan_ang) * 1.65)
        hand_z = 2.4 + math.sin(fan_ang) * 2.25
        gu_parts.append(lib.add_loft_tube(f"Gua_Arm_{ai}", [(ax_root, 0.15, az_root), (elbow_x, -0.15, elbow_z), (hand_x, -0.65, hand_z)], [0.22, 0.18, 0.16], m_gold_statue, segments=8))
        gu_parts.append(lib.add_beveled_box(f"Gua_Palm_{ai}", (0.48, 0.16, 0.58), (hand_x, -0.78, hand_z), m_flame_gold, bevel_width=0.04, rotation=(math.radians(-18), 0, side * fan_ang * 0.3)))
    results.append(lib.finalize_and_export(gu_parts, "Skill_GuanyinBodhisattva", "skills", (_x_pos(6), y_row, 0.28), (0, 0, math.radians(-8)), 0.95, pedestal_radius=2.9))

    lib.set_viewport_material_and_frame(target_loc=(0.0, y_row, 2.5), eye_loc=(0.0, y_row - 26.0, 12.0))
    return results


if __name__ == "__main__":
    res = build_skills_p1()
    print(f"=== BUILT {len(res)} HERO SKILLS ===")
