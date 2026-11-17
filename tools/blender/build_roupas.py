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
- Sneakers: a retro high-top, a low court shoe and a chunky runner, made
  from the base body's own shoes (Item__shoes_high / Item__shoes_low, so
  they cover the feet the same way): panels, toe cap, heel counter, side
  stripe, collar and sole get their own material; the runner's sole flares.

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
GARMENT_FACES = 7000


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


def rib(t, width=0.022):
    """1 on a ribbed band (within width of a hem or cuff), 0 elsewhere."""
    return 1.0 if t < width else 0.0


def front_zip(b, p):
    return abs(p.x) < 0.007 and p.y < b.j["Chest"].y - 0.02 and p.z < b.j["Head"].z + 0.02


def finish_garment(obj, materials, index_of, shade, thickness=0.004):
    kit.solidify(obj, thickness, offset=-1.0)
    kit.finish(obj, materials, index_of, shade)
    return obj


def build_tops(b):
    j = b.j
    out = []

    # Bomber: boxy, ribbed collar, cuffs and hem, a center zipper.
    obj, trim = top(b, "top_bomber", hem_drop=0.012, collar=0.045, neckline=False)
    inflate(obj, lambda p: 0.012 if rib(trim(p)) else (0.026 if on_arm(b, p) else 0.03))
    out.append(finish_garment(obj, ["Item_A", "Item_B", "Item_C"],
                              lambda p: 2 if front_zip(b, p) else (1 if rib(trim(p), 0.024) else 0),
                              lambda p: (0.8 + 0.2 * (0.5 + 0.5 * math.cos(p.z * 900))) if rib(trim(p), 0.024) else 1.0))

    # Varsity: body in the first color, sleeves in the second, striped rib.
    obj, trim = top(b, "top_varsity", hem_drop=0.012, collar=0.045, neckline=False)
    inflate(obj, lambda p: 0.012 if rib(trim(p)) else 0.026)
    stripes = lambda p: SEAM * 0.6 if rib(trim(p), 0.024) and 0.008 < trim(p) < 0.013 else 1.0
    out.append(finish_garment(obj, ["Item_A", "Item_B", "Item_C"],
                              lambda p: 1 if rib(trim(p), 0.024) or on_arm(b, p) else (2 if front_zip(b, p) else 0), stripes))

    # Puffer: thick, quilted in horizontal baffles, high collar.
    obj, trim = top(b, "top_puffer", hem_drop=0.015, collar=0.065, neckline=False)
    base_z = j["Hips"].z

    def puff(p):
        if rib(trim(p), 0.015):
            return 0.02
        wave = abs(math.sin((p.z - base_z) * math.pi / 0.065)) if not on_arm(b, p) else abs(math.sin(b.along_arm(p, "L" if p.x < 0 else "R") * math.pi / 0.06))
        return 0.036 + 0.016 * wave
    inflate(obj, puff)
    quilt = lambda p: SEAM if (not on_arm(b, p) and abs(math.sin((p.z - base_z) * math.pi / 0.065)) < 0.18) else 1.0
    out.append(finish_garment(obj, ["Item_D", "Item_C"], lambda p: 1 if front_zip(b, p) else 0, quilt, thickness=0.005))

    # Windbreaker: light, color-blocked chest band, zipper.
    obj, trim = top(b, "top_windbreaker", hem_drop=0.01, collar=0.05, neckline=False)
    inflate(obj, lambda p: 0.014 if rib(trim(p), 0.015) else 0.022)
    band = lambda p: j["Chest"].z - 0.005 < p.z < j["Chest"].z + 0.05 and not on_arm(b, p)
    out.append(finish_garment(obj, ["Item_A", "Item_B", "Item_C"],
                              lambda p: 2 if front_zip(b, p) else (1 if band(p) else 0),
                              lambda p: SEAM if any(abs(p.z - (j["Chest"].z + d)) < 0.0025 for d in (-0.005, 0.05)) and not on_arm(b, p) else 1.0))

    # Crewneck sweatshirt: ribbed neck, cuffs and hem in the second color.
    obj, trim = top(b, "top_crewneck", hem_drop=0.01)
    inflate(obj, lambda p: 0.012 if rib(trim(p)) else 0.022)
    out.append(finish_garment(obj, ["Item_A", "Item_B"], lambda p: 1 if rib(trim(p), 0.024) else 0,
                              lambda p: (0.82 + 0.18 * (0.5 + 0.5 * math.cos(p.z * 900))) if rib(trim(p), 0.024) else 1.0))

    # Oversized tee: dropped hem, wide half sleeves to the elbow.
    obj, trim = top(b, "top_oversized", sleeve_share=0.55, hem_drop=0.05)
    inflate(obj, lambda p: 0.024 if on_arm(b, p) else 0.022)
    out.append(finish_garment(obj, ["Item_A", "Item_B"], lambda p: 1 if rib(trim(p), 0.012) and p.z > j["Chest"].z else 0,
                              lambda p: SEAM if 0.004 < trim(p) < 0.007 else 1.0))
    return out


