"""Builds the chibi athlete procedurally and exports it as a skinned GLB.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_atleta_chibi.py -- game/avatar/atleta_chibi.glb

The skeleton reuses the joint positions of the current athlete rig
(game/avatar/atleta_experimental.glb) so game/avatar/athlete_motion.gd keeps
working unchanged. tools/normalize_atleta_chibi.gd then rebuilds the rest
pose in Godot. Design record: design/atleta-chibi-plano.md, Etapa 1.

Coordinates: Blender Z-up, character faces -Y, ground at z = 0, meters.
Every radius below is the VISIBLE size of the shape (see Blob).
"""

import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

# ---------------------------------------------------------------- tuning ---
# Every proportion lives here; change a value and re-run.
HEAD_HEIGHT = 0.37          # skull only; hair adds volume (old model ~0.49 with hair)
HEAD_WIDTH = 0.37
HEAD_DEPTH = 0.34
HEAD_BOTTOM = 0.600         # chin height above the ground
NECK_RADIUS = 0.042
CHEST = (0.110, 0.076, 0.078)    # visible half-sizes x, y, z
WAIST = (0.104, 0.072, 0.075)
PELVIS = (0.108, 0.074, 0.070)
UPPER_ARM_RADIUS = 0.037
FOREARM_RADIUS = 0.032
THIGH_RADIUS = 0.052
SHIN_RADIUS = 0.041
SHIRT_GAP = 0.017           # jersey hangs over the shorts
SHORTS_GAP = 0.010
SHORTS_HEM_ABOVE_KNEE = 0.045
SOCK_TOP = 0.150
CLOTH_THICKNESS = 0.004
ARMHOLE_RADIUS = 0.062      # tank-top armhole opening
NECKLINE_RADIUS = 0.064
NECKLINE_TILT = 0.45        # forward lean of the neckline: deeper at the front
HAIR_CURLS = 90             # afro sample: curl budget split over two layers
HAIR_CURL_RADIUS = 0.050
HAIR_LIFT = 0.030           # how far curls sit outside the skull
METABALL_RESOLUTION = 0.004
VOXEL_SIZE = 0.004
BODY_TRIS = 16000
WEIGHT_POWER = 6.0

# ------------------------------------------------------ skeleton (meters) --
# Old rig joints in Godot skeleton space (x, y, z) with -z up and +y forward.
# Converted below with to_blender(): (x, -y, -z).
OLD_JOINTS = {
    "Hips": (0.0, 0.035, -0.380),
    "Spine": (0.0, 0.038, -0.470),
    "Chest": (0.0, 0.027, -0.550),
    "Head": (0.0, 0.020, -0.630),
    "UpperArm.L": (-0.135, 0.039, -0.550),
    "Forearm.L": (-0.220, 0.055, -0.490),
    "Hand.L": (-0.274, 0.072, -0.450),
    "Thigh.L": (-0.069, 0.047, -0.365),
    "Shin.L": (-0.095, 0.052, -0.235),
    "Foot.L": (-0.130, 0.054, -0.072),
}
# Dict order is the old rig's bone order.
PARENTS = {
    "Hips": None, "Spine": "Hips", "Chest": "Spine", "Head": "Chest",
    "UpperArm.L": "Chest", "Forearm.L": "UpperArm.L", "Hand.L": "Forearm.L",
    "WristBlend.L": "Forearm.L", "ElbowBlend.L": "UpperArm.L",
    "UpperArm.R": "Chest", "Forearm.R": "UpperArm.R", "Hand.R": "Forearm.R",
    "WristBlend.R": "Forearm.R", "ElbowBlend.R": "UpperArm.R",
    "Thigh.L": "Hips", "Shin.L": "Thigh.L", "Foot.L": "Shin.L",
    "Thigh.R": "Hips", "Shin.R": "Thigh.R", "Foot.R": "Shin.R",
}
# Rest finger direction the motion code assumes (athlete_motion.gd), Godot avatar space.
FINGERS_GODOT = Vector((0.80, -0.37, 0.48)).normalized()


def to_blender(p):
    return Vector((p[0], -p[1], -p[2]))


def mirror(name):
    return name[:-2] + (".R" if name.endswith(".L") else ".L")


