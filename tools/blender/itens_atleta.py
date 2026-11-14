"""Shop items of the base athlete, built on its own body.

Imported by tools/blender/rig_atleta_corpo.py. Every item is one mesh named
"Item__<part>"; game/avatar/avatar_look.gd shows the part of each equipped
catalog item and hides the rest. Two kinds:

- Garments (shirts, pants, socks, sleeves, wristbands, gloves, knee pads) are
  copies of the body surface cut by planes, pushed out and given thickness.
  They get the body's skin weights, so they bend with it.
- Rigid accessories (hats, glasses, earrings, chains, bags, wings) are built
  from soft shapes placed on the measured body surface and follow one bone.

Coordinates: Blender, Z up, -Y is the face, meters. Design: design/atleta-chibi-plano.md.
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

CUT_MARGIN = 0.025
GARMENT_FACES = 5000      # faces kept per garment before thickness (performance)
ACCESSORY_FACES = 4000
METABALL_RES = 0.004

# Rest positions the game shader layouts depend on (see spatial_athlete_face.gdshader).
EYE_X, EYE_Z = 0.122, 0.797


# ----------------------------------------------------------------- utils ---
def point_segment(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def plane(point, normal):
    return Vector(point), Vector(normal).normalized()


def link(name, mesh):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_modifier(obj, kind, **settings):
    select_only(obj)
    mod = obj.modifiers.new(kind, kind)
    for key, value in settings.items():
        setattr(mod, key, value)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def decimate(obj, faces):
    if len(obj.data.polygons) > faces:
        apply_modifier(obj, "DECIMATE", ratio=faces / len(obj.data.polygons))


def materials_for(obj, names, index_of=None):
    obj.data.materials.clear()
    for n in names:
        obj.data.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
    idx = [index_of(p) if index_of else 0 for p in (obj.matrix_world @ poly.center for poly in obj.data.polygons)]
    obj.data.polygons.foreach_set("material_index", idx)
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))


class Blob:
    """Metaballs whose sizes are the visible surface (see build_cabelos_corpo.py)."""

    SURFACE = {2.0: 0.575, 3.0: 0.644}

    def __init__(self, name):
        self.data = bpy.data.metaballs.new(name)
        self.data.resolution = METABALL_RES
        self.data.render_resolution = METABALL_RES
        self.data.threshold = 0.6
        self.obj = link(name, self.data)

    def ellipsoid(self, at, half, rotation=None, stiffness=2.0):
        k = self.SURFACE[stiffness]
        r = max(half) / k
        e = self.data.elements.new(type="ELLIPSOID")
        e.co = Vector(at)
        e.radius = r
        e.size_x, e.size_y, e.size_z = (h / (r * k) for h in half)
        e.stiffness = stiffness
        if rotation is not None:
            e.rotation = rotation

    def ball(self, at, radius, stiffness=2.0):
        self.ellipsoid(at, (radius, radius, radius), stiffness=stiffness)

    def capsule(self, a, b, radius, stiffness=2.0):
        a, b = Vector(a), Vector(b)
        if (b - a).length < 1e-4:
            self.ball(a, radius, stiffness)
            return
        e = self.data.elements.new(type="CAPSULE")
        e.co = (a + b) * 0.5
        e.radius = radius / self.SURFACE[stiffness]
        e.size_x = (b - a).length * 0.5
        e.rotation = Vector((1.0, 0.0, 0.0)).rotation_difference((b - a).normalized())
        e.stiffness = stiffness

    def polyline(self, points, radius, stiffness=2.0):
        for a, b in zip(points, points[1:]):
            self.capsule(a, b, radius, stiffness)

    def to_mesh(self, name):
        dg = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(self.obj.evaluated_get(dg))
        bpy.data.objects.remove(self.obj)
        return link(name, mesh)


def basis_quat(x_axis, y_axis, z_axis):
    return Matrix((x_axis, y_axis, z_axis)).transposed().to_quaternion()


# --------------------------------------------------------------- context ---
class Body:
    """Measurements of the base body every builder shares."""

    def __init__(self, body, j):
        self.obj = body
        self.j = j
        dg = bpy.context.evaluated_depsgraph_get()
        self.tree = BVHTree.FromObject(body, dg)   # body has an identity transform
        self.verts = [v.co.copy() for v in body.data.vertices]
        neck = j["Head"].z + 0.03
        head = [v for v in self.verts if v.z > neck]
        self.head_top = max(v.z for v in head)
        ys = [v.y for v in head]
        self.skull = Vector((0.0, (max(ys) + min(ys)) * 0.5, (neck + self.head_top) * 0.5))
        self.side = {"L": -1.0, "R": 1.0}

    def cast(self, origin, direction):
        hit, normal, _i, _d = self.tree.ray_cast(Vector(origin), Vector(direction).normalized())
        return (hit, normal) if hit is not None else (None, None)

    def front_point(self, x, z):
        """Body surface seen from the front at (x, z), with its normal."""
        return self.cast((x, -1.0, z), (0, 1, 0))

    def back_point(self, x, z):
        return self.cast((x, 1.0, z), (0, -1, 0))

    def push_out(self, p, margin, center=None):
        """Moves p outside the body along the ray from center (default: skull)."""
        c = Vector(center) if center is not None else self.skull
        d = p - c
        if d.length < 1e-6:
            return p
        hit, n = self.cast(c, d)
        if hit is not None and (hit - c).length + margin > d.length:
            return c + d.normalized() * ((hit - c).length + margin)
        return p

    def arm(self, side):
        a, tip = self.j["UpperArm." + side], self.j["_tip." + side]
        return a, (self.j["Hand." + side] - a).normalized(), tip

    def near_arm(self, p, side):
        a, _axis, tip = self.arm(side)
        return self.side[side] * p.x > 0.075 and point_segment(p, a, tip) < 0.08

    def along_arm(self, p, side):
        a, axis, _tip = self.arm(side)
        return (p - a).dot(axis)


# -------------------------------------------------------------- garments ---
def offset_smooth(bm, gap, rounds=3):
    """Pushes every vertex out by gap along a smoothed normal. The slivers a
    cut leaves along its edge have erratic normals; averaging with the
    neighbours keeps the pushed edge as straight as the cut."""
    bmesh.ops.dissolve_degenerate(bm, dist=0.0006, edges=bm.edges[:])
    bm.normal_update()
    normals = {v: v.normal.copy() for v in bm.verts}
    for _ in range(rounds):
        normals = {v: (normals[v] + sum((normals[e.other_vert(v)] for e in v.link_edges), Vector())).normalized() for v in bm.verts}
    for v in bm.verts:
        v.co += normals[v] * gap


def garment(body, name, keep, cuts, gap, thickness, faces=GARMENT_FACES):
    """Copy of the body cut by (point, normal, region) planes. region=None cuts
    everywhere; otherwise only faces in the region (clean local edges).
    Returns the object and its trim function (distance to the nearest cut)."""

    def applies(cut, p):
        return cut[2] is None or cut[2](p)

    def inside(p, margin=0.0):
        return all((p - pt).dot(n) >= margin for pt, n, r in cuts if r is None or r(p))

    mesh = body.obj.data.copy()
    obj = link("Item__" + name, mesh)
    obj.vertex_groups.clear()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not (keep(f.calc_center_median()) and inside(f.calc_center_median(), -CUT_MARGIN))], context="FACES")
    for cut in cuts:
        point, normal, region = cut
        touched = [f for f in bm.faces if region is None or any(region(v.co) for v in f.verts)]
        geom = list({e for f in touched for e in f.edges}) + touched + list({v for f in touched for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=point, plane_no=normal)
        doomed = [f for f in bm.faces if applies(cut, f.calc_center_median()) and (f.calc_center_median() - point).dot(normal) < 0.0]
        bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    decimate(obj, faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    offset_smooth(bm, gap)
    bm.to_mesh(mesh)
    bm.free()
    apply_modifier(obj, "SOLIDIFY", thickness=thickness, offset=-1.0, use_quality_normals=True)

    def trim(p):
        ds = [(p - pt).dot(n) for pt, n, r in cuts if r is None or r(p)]
        return max(0.0, min(ds)) if ds else 0.0

    return obj, trim


def top_cuts(b, sleeve, hem_drop=0.005):
    """Crew-neck shirt; sleeve = length along the arm from the shoulder joint."""
    j = b.j
    cuts = [plane((0, 0, j["Hips"].z - hem_drop), (0, 0, 1)),
            plane((0, 0, j["Head"].z + 0.035), (0, 0, -1)),
            (Vector(j["Head"]) - Vector((0, 0, 0.004)), Vector((0, -0.3, -1)).normalized(),
             lambda p: abs(p.x) < 0.075 and p.z > j["Chest"].z)]
    for side in ("L", "R"):
        a, axis, _tip = b.arm(side)
        cuts.append((a + axis * sleeve, -axis, lambda p, s=side: b.near_arm(p, s)))
    return [(Vector(c[0]), Vector(c[1]).normalized(), c[2] if len(c) > 2 else None) for c in cuts]


def norm_cuts(cuts):
    return [(Vector(c[0]), Vector(c[1]).normalized(), c[2] if len(c) > 2 else None) for c in cuts]


def arm_length(b, side):
    a, axis, _ = b.arm(side)
    return (b.j["Hand." + side] - a).length


def build_garments(b):
    """Returns [(object, trim, material, kind)]; kind 'cloth' takes the body weights."""
    j = b.j
    out = []
    not_hands = lambda p: abs(p.x) < 0.2 or any(b.along_arm(p, s) < arm_length(b, s) - 0.005 for s in ("L", "R") if b.near_arm(p, s))
    torso = lambda p: p.z > j["Hips"].z - 0.06 and p.z < j["Head"].z + 0.05

    for name, sleeve, gap, hem in (("top_tshirt", 0.075, 0.012, 0.005),
                                   ("top_long", None, 0.008, 0.005),
                                   ("top_hoodie", None, 0.022, 0.045)):
        length = sleeve if sleeve else arm_length(b, "L") - 0.004
        obj, trim = garment(b, name, lambda p: torso(p) and not_hands(p), top_cuts(b, length, hem), gap, 0.004)
        if name == "top_hoodie":
            hood = Blob("Capuz")
            back, _n = b.back_point(0.0, j["Head"].z - 0.01)
            for k in range(-4, 5):
                ang = k / 4.0 * 1.1
                p = Vector((math.sin(ang) * 0.085, back.y + 0.02 - math.cos(ang) * 0.025 + 0.025, j["Head"].z - 0.025 + abs(k) * 0.006))
                hood.ball(p, 0.04)
            hood_obj = hood.to_mesh("Capuz")
            decimate(hood_obj, 1500)
            hood_verts = [v.co.copy() for v in hood_obj.data.vertices]
            hood_lo = Vector((min(v.x for v in hood_verts), min(v.y for v in hood_verts), min(v.z for v in hood_verts)))
            hood_hi = Vector((max(v.x for v in hood_verts), max(v.y for v in hood_verts), max(v.z for v in hood_verts)))
            merge_into(obj, hood_obj)
            body_trim = trim
            # The hood is plain fabric: no trim band on it.
            trim = lambda p, t=body_trim, lo=hood_lo, hi=hood_hi: 1.0 if (lo.x <= p.x <= hi.x and lo.y <= p.y <= hi.y and lo.z <= p.z <= hi.z and p.y > lo.y + 0.01) else t(p)
        out.append((obj, trim, "Recanto_Uniform", "cloth"))

    legs = lambda p: p.z < j["Hips"].z + 0.1 and abs(p.x) < 0.2
    waist = j["Hips"].z + 0.055
    for name, hem_z, gap in (("bottom_short_short", j["Shin.L"].z + 0.10, 0.011),
                             ("bottom_pants", 0.10, 0.012)):
        cuts = norm_cuts([((0, 0, waist), (0, 0, -1)), ((0, 0, hem_z), (0, 0, 1))])
        obj, trim = garment(b, name, legs, cuts, gap, 0.004)
        out.append((obj, trim, "Recanto_Uniform", "cloth"))

    for name, top in (("socks_low", 0.105), ("socks_high", 0.165), ("socks_knee", 0.215)):
        cuts = norm_cuts([((0, 0, top), (0, 0, -1)), ((0, 0, 0.03), (0, 0, 1))])
        obj, trim = garment(b, name, lambda p: abs(p.x) < 0.2, cuts, 0.004, 0.003, faces=2500)
        out.append((obj, trim, "Recanto_Socks", "cloth"))

    # Compression sleeve on the right arm.
    a, axis, _ = b.arm("R")
    length = arm_length(b, "R")
    region = lambda p: b.near_arm(p, "R")
    cuts = [(a + axis * 0.03, axis, region), (a + axis * (length - 0.004), -axis, region)]
    obj, trim = garment(b, "sleeve_arm", region, cuts, 0.006, 0.003, faces=3000)
    out.append((obj, trim, "Item_A", "cloth"))

    # Wristbands on both arms, a band just above the wrist.
    cuts = []
    for side in ("L", "R"):
        a, axis, _ = b.arm(side)
        length = arm_length(b, side)
        region = lambda p, s=side: b.near_arm(p, s)
        cuts += [(a + axis * (length - 0.042), axis, region), (a + axis * (length - 0.006), -axis, region)]
    near_any_arm = lambda p: b.near_arm(p, "L") or b.near_arm(p, "R")
    obj, trim = garment(b, "wristbands", near_any_arm, cuts, 0.009, 0.007, faces=2000)
    out.append((obj, trim, "Item_A", "cloth"))

    # Fingerless gloves: the palm and back of the hand up to the knuckles.
    cuts = []
    for side in ("L", "R"):
        wrist, tip = j["Hand." + side], j["_tip." + side]
        h = (tip - wrist).normalized()
        region = lambda p, s=side: b.side[s] * p.x > 0.2 and point_segment(p, j["Hand." + s] - (j["_tip." + s] - j["Hand." + s]).normalized() * 0.03, j["_tip." + s]) < 0.06
        cuts += [(wrist - h * 0.012, h, region), (wrist + h * 0.05, -h, region)]
    in_hands = lambda p: abs(p.x) > 0.2
    obj, trim = garment(b, "gloves", in_hands, cuts, 0.004, 0.003, faces=2500)
    out.append((obj, trim, "Item_A", "cloth"))

    # Knee pads: a padded band around each knee.
    knee = j["Shin.L"].z
    cuts = norm_cuts([((0, 0, knee - 0.035), (0, 0, 1)), ((0, 0, knee + 0.035), (0, 0, -1))])
    obj, trim = garment(b, "kneepads", lambda p: abs(p.x) < 0.2, cuts, 0.011, 0.012, faces=2500)
    out.append((obj, trim, "Item_A", "cloth"))
    # Tennis polo: the t-shirt with a folded collar around the neck.
    obj, trim = garment(b, "top_polo", lambda p: torso(p) and not_hands(p), top_cuts(b, 0.06, 0.005), 0.012, 0.004)
    collar = Blob("Gola")
    ring = neck_ring(b, j["Head"].z - 0.004, 0.035, 0.014)
    collar.polyline(ring, 0.011, 3.0)
    front = ring[0]
    for sign in (-1.0, 1.0):
        tip = front + Vector((sign * 0.04, -0.012, -0.045))
        collar.capsule(front + Vector((sign * 0.012, -0.004, 0.0)), tip, 0.012, 3.0)
    collar_obj = collar.to_mesh("Gola")
    decimate(collar_obj, 1500)
    merge_into(obj, collar_obj)
    out.append((obj, trim, "Recanto_Uniform", "cloth"))

    # Baggy shorts: loose and down past the knee.
    cuts = norm_cuts([((0, 0, waist), (0, 0, -1)), ((0, 0, j["Shin.L"].z - 0.01), (0, 0, 1))])
    obj, trim = garment(b, "bottom_baggy", legs, cuts, 0.024, 0.004)
    out.append((obj, trim, "Recanto_Uniform", "cloth"))

    # Compression leg sleeve on the left leg, from mid-thigh to the ankle.
    region = lambda p: p.x < -0.005 and p.z < j["Hips"].z
    cuts = [((0, 0, j["Shin.L"].z + 0.07), (0, 0, -1), region), ((0, 0, 0.115), (0, 0, 1), region)]
    obj, trim = garment(b, "leg_sleeve", region, norm_cuts(cuts), 0.006, 0.003, faces=3000)
    out.append((obj, trim, "Item_A", "cloth"))
    return out


def merge_into(target, other):
    """Joins other into target (both identity transforms)."""
    bm = bmesh.new()
    bm.from_mesh(target.data)
    bm.from_mesh(other.data)
    bm.to_mesh(target.data)
    bm.free()
    bpy.data.objects.remove(other)


# ------------------------------------------------------------- headwear ---
def head_plane(b, front_z, back_z):
    """Plane through the forehead at front_z and the back of the head at back_z;
    normal points up into the kept side."""
    f, _ = b.front_point(0.0, front_z)
    k, _ = b.back_point(0.0, back_z)
    d = k - f
    n = Vector((0.0, -d.z, d.y)).normalized()
    if n.z < 0:
        n = -n
    return f, n


SKULL_RADII = Vector((0.2313, 0.1944, 0.2298))   # tools/blender/rig_atleta_corpo.py, CORPO_SKULL
DOME_AZIMUTHS = 72
DOME_ROWS = 22


def skull_point(b, d):
    """Head surface along direction d from the skull center, ignoring the ears:
    a hit farther than the skull ellipsoid (an ear) falls back to the ellipsoid."""
    d = d.normalized()
    reach = 1.0 / math.sqrt((d.x / SKULL_RADII.x) ** 2 + (d.y / SKULL_RADII.y) ** 2 + (d.z / SKULL_RADII.z) ** 2)
    hit, _n = b.cast(b.skull, d)
    if hit is None or (hit - b.skull).length > reach * 1.04:
        return b.skull + d * reach
    return hit


def direction(az, el):
    return Vector((-math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))


def rim_elevation(b, az, point, normal):
    """Elevation where the head surface crosses the plane, at this azimuth."""
    lo, hi = -1.2, 1.5
    for _ in range(30):
        mid = (lo + hi) * 0.5
        if (skull_point(b, direction(az, mid)) - point).dot(normal) < 0.0:
            lo = mid
        else:
            hi = mid
    return hi


def dome(b, name, front_z, back_z, gap, below=None):
    """Smooth shell over the head above a plane (and under `below` for bands):
    a grid of rings following the skull, pushed out by gap. Clean round rim."""
    point, normal = head_plane(b, front_z, back_z)
    bm = bmesh.new()
    rows = []
    for r in range(DOME_ROWS + 1):
        ring = []
        for k in range(DOME_AZIMUTHS):
            az = 2 * math.pi * k / DOME_AZIMUTHS
            low = rim_elevation(b, az, point, normal)
            high = math.pi / 2 if below is None else rim_elevation(b, az, below[0], -below[1])
            t = r / DOME_ROWS
            # Rows bunch toward the rim, where the shape changes fastest.
            el = low + (high - low) * (1.0 - (1.0 - t) ** 1.6) if below is None else low + (high - low) * t
            d = direction(az, el)
            p = skull_point(b, d)
            ring.append(bm.verts.new(p + (p - b.skull).normalized() * gap))
        rows.append(ring)
    for a, c in zip(rows, rows[1:]):
        for k in range(DOME_AZIMUTHS):
            bm.faces.new((a[k], a[(k + 1) % DOME_AZIMUTHS], c[(k + 1) % DOME_AZIMUTHS], c[k]))
    if below is None:
        top = bm.verts.new(skull_point(b, Vector((0, 0, 1))) + Vector((0, 0, gap)))
        last = rows[-1]
        bmesh.ops.remove_doubles(bm, verts=last + [top], dist=0.004)
        bm.verts.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = link(name, mesh)
    # Faces point outward (away from the skull).
    poly = obj.data.polygons[0]
    if poly.normal.dot(poly.center - b.skull) < 0:
        obj.data.flip_normals()
    return obj, point, normal


def crown(b, name, front_z, back_z, gap, below=None):
    """Body head surface above the plane (and above `below` plane if given),
    without the ears, pushed out by gap. Thickness is added later."""
    j = b.j
    point, normal = head_plane(b, front_z, back_z)
    mesh = b.obj.data.copy()
    obj = link(name, mesh)
    obj.vertex_groups.clear()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    ear_x = 0.205
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < j["Head"].z + 0.05
                               or abs(f.calc_center_median().x) > ear_x
                               or (f.calc_center_median() - point).dot(normal) < -CUT_MARGIN], context="FACES")
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6, plane_co=point, plane_no=normal, clear_inner=True)
    if below is not None:
        p2, n2 = below
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6, plane_co=p2, plane_no=n2, clear_inner=True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # Keep the biggest connected piece: drops slivers near the ears.
    keep_largest(bm)
    bm.to_mesh(mesh)
    bm.free()
    decimate(obj, ACCESSORY_FACES)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    offset_smooth(bm, gap)
    bm.to_mesh(mesh)
    bm.free()
    return obj, point, normal


def keep_largest(bm):
    for f in bm.faces:
        f.tag = False
    pieces = []
    for start in bm.faces:
        if start.tag:
            continue
        start.tag = True
        piece, stack = [], [start]
        while stack:
            f = stack.pop()
            piece.append(f)
            for e in f.edges:
                for n in e.link_faces:
                    if not n.tag:
                        n.tag = True
                        stack.append(n)
        pieces.append(piece)
    if len(pieces) > 1:
        pieces.sort(key=len)
        bmesh.ops.delete(bm, geom=[f for p in pieces[:-1] for f in p], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")


def thicken(obj, thickness):
    apply_modifier(obj, "SOLIDIFY", thickness=thickness, offset=1.0)


def brim(b, name, edge_point, outward, half_width, depth, tilt_down=0.18, thickness=0.008):
    """Flat cap brim: a half-ellipse disc starting at edge_point, reaching
    `depth` along `outward` (horizontal), drooping by tilt_down radians."""
    bm = bmesh.new()
    side = Vector((outward.y, -outward.x, 0.0)).normalized()
    out = Vector((outward.x, outward.y, 0.0)).normalized()
    down = math.tan(tilt_down)
    ring = []
    steps = 24
    for i in range(steps + 1):
        a = math.pi * i / steps
        u = math.cos(a)            # across
        v = math.sin(a)            # forward
        p = Vector(edge_point) + side * (u * half_width) + out * (v * depth - 0.03) + Vector((0, 0, -v * depth * down))
        ring.append(bm.verts.new(p))
    bm.faces.new(ring)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = link(name, mesh)
    apply_modifier(obj, "SOLIDIFY", thickness=thickness, offset=0.0)
    apply_modifier(obj, "BEVEL", width=0.003, segments=2, affect="EDGES")
    return obj


def build_headwear(b):
    out = []
    j = b.j

    # Cap: crown + brim in front. Material 0 crown, 1 brim + button.
    cap, point, normal = dome(b, "Item__cap", 0.975, 0.86, 0.022)
    thicken(cap, 0.006)
    front, _ = b.front_point(0.0, 0.975)
    br = brim(b, "Aba", front + Vector((0, 0.01, 0.004)), Vector((0, -1, 0)), 0.16, 0.13)
    top = Vector((0.0, b.skull.y, b.head_top + 0.017))
    button = Blob("Botao")
    button.ellipsoid(top, (0.018, 0.018, 0.008))
    button_obj = button.to_mesh("Botao")
    merge_into(br, button_obj)
    materials_for(cap, ["Item_A"])
    materials_for(br, ["Item_B"])
    merge_keep_materials(cap, br)
    out.append(cap)

    # Backwards cap: same crown, brim over the nape.
    capb, _p, _n = dome(b, "Item__cap_back", 0.975, 0.86, 0.022)
    thicken(capb, 0.006)
    back, _ = b.back_point(0.0, 0.86)
    brb = brim(b, "AbaTras", back + Vector((0, -0.01, 0.006)), Vector((0, 1, 0)), 0.15, 0.11, tilt_down=-0.12)
    materials_for(capb, ["Item_A"])
    materials_for(brb, ["Item_B"])
    merge_keep_materials(capb, brb)
    out.append(capb)

    # Beanie: thick knit crown, cuff band in the second color, pompom.
    beanie, point, normal = dome(b, "Item__beanie", 0.965, 0.84, 0.032)
    thicken(beanie, 0.008)
    pom = Blob("Pompom")
    pom.ball(Vector((0.0, b.skull.y + 0.01, b.head_top + 0.05)), 0.042, 3.0)
    pom_obj = pom.to_mesh("Pompom")
    materials_for(beanie, ["Item_A", "Item_B"], lambda p: 1 if (p - point).dot(normal) < 0.03 else 0)
    materials_for(pom_obj, ["Item_B"])
    merge_keep_materials(beanie, pom_obj)
    out.append(beanie)

    # Bucket hat: crown and a sloped brim all around.
    hat, point, normal = dome(b, "Item__bucket_hat", 0.985, 0.885, 0.028)
    bucket_brim(hat, b.skull, 0.075, 0.035)
    thicken(hat, 0.007)
    materials_for(hat, ["Item_A", "Item_B"], lambda p: 1 if (p - point).dot(normal) < 0.0 else 0)
    out.append(hat)

    # Visor: a band around the head and a brim; no crown.
    # A band is the head surface above a low plane and below a high one.
    high = head_plane(b, 0.975, 0.885)
    visor, point, normal = dome(b, "Item__visor", 0.94, 0.85, 0.03, below=(high[0], -high[1]))
    thicken(visor, 0.006)
    front, _ = b.front_point(0.0, 0.962)
    br = brim(b, "AbaViseira", front + Vector((0, 0.01, 0.0)), Vector((0, -1, 0)), 0.15, 0.12, tilt_down=0.22)
    materials_for(visor, ["Item_A"])
    materials_for(br, ["Item_B"])
    merge_keep_materials(visor, br)
    out.append(visor)

    # Headband: a narrow band at the forehead.
    high = head_plane(b, 0.968, 0.89)
    band, point, normal = dome(b, "Item__headband", 0.935, 0.855, 0.03, below=(high[0], -high[1]))
    thicken(band, 0.008)
    materials_for(band, ["Item_A"])
    out.append(band)

    # Bandana: tight crown and a knot with two tails at the back.
    bandana, point, normal = dome(b, "Item__bandana", 0.985, 0.86, 0.018)
    thicken(bandana, 0.004)
    knot = Blob("No")
    back, n = b.back_point(0.0, 0.875)
    k = back + Vector((0, 0.02, 0))
    knot.ball(k, 0.024)
    knot.capsule(k, k + Vector((-0.03, 0.03, -0.09)), 0.016)
    knot.capsule(k, k + Vector((0.035, 0.025, -0.08)), 0.015)
    knot_obj = knot.to_mesh("No")
    decimate(knot_obj, 1500)
    materials_for(bandana, ["Item_A"])
    materials_for(knot_obj, ["Item_A"])
    merge_keep_materials(bandana, knot_obj)
    out.append(bandana)
    return out


def bucket_brim(obj, skull, width, drop):
    """Extrudes the crown's open rim outward and down into a brim."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    rim = [e for e in bm.edges if e.is_boundary]
    ret = bmesh.ops.extrude_edge_only(bm, edges=rim)
    new_verts = [v for v in ret["geom"] if isinstance(v, bmesh.types.BMVert)]
    for v in new_verts:
        radial = Vector((v.co.x - skull.x, v.co.y - skull.y, 0.0)).normalized()
        v.co += radial * width + Vector((0, 0, -drop))
    bm.to_mesh(obj.data)
    bm.free()


