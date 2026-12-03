"""Rigs the bald, unclothed base athlete (D:/imagens/modelo-sem-roupa.glb).

Run (from the project root):
    blender --background --factory-startup --python tools/blender/rig_atleta_corpo.py -- <in.glb> <out.glb> <atleta_referencia.glb>

1. Welds and reduces the 1.5M-triangle sculpt to TARGET_TRIS.
2. Measures the joints from the body itself (centerlines of arm and leg
   cross-sections, torso midline) and builds the game's 20-bone skeleton with
   the same names, parents and order as atleta_experimental.glb, so
   game/avatar/athlete_motion.gd drives it unchanged.
3. Skins with Blender's automatic (heat) weights.
4. Stores the rest position in two UV layers for the game's shaders:
   UV0 "RestXZ" = (x, height), UV1 "RestDepth" = (forward, 0), Godot avatar
   space in meters (glTF flips V, hence the 1 - v).

tools/normalize_atleta_chibi.gd rebuilds the rest pose in Godot afterwards.
Design record: design/atleta-chibi-plano.md.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import itens_atleta  # noqa: E402  (shop items, built on this body)

TARGET_TRIS = 40000
WELD_DISTANCE = 0.0001
SLAB = 0.012              # half thickness of the cross-sections used for centerlines
SHOULDER_X = 0.115        # where the upper arm bone starts, inside the shoulder
ELBOW_FRACTION = 0.58     # elbow position along shoulder→wrist (old rig: 0.105 / 0.172 ≈ 0.61)
HAND_LENGTH = 0.085       # wrist to fingertip of the old rig's hand bone
HIP_Z = 0.375
SPINE_Z = 0.47
CHEST_Z = 0.55
NECK_Z = 0.625
KNEE_Z = 0.225
ANKLE_Z = 0.075

PARENTS = {
    "Hips": None, "Spine": "Hips", "Chest": "Spine", "Head": "Chest",
    "UpperArm.L": "Chest", "Forearm.L": "UpperArm.L", "Hand.L": "Forearm.L",
    "WristBlend.L": "Forearm.L", "ElbowBlend.L": "UpperArm.L",
    "UpperArm.R": "Chest", "Forearm.R": "UpperArm.R", "Hand.R": "Forearm.R",
    "WristBlend.R": "Forearm.R", "ElbowBlend.R": "UpperArm.R",
    "Thigh.L": "Hips", "Shin.L": "Thigh.L", "Foot.L": "Shin.L",
    "Thigh.R": "Hips", "Shin.R": "Thigh.R", "Foot.R": "Shin.R",
}
DEFORM = {n for n in PARENTS if "Blend" not in n}


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def select_only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def reduce(obj):
    select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=WELD_DISTANCE)
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.object.mode_set(mode="OBJECT")
    dec = obj.modifiers.new("Decimate", "DECIMATE")
    dec.ratio = min(1.0, TARGET_TRIS / triangles(obj))
    dec.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=dec.name)
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))


def centroid(points):
    return sum(points, Vector()) / len(points) if points else None


def slab(verts, axis_point, axis_dir, keep=lambda v: True):
    """Vertices within SLAB of the plane through axis_point normal to axis_dir."""
    return [v for v in verts if abs((v - axis_point).dot(axis_dir)) < SLAB and keep(v)]


def measure_joints(verts):
    """Joint positions (Blender space, Z up, -Y front) measured from the mesh."""
    j = {}
    torso = lambda z: centroid([v for v in verts if abs(v.z - z) < SLAB and abs(v.x) < 0.07])
    for name, z in (("Hips", HIP_Z), ("Spine", SPINE_Z), ("Chest", CHEST_Z), ("Head", NECK_Z)):
        c = torso(z)
        j[name] = Vector((0.0, c.y, z))
    for side, sign in (("L", -1.0), ("R", 1.0)):
        # Arm: tip = outermost vertex; centerline from slabs along the arm.
        arm = [v for v in verts if sign * v.x > 0.13 and 0.38 < v.z < 0.66]
        tip = max(arm, key=lambda v: sign * v.x)
        root = centroid([v for v in arm if abs(sign * v.x - 0.15) < SLAB])
        axis = (tip - root).normalized()
        wrist_guess = tip - axis * HAND_LENGTH
        wrist = centroid(slab(arm, wrist_guess, axis)) or wrist_guess
        shoulder_on_axis = root + axis * ((SHOULDER_X - sign * root.x) / (sign * axis.x))
        shoulder = centroid(slab([v for v in verts if 0.50 < v.z < 0.66], shoulder_on_axis, axis,
                                 lambda v: sign * v.x > 0.08)) or shoulder_on_axis
        shoulder.x = sign * SHOULDER_X
        elbow_guess = shoulder.lerp(wrist, ELBOW_FRACTION)
        elbow = centroid(slab(arm, elbow_guess, (wrist - shoulder).normalized())) or elbow_guess
        j["UpperArm." + side], j["Forearm." + side], j["Hand." + side] = shoulder, elbow, wrist
        j["ElbowBlend." + side], j["WristBlend." + side] = elbow.copy(), wrist.copy()
        j["_tip." + side] = tip
        leg = [v for v in verts if sign * v.x > 0.005 and v.z < 0.36]
        for name, z in (("Thigh", HIP_Z - 0.01), ("Shin", KNEE_Z), ("Foot", ANKLE_Z)):
            band = [v for v in leg if abs(v.z - z) < SLAB] or [v for v in leg if abs(v.z - 0.33) < SLAB]
            c = centroid(band)
            if name == "Foot":
                # The ankle sits over the heel, not over the whole foot.
                c = centroid([v for v in band if v.y > c.y - 0.01]) or c
            j[f"{name}.{side}"] = Vector((c.x, c.y, z))
        toes = [v for v in leg if v.z < 0.04]
        j["_toe." + side] = min(toes, key=lambda v: v.y)
    j["_top"] = Vector((0.0, j["Head"].y, max(v.z for v in verts)))
    # The sculpt is symmetric; slabs near the crotch are not. Average the sides.
    for key in [k for k in j if k.endswith(".L")]:
        left, right = j[key], j[key[:-1] + "R"]
        x, y, z = (abs(left.x) + abs(right.x)) * 0.5, (left.y + right.y) * 0.5, (left.z + right.z) * 0.5
        j[key], j[key[:-1] + "R"] = Vector((-x, y, z)), Vector((x, y, z))
    return j


def tail_of(name, j):
    side = name[-1]
    if name == "Hips":
        return j["Spine"]
    if name == "Spine":
        return j["Chest"]
    if name == "Chest":
        return j["Head"]
    if name == "Head":
        return j["_top"]
    if name.startswith("UpperArm"):
        return j["Forearm." + side]
    if name.startswith("Forearm"):
        return j["Hand." + side]
    if name.startswith("Hand"):
        return j["_tip." + side]
    if name.startswith("Thigh"):
        return j["Shin." + side]
    if name.startswith("Shin"):
        return j["Foot." + side]
    if name.startswith("Foot"):
        return j["_toe." + side]
    if name.startswith("ElbowBlend"):
        return j["Forearm." + side].lerp(j["Hand." + side], 0.3)
    return j["Hand." + side].lerp(j["_tip." + side], 0.3)


def build_armature(j):
    data = bpy.data.armatures.new("Atleta")
    arm = bpy.data.objects.new("Atleta", data)
    bpy.context.scene.collection.objects.link(arm)
    select_only(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = {}
    for name in PARENTS:
        b = data.edit_bones.new(name)
        b.head = j[name]
        b.tail = tail_of(name, j)
        if (b.tail - b.head).length < 0.01:
            b.tail = b.head + Vector((0, 0, 0.03))
        b.use_deform = name in DEFORM
        bones[name] = b
    for name, parent in PARENTS.items():
        if parent:
            bones[name].parent = bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def godot(p):
    return (round(p.x, 4), round(p.z, 4), round(-p.y, 4))


def add_rest_uvs(obj):
    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    xz = mesh.uv_layers.new(name="RestXZ")
    depth = mesh.uv_layers.new(name="RestDepth")
    mw = obj.matrix_world
    for loop in mesh.loops:
        p = mw @ mesh.vertices[loop.vertex_index].co
        xz.data[loop.index].uv = (p.x, 1.0 - p.z)
        depth.data[loop.index].uv = (-p.y, 1.0)




# ------------------------------------------------------------- clothing ---
SHIRT_GAP = 0.010         # jersey distance from the skin
SHORTS_GAP = 0.012
CLOTH_THICKNESS = 0.003
SHOE_COVER = 0.062        # body skin below this is inside every shoe (the low-top too); removed
LOW_SHOE_TOP = 0.07       # the low-top sneakers are the high-tops cut here
ARMHOLE_X = 0.118         # armhole edge at the armpit, distance from the midline
ARMHOLE_SLANT = 0.38      # the edge moves this much inward per meter upward (narrow strap)
ARMPIT_BELOW_SHOULDER = 0.07
TOP_ABOVE_NECK = 0.035     # top cut above the neck joint: removes only the head
NECKLINE_DROP = 0.015     # neckline depth under the neck joint at the sides
NECKLINE_TILT = 0.45      # how much deeper the neckline is at the front
NECKLINE_HALF_WIDTH = 0.056  # the neck hole spans |x| < this; straps sit outside it
SHORTS_WAIST_ABOVE_HIP = 0.055
SHORTS_HEM_ABOVE_KNEE = 0.040
SHOE_MARGIN = 1.06        # shoe sole footprint over the bare foot's footprint
REF_SHOE_TOP = 0.128      # top of the high-top in the reference model
CUT_MARGIN = 0.025        # faces this far outside a cut are kept so the cut has geometry


def plane(point, normal):
    """(point, unit normal); the normal points into the kept side."""
    return Vector(point), Vector(normal).normalized()


def shirt_planes(j):
    """Outer cuts of the jersey: hem, top and the two armholes.

    The top cut sits above the neck: it only removes the head, so the straps
    follow the sloping shoulder instead of ending in a flat ledge. The
    armhole leans inward going up, so each strap ends on top of the shoulder,
    before the arm begins.
    """
    hem = plane((0, 0, j["Hips"].z - 0.005), (0, 0, 1))
    top = plane((0, 0, j["Head"].z + TOP_ABOVE_NECK), (0, 0, -1))
    out = [hem, top]
    armpit_z = j["UpperArm.L"].z - ARMPIT_BELOW_SHOULDER
    for sign in (-1.0, 1.0):
        out.append(plane((sign * ARMHOLE_X, 0.0, armpit_z), (-sign, 0.0, -ARMHOLE_SLANT)))
    return out


def neck_cuts(j):
    """U-shaped neckline: the tilted plane only between the two side walls,
    so the straps over the shoulders stay. Normals point into the kept side."""
    tilted = plane(j["Head"] - Vector((0.0, 0.0, NECKLINE_DROP)), (0.0, -NECKLINE_TILT, -1.0))
    walls = [plane((NECKLINE_HALF_WIDTH, 0, 0), (1, 0, 0)), plane((-NECKLINE_HALF_WIDTH, 0, 0), (-1, 0, 0))]
    return tilted, walls


def neck_distance(p, j):
    """Positive outside the neck hole, negative inside it."""
    (point, normal), walls = neck_cuts(j)
    below = (p - point).dot(normal)
    beside = abs(p.x) - NECKLINE_HALF_WIDTH
    return max(below, beside)


def shorts_planes(j):
    waist, hem = shorts_bounds(j)
    return [plane((0, 0, waist), (0, 0, -1)), plane((0, 0, hem), (0, 0, 1))]


def plane_distance(p, planes):
    return min((p - point).dot(normal) for point, normal in planes)


def shirt_trim(p, j):
    return max(0.0, min(plane_distance(p, shirt_planes(j)), neck_distance(p, j)))


def shorts_bounds(j):
    return j["Hips"].z + SHORTS_WAIST_ABOVE_HIP, j["Shin.L"].z + SHORTS_HEM_ABOVE_KNEE


def shorts_trim(p, j):
    return max(0.0, plane_distance(p, shorts_planes(j)))


def garment(body, name, planes, gap, max_x, j=None):
    """Copy of the body cut by planes (clean edges), pushed out and given thickness.
    With j, the jersey's U neckline is cut too."""
    mesh = body.data.copy()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    coarse = [f for f in bm.faces if abs(f.calc_center_median().x) > max_x
              or plane_distance(f.calc_center_median(), planes) < -CUT_MARGIN]
    bmesh.ops.delete(bm, geom=coarse, context="FACES")
    for point, normal in planes:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6,
                               plane_co=point, plane_no=normal, clear_inner=True)
    if j is not None:
        # Slice along every neckline wall without removing anything, then drop
        # the faces inside the hole: each edge of the hole is an exact cut.
        tilted, walls = neck_cuts(j)
        for point, normal in [tilted] + walls:
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6,
                                   plane_co=point, plane_no=normal)
        hole = [f for f in bm.faces if neck_distance(f.calc_center_median(), j) < 0.0]
        bmesh.ops.delete(bm, geom=hole, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    itens_atleta.offset_smooth(bm, gap)
    bm.to_mesh(mesh)
    bm.free()
    obj.vertex_groups.clear()
    select_only(obj)
    mod = obj.modifiers.new("Solidify", "SOLIDIFY")
    mod.thickness = CLOTH_THICKNESS
    mod.offset = -1.0
    mod.use_quality_normals = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def copy_weights(target, body):
    """Skin weights from the nearest point of the body surface."""
    select_only(target)
    mod = target.modifiers.new("Pesos", "DATA_TRANSFER")
    mod.object = body
    mod.use_vert_data = True
    mod.data_types_verts = {"VGROUP_WEIGHTS"}
    mod.vert_mapping = "POLYINTERP_NEAREST"
    bpy.ops.object.datalayout_transfer(modifier=mod.name)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def rigid_weights(obj, bone_of):
    obj.vertex_groups.clear()
    groups = {}
    for v in obj.data.vertices:
        bone = bone_of(obj.matrix_world @ v.co)
        if bone not in groups:
            groups[bone] = obj.vertex_groups.new(name=bone)
        groups[bone].add([v.index], 1.0, "REPLACE")


def set_uvs(obj, extra):
    """UV0 = rest (x, height); UV1 = (rest Blender y, extra(p)). See add_rest_uvs."""
    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    xz = mesh.uv_layers.new(name="RestXZ")
    second = mesh.uv_layers.new(name="RestY")
    for loop in mesh.loops:
        p = obj.matrix_world @ mesh.vertices[loop.vertex_index].co
        xz.data[loop.index].uv = (p.x, 1.0 - p.z)
        second.data[loop.index].uv = (p.y, 1.0 - extra(p))


def import_reference_parts(path):
    """Shoes and the sculpted afro from the reduced reference athlete (baked atlas)."""
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.context.scene.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    for o in meshes:
        world = o.matrix_world.copy()
        o.modifiers.clear()
        o.parent = None
        o.matrix_world = world
        select_only(o)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    parts = {o.data.materials[0].name.split(".")[0]: o for o in meshes if o.data.materials}
    for o in new:
        if o.type != "MESH" or not o.data.materials:
            bpy.data.objects.remove(o)   # armature, and a stray untextured Icosphere
    return parts


def bbox_of(points):
    return (Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points))),
            Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points))))