JOINTS = {}
for _name, _pos in OLD_JOINTS.items():
    JOINTS[_name] = to_blender(_pos)
    if _name.endswith(".L"):
        JOINTS[mirror(_name)] = to_blender((-_pos[0], _pos[1], _pos[2]))
for _side in ("L", "R"):
    JOINTS["WristBlend." + _side] = JOINTS["Hand." + _side].copy()
    JOINTS["ElbowBlend." + _side] = JOINTS["Forearm." + _side].copy()

BODY_Y = (JOINTS["Hips"].y + JOINTS["Chest"].y) * 0.5
HEAD_CENTER = Vector((0.0, JOINTS["Head"].y - 0.004, HEAD_BOTTOM + HEAD_HEIGHT * 0.5))
HEAD_TOP = HEAD_BOTTOM + HEAD_HEIGHT


def finger_dir(side):
    """Unit vector the fingers point to in the rest pose, Blender space."""
    g = FINGERS_GODOT
    sign = -1.0 if side == "L" else 1.0
    return Vector((sign * g.x, -g.z, g.y)).normalized()


def segment_tail(name):
    """End point of each bone segment, used for weights and bone tails."""
    side = name[-1]
    if name == "Hips":
        return JOINTS["Spine"]
    if name == "Spine":
        return JOINTS["Chest"]
    if name == "Chest":
        return JOINTS["Head"]
    if name == "Head":
        return Vector((0.0, HEAD_CENTER.y, HEAD_TOP))
    if name.startswith("UpperArm"):
        return JOINTS["Forearm." + side]
    if name.startswith("Forearm"):
        return JOINTS["Hand." + side]
    if name.startswith("Hand"):
        return JOINTS[name] + finger_dir(side) * 0.085
    if name.startswith("Thigh"):
        return JOINTS["Shin." + side]
    if name.startswith("Shin"):
        return JOINTS["Foot." + side]
    if name.startswith("Foot"):
        return JOINTS[name] + Vector((0.0, -0.20, -0.05))
    if name.startswith("ElbowBlend"):
        return JOINTS["Forearm." + side] + (JOINTS["Hand." + side] - JOINTS["Forearm." + side]) * 0.3
    if name.startswith("WristBlend"):
        return JOINTS["Hand." + side] + finger_dir(side) * 0.03
    raise KeyError(name)


DEFORM = ["Hips", "Spine", "Chest", "Head"] + [
    f"{b}.{s}" for s in ("L", "R") for b in ("UpperArm", "Forearm", "Hand", "Thigh", "Shin", "Foot")]


# --------------------------------------------------------------- helpers ---
def material(name, color, roughness=0.6):
    mat = bpy.data.materials.new(name)
    # Blender 5 creates node trees by default and deprecates use_nodes.
    if mat.node_tree is None:
        mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
    mat.diffuse_color = (*color, 1.0)
    return mat


def basis_quat(x_axis, y_axis, z_axis):
    return Matrix((x_axis, y_axis, z_axis)).transposed().to_quaternion()