def merge_keep_materials(target, other):
    """Joins other into target, remapping material slots by name."""
    names = [m.name for m in target.data.materials]
    remap = []
    for m in other.data.materials:
        if m.name not in names:
            target.data.materials.append(m)
            names.append(m.name)
        remap.append(names.index(m.name))
    idx = [remap[p.material_index] if remap else 0 for p in other.data.polygons]
    other.data.polygons.foreach_set("material_index", idx)
    bm = bmesh.new()
    bm.from_mesh(target.data)
    bm.from_mesh(other.data)
    bm.to_mesh(target.data)
    bm.free()
    bpy.data.objects.remove(other)
    target.data.polygons.foreach_set("use_smooth", [True] * len(target.data.polygons))


# ----------------------------------------------------------------- face ---
def eye_frame(b, side):
    sign = b.side[side]
    hit, n = b.front_point(sign * EYE_X, EYE_Z)
    return hit, n


def ring_points(center, normal, rx, ry, count=28, squareness=0.0):
    """Ellipse (or rounded rectangle) in the plane facing `normal`."""
    up = Vector((0, 0, 1))
    right = up.cross(normal).normalized()
    up = normal.cross(right).normalized()
    pts = []
    for i in range(count + 1):
        a = 2 * math.pi * i / count
        c, s = math.cos(a), math.sin(a)
        if squareness:
            k = 1.0 / max(abs(c), abs(s)) ** squareness
            c, s = c * k, s * k
        pts.append(center + right * (c * rx) + up * (s * ry))
    return pts