def head_box(verts, neck_z):
    return bbox_of([v for v in verts if v.z > neck_z])


def build_shoes(parts, body_verts):
    """Every reference face below the shoe top (except skin and head parts)
    becomes the shoe, moved onto the new feet and resized to cover them."""
    bm = bmesh.new()
    material = None
    for name, obj in parts.items():
        if name in ("Recanto_Skin", "Recanto_Hair", "Recanto_Couro", "Recanto_Rosto"):
            continue
        part = bmesh.new()
        part.from_mesh(obj.data)
        bmesh.ops.delete(part, geom=[f for f in part.faces if max(v.co.z for v in f.verts) > REF_SHOE_TOP], context="FACES")
        if part.faces and material is None:
            material = obj.data.materials[0]
        mesh = bpy.data.meshes.new("tmp")
        part.to_mesh(mesh)
        part.free()
        bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for side, sign in (("L", -1.0), ("R", 1.0)):
        shoe = [v for v in bm.verts if v.co.x * sign > 0]
        foot = [v for v in body_verts if v.x * sign > 0 and v.z < 0.04]
        s_lo, s_hi = bbox_of([v.co for v in shoe])
        f_lo, f_hi = bbox_of(foot)
        sx = (f_hi.x - f_lo.x) * SHOE_MARGIN / (s_hi.x - s_lo.x)
        sy = (f_hi.y - f_lo.y) * SHOE_MARGIN / (s_hi.y - s_lo.y)
        s_c, f_c = (s_lo + s_hi) * 0.5, (f_lo + f_hi) * 0.5
        for v in shoe:
            v.co = Vector((f_c.x + (v.co.x - s_c.x) * sx, f_c.y + (v.co.y - s_c.y) * sy, v.co.z))
        print("CORPO_SHOE", side, "scale_xy", round(sx, 3), round(sy, 3))
    mesh = bpy.data.meshes.new("Tenis")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.clear()
    material.name = "Recanto_Shoes"
    mesh.materials.append(material)
    mesh.polygons.foreach_set("material_index", [0] * len(mesh.polygons))
    obj = bpy.data.objects.new("Tenis", mesh)
    bpy.context.scene.collection.objects.link(obj)
    rigid_weights(obj, lambda p: "Foot.L" if p.x < 0 else "Foot.R")
    return obj