class Blob:
    """Metaball builder whose sizes are the visible surface, not field radii.

    Measured on Blender 5.3 at threshold 0.6: the surface sits at 0.575 of the
    radius with stiffness 2 and 0.644 with stiffness 3.
    """

    SURFACE = {2.0: 0.575, 3.0: 0.644}

    def __init__(self, name):
        self.data = bpy.data.metaballs.new(name)
        self.data.resolution = METABALL_RESOLUTION
        self.data.render_resolution = METABALL_RESOLUTION
        self.data.threshold = 0.6
        self.obj = bpy.data.objects.new(name, self.data)
        bpy.context.scene.collection.objects.link(self.obj)

    def ellipsoid(self, center, half, rotation=None, stiffness=2.0, negative=False):
        k = self.SURFACE[stiffness]
        r = max(half) / k
        e = self.data.elements.new(type="ELLIPSOID")
        e.co = Vector(center)
        e.radius = r
        e.size_x, e.size_y, e.size_z = (h / (r * k) for h in half)
        e.stiffness = stiffness
        e.use_negative = negative
        if rotation is not None:
            e.rotation = rotation
        return e

    def capsule(self, a, b, radius, stiffness=2.0):
        a, b = Vector(a), Vector(b)
        e = self.data.elements.new(type="CAPSULE")
        e.co = (a + b) * 0.5
        e.radius = radius / self.SURFACE[stiffness]
        e.size_x = (b - a).length * 0.5
        e.rotation = Vector((1.0, 0.0, 0.0)).rotation_difference((b - a).normalized())
        e.stiffness = stiffness
        return e

    def to_mesh(self, name):
        dg = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(self.obj.evaluated_get(dg))
        mesh.name = name
        bpy.data.objects.remove(self.obj)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def bake_modifiers(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    baked = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.clear()
    obj.data = baked
    bpy.data.meshes.remove(old)


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def remesh(obj, smooth_iterations=4):
    mod = obj.modifiers.new("Remesh", "REMESH")
    mod.mode = "VOXEL"
    mod.voxel_size = VOXEL_SIZE
    smooth = obj.modifiers.new("Smooth", "LAPLACIANSMOOTH")
    smooth.lambda_factor = 0.5
    smooth.iterations = smooth_iterations
    bake_modifiers(obj)


def decimate(obj, tris):
    if triangles(obj) > tris:
        dec = obj.modifiers.new("Decimate", "DECIMATE")
        dec.ratio = tris / triangles(obj)
        bake_modifiers(obj)


def cut(obj, point, normal, keep_below):
    """Clean planar cut. keep_below keeps the side opposite to normal."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                           plane_co=Vector(point), plane_no=Vector(normal).normalized(),
                           clear_outer=keep_below, clear_inner=not keep_below)
    bm.to_mesh(obj.data)
    bm.free()


def slice_only(obj, point, normal):
    """Adds an edge loop along a plane without removing anything."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                           plane_co=Vector(point), plane_no=Vector(normal).normalized())
    bm.to_mesh(obj.data)
    bm.free()


def solidify(obj, thickness):
    mod = obj.modifiers.new("Solidify", "SOLIDIFY")
    mod.thickness = thickness
    mod.offset = -1.0
    mod.use_rim = True
    bake_modifiers(obj)


def shade_smooth(obj):
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))


def grow(half, amount):
    return tuple(h + amount for h in half)


# ------------------------------------------------------------------ body ---
def add_torso(b, gap=0.0):
    hips, spine, chest = JOINTS["Hips"], JOINTS["Spine"], JOINTS["Chest"]
    b.ellipsoid((0, BODY_Y + 0.004, hips.z + 0.012), grow(PELVIS, gap))
    b.ellipsoid((0, BODY_Y, (spine.z + hips.z) * 0.5 + 0.03), grow(WAIST, gap))
    b.ellipsoid((0, BODY_Y - 0.004, chest.z - 0.012), grow(CHEST, gap))
    for side in ("L", "R"):
        shoulder = JOINTS["UpperArm." + side]
        inward = 0.025 if side == "R" else -0.025
        b.ellipsoid(shoulder + Vector((-inward, 0.004, 0.004)), grow((0.05, 0.048, 0.042), gap))


