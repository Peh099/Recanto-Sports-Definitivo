"""Streetwear clothing and sneakers for the base athlete's shop.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_roupas.py -- \
        game/avatar/atleta_corpo.glb game/avatar/roupas/roupas.glb

Builds on the finished base body (it does not rebuild it), keeping its
skeleton so every piece bends with the body:

- Tops: bomber jacket, varsity jacket, quilted puffer, windbreaker, crewneck
  sweatshirt, oversized tee. Pants and shorts: cargo pants with side
  pockets, tapered joggers, baggy jeans, striped track pants, long mesh
  basketball shorts. Each is the body surface cut by planes (as the
  original garments, tools/blender/itens_atleta.py) and pushed out by a fit
  that varies over the piece (cinched ribbed cuffs and hems, puffer baffles,
  wide straight legs, tapered ankles), with thickness. Weights are copied
  from the body (nearest surface), so they deform with it.
- Sneakers: a retro high-top, a low court shoe and a chunky runner, from
  the base body's own sculpted shoes (they cover the feet the same way):
  small holes closed, an inner upper over the top of the foot; the toe,
  heel, stripe, collar and sole panels cut per pixel (clean edges).

No brand marks. Materials for the game's tinting (game/avatar/avatar_look.gd):
Item_A main color, Item_B second (ribbing, sole, panels), Item_C third
(zippers, overlays), Item_D satin (puffer shell, first color). Vertex colors
darken seams, quilting and stitching. tools/importar_roupas.gd turns the
pieces into skinned meshes. Coordinates: Blender, Z up, -Y is the face.
Design: design/atleta-chibi-plano.md.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import itens_atleta as base  # noqa: E402
import build_itens_cabeca as kit  # noqa: E402  (paint, finish, solidify...)

SEAM = 0.6
GARMENT_FACES = 10000
# Pants are denser: their stripes and panels are narrow.
BOTTOM_FACES = 12000
# The measured body (set in main), for the sneakers sized on the foot.
BODY = None
# Track pants stripes: centers out from the thigh's center line and half
# width (m); the mesh shorts' side panel starts this far out.
STRIPES = (0.052, 0.066)
STRIPE_HALF = 0.0055
SHORTS_PANEL = 0.066
# Where a sleeve meets the body (|x|, m): the shoulder seam of set-in sleeves.
SHOULDER_SEAM_X = 0.118


# ------------------------------------------------------------ the body ---
def load_body(src):
    """The body copy to measure and cut (world transform applied, skin
    groups kept), the armature, joints, and the base body's shoes."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    j = {bone.name: arm.matrix_world @ bone.head_local for bone in arm.data.bones}
    for side in ("L", "R"):
        j["_tip." + side] = arm.matrix_world @ arm.data.bones["Hand." + side].tail_local
    kept = {}
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and (o.name.startswith("Corpo") or o.name in ("Item__shoes_high", "Item__shoes_low")):
            copy = o.copy()
            copy.data = o.data.copy()
            bpy.context.scene.collection.objects.link(copy)
            copy.parent = None
            for m in list(copy.modifiers):
                copy.modifiers.remove(m)
            copy.data.transform(o.matrix_world)
            copy.matrix_world = Matrix.Identity(4)
            kept["Corpo" if o.name.startswith("Corpo") else o.name] = copy
    for o in list(bpy.context.scene.objects):
        if o != arm and o not in kept.values():
            bpy.data.objects.remove(o)
    body = kept["Corpo"]
    body.name = "CorpoMedida"
    return base.Body(body, j), arm, kept


def copy_weights(target, body):
    """Skin weights from the nearest point of the body surface (as the
    original garments, tools/blender/rig_atleta_corpo.py)."""
    target.vertex_groups.clear()
    for group in body.vertex_groups:
        target.vertex_groups.new(name=group.name)
    kit.base.select_only(target)
    mod = target.modifiers.new("Pesos", "DATA_TRANSFER")
    mod.object = body
    mod.use_vert_data = True
    mod.data_types_verts = {"VGROUP_WEIGHTS"}
    mod.vert_mapping = "POLYINTERP_NEAREST"
    bpy.ops.object.datalayout_transfer(modifier=mod.name)
    bpy.ops.object.modifier_apply(modifier=mod.name)