def build_afro(parts, ref_verts, body_verts, j):
    """The reference's sculpted afro, carried from its head box onto the new one."""
    hair = parts["Recanto_Hair"]
    neck = j["Head"].z + 0.03
    o_lo, o_hi = head_box(ref_verts, neck)
    n_lo, n_hi = head_box(body_verts, neck)
    scale = Vector(((n_hi.x - n_lo.x) / (o_hi.x - o_lo.x), (n_hi.y - n_lo.y) / (o_hi.y - o_lo.y), (n_hi.z - n_lo.z) / (o_hi.z - o_lo.z)))
    o_c, n_c = (o_lo + o_hi) * 0.5, (n_lo + n_hi) * 0.5
    for v in hair.data.vertices:
        d = v.co - o_c
        v.co = n_c + Vector((d.x * scale.x, d.y * scale.y, d.z * scale.z))
    hair.name = "CabeloAfro"
    rigid_weights(hair, lambda p: "Head")
    print("CORPO_AFRO scale", tuple(round(c, 3) for c in scale))
    return hair


def bind(obj, arm):
    obj.parent = arm
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm


def print_skull(body_verts, j):
    """Skull ellipsoid; tools/blender/build_cabelos_corpo.py (CENTER, RADII) uses it."""
    neck = j["Head"].z + 0.03
    head = [v for v in body_verts if v.z > neck]
    lo_z, hi_z = min(v.z for v in head), max(v.z for v in head)
    cz = (lo_z + hi_z) * 0.5
    rz = (hi_z - lo_z) * 0.5
    above_ears = [v for v in head if abs(v.z - (cz + 0.09)) < 0.01]
    rx = max(abs(v.x) for v in above_ears) / (1.0 - (0.09 / rz) ** 2) ** 0.5
    ys = [v.y for v in head]
    ry, cy = (max(ys) - min(ys)) * 0.5, (max(ys) + min(ys)) * 0.5
    print("CORPO_SKULL center_godot", godot(Vector((0.0, cy, cz))), "radii_godot", (round(rx, 4), round(rz, 4), round(ry, 4)))
    print("CORPO_FACE front_forward", round(-min(ys), 4))