def build_body():
    b = Blob("CorpoBlob")
    add_torso(b)
    b.capsule((0, JOINTS["Chest"].y, JOINTS["Chest"].z + 0.03), (0, JOINTS["Head"].y, HEAD_BOTTOM + 0.09), NECK_RADIUS)
    hc = HEAD_CENTER
    b.ellipsoid(hc + Vector((0, 0.006, 0.012)), (HEAD_WIDTH * 0.5, HEAD_DEPTH * 0.5, HEAD_HEIGHT * 0.48))
    # Softer lower face: cheeks and chin.
    b.ellipsoid(hc + Vector((0, -0.03, -HEAD_HEIGHT * 0.18)), (HEAD_WIDTH * 0.43, HEAD_DEPTH * 0.42, HEAD_HEIGHT * 0.30))
    face_front = hc.y - HEAD_DEPTH * 0.5
    # Nose and ears sit outside the skull so the blend leaves a visible bump.
    b.ellipsoid((0, face_front - 0.006, hc.z - HEAD_HEIGHT * 0.10), (0.015, 0.015, 0.018), stiffness=3.0)
    # Big rounded ears with a carved bowl, the "C" of the references.
    for sign in (-1, 1):
        ear = Vector((sign * (HEAD_WIDTH * 0.5 + 0.004), hc.y + 0.012, hc.z - 0.014))
        b.ellipsoid(ear, (0.019, 0.034, 0.046), stiffness=3.0)
        b.ellipsoid(ear + Vector((sign * 0.017, -0.004, 0.002)), (0.012, 0.021, 0.029), stiffness=3.0, negative=True)
    for side in ("L", "R"):
        shoulder, elbow, wrist = JOINTS["UpperArm." + side], JOINTS["Forearm." + side], JOINTS["Hand." + side]
        b.capsule(shoulder, elbow, UPPER_ARM_RADIUS)
        b.capsule(elbow, wrist, FOREARM_RADIUS)
        build_hand(b, side, wrist)
        hip, knee, ankle = JOINTS["Thigh." + side], JOINTS["Shin." + side], JOINTS["Foot." + side]
        b.capsule(hip + Vector((0, 0, 0.02)), knee, THIGH_RADIUS)
        b.capsule(knee, ankle + Vector((0, 0, 0.03)), SHIN_RADIUS)
        b.ellipsoid(ankle + Vector((0, -0.03, -0.03)), (0.034, 0.06, 0.03))
    return b.to_mesh("Corpo")


def build_hand(blob, side, wrist):
    fingers = finger_dir(side)
    across = fingers.cross(Vector((0, 0, -1))).normalized()
    palm_normal = across.cross(fingers).normalized()
    rotation = basis_quat(across, fingers, palm_normal)
    blob.ellipsoid(wrist + fingers * 0.03, (0.030, 0.034, 0.014), rotation=rotation)
    knuckles = wrist + fingers * 0.056
    for spread, length in ((-0.0185, 0.030), (-0.0062, 0.036), (0.0062, 0.034), (0.0185, 0.027)):
        base = knuckles + across * spread
        tip = base + (fingers + across * spread * 3.0).normalized() * length
        blob.capsule(base, tip, 0.0078, stiffness=3.0)
    thumb_dir = (fingers * 0.55 - across * 0.75 + palm_normal * 0.35).normalized()
    thumb_base = wrist + fingers * 0.022 - across * 0.022
    blob.capsule(thumb_base, thumb_base + thumb_dir * 0.034, 0.0088, stiffness=3.0)