def legs_of(b):
    j = b.j
    return lambda p: p.z < j["Hips"].z + 0.1 and abs(p.x) < 0.2


def bottom(b, name, hem_z):
    j = b.j
    waist = j["Hips"].z + 0.055
    cuts = [(Vector((0, 0, waist)), Vector((0, 0, -1)), None), (Vector((0, 0, hem_z)), Vector((0, 0, 1)), None)]
    return cut_body(b, name, legs_of(b), cuts)


def leg_side(b, p):
    """How far toward the outside of its leg p is (-1 inside .. 1 outside)."""
    centre = b.j["Thigh.L" if p.x < 0 else "Thigh.R"].x
    return max(-1.0, min(1.0, (abs(p.x) - abs(centre)) / 0.06))


def build_bottoms(b):
    j = b.j
    out = []
    knee = j["Shin.L"].z
    hips = j["Hips"].z

    def drop(p, low, high):
        """0 at the hips .. 1 at the floor."""
        return max(0.0, min(1.0, (hips - p.z) / max(hips - 0.05, 0.01))) * (high - low) + low

    # Cargo: wide straight legs, a flapped pocket on each thigh's outside.
    obj, trim = bottom(b, "pants_cargo", 0.075)
    pocket = lambda p: leg_side(b, p) > 0.45 and knee + 0.03 < p.z < hips - 0.05
    inflate(obj, lambda p: drop(p, 0.02, 0.04) + (0.012 if pocket(p) else 0.0))
    edge = lambda p: pocket(p) and (abs(p.z - (hips - 0.05)) < 0.004 or abs(p.z - (knee + 0.03)) < 0.004 or abs(p.z - (hips - 0.075)) < 0.003)
    out.append(finish_garment(obj, ["Item_A"], None, lambda p: SEAM if edge(p) or (abs(leg_side(b, p)) > 0.96) else 1.0))

    # Joggers: tapered, ribbed cuffs at the ankles, ribbed waist.
    obj, trim = bottom(b, "pants_jogger", 0.085)
    inflate(obj, lambda p: 0.01 if rib(trim(p), 0.028) else drop(p, 0.022, 0.012))
    out.append(finish_garment(obj, ["Item_A", "Item_B"], lambda p: 1 if rib(trim(p), 0.03) else 0,
                              lambda p: (0.8 + 0.2 * (0.5 + 0.5 * math.cos((p.x + p.y) * 700))) if rib(trim(p), 0.03) else 1.0))

    # Baggy jeans: wide, stitched side seams, a turned-up hem.
    obj, trim = bottom(b, "pants_jeans", 0.075)
    inflate(obj, lambda p: drop(p, 0.022, 0.034))
    out.append(finish_garment(obj, ["Item_A", "Item_B"], lambda p: 1 if trim(p) < 0.03 and p.z < 0.2 else 0,
                              lambda p: SEAM if abs(leg_side(b, p)) > 0.95 or 0.028 < trim(p) < 0.032 else 1.0))

    # Track pants: two stripes down the outside of each leg.
    obj, trim = bottom(b, "pants_track", 0.085)
    inflate(obj, lambda p: drop(p, 0.02, 0.016))
    stripe = lambda p: any(abs(leg_side(b, p) - c) < 0.07 for c in (0.72, 0.9))
    out.append(finish_garment(obj, ["Item_A", "Item_B"], lambda p: 1 if stripe(p) else 0, lambda p: 1.0))

    # Long mesh basketball shorts: past the knee, wide, side panel.
    obj, trim = bottom(b, "shorts_mesh", knee - 0.035)
    inflate(obj, lambda p: drop(p, 0.026, 0.04))
    panel = lambda p: leg_side(b, p) > 0.62
    out.append(finish_garment(obj, ["Item_A", "Item_B"], lambda p: 1 if panel(p) or rib(trim(p), 0.018) else 0,
                              lambda p: 0.85 + 0.15 * (0.5 + 0.5 * math.cos(p.x * 1400) * math.cos(p.z * 1400))))
    return out