# ---------------------------------------------------------- face shapes ---
# Shape keys driven by the wardrobe sliders (game/avatar/avatar_look.gd):
# Rosto_Largo / Rosto_Fino (face shape), Orelha_Grande / Orelha_Pequena (ears)
# and Nariz (nose size; the game keeps it half on by default).
FACE_WIDEN = 0.22          # jaw and cheeks widen by this fraction at full slider
FACE_CHIN_DROP = 0.03      # the narrow face also gets a longer chin (meters)
EAR_GROW, EAR_SHRINK = 0.45, -0.35
NOSE_HEIGHT = 0.755        # nose center height (between the drawn eyes and mouth)
NOSE_AMPLITUDE = 0.03      # how far the full nose stands out of the face
NOSE_RADIUS = 0.026


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def add_face_shapes(body, j):
    from mathutils.bvhtree import BVHTree
    mesh = body.data
    verts = [v.co.copy() for v in mesh.vertices]
    normals = [v.normal.copy() for v in mesh.vertices]
    neck = j["Head"].z + 0.03
    head = [p for p in verts if p.z > neck]
    cy = (min(p.y for p in head) + max(p.y for p in head)) * 0.5
    ears = {}
    for side, sign in (("L", -1.0), ("R", 1.0)):
        pts = [p for p in verts if sign * p.x > 0.212 and neck + 0.03 < p.z]
        center = sum(pts, Vector()) / len(pts)
        ears[sign] = (Vector((sign * 0.198, center.y, center.z)), center)
    tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    nose, _n, _i, _d = tree.ray_cast(Vector((0.0, -1.0, NOSE_HEIGHT)), Vector((0, 1, 0)))

    def ear_weight(p):
        sign = 1.0 if p.x > 0 else -1.0
        pivot, center = ears[sign]
        return smooth(0.198, 0.22, sign * p.x) * (1.0 - smooth(0.06, 0.1, abs(p.z - center.z)))

    def jaw_weight(p):
        # Strongest at the jaw, nothing at the eyes or at the jersey neckline.
        return smooth(0.84, 0.72, p.z) * smooth(0.655, 0.69, p.z) * (1.0 - ear_weight(p))

    shapes = {
        "Rosto_Largo": lambda p, n: Vector((p.x * FACE_WIDEN, (p.y - cy) * 0.03, 0.0)) * jaw_weight(p),
        "Rosto_Fino": lambda p, n: Vector((-p.x * FACE_WIDEN, 0.0, -FACE_CHIN_DROP * smooth(-0.02, -0.12, p.y - cy) * smooth(0.76, 0.68, p.z))) * jaw_weight(p),
        "Orelha_Grande": lambda p, n: (p - ears[1.0 if p.x > 0 else -1.0][0]) * EAR_GROW * ear_weight(p),
        "Orelha_Pequena": lambda p, n: (p - ears[1.0 if p.x > 0 else -1.0][0]) * EAR_SHRINK * ear_weight(p),
        "Nariz": lambda p, n: n * NOSE_AMPLITUDE * math.exp(-((p - nose).length / NOSE_RADIUS) ** 2) if p.y < cy - 0.1 else Vector(),
    }
    body.shape_key_add(name="Basis", from_mix=False)
    for name, offset in shapes.items():
        key = body.shape_key_add(name=name, from_mix=False)
        moved = 0
        for i, p in enumerate(verts):
            d = offset(p, normals[i])
            if d.length > 1e-6:
                key.data[i].co = p + d
                moved += 1
        print("CORPO_SHAPE", name, "vertices", moved)