# ----------------------------------------------------------- garments ---
def cut_body(b, name, keep, cuts, faces=GARMENT_FACES):
    """The body surface kept by keep(p) and the (point, normal, region) cuts,
    as base.garment() but without pushing it out. Returns (obj, trim):
    trim(p) is the distance to the nearest cut (0 at a hem or cuff)."""
    def inside(p, margin=0.0):
        return all((p - pt).dot(n) >= margin for pt, n, r in cuts if r is None or r(p))

    mesh = b.obj.data.copy()
    obj = base.link("Item__" + name, mesh)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not (keep(f.calc_center_median()) and inside(f.calc_center_median(), -base.CUT_MARGIN))], context="FACES")
    for point, normal, region in cuts:
        touched = [f for f in bm.faces if region is None or any(region(v.co) for v in f.verts)]
        geom = list({e for f in touched for e in f.edges}) + touched + list({v for f in touched for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=point, plane_no=normal)
        doomed = [f for f in bm.faces if (region is None or region(f.calc_center_median())) and (f.calc_center_median() - point).dot(normal) < 0.0]
        bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    if mesh.shape_keys:
        obj.shape_key_clear()
    base.decimate(obj, faces)

    def trim(p):
        ds = [(p - pt).dot(n) for pt, n, r in cuts if r is None or r(p)]
        return max(0.0, min(ds)) if ds else 0.0
    return obj, trim


def inflate(obj, gap_of, rounds=4):
    """Pushes each vertex out along a smoothed normal by gap_of(point)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0006, edges=bm.edges[:])
    bm.normal_update()
    normals = {v: v.normal.copy() for v in bm.verts}
    for _ in range(rounds):
        normals = {v: (normals[v] + sum((normals[e.other_vert(v)] for e in v.link_edges), Vector())).normalized() for v in bm.verts}
    origin = {v: v.co.copy() for v in bm.verts}
    for v in bm.verts:
        v.co += normals[v] * gap_of(origin[v])
    bm.to_mesh(obj.data)
    bm.free()


def top_cuts(b, sleeve, hem_drop=0.005, collar=0.035, neckline=True):
    """A top's cuts: hem below the hips, collar (collar above the Head bone,
    the base of the neck), a crew neckline at the front, sleeves of length
    sleeve along the arm."""
    j = b.j
    cuts = [((0, 0, j["Hips"].z - hem_drop), (0, 0, 1), None),
            ((0, 0, j["Head"].z + collar), (0, 0, -1), None)]
    if neckline:
        cuts.append((Vector(j["Head"]) - Vector((0, 0, 0.004)), Vector((0, -0.3, -1)), lambda p: abs(p.x) < 0.075 and p.z > j["Chest"].z))
    for side in ("L", "R"):
        a, axis, _tip = b.arm(side)
        cuts.append((a + axis * sleeve, -axis, lambda p, s=side: b.near_arm(p, s)))
    return [(Vector(c[0]), Vector(c[1]).normalized(), c[2]) for c in cuts]


def arm_length(b, side):
    return base.arm_length(b, side)


def top(b, name, sleeve_share=1.0, hem_drop=0.005, collar=0.035, neckline=True):
    j = b.j
    not_hands = lambda p: abs(p.x) < 0.2 or any(b.along_arm(p, s) < arm_length(b, s) - 0.005 for s in ("L", "R") if b.near_arm(p, s))
    torso = lambda p: p.z > j["Hips"].z - 0.09 and p.z < j["Head"].z + 0.08
    sleeve = (arm_length(b, "L") - 0.004) * sleeve_share
    return cut_body(b, name, lambda p: torso(p) and not_hands(p), top_cuts(b, sleeve, hem_drop, collar, neckline))


def on_arm(b, p):
    return b.near_arm(p, "L") or b.near_arm(p, "R")


# Width (m) of the ramp painted across a panel edge (see panels()).
RAMP = 0.006


def ramp(d):
    """Panel weight from a signed distance d (m, > 0 inside the panel): a
    smooth ramp across the edge, 0.5 exactly on it (the game's shader splits
    there, game/avatar/spatial_item_panels.gdshader)."""
    return max(0.0, min(1.0, 0.5 + d / RAMP))


def panels(obj, second=None, third=None, shade=None, thickness=0.004):
    """Thickness, then per-vertex colors: R = second-color weight, G =
    third-color weight, B = shading (1 plain). One material, Item_P."""
    if thickness > 0.0:
        kit.solidify(obj, thickness, offset=-1.0)
    base.materials_for(obj, ["Item_P"])
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    mesh = obj.data
    while mesh.color_attributes:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in mesh.vertices:
        p = obj.matrix_world @ v.co
        layer.data[v.index].color = (second(p) if second else 0.0, third(p) if third else 0.0, shade(p) if shade else 1.0, 1.0)
    mesh.color_attributes.active_color = layer
    return obj


def line(d, width):
    """Shading of a stitched line at signed distance d (0 on it)."""
    return SEAM if abs(d) < width else 1.0


def rib_shade(p, trim, width):
    """Fine ribs on a band near a hem or cuff."""
    return 0.82 + 0.18 * (0.5 + 0.5 * math.cos((p.x + p.y + p.z) * 900)) if trim(p) < width else 1.0


def zip_weight(b, p):
    """Center-front zipper: a thin metal line down the front."""
    front = p.y < b.j["Chest"].y - 0.02 and p.z < b.j["Head"].z + 0.03
    return ramp(0.004 - abs(p.x)) if front else 0.0


def build_tops(b):
    j = b.j
    out = []
    RIB = 0.024

    # Bomber: boxy, ribbed collar, cuffs and hem (second color), metal zipper.
    obj, trim = top(b, "top_bomber", hem_drop=0.012, collar=0.045, neckline=False)
    inflate(obj, lambda p: 0.012 if trim(p) < RIB else (0.026 if on_arm(b, p) else 0.03))
    out.append(panels(obj, lambda p: ramp(RIB - trim(p)), lambda p: zip_weight(b, p), lambda p: rib_shade(p, trim, RIB)))

    # Varsity: body first color, sleeves and ribbing second, a stripe in the rib.
    obj, trim = top(b, "top_varsity", hem_drop=0.012, collar=0.045, neckline=False)
    inflate(obj, lambda p: 0.012 if trim(p) < RIB else 0.026)
    sleeve = lambda p: max(ramp(RIB - trim(p)), ramp(abs(p.x) - SHOULDER_SEAM_X))
    stripe = lambda p: ramp(0.0025 - abs(trim(p) - 0.011)) if abs(p.x) < SHOULDER_SEAM_X else 0.0
    out.append(panels(obj, lambda p: sleeve(p) * (1.0 - stripe(p)), lambda p: zip_weight(b, p), lambda p: rib_shade(p, trim, RIB)))

    # Puffer: thick, quilted in horizontal baffles, high collar, satin shell.
    obj, trim = top(b, "top_puffer", hem_drop=0.015, collar=0.065, neckline=False)
    hips = j["Hips"].z

    def baffle(p):
        if on_arm(b, p):
            return b.along_arm(p, "L" if p.x < 0 else "R") * math.pi / 0.06
        return (p.z - hips) * math.pi / 0.065
    inflate(obj, lambda p: 0.02 if trim(p) < 0.015 else 0.036 + 0.016 * abs(math.sin(baffle(p))))
    out.append(panels(obj, None, lambda p: zip_weight(b, p), lambda p: SEAM if abs(math.sin(baffle(p))) < 0.16 else 1.0, thickness=0.005))

    # Windbreaker: light, color-blocked chest band all round, zipper.
    obj, trim = top(b, "top_windbreaker", hem_drop=0.01, collar=0.05, neckline=False)
    inflate(obj, lambda p: 0.014 if trim(p) < 0.015 else 0.022)
    low, high = j["Chest"].z - 0.005, j["Chest"].z + 0.05
    band = lambda p: ramp(min(p.z - low, high - p.z, SHOULDER_SEAM_X - abs(p.x)))
    out.append(panels(obj, band, lambda p: zip_weight(b, p), lambda p: min(line(p.z - low, 0.002), line(p.z - high, 0.002))))

    # Crewneck sweatshirt: ribbed neck, cuffs and hem in the second color.
    obj, trim = top(b, "top_crewneck", hem_drop=0.01)
    inflate(obj, lambda p: 0.012 if trim(p) < RIB else 0.022)
    out.append(panels(obj, lambda p: ramp(RIB - trim(p)), None, lambda p: rib_shade(p, trim, RIB)))

    # Oversized tee: wide half sleeves to the elbow, a little longer, ribbed collar.
    obj, trim = top(b, "top_oversized", sleeve_share=0.55, hem_drop=0.025)
    inflate(obj, lambda p: 0.024 if on_arm(b, p) else 0.022)
    collar = lambda p: ramp(0.012 - trim(p)) if p.z > j["Chest"].z + 0.03 and not on_arm(b, p) else 0.0
    out.append(panels(obj, collar, None, lambda p: line(trim(p) - 0.006, 0.0015)))
    return out


def legs_of(b):
    j = b.j
    return lambda p: p.z < j["Hips"].z + 0.1 and abs(p.x) < 0.2


def bottom(b, name, hem_z):
    j = b.j
    waist = j["Hips"].z + 0.055
    cuts = [(Vector((0, 0, waist)), Vector((0, 0, -1)), None), (Vector((0, 0, hem_z)), Vector((0, 0, 1)), None)]
    return cut_body(b, name, legs_of(b), cuts, faces=BOTTOM_FACES)


def leg_side(b, p):
    """How far toward the outside of its leg p is (-1 inside .. 1 outside)."""
    centre = b.j["Thigh.L" if p.x < 0 else "Thigh.R"].x
    return max(-1.0, min(1.0, (abs(p.x) - abs(centre)) / 0.06))


def leg_out(b, p):
    """How far out from its thigh's center line p is, sideways (m)."""
    return abs(p.x) - abs(b.j["Thigh.L" if p.x < 0 else "Thigh.R"].x)