# ------------------------------------------------------------- shoes ---
def build_shoes(kept):
    """Sneakers made from the base body's own shoes, painted in panels."""
    out = []

    def shoe_from(source, name):
        obj = source.copy()
        obj.data = source.data.copy()
        bpy.context.scene.collection.objects.link(obj)
        obj.name = "Item__" + name
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.normal_update()
        for v in bm.verts:
            v.co += v.normal * 0.0015
        bm.to_mesh(obj.data)
        bm.free()
        return obj

    def frame(obj):
        """Per side (x sign): toe y, heel y, half width, center x, top z."""
        out_frames = {}
        for sign in (-1.0, 1.0):
            pts = [v.co for v in obj.data.vertices if v.co.x * sign > 0]
            ys = [p.y for p in pts]
            xs = [p.x for p in pts]
            out_frames[sign] = {"toe": min(ys), "heel": max(ys), "cx": (max(xs) + min(xs)) * 0.5,
                                "half": (max(xs) - min(xs)) * 0.5, "top": max(p.z for p in pts)}
        return out_frames

    def regions(obj, f, p):
        side = f[1.0 if p.x > 0 else -1.0]
        length = side["heel"] - side["toe"]
        u = (p.y - side["toe"]) / max(length, 1e-4)            # 0 toe .. 1 heel
        outward = (abs(p.x) - abs(side["cx"])) / max(side["half"], 1e-4)
        sole = p.z < 0.026
        toe = u < 0.2 and p.z < 0.06
        heel = u > 0.82 and p.z < 0.1
        collar = p.z > side["top"] - 0.016
        swoop = abs(outward) > 0.55 and 0.035 + 0.05 * u < p.z < 0.055 + 0.06 * u and 0.2 < u < 0.85
        return sole, toe, heel, collar, swoop, u

    # Retro high-top: white base, colored overlays (toe, heel, side, collar).
    obj = shoe_from(kept["Item__shoes_high"], "shoes_retro")
    f = frame(obj)

    def retro(p):
        sole, toe, heel, collar, swoop, _u = regions(obj, f, p)
        return 1 if sole else (2 if toe or heel or swoop or collar else 0)
    kit.finish(obj, ["Item_A", "Item_B", "Item_C"], retro, lambda p: SEAM if 0.024 < p.z < 0.03 else 1.0)
    out.append(obj)

    # Low court shoe: clean upper, gum sole, a heel tab.
    obj = shoe_from(kept["Item__shoes_low"], "shoes_court")
    f = frame(obj)

    def court(p):
        sole, _toe, heel, _collar, _swoop, _u = regions(obj, f, p)
        return 1 if sole else (2 if heel and p.z > 0.04 else 0)
    kit.finish(obj, ["Item_A", "Item_B", "Item_C"], court, lambda p: SEAM if 0.024 < p.z < 0.029 else 1.0)
    out.append(obj)

    # Chunky runner: the sole flares out, layered panels and a mesh toe.
    obj = shoe_from(kept["Item__shoes_low"], "shoes_runner")
    f = frame(obj)
    for v in obj.data.vertices:
        if v.co.z < 0.03:
            side = f[1.0 if v.co.x > 0 else -1.0]
            centre = Vector((side["cx"], (side["toe"] + side["heel"]) * 0.5, v.co.z))
            flare = 1.0 + 0.16 * (1.0 - v.co.z / 0.03)
            v.co = centre + (v.co - centre) * Vector((flare, 1.0 + 0.05 * (1.0 - v.co.z / 0.03), 1.0))

    def runner(p):
        sole, toe, heel, collar, swoop, u = regions(obj, f, p)
        return 1 if sole else (2 if heel or swoop or (0.3 < u < 0.6 and p.z < 0.05) else 0)
    kit.finish(obj, ["Item_A", "Item_B", "Item_C"], runner,
               lambda p: SEAM if (0.024 < p.z < 0.03 or 0.012 < p.z < 0.015) else (0.85 if p.z < 0.06 and (p.y * 600) % 2 < 0.5 else 1.0))
    out.append(obj)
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