def main():
    src, out, reference = sys.argv[sys.argv.index("--") + 1:][:3]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    body = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    # Bake the import transform into the mesh so object space = world space.
    select_only(body)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    body.parent = None
    body.name = "Corpo"
    reduce(body)
    print("CORPO_TRIS", triangles(body))
    verts = [v.co.copy() for v in body.data.vertices]
    j = measure_joints(verts)
    for name in PARENTS:
        print("CORPO_JOINT %-13s %s" % (name, godot(j[name])))
    print_skull(verts, j)
    for img in list(bpy.data.images):
        bpy.data.images.remove(img)

    # Clothing and shop items are cut from the full body, before the skin
    # hidden in the shoes is removed. Every optional part is "Item__<part>";
    # the defaults are top_tank, bottom_shorts, socks_high and shoes_high.
    materials = {n: bpy.data.materials.new(n) for n in ("Recanto_Skin", "Recanto_Socks", "Recanto_Uniform")}
    shirt = garment(body, "Item__top_tank", shirt_planes(j), SHIRT_GAP, 0.2, j)
    shorts = garment(body, "Item__bottom_shorts", shorts_planes(j), SHORTS_GAP, 0.2)
    cloth, rigid = itens_atleta.build_items(body, j)

    parts = import_reference_parts(reference)
    ref_verts = [v.co.copy() for name, o in parts.items() if name != "Recanto_Hair" for v in o.data.vertices]
    shoes = build_shoes(parts, verts)
    shoes.name = "Item__shoes_high"
    low = itens_atleta.low_shoes(shoes, LOW_SHOE_TOP)
    rigid_weights(low, lambda p: "Foot.L" if p.x < 0 else "Foot.R")
    afro = build_afro(parts, ref_verts, verts, j)
    for obj in list(parts.values()):
        if obj != afro:
            bpy.data.objects.remove(obj)

    # Body: one skin material; skin always hidden inside the shoes is removed.
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(v.co.z for v in f.verts) < SHOE_COVER], context="FACES")
    bm.to_mesh(body.data)
    bm.free()
    body.data.materials.clear()
    body.data.materials.append(materials["Recanto_Skin"])
    for obj in (shirt, shorts):
        obj.data.materials.clear()
        obj.data.materials.append(materials["Recanto_Uniform"])
        obj.data.polygons.foreach_set("material_index", [0] * len(obj.data.polygons))
    for obj, _trim, material in cloth:
        obj.data.materials.clear()
        obj.data.materials.append(materials.get(material) or bpy.data.materials.get(material) or bpy.data.materials.new(material))
        obj.data.polygons.foreach_set("material_index", [0] * len(obj.data.polygons))
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    add_rest_uvs(body)
    set_uvs(shirt, lambda p: shirt_trim(p, j))
    set_uvs(shorts, lambda p: shorts_trim(p, j))
    for obj, trim, _m in cloth:
        set_uvs(obj, trim)
    for obj, _bone in rigid:
        set_uvs(obj, lambda p: 0.0)

    add_face_shapes(body, j)
    arm = build_armature(j)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    weighted = sum(1 for v in body.data.vertices if v.groups and sum(g.weight for g in v.groups) > 1e-4)
    print("CORPO_WEIGHTED", weighted, "of", len(body.data.vertices))
    deforming = [shirt, shorts] + [o for o, _t, _m in cloth]
    for obj in deforming:
        copy_weights(obj, body)
    for obj, bone in rigid:
        rigid_weights(obj, lambda p, b=bone: b)
    for obj in deforming + [shoes, low, afro] + [o for o, _b in rigid]:
        bind(obj, arm)
        print("CORPO_PART", obj.name, triangles(obj), "groups", len(obj.vertex_groups))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
    print("CORPO_EXPORTED", out)


if __name__ == "__main__":
    main()