def build_bottoms(b):
    j = b.j
    out = []
    knee = j["Shin.L"].z
    hips = j["Hips"].z

    def drop(p, low, high):
        """low at the hips .. high at the floor."""
        return max(0.0, min(1.0, (hips - p.z) / max(hips - 0.05, 0.01))) * (high - low) + low

    # Cargo: wide straight legs, a flapped pocket on each thigh's outside.
    obj, trim = bottom(b, "pants_cargo", 0.075)
    top_p, bottom_p = hips - 0.05, knee + 0.03
    pocket = lambda p: leg_side(b, p) > 0.45 and bottom_p < p.z < top_p
    inflate(obj, lambda p: drop(p, 0.02, 0.04) + (0.012 if pocket(p) else 0.0))

    def cargo_shade(p):
        if leg_side(b, p) > 0.4 and bottom_p - 0.004 < p.z < top_p + 0.004:
            return min(line(p.z - top_p, 0.003), line(p.z - bottom_p, 0.003), line(p.z - (top_p - 0.022), 0.002))
        return line(abs(leg_side(b, p)) - 1.0, 0.04)
    out.append(panels(obj, None, None, cargo_shade))

    # Joggers: tapered, ribbed cuffs at the ankles and a ribbed waist.
    obj, trim = bottom(b, "pants_jogger", 0.085)
    inflate(obj, lambda p: 0.01 if trim(p) < 0.03 else drop(p, 0.022, 0.012))
    out.append(panels(obj, lambda p: ramp(0.03 - trim(p)), None, lambda p: rib_shade(p, trim, 0.03)))

    # Baggy jeans: wide, stitched side seams, a turned-up hem in a lighter wash.
    obj, trim = bottom(b, "pants_jeans", 0.075)
    inflate(obj, lambda p: drop(p, 0.022, 0.034))
    hem = lambda p: ramp(0.03 - trim(p)) if p.z < 0.2 else 0.0
    out.append(panels(obj, hem, None, lambda p: min(line(abs(leg_side(b, p)) - 1.0, 0.035), line(trim(p) - 0.03, 0.002))))

    # Track pants: two stripes down the outside of each leg.
    obj, trim = bottom(b, "pants_track", 0.085)
    inflate(obj, lambda p: drop(p, 0.02, 0.016))
    stripes = lambda p: max(ramp(STRIPE_HALF - abs(leg_out(b, p) - c)) for c in STRIPES)
    out.append(panels(obj, lambda p: stripes(p) if p.z < hips + 0.03 else 0.0))

    # Long mesh basketball shorts: past the knee, wide, a side panel.
    obj, trim = bottom(b, "shorts_mesh", knee - 0.035)
    inflate(obj, lambda p: drop(p, 0.026, 0.04))
    side = lambda p: max(ramp(leg_out(b, p) - SHORTS_PANEL), ramp(0.016 - trim(p)) if p.z < hips else 0.0)
    out.append(panels(obj, side, None, lambda p: 0.86 + 0.14 * (0.5 + 0.5 * math.cos(p.x * 1400) * math.cos(p.z * 1400))))
    return out


