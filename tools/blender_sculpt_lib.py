"""
Anime Doom Sumo - Shared Blender 5.3.1 Sculpting & FBX Export Library
Provides organic lofting, beveled curved katana blades, spiky aura geometry,
sculpted studio lighting/pedestals, auto-decimation (< 9500 tris for Roblox),
and clean per-model FBX export to e:/RobloxGame/DoomSumo/assets_fbx/.
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

EXPORT_ROOT = r"e:\RobloxGame\DoomSumo\assets_fbx"
WEAPONS_DIR = os.path.join(EXPORT_ROOT, "weapons")
SKILLS_DIR = os.path.join(EXPORT_ROOT, "skills")

os.makedirs(EXPORT_ROOT, exist_ok=True)
os.makedirs(WEAPONS_DIR, exist_ok=True)
os.makedirs(SKILLS_DIR, exist_ok=True)

_MAT_CACHE = {}


def get_or_create_collection(name: str, parent=None):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        if parent is None:
            bpy.context.scene.collection.children.link(col)
        else:
            parent.children.link(col)
    return col


def link_to_collection(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def smooth_obj(obj):
    if obj and obj.type == "MESH" and len(obj.data.polygons) > 0:
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
        obj.data.update()


def flat_obj(obj):
    if obj and obj.type == "MESH" and len(obj.data.polygons) > 0:
        obj.data.polygons.foreach_set("use_smooth", [False] * len(obj.data.polygons))
        obj.data.update()


def make_mat(name: str, base_color, metallic: float = 0.0, roughness: float = 0.35, emission_color=None, emission_strength: float = 0.0):
    existing = bpy.data.materials.get(name)
    if existing is not None:
        mat = existing
    else:
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = None
    for node in nt.nodes:
        if node.type == "BSDF_PRINCIPLED":
            bsdf = node
            break
    if bsdf is None:
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    rgba = (base_color[0], base_color[1], base_color[2], base_color[3] if len(base_color) > 3 else 1.0)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_color is not None and emission_strength > 0.0:
        ec = (emission_color[0], emission_color[1], emission_color[2], 1.0)
        bsdf.inputs["Emission Color"].default_value = ec
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    else:
        bsdf.inputs["Emission Color"].default_value = (0.0, 0.0, 0.0, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 0.0
    _MAT_CACHE[name] = mat
    return mat


def _create_mesh_obj(name: str, bm: bmesh.types.BMesh, mat=None, smooth: bool = True, location=(0.0, 0.0, 0.0)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    bpy.context.scene.collection.objects.link(obj)
    if mat is not None:
        obj.data.materials.append(mat)
    if smooth:
        smooth_obj(obj)
    else:
        flat_obj(obj)
    return obj


def clear_scene_and_setup_studio():
    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)
    _MAT_CACHE.clear()

    studio_col = get_or_create_collection("Studio_Setup")

    # Dark moody anime showcase world background
    world = bpy.context.scene.world
    if world is None:
        world = bpy.data.worlds.new("AnimeShowcaseWorld")
        bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.025, 0.03, 0.05, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    # Showcase Gallery Ground Plane (dark reflective slate floor)
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=65.0)
    floor_mat = make_mat("Studio_Floor", (0.04, 0.045, 0.065), metallic=0.25, roughness=0.45)
    floor = _create_mesh_obj("Studio_FloorPlane", bm, mat=floor_mat, smooth=False, location=(0.0, 2.0, -0.02))
    link_to_collection(floor, studio_col)

    # Row Divider glowing trim strips
    strip_mat = make_mat("Studio_TrimGlow", (0.12, 0.55, 0.95), metallic=0.1, roughness=0.2, emission_color=(0.2, 0.65, 1.0), emission_strength=2.2)
    for idx, y_val in enumerate((-10.5, -5.0, 7.8)):
        bm_s = bmesh.new()
        bmesh.ops.create_cube(bm_s, size=1.0)
        bmesh.ops.scale(bm_s, vec=(56.0, 0.14, 0.03), verts=bm_s.verts)
        strip = _create_mesh_obj(f"Studio_Trim_{idx}", bm_s, mat=strip_mat, smooth=False, location=(0.0, y_val, 0.0))
        link_to_collection(strip, studio_col)

    # 3-Point Studio Lighting Rig
    def add_light(name, ltype, loc, rot_deg, energy, color, size=12.0):
        ldata = bpy.data.lights.new(name=name, type=ltype)
        ldata.energy = energy
        ldata.color = color
        if ltype == "AREA":
            ldata.size = size
        elif ltype == "SUN":
            ldata.angle = math.radians(12)
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        lobj.location = Vector(loc)
        lobj.rotation_euler = Euler((math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2])), "XYZ")
        studio_col.objects.link(lobj)
        return lobj

    add_light("Key_Sun", "SUN", (10, -20, 28), (48, 10, -22), 2.8, (1.0, 0.96, 0.90))
    add_light("Rim_Cool_Area", "AREA", (-10, 26, 20), (-58, 0, 180), 4200.0, (0.35, 0.72, 1.0), size=26.0)
    add_light("Fill_Warm_Area", "AREA", (16, -24, 16), (62, 0, 25), 2600.0, (1.0, 0.82, 0.72), size=24.0)

    # Camera setup (placed behind viewport framing so it never obscures the view)
    cam_data = bpy.data.cameras.new("Showcase_Camera")
    cam_data.lens = 35
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("Showcase_Camera", cam_data)
    cam_obj.location = Vector((0.0, -45.0, 24.0))
    direction = Vector((0.0, 3.0, 2.0)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    studio_col.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    # Set all 3D Viewports to MATERIAL preview so glow & colors pop live
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                for space in area.spaces:
                    if space.type == "VIEW_3D":
                        space.shading.type = "MATERIAL"
                        space.clip_end = 500.0


def set_viewport_material_and_frame(target_loc=(0.0, 2.0, 3.0), eye_loc=(0.0, -36.0, 20.0)):
    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                for space in area.spaces:
                    if space.type == "VIEW_3D":
                        space.shading.type = "MATERIAL"
                        space.clip_end = 500.0
                        r3d = space.region_3d
                        if r3d:
                            r3d.view_location = Vector(target_loc)
                            vec = Vector(eye_loc) - Vector(target_loc)
                            r3d.view_distance = vec.length
                            r3d.view_rotation = vec.to_track_quat("Z", "Y")


# ============================================================================
# ORGANIC GEOMETRY PRIMITIVES (bmesh)
# ============================================================================

def add_loft_tube(
    name: str,
    points,
    radii,
    mat,
    segments: int = 12,
    cap_ends: bool = True,
    flatten_x: float = 1.0,
    flatten_y: float = 1.0,
    twist: float = 0.0,
    smooth: bool = True,
):
    """Builds a smooth tapered 3D tube lofted along a spline of 3D points."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    assert n >= 2, "Need at least 2 points for loft tube"
    if isinstance(radii, (int, float)):
        rads = [float(radii)] * n
    else:
        rads = [float(r) for r in radii]

    bm = bmesh.new()
    rings = []
    prev_up = Vector((0.0, 0.0, 1.0))

    for i in range(n):
        if i == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[i + 1] - pts[i - 1]).normalized()
        if tangent.length < 1e-6:
            tangent = Vector((0.0, 0.0, 1.0))

        # Parallel transport frame to avoid twisting glitches
        side = tangent.cross(prev_up)
        if side.length < 1e-4:
            alt = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.8 else Vector((0.0, 1.0, 0.0))
            side = tangent.cross(alt)
        side.normalize()
        up = side.cross(tangent).normalized()
        prev_up = up

        r = max(rads[i], 0.002)
        tw = twist * (i / max(n - 1, 1))
        ring = []
        for s in range(segments):
            ang = (s / segments) * 2.0 * math.pi + tw
            lx = math.cos(ang) * r * flatten_x
            ly = math.sin(ang) * r * flatten_y
            pos = pts[i] + side * lx + up * ly
            ring.append(bm.verts.new(pos))
        rings.append(ring)

    for i in range(n - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(segments):
            sn = (s + 1) % segments
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    if cap_ends:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    return _create_mesh_obj(name, bm, mat=mat, smooth=smooth)


def add_curved_blade(
    name: str,
    length: float = 1.6,
    width: float = 0.085,
    thickness: float = 0.022,
    curve_back: float = 0.14,
    slices: int = 18,
    mat=None,
    jagged_notches: int = 0,
    double_edge: bool = False,
):
    """
    Creates an authentic beveled curved blade growing along +Z, sharp edge facing -Y/+Y.
    Cross-section has 4 vertices (spine, left flat, sharp edge, right flat) or diamond if double_edge.
    """
    bm = bmesh.new()
    rings = []
    for i in range(slices + 1):
        t = i / slices
        z = t * length
        # Sori curve bends toward +Y as z rises
        y_off = (t ** 1.8) * curve_back
        # Taper towards kissaki tip cleanly in the final 22%
        w_taper = 1.0
        th_taper = 1.0 - t * 0.45
        if t > 0.78:
            tip_f = (t - 0.78) / 0.22
            w_taper = max(0.05, math.cos(tip_f * math.pi * 0.48))
            th_taper = max(0.12, th_taper * (1.0 - tip_f * 0.8))

        w = width * w_taper
        th = thickness * th_taper

        # Optional Kenpachi battle notches along the cutting edge (-Y side)
        notch = 0.0
        if jagged_notches > 0 and 0.12 < t < 0.88:
            phase = (t - 0.12) / 0.76 * jagged_notches * math.pi * 2.0
            if math.sin(phase) > 0.45:
                notch = w * 0.36

        if double_edge:
            v_front = bm.verts.new((0.0, y_off - (w * 0.5 - notch), z))
            v_right = bm.verts.new((th * 0.5, y_off, z))
            v_back = bm.verts.new((0.0, y_off + w * 0.5, z))
            v_left = bm.verts.new((-th * 0.5, y_off, z))
            rings.append([v_front, v_right, v_back, v_left])
        else:
            # Katana cross-section: flat back spine (+Y), bevel ridge (shinogi), razor edge (-Y)
            v_edge = bm.verts.new((0.0, y_off - (w * 0.58 - notch), z))
            v_shin_r = bm.verts.new((th * 0.52, y_off + w * 0.15, z))
            v_spine_r = bm.verts.new((th * 0.38, y_off + w * 0.42, z))
            v_spine_l = bm.verts.new((-th * 0.38, y_off + w * 0.42, z))
            v_shin_l = bm.verts.new((-th * 0.52, y_off + w * 0.15, z))
            rings.append([v_edge, v_shin_r, v_spine_r, v_spine_l, v_shin_l])

    m = len(rings[0])
    for i in range(slices):
        r0 = rings[i]
        r1 = rings[i + 1]
        for k in range(m):
            kn = (k + 1) % m
            bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))

    # Cap base and converge tip
    bm.faces.new(list(reversed(rings[0])))
    tip_pt = Vector((0.0, curve_back + width * 0.12, length + 0.04))
    tip_v = bm.verts.new(tip_pt)
    top_r = rings[-1]
    for k in range(m):
        kn = (k + 1) % m
        bm.faces.new((top_r[k], top_r[kn], tip_v))

    return _create_mesh_obj(name, bm, mat=mat, smooth=False)


