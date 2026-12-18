"""
Anime Doom Sumo - Master Blender 5.3.1 Showcase & FBX Exporter (All 26 Models)
Run inside Blender (via Blender MCP or Blender Scripting tab) to sculpt, display
in a 3-Row Illuminated Showcase Gallery, save AnimeDoomSumo_AllModels.blend,
and export all 26 individual Roblox-ready .fbx files (< 9,200 tris each) to assets_fbx/.
"""

import importlib
import os
import sys
import bpy

TOOLS_DIR = r"e:\RobloxGame\DoomSumo\tools"
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import blender_sculpt_lib as lib
import blender_sculpt_weapons
import blender_sculpt_skills_p1
import blender_sculpt_skills_p2


def build_all_and_save():
    importlib.reload(lib)
    importlib.reload(blender_sculpt_weapons)
    importlib.reload(blender_sculpt_skills_p1)
    importlib.reload(blender_sculpt_skills_p2)

    all_results = []
    all_results.extend(blender_sculpt_weapons.build_all_weapons(setup_studio=True))
    all_results.extend(blender_sculpt_skills_p1.build_skills_p1())
    all_results.extend(blender_sculpt_skills_p2.build_skills_p2())

    # Frame the entire 3-row 26-model Showcase Gallery beautifully in viewport & render camera
    lib.set_viewport_material_and_frame(target_loc=(0.0, 2.5, 2.2), eye_loc=(0.0, -34.0, 19.5))

    blend_path = os.path.join(lib.EXPORT_ROOT, "AnimeDoomSumo_AllModels.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"=== SAVED BLEND SHOWCASE: {blend_path} ===")
    print(f"=== TOTAL MODELS EXPORTED: {len(all_results)} ===")
    return all_results


if __name__ == "__main__":
    build_all_and_save()
