"""
Anime Doom Sumo - 16 Canon-Accurate Sculpted Anime Weapons (Row 1 Showcase + FBX Export)
Matches researched canon designs, colors, hilt wraps, tsuba shapes, chains, and blade patterns!
"""

import math
import sys

TOOLS_DIR = r"e:\RobloxGame\DoomSumo\tools"
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import blender_sculpt_lib as lib


def _x_pos(idx: int, total: int = 16, spacing: float = 2.75) -> float:
    return (idx - (total - 1) * 0.5) * spacing


def _add_chain_links(parts, prefix, start_xyz, count, step_xyz, mat, radius=0.042):
    sx, sy, sz = start_xyz
    dx, dy, dz = step_xyz
    for ci in range(count):
        parts.append(
            lib.add_torus_ring(
                f"{prefix}_Chain_{ci}",
                radius,
                radius * 0.25,
                (sx + dx * ci, sy + dy * ci, sz + dz * ci),
                mat,
                major_seg=12,
                minor_seg=6,
                rotation=(math.radians(90), 0, math.radians(90 * (ci % 2))),
            )
        )


def _build_canon_katana(prefix: str, blade_mat, edge_mat, wrap_mat, same_mat, metal_mat, blade_len=1.68, curve_back=0.14, notches=0):
    parts = []
    # Kashira pommel & Fuchi collar
    parts.append(lib.add_tapered_cyl(f"{prefix}_Kashira", 0.042, 0.046, 0.075, (0, 0, -0.35), metal_mat, segments=14))
    parts.append(lib.add_beveled_box(f"{prefix}_Tsuka", (0.044, 0.068, 0.45), (0, 0, -0.10), wrap_mat, bevel_width=0.012, segments=2))
    # Diamond samegawa / tsuka-ito inlays
    if same_mat is not None:
        for i in range(6):
            z = -0.27 + i * 0.068
            parts.append(lib.add_beveled_box(f"{prefix}_Same_{i}", (0.052, 0.052, 0.036), (0, 0, z), same_mat, bevel_width=0.003, rotation=(math.radians(45), 0, 0)))
    parts.append(lib.add_beveled_box(f"{prefix}_Habaki", (0.038, 0.088, 0.078), (0, 0, 0.168), metal_mat, bevel_width=0.006))
    blade = lib.add_curved_blade(f"{prefix}_Blade", length=blade_len, width=0.088, thickness=0.024, curve_back=curve_back, slices=18, mat=blade_mat, jagged_notches=notches)
    blade.location = (0.0, 0.0, 0.18)
    parts.append(blade)

    if edge_mat is not None:
        edge_pts = []
        edge_rads = []
        for i in range(15):
            t = i / 14.0
            z = 0.19 + t * (blade_len * 0.96)
            y = (t ** 1.8) * curve_back - 0.043 * (1.0 - max(0.0, (t - 0.78) / 0.22) * 0.85)
            edge_pts.append((0.0, y, z))
            edge_rads.append(0.008 * (1.0 - t * 0.4))
        parts.append(lib.add_loft_tube(f"{prefix}_Edge", edge_pts, edge_rads, edge_mat, segments=8, cap_ends=True))
    return parts