def add_beveled_box(name: str, size, location, mat, bevel_width: float = 0.02, segments: int = 2, rotation=(0, 0, 0), smooth: bool = True):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel_width > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_width, segments=segments, affect="EDGES", clamp_overlap=True)
    obj = _create_mesh_obj(name, bm, mat=mat, smooth=smooth, location=location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    return obj


def add_tapered_cyl(name: str, r_bottom: float, r_top: float, height: float, location, mat, segments: int = 16, rotation=(0, 0, 0), smooth: bool = True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=r_bottom, radius2=r_top, depth=height)
    obj = _create_mesh_obj(name, bm, mat=mat, smooth=smooth, location=location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    return obj


def add_torus_ring(name: str, major_r: float, minor_r: float, location, mat, major_seg: int = 24, minor_seg: int = 10, rotation=(0, 0, 0), flatten_z: float = 1.0):
    pts = []
    for i in range(major_seg):
        a = (i / major_seg) * 2.0 * math.pi
        pts.append(Vector((math.cos(a) * major_r, math.sin(a) * major_r, 0.0)))
    bm = bmesh.new()
    rings = []
    for i in range(major_seg):
        p = pts[i]
        rad_dir = p.normalized()
        up = Vector((0.0, 0.0, 1.0))
        ring = []
        for j in range(minor_seg):
            b = (j / minor_seg) * 2.0 * math.pi
            pos = p + rad_dir * (math.cos(b) * minor_r) + up * (math.sin(b) * minor_r * flatten_z)
            ring.append(bm.verts.new(pos))
        rings.append(ring)
    for i in range(major_seg):
        inext = (i + 1) % major_seg
        for j in range(minor_seg):
            jnext = (j + 1) % minor_seg
            bm.faces.new((rings[i][j], rings[inext][j], rings[inext][jnext], rings[i][jnext]))
    obj = _create_mesh_obj(name, bm, mat=mat, smooth=True, location=location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    return obj


def add_sphere_sculpt(name: str, radius: float, scale_xyz, location, mat, u_seg: int = 18, v_seg: int = 12, rotation=(0, 0, 0), smooth: bool = True, crater_seed: int = 0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u_seg, v_segments=v_seg, radius=radius)
    sx, sy, sz = scale_xyz
    for v in bm.verts:
        p = v.co
        if crater_seed != 0:
            # Faceted rocky asteroid craters & ridges
            n1 = math.sin(p.x * 2.3 + crater_seed) * math.cos(p.y * 2.1 - crater_seed) * math.sin(p.z * 2.7)
            n2 = math.cos(p.x * 4.5 - p.z * 3.8 + crater_seed) * 0.08
            disp = 1.0 + n1 * 0.16 + n2
            v.co = Vector((p.x * sx * disp, p.y * sy * disp, p.z * sz * disp))
        else:
            v.co = Vector((p.x * sx, p.y * sy, p.z * sz))
    obj = _create_mesh_obj(name, bm, mat=mat, smooth=smooth, location=location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    return obj


def add_star_prism(name: str, points_count: int, outer_r: float, inner_r: float, thickness: float, location, mat, rotation=(0, 0, 0)):
    """Creates a clean crisp star/shuriken/sun-emblem prism."""
    bm = bmesh.new()
    top_ring = []
    bot_ring = []
    total = points_count * 2
    for i in range(total):
        ang = (i / total) * 2.0 * math.pi
        r = outer_r if i % 2 == 0 else inner_r
        x = math.cos(ang) * r
        y = math.sin(ang) * r
        top_ring.append(bm.verts.new((x, y, thickness * 0.5)))
        bot_ring.append(bm.verts.new((x, y, -thickness * 0.5)))
    for i in range(total):
        inext = (i + 1) % total
        bm.faces.new((bot_ring[i], bot_ring[inext], top_ring[inext], top_ring[i]))
    bm.faces.new(top_ring)
    bm.faces.new(list(reversed(bot_ring)))
    obj = _create_mesh_obj(name, bm, mat=mat, smooth=False, location=location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    return obj


# ============================================================================
# SHOWCASE PEDESTAL + JOIN + AUTO-DECIMATE + FBX EXPORT
# ============================================================================

def create_pedestal(name: str, x: float, y: float, radius: float = 1.15, height: float = 0.25):
    studio_col = get_or_create_collection("Studio_Setup")
    ped_mat = make_mat("Studio_Pedestal", (0.09, 0.1, 0.14), metallic=0.65, roughness=0.28)
    rim_mat = make_mat("Studio_PedestalRim", (0.25, 0.72, 1.0), metallic=0.2, roughness=0.2, emission_color=(0.25, 0.78, 1.0), emission_strength=1.8)
    base = add_tapered_cyl(f"Ped_{name}", radius, radius * 0.9, height, (x, y, height * 0.5), ped_mat, segments=24, smooth=False)
    rim = add_torus_ring(f"PedRim_{name}", radius * 0.92, 0.035, (x, y, height + 0.01), rim_mat, major_seg=28, minor_seg=8)
    link_to_collection(base, studio_col)
    link_to_collection(rim, studio_col)


def _count_tris(obj) -> int:
    return sum(max(1, len(p.vertices) - 2) for p in obj.data.polygons)


def finalize_and_export(
    parts,
    model_name: str,
    category: str,  # "weapons" or "skills"
    gallery_pos,
    gallery_rot=(0.0, 0.0, 0.0),
    gallery_scale: float = 1.0,
    pedestal_radius: float = 0.0,
):
    """
    Joins `parts` into one clean multi-material mesh object `model_name`,
    auto-decimates if > 9,000 triangles (for Roblox MeshPart < 10k limit),
    exports FBX at world origin (0,0,0), then places in Showcase Gallery.
    """
    valid = [p for p in parts if p is not None and p.type == "MESH"]
    assert len(valid) > 0, f"No valid mesh parts for {model_name}"

    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    bpy.ops.object.select_all(action="DESELECT")
    for p in valid:
        p.select_set(True)
    bpy.context.view_layer.objects.active = valid[0]
    if len(valid) > 1:
        bpy.ops.object.join()

    obj = bpy.context.view_layer.objects.active
    obj.name = model_name
    obj.data.name = model_name + "_Mesh"

    # Apply all transforms so vertex coords are in true world space, then shift
    # bottom-center XY-centroid / min-Z cleanly to origin (0, 0, 0) for Roblox & pedestals
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(obj.data.vertices) > 0:
        zs = [v.co.z for v in obj.data.vertices]
        xs = [v.co.x for v in obj.data.vertices]
        ys = [v.co.y for v in obj.data.vertices]
        min_z = min(zs)
        mid_x = 0.5 * (min(xs) + max(xs))
        mid_y = 0.5 * (min(ys) + max(ys))
        # Preserve grip pivot on upright/short weapons when close to origin, center bulky skills
        if category == "skills":
            shift = Vector((-mid_x, -mid_y, -min_z))
        else:
            shift = Vector((0.0, 0.0, -min(0.0, min_z)))
        for v in obj.data.vertices:
            v.co += shift
        obj.data.update()

    # Check triangle budget (< 9,200 tris for Roblox MeshPart safety)
    tris = _count_tris(obj)
    if tris > 9000:
        ratio = 8200.0 / float(tris)
        mod = obj.modifiers.new(name="RobloxTriLimit", type="DECIMATE")
        mod.ratio = max(0.15, min(0.95, ratio))
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        tris = _count_tris(obj)

    # Export clean FBX centered at (0, 0, 0)
    out_dir = WEAPONS_DIR if category == "weapons" else SKILLS_DIR
    fbx_path = os.path.join(out_dir, f"{model_name}.fbx")

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        apply_scale_options="FBX_SCALE_ALL",
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        add_leaf_bones=False,
    )

    # Place in Showcase Gallery (rotate around center after grounding if requested)
    col_name = "Showcase_Weapons" if category == "weapons" else "Showcase_Skills"
    col = get_or_create_collection(col_name)
    link_to_collection(obj, col)
    obj.location = Vector(gallery_pos)
    obj.rotation_euler = Euler(gallery_rot, "XYZ")
    obj.scale = Vector((gallery_scale, gallery_scale, gallery_scale))

    # Re-ensure tilted gallery objects don't dip below their pedestal top in Showcase view
    if gallery_rot != (0.0, 0.0, 0.0):
        bpy.context.view_layer.update()
        mat_w = obj.matrix_world
        min_wz = min((mat_w @ v.co).z for v in obj.data.vertices)
        if min_wz < gallery_pos[2]:
            obj.location.z += (gallery_pos[2] - min_wz)

    if pedestal_radius > 0.0:
        create_pedestal(model_name, gallery_pos[0], gallery_pos[1], radius=pedestal_radius)

    size_bytes = os.path.getsize(fbx_path) if os.path.exists(fbx_path) else 0
    print(f"[EXPORTED] {model_name:28s} | tris={tris:5d} | {size_bytes:7d} bytes -> {fbx_path}")
    return {"name": model_name, "category": category, "tris": tris, "path": fbx_path, "bytes": size_bytes}