def build_glasses(b):
    out = []
    face_n = Vector((0, -1, 0))
    temple_end = lambda sign: b.push_out(Vector((sign * 0.21, b.skull.y - 0.02, 0.86)), 0.008)

    for name, rx, ry, square, radius in (("glasses_round", 0.082, 0.072, 0.0, 0.0065),
                                         ("glasses_square", 0.086, 0.066, 0.85, 0.0075)):
        blob = Blob(name)
        rims = {}
        for side in ("L", "R"):
            hit, n = eye_frame(b, side)
            center = hit + face_n * 0.03
            pts = ring_points(center, face_n, rx, ry, squareness=square)
            blob.polyline(pts, radius, 3.0)
            rims[side] = center
            outer = center + Vector((b.side[side] * rx, 0, 0.02))
            blob.polyline([outer, b.push_out(outer + Vector((b.side[side] * 0.03, 0.06, 0.01)), 0.008), temple_end(b.side[side])], radius * 0.8, 3.0)
        bridge_l = rims["L"] + Vector((rx * 0.95, 0, 0.02))
        bridge_r = rims["R"] + Vector((-rx * 0.95, 0, 0.02))
        mid = (bridge_l + bridge_r) * 0.5 + Vector((0, -0.006, 0.012))
        blob.polyline([bridge_l, mid, bridge_r], radius, 3.0)
        obj = blob.to_mesh("Item__" + name)
        decimate(obj, ACCESSORY_FACES)
        materials_for(obj, ["Item_A"])
        out.append(obj)

    # Sport glasses: one wrap-around lens over both eyes, strap to the ears.
    blob = Blob("glasses_sport")
    left, _ = eye_frame(b, "L")
    right, _ = eye_frame(b, "R")
    z = (left.z + right.z) * 0.5
    for k in range(-24, 25):
        x = k / 24.0 * 0.215
        hit, n = b.front_point(x, z)
        if hit is None:
            continue
        p = hit + n * 0.03
        blob.ellipsoid(p, (0.02, 0.007, 0.056 * (1.0 - 0.25 * (abs(k) / 24.0) ** 2)))
    lens = blob.to_mesh("Item__glasses_sport")
    decimate(lens, ACCESSORY_FACES)
    strap = Blob("Alca")
    for sign in (-1.0, 1.0):
        start = Vector((sign * 0.21, left.y + 0.04, z))
        strap.polyline([start, temple_end(sign)], 0.007, 3.0)
    strap_obj = strap.to_mesh("Alca")
    materials_for(lens, ["Item_C"])
    materials_for(strap_obj, ["Item_A"])
    merge_keep_materials(lens, strap_obj)
    out.append(lens)
    return out