def build_all_weapons(setup_studio: bool = False):
    if setup_studio:
        lib.clear_scene_and_setup_studio()

    results = []
    y_row = -8.5

    # Canon PBR Materials
    mat_steel = lib.make_mat("Wep_Steel", (0.80, 0.84, 0.90), metallic=0.94, roughness=0.16)
    mat_jet_black = lib.make_mat("Wep_JetBlack", (0.04, 0.04, 0.055), metallic=0.72, roughness=0.20)
    mat_haki_black = lib.make_mat("Wep_HakiGloss", (0.04, 0.025, 0.06), metallic=0.68, roughness=0.14)
    mat_gold = lib.make_mat("Wep_Gold", (0.95, 0.76, 0.22), metallic=0.95, roughness=0.20)
    mat_bronze = lib.make_mat("Wep_Bronze", (0.68, 0.46, 0.22), metallic=0.90, roughness=0.28)
    mat_white_wrap = lib.make_mat("Wep_WhiteWrap", (0.94, 0.94, 0.96), metallic=0.0, roughness=0.65)
    mat_lavender = lib.make_mat("Wep_Lavender", (0.56, 0.34, 0.82), metallic=0.08, roughness=0.48)
    mat_kitetsu_red = lib.make_mat("Wep_KitetsuRed", (0.52, 0.08, 0.11), metallic=0.08, roughness=0.55)
    mat_teal_wrap = lib.make_mat("Wep_TealWrap", (0.14, 0.56, 0.50), metallic=0.05, roughness=0.58)
    mat_green_wrap = lib.make_mat("Wep_GreenWrap", (0.12, 0.44, 0.22), metallic=0.05, roughness=0.58)
    mat_dark_wrap = lib.make_mat("Wep_DarkWrap", (0.07, 0.07, 0.09), metallic=0.05, roughness=0.72)
    mat_wood_tan = lib.make_mat("Wep_WoodTan", (0.76, 0.62, 0.42), metallic=0.0, roughness=0.52)
    mat_haki_red = lib.make_mat("Wep_HakiRedGlow", (0.96, 0.08, 0.18), metallic=0.1, roughness=0.2, emission_color=(1.0, 0.1, 0.2), emission_strength=3.6)
    mat_enma_purple = lib.make_mat("Wep_EnmaPurple", (0.68, 0.20, 1.0), metallic=0.1, roughness=0.18, emission_color=(0.72, 0.22, 1.0), emission_strength=3.8)
    mat_flame_red = lib.make_mat("Wep_FlameRed", (0.96, 0.24, 0.06), metallic=0.12, roughness=0.2, emission_color=(1.0, 0.28, 0.06), emission_strength=3.4)
    mat_thunder_gold = lib.make_mat("Wep_ThunderGold", (1.0, 0.84, 0.14), metallic=0.25, roughness=0.18, emission_color=(1.0, 0.86, 0.16), emission_strength=3.8)
    mat_cyan_glow = lib.make_mat("Wep_CyanGlow", (0.20, 0.86, 1.0), metallic=0.1, roughness=0.15, emission_color=(0.22, 0.88, 1.0), emission_strength=3.8)
    mat_titan_crystal = lib.make_mat("Wep_TitanCrystal", (0.58, 0.92, 1.0), metallic=0.15, roughness=0.08, emission_color=(0.45, 0.88, 1.0), emission_strength=2.6)
    mat_crimson = lib.make_mat("Wep_Crimson", (0.74, 0.08, 0.12), metallic=0.2, roughness=0.32)

    # 1. Weapon_HakiFistGauntlet (Luffy glossy black Armament Haki fist + red Conqueror sparks)
    p1 = [
        lib.add_tapered_cyl("Haki_Forearm", 0.22, 0.26, 0.52, (0, 0, 0.26), mat_haki_black, segments=16),
        lib.add_torus_ring("Haki_Ring1", 0.27, 0.032, (0, 0, 0.20), mat_haki_red),
        lib.add_torus_ring("Haki_Ring2", 0.29, 0.036, (0, 0, 0.46), mat_haki_red),
        lib.add_beveled_box("Haki_Palm", (0.48, 0.30, 0.40), (0, 0, 0.68), mat_haki_black, bevel_width=0.055, segments=2),
    ]
    for fi in range(4):
        fx = -0.175 + fi * 0.116
        p1.append(lib.add_loft_tube(f"Haki_Finger_{fi}", [(fx, -0.05, 0.86), (fx, -0.18, 0.94), (fx, -0.22, 0.80), (fx, -0.12, 0.68)], [0.064, 0.058, 0.054, 0.048], mat_haki_black, segments=10))
        p1.append(lib.add_sphere_sculpt(f"Haki_Knuckle_{fi}", 0.052, (1.0, 1.0, 0.85), (fx, -0.19, 0.91), mat_haki_red, u_seg=10, v_seg=8))
    p1.append(lib.add_loft_tube("Haki_Thumb", [(0.26, -0.06, 0.62), (0.28, -0.22, 0.72), (0.14, -0.26, 0.76), (0.02, -0.23, 0.74)], [0.07, 0.062, 0.056, 0.048], mat_haki_black, segments=10))
    results.append(lib.finalize_and_export(p1, "Weapon_HakiFistGauntlet", "weapons", (_x_pos(0), y_row, 0.42), (0, 0, math.radians(-15)), 1.25, pedestal_radius=1.05))

    # 2. Weapon_CrystalTitanFist (Eren Hardened Crystal Fist)
    p2 = [
        lib.add_tapered_cyl("Cry_Forearm", 0.23, 0.27, 0.50, (0, 0, 0.25), mat_titan_crystal, segments=14),
        lib.add_beveled_box("Cry_Palm", (0.50, 0.32, 0.42), (0, 0, 0.68), mat_titan_crystal, bevel_width=0.05),
    ]
    for fi in range(4):
        fx = -0.18 + fi * 0.12
        p2.append(lib.add_loft_tube(f"Cry_Finger_{fi}", [(fx, -0.06, 0.86), (fx, -0.19, 0.94), (fx, -0.22, 0.79), (fx, -0.12, 0.68)], [0.065, 0.06, 0.055, 0.05], mat_titan_crystal, segments=8))
    for si, (loc, rot, h) in enumerate([
        ((-0.18, -0.16, 0.96), (math.radians(-38), math.radians(-15), 0), 0.38),
        ((-0.04, -0.18, 0.98), (math.radians(-35), math.radians(-4), 0), 0.46),
        ((0.10, -0.18, 0.98), (math.radians(-35), math.radians(6), 0), 0.44),
        ((0.22, -0.16, 0.95), (math.radians(-38), math.radians(16), 0), 0.36),
    ]):
        p2.append(lib.add_tapered_cyl(f"Cry_Spike_{si}", 0.075, 0.004, h, loc, mat_titan_crystal, segments=6, rotation=rot, smooth=False))
    results.append(lib.finalize_and_export(p2, "Weapon_CrystalTitanFist", "weapons", (_x_pos(1), y_row, 0.42), (0, 0, math.radians(12)), 1.25, pedestal_radius=1.05))

    # 3. Weapon_Katana_Enma (Canon Zoro Enma: lavender grip + gold 4-petal mokko flower tsuba + purple Haki edge)
    p3 = _build_canon_katana("Enma", mat_steel, mat_enma_purple, mat_lavender, mat_white_wrap, mat_gold, blade_len=1.72)
    p3.append(lib.add_tapered_cyl("Enma_TsubaCore", 0.088, 0.088, 0.024, (0, 0, 0.125), mat_gold, segments=20, smooth=False))
    for k in range(4):
        ang = math.radians(45) + k * math.pi * 0.5
        p3.append(lib.add_tapered_cyl(f"Enma_Petal_{k}", 0.062, 0.062, 0.022, (math.cos(ang) * 0.068, math.sin(ang) * 0.068, 0.125), mat_gold, segments=14, smooth=False))
    results.append(lib.finalize_and_export(p3, "Weapon_Katana_Enma", "weapons", (_x_pos(2), y_row, 0.45), (math.radians(8), 0, math.radians(30)), 1.2, pedestal_radius=1.05))

    # 4. Weapon_Sandai_Kitetsu (Canon Zoro Sandai Kitetsu: dark red grip + gold 4-point cross tsuba)
    p_kit = _build_canon_katana("Kitetsu", mat_steel, mat_crimson, mat_kitetsu_red, mat_white_wrap, mat_gold, blade_len=1.68, curve_back=0.16)
    for k in range(2):
        p_kit.append(lib.add_beveled_box(f"Kit_Cross_{k}", (0.24, 0.075, 0.024), (0, 0, 0.125), mat_gold, bevel_width=0.005, rotation=(0, 0, k * math.pi * 0.5)))
    results.append(lib.finalize_and_export(p_kit, "Weapon_Sandai_Kitetsu", "weapons", (_x_pos(3), y_row, 0.45), (math.radians(8), 0, math.radians(30)), 1.2, pedestal_radius=1.05))

    # 5. Weapon_Wado_Ichimonji (Canon Zoro Wado: pure white wrap + simple round gold tsuba)
    p_wado = _build_canon_katana("Wado", mat_steel, None, mat_white_wrap, None, mat_gold, blade_len=1.65, curve_back=0.12)
    p_wado.append(lib.add_tapered_cyl("Wado_RoundTsuba", 0.115, 0.115, 0.022, (0, 0, 0.125), mat_gold, segments=24, smooth=False))
    results.append(lib.finalize_and_export(p_wado, "Weapon_Wado_Ichimonji", "weapons", (_x_pos(4), y_row, 0.45), (math.radians(8), 0, math.radians(30)), 1.2, pedestal_radius=1.05))

    # 6. Weapon_Nichirin_Sun (Canon Tanjiro jet-black Nichirin + Rengoku blazing flame guard)
    p4 = _build_canon_katana("Sun", mat_jet_black, mat_flame_red, mat_dark_wrap, mat_white_wrap, mat_gold, blade_len=1.68)
    p4.append(lib.add_tapered_cyl("Sun_TsubaCore", 0.08, 0.08, 0.024, (0, 0, 0.125), mat_gold, segments=18))
    p4.append(lib.add_star_prism("Sun_TsubaFlame", 8, 0.135, 0.062, 0.022, (0, 0, 0.125), mat_flame_red))
    results.append(lib.finalize_and_export(p4, "Weapon_Nichirin_Sun", "weapons", (_x_pos(5), y_row, 0.45), (math.radians(8), 0, math.radians(30)), 1.2, pedestal_radius=1.05))

    # 7. Weapon_Nichirin_Thunder (Canon Zenitsu yellow lightning-bolt blade + rounded-square gold tsuba)
    p5 = _build_canon_katana("Thund", mat_steel, mat_thunder_gold, mat_white_wrap, mat_thunder_gold, mat_gold, blade_len=1.68)
    p5.append(lib.add_beveled_box("Thund_Tsuba", (0.19, 0.19, 0.024), (0, 0, 0.125), mat_white_wrap, bevel_width=0.02))
    p5.append(lib.add_star_prism("Thund_Spark", 4, 0.105, 0.055, 0.028, (0, 0, 0.125), mat_gold))
    for zi in range(5):
        tz = 0.35 + zi * 0.28
        ty = ((tz - 0.18) / 1.68) ** 1.8 * 0.14
        p5.append(lib.add_beveled_box(f"Thund_Bolt_{zi}", (0.032, 0.026, 0.14), (0, ty, tz), mat_thunder_gold, bevel_width=0.003, rotation=(math.radians(28 if zi % 2 == 0 else -28), 0, 0)))
    results.append(lib.finalize_and_export(p5, "Weapon_Nichirin_Thunder", "weapons", (_x_pos(6), y_row, 0.45), (math.radians(8), 0, math.radians(30)), 1.2, pedestal_radius=1.05))

    # 8. Weapon_Zangetsu_Greatblade (Canon Tensa Zangetsu: pitch-black blade + black manji tsuba + pommel chain + red Getsuga edge)
    p6 = _build_canon_katana("Tensa", mat_jet_black, mat_haki_red, mat_dark_wrap, mat_crimson, mat_jet_black, blade_len=1.88, curve_back=0.10)
    # Black Manji (卍) Tsuba
    for k in range(4):
        ang = k * math.pi * 0.5
        p6.append(lib.add_beveled_box(f"Manji_Arm_{k}", (0.13, 0.036, 0.026), (math.cos(ang) * 0.065, math.sin(ang) * 0.065, 0.125), mat_jet_black, bevel_width=0.003, rotation=(0, 0, ang)))
        p6.append(lib.add_beveled_box(f"Manji_Hook_{k}", (0.036, 0.10, 0.026), (math.cos(ang) * 0.115 - math.sin(ang) * 0.04, math.sin(ang) * 0.115 + math.cos(ang) * 0.04, 0.125), mat_jet_black, bevel_width=0.003, rotation=(0, 0, ang)))
    _add_chain_links(p6, "Tensa", (0, 0, -0.40), 6, (0, 0.015, -0.055), mat_jet_black, radius=0.038)
    results.append(lib.finalize_and_export(p6, "Weapon_Zangetsu_Greatblade", "weapons", (_x_pos(7), y_row, 0.45), (math.radians(6), 0, math.radians(28)), 1.18, pedestal_radius=1.05))

    # 9. Weapon_Kyoka_Suigetsu (Canon Aizen: teal wrap over white rayskin + gold hexagonal tsuba)
    p_aiz = _build_canon_katana("Aizen", mat_steel, None, mat_teal_wrap, mat_white_wrap, mat_gold, blade_len=1.68)
    p_aiz.append(lib.add_tapered_cyl("Aizen_HexTsuba", 0.125, 0.125, 0.024, (0, 0, 0.125), mat_gold, segments=6, smooth=False))
    p_aiz.append(lib.add_tapered_cyl("Aizen_HexInner", 0.085, 0.085, 0.028, (0, 0, 0.125), mat_jet_black, segments=6, smooth=False))
    results.append(lib.finalize_and_export(p_aiz, "Weapon_Kyoka_Suigetsu", "weapons", (_x_pos(8), y_row, 0.45), (math.radians(8), 0, math.radians(30)), 1.2, pedestal_radius=1.05))

    # 10. Weapon_Law_Kikoku (Canon Law Nodachi: long blade + big fluffy white fur tsuba + purple grip)
    p_law = _build_canon_katana("Kikoku", mat_steel, mat_cyan_glow, mat_lavender, mat_white_wrap, mat_gold, blade_len=2.12, curve_back=0.18)
    p_law.append(lib.add_torus_ring("Kikoku_FurTsuba", 0.115, 0.055, (0, 0, 0.125), mat_white_wrap, major_seg=22, minor_seg=10))
    results.append(lib.finalize_and_export(p_law, "Weapon_Law_Kikoku", "weapons", (_x_pos(9), y_row, 0.45), (math.radians(8), 0, math.radians(30)), 1.12, pedestal_radius=1.05))

    # 11. Weapon_Kenpachi_Cleaver (Canon Nozarashi: rag-wrapped long grip + chipped battle-notched broadsword)
    p7 = _build_canon_katana("Kenp", mat_steel, mat_thunder_gold, mat_white_wrap, mat_bronze, mat_bronze, blade_len=2.02, notches=8)
    p7.append(lib.add_tapered_cyl("Kenp_FacetTsuba", 0.14, 0.10, 0.07, (0, 0, 0.13), mat_bronze, segments=8, smooth=False))
    results.append(lib.finalize_and_export(p7, "Weapon_Kenpachi_Cleaver", "weapons", (_x_pos(10), y_row, 0.45), (math.radians(8), 0, math.radians(28)), 1.12, pedestal_radius=1.05))

    # 12. Weapon_Madara_Gunbai (Canon: tan gourd fan, small neck + huge top lobe, bold black border, 3 red tomoe + chain & kama)
    p8 = [
        lib.add_tapered_cyl("Gun_Shaft", 0.042, 0.048, 1.05, (0, 0, 0.30), mat_dark_wrap, segments=14),
        lib.add_tapered_cyl("Gun_Neck", 0.34, 0.34, 0.055, (0, 0, 1.02), mat_wood_tan, segments=22, rotation=(math.radians(90), 0, 0)),
        lib.add_torus_ring("Gun_NeckRim", 0.35, 0.034, (0, 0, 1.02), mat_jet_black, major_seg=22, minor_seg=8, rotation=(math.radians(90), 0, 0)),
        lib.add_tapered_cyl("Gun_Top", 0.62, 0.62, 0.055, (0, 0, 1.75), mat_wood_tan, segments=28, rotation=(math.radians(90), 0, 0)),
        lib.add_torus_ring("Gun_TopRim", 0.63, 0.042, (0, 0, 1.75), mat_jet_black, major_seg=28, minor_seg=8, rotation=(math.radians(90), 0, 0)),
    ]
    _add_chain_links(p8, "Gun", (0, 0, -0.26), 6, (0, 0, -0.055), mat_jet_black, radius=0.042)
    # 3 Crimson Tomoe on both faces of the large top lobe
    for ti in range(3):
        ang = (ti / 3.0) * 2.0 * math.pi + math.radians(90)
        tx = math.cos(ang) * 0.28
        tz = 1.75 + math.sin(ang) * 0.28
        for face_y in (-0.036, 0.036):
            p8.append(lib.add_sphere_sculpt(f"Gun_TomoeH_{ti}_{face_y}", 0.088, (1.0, 0.42, 1.0), (tx, face_y, tz), mat_crimson, u_seg=12, v_seg=8))
            tail_pts = [(tx, face_y, tz), (tx + math.cos(ang + 0.7) * 0.1, face_y, tz + math.sin(ang + 0.7) * 0.1), (tx + math.cos(ang + 1.25) * 0.15, face_y, tz + math.sin(ang + 1.25) * 0.15)]
            p8.append(lib.add_loft_tube(f"Gun_TomoeT_{ti}_{face_y}", tail_pts, [0.04, 0.025, 0.008], mat_crimson, segments=6))
    results.append(lib.finalize_and_export(p8, "Weapon_Madara_Gunbai", "weapons", (_x_pos(11), y_row, 0.45), (0, 0, math.radians(15)), 1.08, pedestal_radius=1.05))

    # 13. Weapon_Toji_InvertedSpear (Canon Inverted Spear of Heaven + Chain of a Thousand Miles)
    p9 = [
        lib.add_torus_ring("Spear_Ring", 0.068, 0.016, (0, 0, -0.38), mat_gold, rotation=(math.radians(90), 0, 0)),
        lib.add_tapered_cyl("Spear_Grip", 0.038, 0.044, 0.42, (0, 0, -0.10), mat_dark_wrap, segments=12),
        lib.add_beveled_box("Spear_Guard", (0.065, 0.24, 0.078), (0, 0, 0.13), mat_gold, bevel_width=0.014),
    ]
    main_b = lib.add_curved_blade("Spear_MainBlade", length=1.35, width=0.19, thickness=0.038, curve_back=0.06, slices=16, mat=mat_steel, double_edge=True)
    main_b.location = (0, 0, 0.16)
    p9.append(main_b)
    p9.append(lib.add_loft_tube("Spear_ReverseProng", [(0, 0.02, 0.20), (0, 0.18, 0.48), (0, 0.25, 0.34), (0, 0.18, 0.14)], [0.046, 0.044, 0.032, 0.008], mat_steel, segments=8, flatten_x=0.38))
    _add_chain_links(p9, "Spear", (0, 0, -0.45), 6, (0, 0, -0.05), mat_steel, radius=0.036)
    results.append(lib.finalize_and_export(p9, "Weapon_Toji_InvertedSpear", "weapons", (_x_pos(12), y_row, 0.45), (math.radians(8), 0, math.radians(28)), 1.2, pedestal_radius=1.05))

    # 14. Weapon_ODM_GearSet (Canon AoT Box-Cutter Blade + Blade Box & Twin Gas Canisters)
    p10 = [
        lib.add_beveled_box("ODM_Grip", (0.06, 0.14, 0.34), (0, 0, -0.05), mat_jet_black, bevel_width=0.012, rotation=(math.radians(-14), 0, 0)),
        lib.add_beveled_box("ODM_HandGuard", (0.08, 0.24, 0.12), (0, -0.08, 0.08), mat_steel, bevel_width=0.015),
    ]
    blade_odm = lib.add_curved_blade("ODM_Blade", length=1.42, width=0.11, thickness=0.022, curve_back=0.02, slices=14, mat=mat_steel)
    blade_odm.location = (0, 0, 0.15)
    p10.append(blade_odm)
    for seg_i in range(6):
        p10.append(lib.add_beveled_box(f"ODM_Score_{seg_i}", (0.028, 0.10, 0.008), (0, 0.01, 0.30 + seg_i * 0.18), mat_jet_black, bevel_width=0.001, rotation=(math.radians(24), 0, 0)))
    for side in (-1, 1):
        p10.append(lib.add_tapered_cyl(f"ODM_Tank_{side}", 0.105, 0.105, 0.85, (side * 0.24, 0.16, 0.45), mat_steel, segments=16))
        p10.append(lib.add_tapered_cyl(f"ODM_Nozzle_{side}", 0.095, 0.045, 0.16, (side * 0.24, 0.16, 0.94), mat_cyan_glow, segments=14))
    results.append(lib.finalize_and_export(p10, "Weapon_ODM_GearSet", "weapons", (_x_pos(13), y_row, 0.45), (0, 0, math.radians(-18)), 1.2, pedestal_radius=1.05))

    # 15. Weapon_Naruto_Kunai (Canon 3-Prong Hiraishin Kunai + Rasengan Chakra Sphere)
    p11 = [
        lib.add_torus_ring("Kunai_Ring", 0.085, 0.018, (0, 0, -0.32), mat_jet_black, major_seg=18, minor_seg=8, rotation=(math.radians(90), 0, 0)),
        lib.add_tapered_cyl("Kunai_Handle", 0.038, 0.044, 0.36, (0, 0, -0.06), mat_white_wrap, segments=12),
    ]
    kb = lib.add_curved_blade("Kunai_MainTip", length=0.82, width=0.22, thickness=0.045, curve_back=0.0, slices=10, mat=mat_jet_black, double_edge=True)
    kb.location = (0, 0, 0.12)
    p11.append(kb)
    for side in (-1, 1):
        p11.append(lib.add_tapered_cyl(f"Kunai_Wing_{side}", 0.095, 0.004, 0.34, (0, side * 0.14, 0.28), mat_steel, segments=4, rotation=(side * math.radians(48), 0, 0), smooth=False))
    p11.append(lib.add_sphere_sculpt("Kunai_RasenganCore", 0.28, (1, 1, 1), (0.48, 0, 0.55), mat_cyan_glow, u_seg=18, v_seg=12))
    for r_i in range(3):
        p11.append(lib.add_torus_ring(f"Kunai_RasRing_{r_i}", 0.33, 0.018, (0.48, 0, 0.55), mat_cyan_glow, major_seg=22, minor_seg=6, rotation=(math.radians(45 * r_i), math.radians(60 * r_i), 0)))
    results.append(lib.finalize_and_export(p11, "Weapon_Naruto_Kunai", "weapons", (_x_pos(14), y_row, 0.45), (0, 0, math.radians(-18)), 1.25, pedestal_radius=1.05))

    # 16. Weapon_Killua_YoYo (Canon Chrome 50kg Alloy Yo-Yo + Lightning Axle)
    p12 = []
    for side in (-1, 1):
        p12.append(lib.add_tapered_cyl(f"Yo_Disc_{side}", 0.42, 0.36, 0.09, (side * 0.11, 0, 0.45), mat_steel, segments=26, rotation=(0, math.radians(90 * side), 0)))
        p12.append(lib.add_torus_ring(f"Yo_Rim_{side}", 0.41, 0.032, (side * 0.13, 0, 0.45), mat_jet_black, major_seg=26, minor_seg=8, rotation=(0, math.radians(90), 0)))
        p12.append(lib.add_star_prism(f"Yo_Star_{side}", 5, 0.28, 0.12, 0.03, (side * 0.16, 0, 0.45), mat_cyan_glow, rotation=(0, math.radians(90), 0)))
    p12.append(lib.add_tapered_cyl("Yo_Axle", 0.11, 0.11, 0.22, (0, 0, 0.45), mat_cyan_glow, segments=16, rotation=(0, math.radians(90), 0)))
    p12.append(lib.add_loft_tube("Yo_Wire", [(0, 0, 0.56), (0.04, 0.05, 0.95), (-0.03, -0.04, 1.35), (0, 0, 1.68)], [0.014, 0.014, 0.014, 0.014], mat_cyan_glow, segments=6))
    p12.append(lib.add_torus_ring("Yo_FingerLoop", 0.075, 0.014, (0, 0, 1.75), mat_steel, major_seg=18, minor_seg=6, rotation=(math.radians(90), 0, 0)))
    results.append(lib.finalize_and_export(p12, "Weapon_Killua_YoYo", "weapons", (_x_pos(15), y_row, 0.35), (0, 0, math.radians(-28)), 1.25, pedestal_radius=1.05))

    return results


if __name__ == "__main__":
    res = build_all_weapons(setup_studio=True)
    print(f"=== BUILT {len(res)} CANON WEAPONS ===")