# -------------------------------------------------------------- clothing ---
def cylinder_cutter(name, center, axis, radius, length):
    """Closed cylinder used as a boolean cutter."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=64,
                          radius1=radius, radius2=radius, depth=length)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized())
    obj.location = Vector(center)
    return obj


def subtract(obj, cutter):
    mod = obj.modifiers.new("Cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    bake_modifiers(obj)
    bpy.data.objects.remove(cutter)


def shirt_openings():
    """Neck and armhole cutters as (center, axis, radius, length) — shared by
    the boolean cut and by the trim distance, so the trim follows the edge."""
    chest = JOINTS["Chest"]
    out = [("neck", Vector((0, chest.y - 0.004, chest.z + 0.075)), Vector((0, -NECKLINE_TILT, 1)), NECKLINE_RADIUS, 0.12)]
    for side, sign in (("L", -1.0), ("R", 1.0)):
        axis = Vector((sign, 0, -0.3)).normalized()
        shoulder = JOINTS["UpperArm." + side]
        out.append(("arm" + side, shoulder + axis * 0.065, axis, ARMHOLE_RADIUS, 0.20))
    return out


SHIRT_HEM_Z = JOINTS["Hips"].z - 0.005
SHORTS_WAIST_Z = JOINTS["Hips"].z + 0.03
SHORTS_HEM_Z = JOINTS["Shin.L"].z + SHORTS_HEM_ABOVE_KNEE


def shirt_trim_distance(p):
    """Distance from p to the nearest jersey opening (hem, neck, armholes)."""
    best = p.z - SHIRT_HEM_Z
    for _name, center, axis, radius, length in shirt_openings():
        half = Vector(axis).normalized() * length * 0.5
        best = min(best, point_segment(p, center - half, center + half) - radius)
    return max(0.0, best)


def shorts_trim_distance(p):
    return max(0.0, min(SHORTS_WAIST_Z - p.z, p.z - SHORTS_HEM_Z))


def build_shirt():
    b = Blob("CamisetaBlob")
    add_torso(b, SHIRT_GAP)
    shirt = b.to_mesh("Camiseta")
    remesh(shirt)
    for name, center, axis, radius, length in shirt_openings():
        subtract(shirt, cylinder_cutter("cut_" + name, center, axis, radius, length))
    cut(shirt, (0, 0, SHIRT_HEM_Z), (0, 0, 1), keep_below=False)
    solidify(shirt, CLOTH_THICKNESS)
    return shirt


def build_shorts():
    b = Blob("ShortBlob")
    hips = JOINTS["Hips"]
    b.ellipsoid((0, BODY_Y + 0.004, hips.z + 0.012), grow(PELVIS, SHORTS_GAP))
    for side in ("L", "R"):
        hip, knee = JOINTS["Thigh." + side], JOINTS["Shin." + side]
        b.capsule(hip + Vector((0, 0, 0.02)), knee, THIGH_RADIUS + SHORTS_GAP + 0.006)
    shorts = b.to_mesh("Short")
    remesh(shorts)
    cut(shorts, (0, 0, SHORTS_WAIST_Z), (0, 0, 1), keep_below=True)
    cut(shorts, (0, 0, SHORTS_HEM_Z), (0, 0, 1), keep_below=False)
    solidify(shorts, CLOTH_THICKNESS)
    return shorts


SHOE_LENGTH_FRONT = 0.165   # toe distance in front of the ankle joint
SHOE_LENGTH_BACK = 0.058
SHOE_COLLAR_Z = 0.128


def shoe_frame(side):
    ankle = JOINTS["Foot." + side]
    toe_y = ankle.y - SHOE_LENGTH_FRONT
    heel_y = ankle.y + SHOE_LENGTH_BACK
    return ankle, toe_y, heel_y, (toe_y + heel_y) * 0.5, (heel_y - toe_y) * 0.5


def surface_point(tree, x, y, z_from=0.4):
    """Top of the mesh under (x, y), with its normal (None if the ray misses)."""
    hit, normal, _index, _dist = tree.ray_cast(Vector((x, y, z_from)), Vector((0, 0, -1)))
    return (hit, normal) if hit is not None else (None, None)


def build_shoes():
    """High-top sneakers: upper, sole, padded collar and laces resting on the upper."""
    from mathutils.bvhtree import BVHTree
    upper, sole, collar = Blob("TenisCabedal"), Blob("TenisSola"), Blob("TenisGola")
    for side in ("L", "R"):
        ankle, toe_y, heel_y, mid_y, half_len = shoe_frame(side)
        x = ankle.x
        upper.ellipsoid((x, mid_y, 0.050), (0.050, half_len - 0.006, 0.036))
        upper.ellipsoid((x, toe_y + 0.045, 0.040), (0.049, 0.048, 0.030))
        upper.ellipsoid((x, ankle.y + 0.012, 0.098), (0.046, 0.048, 0.056))
        upper.ellipsoid((x, heel_y - 0.03, 0.060), (0.045, 0.035, 0.045))
        # Tongue rising in front of the shin.
        upper.ellipsoid((x, ankle.y - 0.034, 0.112), (0.024, 0.026, 0.034))
        # Sole: separate blob so its edge stays crisp against the upper.
        sole.ellipsoid((x, mid_y, 0.016), (0.056, half_len + 0.006, 0.016), stiffness=3.0)
        # Padded collar hugging the cut top of the shaft.
        top = Vector((x, ankle.y + 0.012, SHOE_COLLAR_Z))
        for i in range(16):
            a = i / 16.0 * 2.0 * math.pi
            collar.ellipsoid(top + Vector((0.043 * math.cos(a), 0.047 * math.sin(a), 0)), (0.011, 0.011, 0.010), stiffness=3.0)
    upper_obj = upper.to_mesh("TenisCabedal")
    remesh(upper_obj, smooth_iterations=2)
    cut(upper_obj, (0, 0, SHOE_COLLAR_Z + 0.004), (0, 0, 1), keep_below=True)
    # Laces: bars that follow the real instep surface, found by ray casting.
    tree = BVHTree.FromObject(upper_obj, bpy.context.evaluated_depsgraph_get())
    laces = Blob("TenisCadarco")
    for side in ("L", "R"):
        ankle, toe_y, *_ = shoe_frame(side)
        for i in range(5):
            y = ankle.y - 0.006 - i * 0.019
            ends = []
            for dx in (-0.019, 0.019):
                hit, normal = surface_point(tree, ankle.x + dx, y)
                if hit is not None:
                    ends.append(hit + normal * 0.004)
            if len(ends) == 2:
                laces.capsule(ends[0], ends[1], 0.0045, stiffness=3.0)
    parts = [upper_obj]
    for blob, name, iterations in ((sole, "TenisSola", 1), (collar, "TenisGola", 1), (laces, "TenisCadarco", 0)):
        obj = blob.to_mesh(name)
        remesh(obj, smooth_iterations=iterations)
        parts.append(obj)
    return parts


def join(objects, name):
    """Merges meshes into one object; material slot i = objects[i]."""
    bm = bmesh.new()
    for index, obj in enumerate(objects):
        before = len(bm.faces)
        bm.from_mesh(obj.data)
        bm.faces.ensure_lookup_table()
        for face in bm.faces[before:]:
            face.material_index = index
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for obj in objects:
        bpy.data.objects.remove(obj)
    joined = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(joined)
    return joined


def build_afro():
    """Afro sample: curl clumps over the skull, leaving the face and ears open."""
    b = Blob("CabeloBlob")
    hc = HEAD_CENTER + Vector((0, 0.006, 0.012))
    skull = Vector((HEAD_WIDTH * 0.5, HEAD_DEPTH * 0.5, HEAD_HEIGHT * 0.48))
    # Thin inner cap only closes the gaps; the curls make the silhouette.
    b.ellipsoid(hc + Vector((0, 0.008, 0.016)), (skull.x + 0.010, skull.y + 0.012, skull.z + 0.008))
    golden = math.pi * (3.0 - math.sqrt(5.0))

    def covered(n):
        front = n.y < -0.30 and n.z < 0.38   # forehead stays open below the hairline
        ears = abs(n.x) > 0.55 and n.z < 0.10
        return not (n.z < -0.08 or front or ears)

    # Two layers: big round puffs that shape the outline, smaller ones between them.
    for layer, (count, radius, lift) in enumerate(((HAIR_CURLS // 3, HAIR_CURL_RADIUS * 1.3, HAIR_LIFT * 1.6),
                                                   (HAIR_CURLS // 2, HAIR_CURL_RADIUS * 0.9, HAIR_LIFT))):
        total = count * 2
        for i in range(total):
            z = 1.0 - (i + 0.5) / total * 2.0
            r = math.sqrt(1.0 - z * z)
            angle = golden * i + layer * 1.3
            n = Vector((math.cos(angle) * r, math.sin(angle) * r, z))
            if not covered(n):
                continue
            jitter = ((i * 37 + layer * 11) % 13) / 13.0
            size = radius * (0.88 + 0.24 * jitter)
            surface = hc + Vector((n.x * skull.x, n.y * skull.y, n.z * skull.z))
            b.ellipsoid(surface + n * lift, (size, size, size * 0.94), stiffness=3.0)
    hair = b.to_mesh("Cabelo")
    remesh(hair, smooth_iterations=1)
    return hair


def hair_depth(p):
    """0 deep between curls, 1 at the curl tops; drives the hair shader's shading."""
    hc = HEAD_CENTER + Vector((0, 0.006, 0.012))
    skull = Vector((HEAD_WIDTH * 0.5, HEAD_DEPTH * 0.5, HEAD_HEIGHT * 0.48))
    q = p - hc
    scaled = Vector((q.x / skull.x, q.y / skull.y, q.z / skull.z)).length
    lift = (scaled - 1.0) * min(skull)
    return max(0.0, min(1.0, lift / (HAIR_LIFT + HAIR_CURL_RADIUS)))