# ----------------------------------------------------------------- ears ---
def ears(b):
    """Earlobe and ear center per side (the ears stick out past the skull)."""
    out = {}
    for side, sign in (("L", -1.0), ("R", 1.0)):
        pts = [v for v in b.verts if sign * v.x > 0.212 and b.j["Head"].z + 0.06 < v.z < b.head_top - 0.1]
        lobe = min(pts, key=lambda v: v.z)
        center = sum(pts, Vector()) / len(pts)
        tip = max(pts, key=lambda v: sign * v.x)
        out[side] = (lobe, center, tip)
    return out


def star(center, normal, size, depth):
    bm = bmesh.new()
    up = Vector((0, 0, 1))
    right = up.cross(normal).normalized()
    up = normal.cross(right).normalized()
    ring = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        r = size if i % 2 == 0 else size * 0.45
        ring.append(bm.verts.new(center + right * math.cos(a) * r + up * math.sin(a) * r))
    face = bm.faces.new(ring)
    ret = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in [e for e in ret["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co += normal * depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("Estrela")
    bm.to_mesh(mesh)
    bm.free()
    return link("Estrela", mesh)


def build_ear_items(b):
    out = []
    e = ears(b)
    target = None
    for side, sign in (("L", -1.0), ("R", 1.0)):
        lobe, center, tip = e[side]
        s = star(lobe + Vector((sign * 0.006, -0.004, -0.018)), Vector((sign, -0.2, 0)).normalized(), 0.022, 0.007)
        if target is None:
            target = s
            target.name = "Item__earrings"
        else:
            merge_into(target, s)
    materials_for(target, ["Item_A"])
    out.append(target)

    phones = Blob("headphones")
    cups = {}
    for side, sign in (("L", -1.0), ("R", 1.0)):
        lobe, center, tip = e[side]
        c = Vector((tip.x + sign * 0.012, center.y, center.z))
        phones.ellipsoid(c, (0.03, 0.058, 0.066))
        cups[side] = c
    arc = []
    for k in range(17):
        t = k / 16.0
        ang = math.pi * t
        x = -math.cos(ang) * (cups["R"].x)
        zc = cups["L"].z + math.sin(ang) * (b.head_top + 0.03 - cups["L"].z)
        arc.append(b.push_out(Vector((x, b.skull.y + 0.01, zc)), 0.03))
    band = Blob("Arco")
    band.polyline(arc, 0.013, 3.0)
    obj = phones.to_mesh("Item__headphones")
    band_obj = band.to_mesh("Arco")
    decimate(obj, 2500)
    decimate(band_obj, 1500)
    materials_for(obj, ["Item_A"])
    materials_for(band_obj, ["Item_B"])
    merge_keep_materials(obj, band_obj)
    out.append(obj)
    return out


# ----------------------------------------------------------------- neck ---
def neck_ring(b, base_z, dip, margin, count=36):
    """Points around the neck base, dipping at the front, on the body surface."""
    axis = Vector((0.0, b.j["Head"].y, 0.0))
    pts = []
    for i in range(count + 1):
        a = 2 * math.pi * i / count
        d = Vector((math.sin(a), -math.cos(a), 0.0))          # a=0: front
        z = base_z - dip * max(0.0, math.cos(a)) ** 2
        origin = Vector((axis.x, axis.y, z))
        hit, n = b.cast(origin + d * 0.3, -d)
        pts.append((hit + n * margin) if hit is not None else origin + d * 0.06)
    return pts


def build_neck_items(b):
    out = []
    j = b.j
    chain = Blob("chain")
    ring = neck_ring(b, j["Head"].z - 0.018, 0.05, 0.006)
    chain.polyline(ring, 0.005, 3.0)
    front = ring[0]
    chain.ellipsoid(front + Vector((0, -0.006, -0.026)), (0.02, 0.006, 0.024))
    obj = chain.to_mesh("Item__chain")
    decimate(obj, 3000)
    materials_for(obj, ["Item_A"])
    out.append(obj)

    cord = Blob("whistle")
    ring = neck_ring(b, j["Head"].z - 0.022, 0.085, 0.005)
    cord.polyline(ring, 0.0035, 3.0)
    cord_obj = cord.to_mesh("Cordao")
    whistle = Blob("Apito")
    front = ring[0] + Vector((0, -0.012, -0.03))
    whistle.capsule(front + Vector((-0.016, 0, 0)), front + Vector((0.02, -0.004, 0.004)), 0.012)
    whistle.ball(front + Vector((0.022, -0.004, -0.006)), 0.013)
    whistle_obj = whistle.to_mesh("Item__whistle")
    decimate(whistle_obj, 1500)
    decimate(cord_obj, 1500)
    materials_for(whistle_obj, ["Item_A"])
    materials_for(cord_obj, ["Item_B"])
    merge_keep_materials(whistle_obj, cord_obj)
    out.append(whistle_obj)
    return out


# ----------------------------------------------------------------- back ---
def build_back_items(b):
    out = []
    j = b.j
    chest_z = j["Chest"].z - 0.03
    back, _ = b.back_point(0.0, chest_z)
    shoulder_z = j["UpperArm.L"].z + 0.03

    # Backpack: body, front pocket and two straps over the shoulders.
    pack = Blob("pack")
    c = back + Vector((0, 0.07, -0.005))
    pack.ellipsoid(c, (0.12, 0.065, 0.13))
    pack.ellipsoid(c + Vector((0, 0.06, -0.04)), (0.085, 0.03, 0.06))
    body_obj = pack.to_mesh("Item__backpack")
    straps = Blob("Alcas")
    for sign in (-1.0, 1.0):
        x = sign * 0.065
        top_back, _ = b.back_point(x, shoulder_z - 0.02)
        top = b.push_out(Vector((x, j["Chest"].y, shoulder_z + 0.01)), 0.012, center=Vector((0, j["Chest"].y, j["Chest"].z)))
        front, _ = b.front_point(x * 1.2, j["Chest"].z - 0.02)
        low, _ = b.front_point(x * 1.35, j["Spine"].z)
        pts = [c + Vector((x, 0, 0.08)), top_back + Vector((0, 0.012, 0)), top]
        if front is not None:
            pts.append(front + Vector((0, -0.012, 0)))
        if low is not None:
            pts.append(low + Vector((0, -0.012, 0)))
        straps.polyline(pts, 0.011, 3.0)
    straps_obj = straps.to_mesh("Alcas")
    decimate(body_obj, 2500)
    decimate(straps_obj, 2000)
    materials_for(body_obj, ["Item_A", "Item_B"], lambda p: 1 if p.y > c.y + 0.05 else 0)
    materials_for(straps_obj, ["Item_B"])
    merge_keep_materials(body_obj, straps_obj)
    out.append(body_obj)

    # Court duffel: a bag lying across the back, strap across the chest.
    bag = Blob("duffel")
    a = back + Vector((-0.13, 0.075, -0.07))
    e = back + Vector((0.13, 0.075, 0.06))
    bag.capsule(a, e, 0.06)
    bag_obj = bag.to_mesh("Item__duffel")
    strap = Blob("AlcaBolsa")
    pts = [e]
    for t in (0.0, 0.33, 0.66, 1.0):
        x = 0.1 - 0.22 * t
        z = shoulder_z - 0.25 * t
        hit, n = b.front_point(x, z)
        if hit is not None:
            pts.append(hit + n * 0.012)
    pts.append(a)
    strap.polyline(pts, 0.009, 3.0)
    strap_obj = strap.to_mesh("AlcaBolsa")
    decimate(bag_obj, 2500)
    decimate(strap_obj, 2000)
    materials_for(bag_obj, ["Item_A", "Item_B"], lambda p: 1 if min((p - a).length, (p - e).length) < 0.05 else 0)
    materials_for(strap_obj, ["Item_B"])
    merge_keep_materials(bag_obj, strap_obj)
    out.append(bag_obj)

    # Skateboard strapped diagonally to the back.
    deck = Blob("skate")
    center = back + Vector((0, 0.05, 0.0))
    along = Vector((math.sin(0.5), 0, math.cos(0.5)))
    across = Vector((math.cos(0.5), 0, -math.sin(0.5)))
    deck.ellipsoid(center, (0.075, 0.009, 0.24), rotation=basis_quat(across, Vector((0, 1, 0)), along))
    deck_obj = deck.to_mesh("Item__skateboard")
    wheels = Blob("Rodas")
    for end in (-1.0, 1.0):
        for side in (-1.0, 1.0):
            wheels.ellipsoid(center + along * end * 0.17 + across * side * 0.05 + Vector((0, 0.03, 0)), (0.016, 0.014, 0.016), stiffness=3.0)
        wheels.capsule(center + along * end * 0.17 - across * 0.05 + Vector((0, 0.02, 0)), center + along * end * 0.17 + across * 0.05 + Vector((0, 0.02, 0)), 0.007)
    wheels_obj = wheels.to_mesh("Rodas")
    decimate(deck_obj, 1500)
    decimate(wheels_obj, 1500)
    materials_for(deck_obj, ["Item_A"])
    materials_for(wheels_obj, ["Item_B"])
    merge_keep_materials(deck_obj, wheels_obj)
    out.append(deck_obj)

    # Feathered wings.
    root = back + Vector((0, 0.03, 0.02))
    feathers = Blob("wings_feather")
    for sign in (-1.0, 1.0):
        base = root + Vector((sign * 0.04, 0, 0))
        feathers.capsule(base, base + Vector((sign * 0.2, 0.06, 0.12)), 0.022)
        for i in range(6):
            ang = math.radians(35 - i * 17)
            length = 0.26 - i * 0.025
            d = Vector((sign * math.cos(ang), 0.07, math.sin(ang))).normalized()
            start = base + Vector((sign * (0.03 + 0.025 * i), 0.01 * i, 0.08 - 0.02 * i))
            mid = start + d * length * 0.5
            rot = basis_quat(Vector((0, 1, 0)).cross(d).normalized(), Vector((0, 1, 0)), d)
            feathers.ellipsoid(mid, (0.035, 0.012, length * 0.5), rotation=rot, stiffness=3.0)
    wings_obj = feathers.to_mesh("Item__wings_feather")
    decimate(wings_obj, ACCESSORY_FACES)
    materials_for(wings_obj, ["Item_A"])
    out.append(wings_obj)

    # Bat wings: three finger bones with a scalloped membrane between them.
    bat = Blob("wings_bat")
    for sign in (-1.0, 1.0):
        base = root + Vector((sign * 0.04, 0, 0.01))
        elbow = base + Vector((sign * 0.15, 0.06, 0.12))
        tips = [elbow + Vector((sign * 0.17, 0.04, 0.05)), elbow + Vector((sign * 0.16, 0.04, -0.1)), elbow + Vector((sign * 0.06, 0.03, -0.2))]
        bat.capsule(base, elbow, 0.014)
        for t in tips:
            bat.capsule(elbow, t, 0.008)
        for k, t in enumerate(tips):
            prev = tips[k - 1] if k else elbow + Vector((0, 0, 0.02))
            mid = (elbow + t + prev) / 3.0
            span = (t - prev).length
            d = (t - prev).normalized()
            rot = basis_quat(d, Vector((0, 1, 0)), d.cross(Vector((0, 1, 0))).normalized())
            bat.ellipsoid(mid, (span * 0.55, 0.004, 0.07), rotation=rot)
        bat.ellipsoid((base + tips[2]) * 0.5 + Vector((0, 0.02, 0.02)), (0.09, 0.004, 0.07),
                      rotation=basis_quat((tips[2] - base).normalized(), Vector((0, 1, 0)), (tips[2] - base).normalized().cross(Vector((0, 1, 0))).normalized()))
    bat_obj = bat.to_mesh("Item__wings_bat")
    decimate(bat_obj, ACCESSORY_FACES)
    materials_for(bat_obj, ["Item_A"])
    out.append(bat_obj)
    return out


def build_watch(b):
    """Sport watch on the left wrist: a ring around the forearm and a face on top."""
    a, axis, _ = b.arm("L")
    length = arm_length(b, "L")
    c = a + axis * (length - 0.028)
    blob = Blob("watch")
    up = Vector((0, 0, 1))
    side = axis.cross(up).normalized()
    up = side.cross(axis).normalized()
    pts = []
    for i in range(25):
        ang = 2 * math.pi * i / 24
        d = side * math.cos(ang) + up * math.sin(ang)
        hit, n = b.cast(c + d * 0.1, -d)
        pts.append(hit + n * 0.007 if hit is not None else c + d * 0.04)
    blob.polyline(pts, 0.007, 3.0)
    obj = blob.to_mesh("Item__watch")
    top_hit, top_n = b.cast(c + up * 0.1, -up)
    face = Blob("Mostrador")
    face.ellipsoid(top_hit + top_n * 0.014, (0.02, 0.022, 0.009), rotation=basis_quat(side, axis, up))
    face_obj = face.to_mesh("Mostrador")
    decimate(obj, 1500)
    decimate(face_obj, 1000)
    materials_for(obj, ["Item_A"])
    materials_for(face_obj, ["Item_C"])
    merge_keep_materials(obj, face_obj)
    return obj


# ----------------------------------------------------------- extra items ---
def build_extra_items(b):
    """Champion crown, aviator glasses, hoop earrings and a tennis racket on the back."""
    out = []
    j = b.j

    # Crown: a gold band around the top of the head with points and gems.
    crown_obj = Blob("crown_gold")
    gems = Blob("Gemas")
    ring = []
    for k in range(37):
        az = 2 * math.pi * k / 36
        p = skull_point(b, direction(az, math.radians(52)))
        ring.append(p + (p - b.skull).normalized() * 0.012)
    crown_obj.polyline(ring, 0.012, 3.0)
    for k in range(8):
        base = ring[k * 36 // 8]
        out_dir = (base - b.skull).normalized()
        tip = base + (Vector((0, 0, 1)) * 0.8 + out_dir * 0.35).normalized() * 0.055
        crown_obj.capsule(base, tip, 0.011, 3.0)
        gems.ball(tip + Vector((0, 0, 0.008)), 0.011, 3.0)
    obj = crown_obj.to_mesh("Item__crown_gold")
    gem_obj = gems.to_mesh("Gemas")
    decimate(obj, 3000)
    decimate(gem_obj, 800)
    materials_for(obj, ["Item_A"])
    materials_for(gem_obj, ["Item_B"])
    merge_keep_materials(obj, gem_obj)
    out.append(obj)

    # Aviators: teardrop rims, dark glossy lenses, double bridge.
    face_n = Vector((0, -1, 0))
    rims = Blob("glasses_aviator")
    lenses = Blob("Lentes")
    centers = {}
    for side in ("L", "R"):
        hit, _n = eye_frame(b, side)
        c = hit + face_n * 0.032 + Vector((0, 0, -0.008))
        centers[side] = c
        pts = []
        for i in range(33):
            a = 2 * math.pi * i / 32
            s, co = math.sin(a), math.cos(a)
            ry = 0.062 if s > 0 else 0.082          # deeper at the bottom: teardrop
            x = co * 0.084 * (1.0 - 0.18 * max(0.0, -s) * (1.0 if b.side[side] * co < 0 else 0.4))
            pts.append(c + Vector((x, 0, s * ry)))
        rims.polyline(pts, 0.0045, 3.0)
        lenses.ellipsoid(c + Vector((0, 0.002, -0.006)), (0.08, 0.004, 0.068))
        outer = c + Vector((b.side[side] * 0.084, 0, 0.03))
        temple = b.push_out(Vector((b.side[side] * 0.21, b.skull.y - 0.02, 0.86)), 0.008)
        rims.polyline([outer, b.push_out(outer + Vector((b.side[side] * 0.03, 0.06, 0.0)), 0.008), temple], 0.004, 3.0)
    for dz in (0.035, 0.012):
        rims.polyline([centers["L"] + Vector((0.07, 0, dz)), (centers["L"] + centers["R"]) * 0.5 + Vector((0, -0.004, dz + 0.004)),
                       centers["R"] + Vector((-0.07, 0, dz))], 0.0038, 3.0)
    obj = rims.to_mesh("Item__glasses_aviator")
    lens_obj = lenses.to_mesh("Lentes")
    decimate(obj, 3000)
    decimate(lens_obj, 1200)
    materials_for(obj, ["Item_A"])
    materials_for(lens_obj, ["Item_C"])
    merge_keep_materials(obj, lens_obj)
    out.append(obj)

    # Hoop earrings hanging from each lobe.
    hoops = Blob("earrings_hoop")
    for side, sign in (("L", -1.0), ("R", 1.0)):
        lobe, _center, _tip = ears(b)[side]
        c = lobe + Vector((sign * 0.008, -0.002, -0.026))
        pts = [c + Vector((0, math.cos(a) * 0.022, math.sin(a) * 0.022)) for a in (2 * math.pi * i / 24 for i in range(25))]
        hoops.polyline(pts, 0.0035, 3.0)
    obj = hoops.to_mesh("Item__earrings_hoop")
    decimate(obj, 1500)
    materials_for(obj, ["Item_A"])
    out.append(obj)

    # Tennis racket strapped diagonally to the back.
    back, _ = b.back_point(0.0, j["Chest"].z - 0.03)
    centre = back + Vector((0.03, 0.045, 0.06))
    along = Vector((math.sin(-0.45), 0, math.cos(-0.45)))
    across = Vector((math.cos(-0.45), 0, -math.sin(-0.45)))
    frame = Blob("racket_back")
    head_pts = [centre + across * (math.cos(a) * 0.085) + along * (math.sin(a) * 0.11)
                for a in (2 * math.pi * i / 32 for i in range(33))]
    frame.polyline(head_pts, 0.008, 3.0)
    throat = centre - along * 0.11
    frame.polyline([throat + across * 0.03, throat - along * 0.05, throat - across * 0.03], 0.007, 3.0)
    handle = Blob("Cabo")
    handle.capsule(throat - along * 0.05, throat - along * 0.19, 0.013, 3.0)
    strings = Blob("Cordas")
    strings.ellipsoid(centre, (0.08, 0.0025, 0.105), rotation=basis_quat(across, Vector((0, 1, 0)), along))
    obj = frame.to_mesh("Item__racket_back")
    handle_obj = handle.to_mesh("Cabo")
    strings_obj = strings.to_mesh("Cordas")
    for part, faces in ((obj, 2000), (handle_obj, 800), (strings_obj, 600)):
        decimate(part, faces)
    materials_for(obj, ["Item_A"])
    materials_for(handle_obj, ["Item_B"])
    materials_for(strings_obj, ["Item_C"])
    merge_keep_materials(obj, handle_obj)
    merge_keep_materials(obj, strings_obj)
    out.append(obj)
    return out


# ----------------------------------------------------------------- shoes ---
def low_shoes(shoes, top_z):
    """Copy of the sculpted high-tops cut at top_z, with the opening capped."""
    mesh = shoes.data.copy()
    obj = link("Item__shoes_low", mesh)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6,
                           plane_co=(0, 0, top_z), plane_no=(0, 0, 1), clear_outer=True)
    rim = [e for e in bm.edges if e.is_boundary and all(abs(v.co.z - top_z) < 0.002 for v in e.verts)]
    bmesh.ops.holes_fill(bm, edges=rim, sides=0)
    bm.to_mesh(mesh)
    bm.free()
    return obj


# ------------------------------------------------------------------ main ---
RIGID_BONES = {
    "cap": "Head", "cap_back": "Head", "beanie": "Head", "bucket_hat": "Head", "visor": "Head",
    "headband": "Head", "bandana": "Head", "glasses_round": "Head", "glasses_square": "Head",
    "glasses_sport": "Head", "earrings": "Head", "headphones": "Head",
    "chain": "Chest", "whistle": "Chest", "backpack": "Chest", "duffel": "Chest",
    "skateboard": "Chest", "wings_feather": "Chest", "wings_bat": "Chest", "watch": "Forearm.L",
    "crown_gold": "Head", "glasses_aviator": "Head", "earrings_hoop": "Head", "racket_back": "Chest",
}


def build_items(body, j):
    """Builds every shop item. Returns (cloth, rigid): cloth = [(obj, trim, material)]
    to receive the body weights; rigid = [(obj, bone)]."""
    b = Body(body, j)
    cloth = [(o, t, m) for o, t, m, _k in build_garments(b)]
    rigid = []
    for obj in build_headwear(b) + build_glasses(b) + build_ear_items(b) + build_neck_items(b) + build_back_items(b) + [build_watch(b)] + build_extra_items(b):
        part = obj.name.split("__", 1)[1].split(".")[0]
        obj.name = "Item__" + part
        rigid.append((obj, RIGID_BONES[part]))
    for obj, _t, _m in cloth:
        print("ITEM", obj.name, len(obj.data.polygons), "faces (cloth)")
    for obj, bone in rigid:
        print("ITEM", obj.name, len(obj.data.polygons), "faces ->", bone)
    return cloth, rigid