# ------------------------------------------------------------- shoes ---
# Sneakers start from the base body's own sculpted shoes (they cover the feet
# the same way), cleaned: small holes closed, a little more room at the
# instep, an inner upper over the top of the foot (the sculpt has no tongue).
# Not subdivided: its pieces are open shells, and smoothing pulls their edges
# apart (cracks). The panels' edges are cut per pixel instead (SHOE_RAMP).
SHOE_HOLE_SIDES = 40
SHOE_ROOM = 0.008
INSTEP_AT = 0.42
INSTEP_Z = 0.07
INSTEP_RADIUS = 0.05
INNER_UPPER_LOW = 0.025
INNER_UPPER_ABOVE = 0.004
INNER_UPPER_BACK = 0.62
INNER_UPPER_GAP = 0.006
# On the shoes the panels' distance is kept linear over a wide band (m): the
# GPU interpolates it inside each (large) triangle and cuts the edge per
# pixel, so it is smooth and every overlapping layer of the sculpt cuts it
# in the same place.
SHOE_RAMP = 0.04


def sramp(d):
    return max(0.0, min(1.0, 0.5 + d / SHOE_RAMP))
SOLE = 0.026


def shoe_from(source, name):
    obj = source.copy()
    obj.data = source.data.copy()
    bpy.context.scene.collection.objects.link(obj)
    obj.name = "Item__" + name
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=SHOE_HOLE_SIDES)
    bm.to_mesh(obj.data)
    bm.free()
    insteps = {}
    for sign in (-1.0, 1.0):
        pts = [v.co for v in obj.data.vertices if v.co.x * sign > 0]
        toe, heel = min(q.y for q in pts), max(q.y for q in pts)
        xs = [q.x for q in pts]
        insteps[sign] = Vector(((max(xs) + min(xs)) * 0.5, toe + (heel - toe) * INSTEP_AT, INSTEP_Z))

    def room(p):
        d = (p - insteps[1.0 if p.x > 0 else -1.0]).length
        return SHOE_ROOM * max(0.0, 1.0 - d / INSTEP_RADIUS) ** 2
    inflate(obj, room)
    # Inner upper: the foot's skin under the opening, cut by a plane (a
    # straight top edge), pushed out a little.
    top_z = max(v.co.z for v in obj.data.vertices)
    heel = max(v.co.y for v in obj.data.vertices)
    toe = min(v.co.y for v in obj.data.vertices)
    reach = toe + (heel - toe) * INNER_UPPER_BACK
    cuts = [(Vector((0.0, 0.0, top_z + INNER_UPPER_ABOVE)), Vector((0.0, 0.0, -1.0)), None),
            (Vector((0.0, reach, 0.0)), Vector((0.0, -1.0, 0.0)), None),
            (Vector((0.0, 0.0, INNER_UPPER_LOW)), Vector((0.0, 0.0, 1.0)), None)]
    inner, _trim = cut_body(BODY, "ParteInterna", lambda p: p.z < top_z + 0.02 and abs(p.x) < 0.2, cuts, faces=4000)
    inflate(inner, lambda p: INNER_UPPER_GAP)
    for group in obj.vertex_groups:
        if group.name not in inner.vertex_groups:
            inner.vertex_groups.new(name=group.name)
    for v in inner.data.vertices:
        inner.vertex_groups["Foot.L" if v.co.x < 0 else "Foot.R"].add([v.index], 1.0, "REPLACE")
    base.merge_into(obj, inner)
    return obj