def set_rest_uvs(obj, extra=None):
    """UV0 = rest (x, z), UV1 = rest (y, extra(p)).

    Shaders read the rest position from the UVs, so painted details (face,
    trims, stripes) stay glued to the body while it deforms. Values are stored
    as 1 - v because the glTF exporter flips V; Godot reads them back as-is.
    """
    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    rest = mesh.uv_layers.new(name="RestXZ")
    depth = mesh.uv_layers.new(name="RestY")
    for loop in mesh.loops:
        p = obj.matrix_world @ mesh.vertices[loop.vertex_index].co
        rest.data[loop.index].uv = (p.x, 1.0 - p.z)
        depth.data[loop.index].uv = (p.y, 1.0 - (extra(p) if extra else 0.0))


def remove_covered_skin(body):
    """Deletes skin that clothing always hides, so it cannot poke through."""
    hips, chest = JOINTS["Hips"], JOINTS["Chest"]
    knee_z = JOINTS["Shin.L"].z

    def arm_distance(p):
        return min(point_segment(p, JOINTS["UpperArm." + s], JOINTS["Forearm." + s]) for s in ("L", "R"))

    def covered(p):
        # Keep the upper chest: it fills the view through the neckline.
        torso = hips.z - 0.005 < p.z < chest.z - 0.03 and abs(p.x) < 0.10 \
            and arm_distance(p) > UPPER_ARM_RADIUS + 0.02
        legs = knee_z + SHORTS_HEM_ABOVE_KNEE + 0.012 < p.z < hips.z
        return torso or legs

    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if covered(f.calc_center_median())], context="FACES")
    bm.to_mesh(body.data)
    bm.free()


