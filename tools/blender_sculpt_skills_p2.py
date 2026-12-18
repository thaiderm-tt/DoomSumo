"""
Anime Doom Sumo - 7 Iconic Anime Skill Sculptures Part 2 (Row 3 Showcase + FBX Export)
Rasenshuriken, Colossal Titan, Kurohitsugi, Hakuteiken Wings, Ashura Avatar, Akaza Compass, Tengai Meteor.
"""

import math
import sys

TOOLS_DIR = r"e:\RobloxGame\DoomSumo\tools"
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import blender_sculpt_lib as lib


def _x_pos(idx: int, total: int = 7, spacing: float = 7.6) -> float:
    return (idx - (total - 1) * 0.5) * spacing


def build_skills_p2():
    results = []
    y_row = 14.0

    m_cyan_glow = lib.make_mat("Sk2_CyanGlow", (0.20, 0.88, 1.0), metallic=0.1, roughness=0.12, emission_color=(0.25, 0.90, 1.0), emission_strength=3.8)
    m_white_core = lib.make_mat("Sk2_WhiteCore", (0.94, 0.99, 1.0), metallic=0.0, roughness=0.10, emission_color=(0.95, 1.0, 1.0), emission_strength=4.6)
    m_titan_flesh = lib.make_mat("Sk2_TitanFlesh", (0.72, 0.16, 0.14), metallic=0.08, roughness=0.45)
    m_titan_tendon = lib.make_mat("Sk2_TitanTendon", (0.90, 0.78, 0.70), metallic=0.05, roughness=0.38)
    m_steam = lib.make_mat("Sk2_Steam", (0.92, 0.94, 0.98), metallic=0.0, roughness=0.65, emission_color=(0.85, 0.9, 1.0), emission_strength=0.9)
    m_obsidian = lib.make_mat("Sk2_Obsidian", (0.04, 0.03, 0.06), metallic=0.72, roughness=0.22)
    m_void_purple = lib.make_mat("Sk2_VoidPurple", (0.58, 0.12, 1.0), metallic=0.1, roughness=0.15, emission_color=(0.65, 0.15, 1.0), emission_strength=4.2)
    m_sakura = lib.make_mat("Sk2_SakuraPink", (1.0, 0.42, 0.74), metallic=0.1, roughness=0.18, emission_color=(1.0, 0.45, 0.78), emission_strength=3.4)
    m_sakura_pale = lib.make_mat("Sk2_SakuraPale", (1.0, 0.80, 0.92), metallic=0.05, roughness=0.16, emission_color=(1.0, 0.82, 0.92), emission_strength=4.2)
    m_ashura_green = lib.make_mat("Sk2_AshuraGreen", (0.18, 0.94, 0.52), metallic=0.15, roughness=0.18, emission_color=(0.20, 0.96, 0.55), emission_strength=3.8)
    m_compass_pink = lib.make_mat("Sk2_CompassPink", (1.0, 0.25, 0.62), metallic=0.15, roughness=0.18, emission_color=(1.0, 0.28, 0.65), emission_strength=3.6)
    m_meteor_rock = lib.make_mat("Sk2_MeteorRock", (0.16, 0.12, 0.14), metallic=0.10, roughness=0.82)
    m_magma = lib.make_mat("Sk2_Magma", (1.0, 0.28, 0.04), metallic=0.0, roughness=0.25, emission_color=(1.0, 0.34, 0.04), emission_strength=4.4)

    # 1. Skill_Rasenshuriken (Glowing Chakra Core + Vortex Rings + 4 Curved Aerodynamic Wind Blades)
    ra_parts = []
    ra_parts.append(lib.add_sphere_sculpt("Ras_Core", 0.72, (1, 1, 1), (0, 0, 2.2), m_white_core, u_seg=18, v_seg=12))
    for ri in range(3):
        ra_parts.append(lib.add_torus_ring(f"Ras_Ring_{ri}", 0.92 + ri * 0.15, 0.048, (0, 0, 2.2), m_cyan_glow, major_seg=24, minor_seg=6, rotation=(math.radians(52 * ri), math.radians(38 * ri), 0)))
    # 4 curved swept aerodynamic wind-shuriken blades
    for bi in range(4):
        ang = bi * math.pi * 0.5
        bpts = []
        brads = []
        for s in range(10):
            t = s / 9.0
            a = ang + t * 0.52
            r = 0.72 + t * 2.15
            bpts.append((math.cos(a) * r, math.sin(a) * r, 2.2 + math.sin(t * math.pi) * 0.08))
            brads.append(0.32 * (1.0 - t * 0.85))
        ra_parts.append(lib.add_loft_tube(f"Ras_Blade_{bi}", bpts, brads, m_cyan_glow, segments=6, flatten_x=1.4, flatten_y=0.22))
    results.append(lib.finalize_and_export(ra_parts, "Skill_Rasenshuriken", "skills", (_x_pos(0), y_row, 0.28), (math.radians(22), 0, 0), 1.0, pedestal_radius=2.8))

    # 2. Skill_ColossalTitan (Flayed Muscle Head + Glowing Eye Sockets + Jaw Teeth + Muscular Torso + Steam Collar)
    ct_parts = []
    # Billowing Steam Collar around base
    for si in range(10):
        ang = (si / 10.0) * 2.0 * math.pi
        ct_parts.append(lib.add_sphere_sculpt(f"CT_Steam_{si}", 0.75, (1.2, 1.2, 0.72), (math.cos(ang) * 1.95, math.sin(ang) * 1.45, 0.85 + (si % 2) * 0.22), m_steam, u_seg=10, v_seg=8))
    # Massive Muscular Shoulders & Torso with exposed bone ribs/clavicle bands
    ct_parts.append(lib.add_beveled_box("CT_Torso", (3.2, 1.75, 2.4), (0, 0, 1.85), m_titan_flesh, bevel_width=0.38))
    for side in (-1, 1):
        ct_parts.append(lib.add_sphere_sculpt(f"CT_Shoulder_{side}", 0.95, (1.15, 0.95, 0.92), (side * 1.85, 0, 2.75), m_titan_flesh, u_seg=12, v_seg=8))
        for ri in range(3):
            ct_parts.append(lib.add_loft_tube(f"CT_Tendon_{side}_{ri}", [(0, -0.82, 1.2 + ri * 0.45), (side * 0.85, -0.85, 1.45 + ri * 0.42), (side * 1.45, -0.35, 1.75 + ri * 0.42)], [0.09, 0.08, 0.05], m_titan_tendon, segments=6))
        # Thick sinewy neck sternocleidomastoid bundles
        ct_parts.append(lib.add_loft_tube(f"CT_Neck_{side}", [(side * 0.52, -0.15, 2.85), (side * 0.35, -0.25, 3.85)], [0.36, 0.30], m_titan_flesh, segments=8))
    # Sculpted Flayed Titan Skull + Brow Ridges + Jaw + Exposed Teeth
    ct_parts.append(lib.add_sphere_sculpt("CT_Head", 0.88, (0.92, 1.05, 1.18), (0, -0.15, 4.35), m_titan_flesh, u_seg=14, v_seg=10))
    for side in (-1, 1):
        ct_parts.append(lib.add_sphere_sculpt(f"CT_Eye_{side}", 0.16, (1.15, 0.7, 0.75), (side * 0.34, -0.96, 4.48), m_magma, u_seg=8, v_seg=6))
    for ti in range(-3, 4):
        ct_parts.append(lib.add_beveled_box(f"CT_Teeth_{ti}", (0.11, 0.12, 0.24), (ti * 0.13, -0.96, 3.72), m_titan_tendon, bevel_width=0.02))
    results.append(lib.finalize_and_export(ct_parts, "Skill_ColossalTitan", "skills", (_x_pos(1), y_row, 0.28), (0, 0, 0), 0.95, pedestal_radius=2.8))

    # 3. Skill_Kurohitsugi (Aizen Hado #90 Black Coffin + Purple Energy Seams + 8 Obsidian Spears)
    kh_parts = []
    # Towering Tapered Black Obsidian Coffin Prism
    kh_parts.append(lib.add_beveled_box("KurH_CoffinBody", (2.4, 2.4, 5.4), (0, 0, 2.85), m_obsidian, bevel_width=0.14, smooth=False))
    kh_parts.append(lib.add_beveled_box("KurH_CoffinCap", (2.7, 2.7, 0.45), (0, 0, 5.62), m_obsidian, bevel_width=0.08, smooth=False))
    # Recessed Glowing Violet Gravity Cross Seams on all 4 faces
    for face_rot in (0, math.pi * 0.5):
        kh_parts.append(lib.add_beveled_box(f"KurH_CrossV_{face_rot}", (0.18, 2.48, 4.8), (0, 0, 2.85), m_void_purple, bevel_width=0.02, rotation=(0, 0, face_rot)))
        kh_parts.append(lib.add_beveled_box(f"KurH_CrossH_{face_rot}", (0.18, 2.48, 2.1), (0, 0, 3.55), m_void_purple, bevel_width=0.02, rotation=(math.radians(90), 0, face_rot)))
    # 8 Piercing Obsidian Spear Pinnacles jutting from sides & top crown
    for si in range(4):
        ang = si * math.pi * 0.5 + math.radians(45)
        dx, dy = math.cos(ang), math.sin(ang)
        kh_parts.append(lib.add_tapered_cyl(f"KurH_SideSpear_{si}", 0.16, 0.01, 2.1, (dx * 1.45, dy * 1.45, 2.6), m_obsidian, segments=6, rotation=(dy * math.radians(-52), dx * math.radians(52), 0), smooth=False))
        kh_parts.append(lib.add_tapered_cyl(f"KurH_TopSpear_{si}", 0.18, 0.01, 1.8, (dx * 1.15, dy * 1.15, 6.2), m_void_purple, segments=6, rotation=(dy * math.radians(-18), dx * math.radians(18), 0), smooth=False))
    results.append(lib.finalize_and_export(kh_parts, "Skill_Kurohitsugi", "skills", (_x_pos(2), y_row, 0.28), (0, 0, math.radians(18)), 0.90, pedestal_radius=2.6))

    # 4. Skill_HakuteikenWings (Byakuya White Emperor Wings — 24 Curved Sakura Feather-Blades + Floral Halo)
    hk_parts = []
    hk_parts.append(lib.add_torus_ring("Hak_Halo", 1.25, 0.12, (0, 0.2, 2.8), m_sakura_pale, major_seg=24, minor_seg=8, rotation=(math.radians(90), 0, 0)))
    hk_parts.append(lib.add_star_prism("Hak_CenterEmblem", 6, 0.95, 0.42, 0.14, (0, 0.2, 2.8), m_sakura, rotation=(math.radians(90), 0, 0)))
    # 24 Layered Curved Feather-Blades (12 per wing)
    for side in (-1, 1):
        for fi in range(12):
            frac = fi / 11.0
            ang = math.radians(-30 + frac * 115)
            f_len = 1.65 + (1.0 - abs(frac - 0.55)) * 1.65
            r0 = 0.85
            p0 = (side * (r0 + math.cos(ang) * 0.25), 0.18, 2.8 + math.sin(ang) * 0.45)
            p1 = (side * (r0 + math.cos(ang) * (f_len * 0.55)), 0.35, 2.8 + math.sin(ang) * (f_len * 0.65) + 0.35)
            p2 = (side * (r0 + math.cos(ang) * f_len), 0.55, 2.8 + math.sin(ang) * f_len + 0.55)
            mat_f = m_sakura_pale if fi % 2 == 0 else m_sakura
            hk_parts.append(lib.add_loft_tube(f"Hak_Feather_{side}_{fi}", [p0, p1, p2], [0.22, 0.18, 0.02], mat_f, segments=6, flatten_x=1.4, flatten_y=0.22))
    results.append(lib.finalize_and_export(hk_parts, "Skill_HakuteikenWings", "skills", (_x_pos(3), y_row, 0.28), (0, 0, 0), 0.95, pedestal_radius=2.8))

    # 5. Skill_AshuraAvatar (Zoro Nine-Sword Style Demon Spirit — 3 Heads, 6 Arms, 6 Spectral Katanas)
    as_parts = []
    as_parts.append(lib.add_tapered_cyl("Ash_Torso", 0.95, 1.35, 2.25, (0, 0, 1.65), m_void_purple, segments=14))
    # 3 Demon Samurai Heads (Center + Left + Right)
    for hi, (hx, hy, rot_z) in enumerate(((0, -0.15, 0), (-0.88, 0.15, math.radians(-35)), (0.88, 0.15, math.radians(35)))):
        as_parts.append(lib.add_sphere_sculpt(f"Ash_Head_{hi}", 0.52, (0.95, 1.0, 1.1), (hx, hy, 3.28), m_void_purple, u_seg=12, v_seg=8))
        for side in (-1, 1):
            as_parts.append(lib.add_tapered_cyl(f"Ash_Horn_{hi}_{side}", 0.10, 0.015, 0.65, (hx + side * 0.28, hy, 3.85), m_ashura_green, segments=6, rotation=(0, side * math.radians(24), rot_z)))
    # 6 Outstretched Arms wielding 6 Spectral Emerald Katanas
    for side in (-1, 1):
        for arm in range(3):
            z_off = 1.65 + arm * 0.65
            el_x = side * (1.85 + arm * 0.15)
            h_x = side * (2.65 + arm * 0.25)
            h_z = z_off + (arm - 1) * 0.45
            as_parts.append(lib.add_loft_tube(f"Ash_Arm_{side}_{arm}", [(side * 0.95, 0, z_off), (el_x, -0.2, z_off + 0.15), (h_x, -0.55, h_z)], [0.22, 0.18, 0.16], m_void_purple, segments=7))
            blade = lib.add_curved_blade(f"Ash_Sword_{side}_{arm}", length=2.45, width=0.22, thickness=0.055, curve_back=0.14, slices=12, mat=m_ashura_green)
            blade.location = (h_x, -0.55, h_z)
            blade.rotation_euler = (math.radians(-42 + arm * 18), side * math.radians(22 + arm * 14), 0)
            as_parts.append(blade)
    results.append(lib.finalize_and_export(as_parts, "Skill_AshuraAvatar", "skills", (_x_pos(4), y_row, 0.28), (0, 0, 0), 0.92, pedestal_radius=2.8))

    # 6. Skill_AkazaCompass (12-Point Crystalline Compass Needle Emblem tilted forward for dramatic display)
    ak_parts = []
    ak_parts.append(lib.add_torus_ring("Aka_OuterRing", 2.35, 0.10, (0, 0, 2.55), m_cyan_glow, major_seg=12, minor_seg=6, rotation=(math.radians(90), 0, 0)))
    ak_parts.append(lib.add_torus_ring("Aka_InnerRing", 1.25, 0.08, (0, 0, 2.55), m_compass_pink, major_seg=12, minor_seg=6, rotation=(math.radians(90), 0, 0)))
    ak_parts.append(lib.add_star_prism("Aka_CenterStar", 6, 1.05, 0.42, 0.16, (0, 0, 2.55), m_white_core, rotation=(math.radians(90), 0, 0)))
    # 12 Alternating Long/Short Crystal Needles radiating radially
    for ni in range(12):
        ang = (ni / 12.0) * 2.0 * math.pi
        n_len = 2.45 if ni % 2 == 0 else 1.75
        mat_n = m_cyan_glow if ni % 2 == 0 else m_compass_pink
        nx = math.cos(ang) * (n_len * 0.55)
        nz = 2.55 + math.sin(ang) * (n_len * 0.55)
        ak_parts.append(lib.add_tapered_cyl(f"Aka_Needle_{ni}", 0.18, 0.012, n_len, (nx, 0, nz), mat_n, segments=4, rotation=(0, ang - math.pi * 0.5, 0), smooth=False))
    results.append(lib.finalize_and_export(ak_parts, "Skill_AkazaCompass", "skills", (_x_pos(5), y_row, 0.28), (math.radians(-12), 0, 0), 1.0, pedestal_radius=2.6))

    # 7. Skill_TengaiMeteor (Madara Tengai Shinsei Cratered Asteroid + Glowing Molten Magma Fissures)
    me_parts = []
    me_parts.append(lib.add_sphere_sculpt("Met_RockCore", 2.05, (1.05, 0.96, 1.02), (0, 0, 2.55), m_meteor_rock, u_seg=22, v_seg=14, smooth=False, crater_seed=7))
    me_parts.append(lib.add_torus_ring("Met_MagmaBelt1", 2.12, 0.11, (0, 0, 2.55), m_magma, major_seg=24, minor_seg=8, rotation=(math.radians(28), math.radians(-18), 0)))
    me_parts.append(lib.add_torus_ring("Met_MagmaBelt2", 2.08, 0.09, (0, 0, 2.55), m_magma, major_seg=22, minor_seg=8, rotation=(math.radians(-42), math.radians(35), 0)))
    for si in range(6):
        ang = (si / 6.0) * 2.0 * math.pi
        me_parts.append(lib.add_sphere_sculpt(f"Met_Vein_{si}", 0.45, (1.3, 0.6, 0.6), (math.cos(ang) * 1.85, math.sin(ang) * 1.85, 2.55 + math.sin(ang * 2) * 0.6), m_magma, u_seg=10, v_seg=8))
    results.append(lib.finalize_and_export(me_parts, "Skill_TengaiMeteor", "skills", (_x_pos(6), y_row, 0.28), (0, 0, 0), 1.0, pedestal_radius=2.6))

    return results


if __name__ == "__main__":
    res = build_skills_p2()
    print(f"=== BUILT {len(res)} SKILLS P2 ===")