def frames(obj):
    result = {}
    for sign in (-1.0, 1.0):
        pts = [v.co for v in obj.data.vertices if v.co.x * sign > 0]
        ys = [q.y for q in pts]
        xs = [q.x for q in pts]
        result[sign] = {"toe": min(ys), "heel": max(ys), "cx": (max(xs) + min(xs)) * 0.5,
                        "half": (max(xs) - min(xs)) * 0.5, "top": max(q.z for q in pts)}
    return result


def measure(f, p):
    """(u 0 toe .. 1 heel, side 0 middle .. 1 at the shoe's edge, z, top, length)."""
    side = f[1.0 if p.x > 0 else -1.0]
    length = side["heel"] - side["toe"]
    u = (p.y - side["toe"]) / max(length, 1e-4)
    return u, abs(p.x - side["cx"]) / max(side["half"], 1e-4), p.z, side["top"], length


def build_shoes(kept):
    out = []

    def sole(p):
        return sramp(SOLE - p.z)

    # Retro high-top: colored overlays (toe, heel, side stripe, collar).
    obj = shoe_from(kept["Item__shoes_high"], "shoes_retro")
    f = frames(obj)

    def retro(p):
        u, out_, z, top_z, length = measure(f, p)
        toe = min((0.2 - u) * length, 0.058 - z)
        heel = min((u - 0.8) * length, 0.088 - z)
        collar = z - (top_z - 0.016)
        centre = 0.04 + 0.035 * u
        stripe = min(0.012 - abs(z - centre), (out_ - 0.5) * 0.04, (u - 0.22) * length, (0.86 - u) * length)
        return sramp(max(toe, heel, collar, stripe))
    out.append(panels(obj, sole, lambda p: min(retro(p), 1.0 - sole(p)), None, thickness=0.0))

    # Low court shoe: clean upper, contrasting sole, a heel tab.
    obj = shoe_from(kept["Item__shoes_low"], "shoes_court")
    f = frames(obj)

    def tab(p):
        u, _o, z, _t, length = measure(f, p)
        return sramp(min((u - 0.86) * length, z - 0.045, 0.012 - abs(p.x - f[1.0 if p.x > 0 else -1.0]["cx"])))
    out.append(panels(obj, sole, lambda p: min(tab(p), 1.0 - sole(p)), None, thickness=0.0))

    # Chunky runner: the sole flares out, layered side and heel panels.
    obj = shoe_from(kept["Item__shoes_low"], "shoes_runner")
    f = frames(obj)
    for v in obj.data.vertices:
        if v.co.z < 0.03:
            side = f[1.0 if v.co.x > 0 else -1.0]
            centre = Vector((side["cx"], (side["toe"] + side["heel"]) * 0.5, v.co.z))
            flare = 1.0 - v.co.z / 0.03
            v.co = centre + (v.co - centre) * Vector((1.0 + 0.16 * flare, 1.0 + 0.05 * flare, 1.0))

    def runner(p):
        u, out_, z, _t, length = measure(f, p)
        heel = min((u - 0.72) * length, 0.075 - z)
        mid = min(0.05 - z, (u - 0.3) * length, (0.62 - u) * length, (out_ - 0.4) * 0.05)
        return sramp(max(heel, mid))
    out.append(panels(obj, sole, lambda p: min(runner(p), 1.0 - sole(p)), None, thickness=0.0))
    return out


# ---------------------------------------------------------------- main ---
def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    only = args[2:]
    b, arm, kept = load_body(src)
    body = b.obj
    made = []
    if not only or "tops" in only:
        made += build_tops(b)
    if not only or "bottoms" in only:
        made += build_bottoms(b)
    for obj in made:
        copy_weights(obj, body)
    global BODY
    BODY = b
    shoes = build_shoes(kept) if not only or "shoes" in only else []
    for obj in made + shoes:
        obj.data.name = obj.name
        obj.parent = arm
        obj.matrix_parent_inverse = arm.matrix_world.inverted()
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
        print("ROUPA", obj.name, len(obj.data.polygons), "faces", len(obj.vertex_groups), "grupos")
    for o in list(bpy.context.scene.objects):
        if o not in made + shoes and o != arm:
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE", export_skins=True)
    print("ROUPAS_EXPORTED", out)


if __name__ == "__main__":
    main()