# --------------------------------------------------------------- weights ---
def point_segment(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


SHIRT_BONES = ("Hips", "Spine", "Chest")
SHORTS_BONES = ("Hips", "Thigh.L", "Thigh.R")


def inside_head(p, margin=1.08):
    """True for points in the skull volume (chin, cheeks and ears included)."""
    q = p - HEAD_CENTER
    k = Vector((q.x / (HEAD_WIDTH * 0.5 + 0.03), q.y / (HEAD_DEPTH * 0.5), q.z / (HEAD_HEIGHT * 0.5)))
    return k.length < margin


def bone_weights(p, allowed=DEFORM):
    """Inverse-distance weights over the 3 nearest bone segments on p's side."""
    if "Head" in allowed:
        if inside_head(p) or p.z > HEAD_BOTTOM + 0.04:
            return {"Head": 1.0}
        # Neck: a smooth hand-over from the chest to the head, so turning the
        # head twists the neck instead of dragging the jaw.
        chest = JOINTS["Chest"]
        if abs(p.x) < NECK_RADIUS + 0.02 and p.z > chest.z + 0.02:
            t = max(0.0, min(1.0, (p.z - (chest.z + 0.02)) / (HEAD_BOTTOM + 0.01 - (chest.z + 0.02))))
            t = t * t * (3.0 - 2.0 * t)
            return {"Head": t, "Chest": 1.0 - t} if t > 0.01 else {"Chest": 1.0}
    candidates = []
    for bone in allowed:
        side = bone[-1] if "." in bone else ""
        if side == "L" and p.x > 0.02:
            continue
        if side == "R" and p.x < -0.02:
            continue
        candidates.append((point_segment(p, JOINTS[bone], segment_tail(bone)), bone))
    candidates.sort()
    raw = {bone: 1.0 / (d + 0.004) ** WEIGHT_POWER for d, bone in candidates[:3]}
    total = sum(raw.values())
    return {bone: w / total for bone, w in raw.items() if w / total > 0.01}


def assign_weights(obj, rigid=None, allowed=DEFORM):
    groups = {name: obj.vertex_groups.new(name=name) for name in DEFORM}
    for v in obj.data.vertices:
        p = obj.matrix_world @ v.co
        weights = {rigid(p): 1.0} if rigid else bone_weights(p, allowed)
        total = sum(weights.values())
        for bone, w in weights.items():
            groups[bone].add([v.index], w / total, "REPLACE")


def shoe_bone(p):
    return "Foot.L" if p.x < 0 else "Foot.R"


# -------------------------------------------------------------- armature ---
def build_armature():
    arm_data = bpy.data.armatures.new("Atleta")
    arm = bpy.data.objects.new("Atleta", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    edit = {}
    for name in PARENTS:
        bone = arm_data.edit_bones.new(name)
        bone.head = JOINTS[name]
        tail = segment_tail(name)
        if (tail - bone.head).length < 0.01:
            tail = bone.head + Vector((0, 0, 0.03))
        bone.tail = tail
        bone.use_deform = name in DEFORM
        edit[name] = bone
    for name, parent in PARENTS.items():
        if parent:
            edit[name].parent = edit[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def bind(obj, arm):
    obj.parent = arm
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm


# ------------------------------------------------------------------ main ---
def main():
    out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "atleta_chibi.glb"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    skin = material("Recanto_Skin", (0.80, 0.80, 0.80), 0.55)
    socks = material("Recanto_Socks", (0.95, 0.95, 0.95), 0.8)
    uniform = material("Recanto_Uniform", (0.95, 0.95, 0.95), 0.75)
    shoes_mat = material("Recanto_Shoes", (0.95, 0.95, 0.95), 0.5)
    sole = material("Recanto_Sole", (0.97, 0.97, 0.97), 0.7)
    collar_mat = material("Recanto_ShoeTrim", (0.15, 0.15, 0.17), 0.6)
    laces_mat = material("Recanto_Laces", (0.12, 0.12, 0.13), 0.7)
    hair_mat = material("Recanto_Hair", (0.1, 0.1, 0.1), 0.65)

    body = build_body()
    remesh(body)
    shirt = build_shirt()
    shorts = build_shorts()
    shoe_parts = build_shoes()
    hair = build_afro()

    remove_covered_skin(body)
    decimate(body, BODY_TRIS)
    decimate(shirt, 4500)
    decimate(shorts, 3500)
    decimate(hair, 9000)
    for part, tris in zip(shoe_parts, (2400, 900, 700, 500)):
        decimate(part, tris)
    shoes = join(shoe_parts, "Tenis")
    # Slice after decimating, or the material border loses its straight loop.
    slice_only(body, (0, 0, SOCK_TOP), (0, 0, 1))

    # Booleans leave empty material slots behind; start the cut pieces clean.
    # Not the shoes: clear() resets the per-part indices join() wrote.
    for obj in (body, shirt, shorts, hair):
        obj.data.materials.clear()
    body.data.materials.append(skin)
    body.data.materials.append(socks)
    for poly in body.data.polygons:
        poly.material_index = 1 if poly.center.z < SOCK_TOP else 0
    shirt.data.materials.append(uniform)
    shorts.data.materials.append(uniform)
    for obj in (shirt, shorts, hair):
        obj.data.polygons.foreach_set("material_index", [0] * len(obj.data.polygons))
    for mat in (shoes_mat, sole, collar_mat, laces_mat):
        shoes.data.materials.append(mat)
    hair.data.materials.append(hair_mat)

    set_rest_uvs(body)
    set_rest_uvs(shirt, shirt_trim_distance)
    set_rest_uvs(shorts, shorts_trim_distance)
    set_rest_uvs(shoes)
    set_rest_uvs(hair, hair_depth)

    pieces = (body, shirt, shorts, shoes, hair)
    for obj in pieces:
        shade_smooth(obj)

    arm = build_armature()
    assign_weights(body)
    # Cloth follows the torso and thighs only, so it never flies off with a limb.
    assign_weights(shirt, allowed=SHIRT_BONES)
    assign_weights(shorts, allowed=SHORTS_BONES)
    assign_weights(shoes, shoe_bone)
    assign_weights(hair, lambda p: "Head")
    for obj in pieces:
        bind(obj, arm)

    report = {o.name: triangles(o) for o in pieces}
    print("CHIBI_TRIS", report, "total", sum(report.values()))
    print("CHIBI_HEIGHT", round(HEAD_TOP, 3), "head_ratio", round(HEAD_HEIGHT / HEAD_TOP, 3))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
    print("CHIBI_EXPORTED", out)


main()
