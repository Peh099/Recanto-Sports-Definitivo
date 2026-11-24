"""Golfe gear for the base athlete's shop.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_golfe.py -- \
        game/avatar/atleta_corpo.glb game/avatar/golfe/golfe.glb

Then import (Godot):
    godot --headless --path . --import
    godot --headless --path . -s tools/importar_roupas.gd -- \
        res://game/avatar/golfe/golfe.glb res://game/avatar/golfe res://game/avatar/golfe/golfe.json

Builds on the finished base body with the streetwear tools
(tools/blender/build_roupas.py) and the back items' helpers
(tools/blender/build_costas.py), keeping its skeleton:

- shoes_golf: a low shoe from the base body's low shoe, with a saddle
  across the instep (second color), a light sole (third color) and short
  soft spikes under it, bound to the foot.
- glove_golf: one glove, on the left hand only (as golfers wear it), close
  to the hand, with a cuff strap at the wrist in the second color.
- golf_bag: a round bag across the back (bottom at the right hip, mouth at
  the left shoulder) with a collar and a base in the second color, a strap
  across the chest, and three club heads standing out of its mouth (third
  color, metal); every vertex follows the Chest bone.

Materials as the streetwear (game/avatar/spatial_item_panels.gdshader): one
Item_P material; per-vertex R = second color weight, G = third color
weight, B = shading. No brand marks. Coordinates: Blender, Z up, -Y is the
face, L side at -X, +Y the back. Design: design/atleta-chibi-plano.md.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_roupas as R  # noqa: E402  (load_body, shoes, cuts, panels...)
import build_costas as C  # noqa: E402  (back_y, around_torso, ribbon, role)

base = R.base
kit = R.kit

# Spikes: radius, height (m) and where they sit along the sole (u 0 toe ..
# 1 heel, across -1..1 of the half width): soft and low, unlike cleats.
SPIKE_RADIUS = 0.0034
SPIKE_HEIGHT = 0.0028
SPIKES = [(0.14, -0.4), (0.14, 0.4), (0.3, 0.0), (0.42, -0.45), (0.42, 0.45), (0.8, -0.35), (0.8, 0.35)]
# Saddle: where it runs along the shoe (u) and how high above the sole (m).
SADDLE = (0.3, 0.6)
# Glove: gap over the hand, the strap's width at the wrist, how far it goes
# up the forearm.
GLOVE_GAP = 0.0042
STRAP = 0.012
CUFF_LENGTH = 0.02
# Bag: its axis from the bottom (right hip) to the mouth (left shoulder),
# radius, how far off the back, the strap's gap.
BAG_BOTTOM = Vector((0.085, 0.0, 0.36))
BAG_TOP = Vector((-0.07, 0.0, 0.62))
BAG_RADIUS = 0.05
BAG_OFF = 0.058
STRAP_GAP = 0.012


def side_of(p):
    return "L" if p.x < 0 else "R"


def split_at(obj, point, normal, region):
    """Cuts the mesh along a plane (only where region(p)), so a color edge
    there follows an edge loop instead of crossing big triangles."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    faces = [f for f in bm.faces if region(f.calc_center_median())]
    geom = list({e for f in faces for e in f.edges}) + faces + list({v for f in faces for v in f.verts})
    bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=point, plane_no=normal)
    bm.to_mesh(obj.data)
    bm.free()


# --------------------------------------------------------------- shoes ---
def build_shoes(kept):
    obj = R.shoe_from(kept["Item__shoes_low"], "shoes_golf")
    f = R.frames(obj)
    sole_z = min(v.co.z for v in obj.data.vertices)
    spikes_mesh = bpy.data.meshes.new("Cravos")
    bm = bmesh.new()
    deform = bm.verts.layers.deform.verify()
    groups = [g.name for g in obj.vertex_groups]
    for sign in (-1.0, 1.0):
        side = f[sign]
        length = side["heel"] - side["toe"]
        foot = groups.index("Foot.L" if sign < 0 else "Foot.R")
        for u, across in SPIKES:
            centre = Vector((side["cx"] + across * side["half"] * 0.8, side["toe"] + u * length, sole_z))
            made = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8,
                                         radius1=SPIKE_RADIUS * 0.6, radius2=SPIKE_RADIUS, depth=SPIKE_HEIGHT)
            for v in made["verts"]:
                v.co += centre + Vector((0.0, 0.0, -SPIKE_HEIGHT * 0.5 + 0.001))
                v[deform][foot] = 1.0
    bm.to_mesh(spikes_mesh)
    bm.free()
    spikes = base.link("Cravos", spikes_mesh)
    for name in groups:
        spikes.vertex_groups.new(name=name)
    base.merge_into(obj, spikes)

    # Cut the shoe at the saddle's two edges (across each foot), so the
    # brown band ends on a straight edge loop.
    for sign in (-1.0, 1.0):
        side = f[sign]
        length = side["heel"] - side["toe"]
        region = (lambda s: lambda p: p.x * s > 0)(sign)
        for u in SADDLE:
            split_at(obj, Vector((0.0, side["toe"] + u * length, 0.0)), Vector((0.0, 1.0, 0.0)), region)

    def sole(p):
        return R.sramp(R.SOLE - p.z)

    def saddle(p):
        # A band over the instep, from the sole's edge up over the laces.
        u, _out, _z, _top, length = R.measure(f, p)
        return min(R.sramp(min((u - SADDLE[0]) * length, (SADDLE[1] - u) * length)), 1.0 - sole(p))
    return R.panels(obj, saddle, sole, None, thickness=0.0)


# --------------------------------------------------------------- glove ---
def build_glove(b, body):
    j = b.j
    wrist = j["Hand.L"]
    axis = (j["_tip.L"] - wrist).normalized()

    def keep(p):
        return p.x < 0 and (p - wrist).dot(axis) > -CUFF_LENGTH - 0.03 and (p - wrist).length < 0.26
    region = lambda p: p.x < 0  # noqa: E731
    # Fine enough to keep the fingers apart (a golf glove is thin, not a mitt).
    obj, _trim = R.cut_body(b, "glove_golf", keep, [(wrist - axis * CUFF_LENGTH, axis, region)], faces=12000)
    # The strap's edges follow edge loops, so it is a clean band.
    for at in (0.004 - STRAP * 0.5, 0.004 + STRAP * 0.5):
        split_at(obj, wrist + axis * at, axis, region)
    R.inflate(obj, lambda p: GLOVE_GAP)
    R.copy_weights(obj, body)

    def strap(p):
        # The strap round the wrist, in the second color.
        along = (p - wrist).dot(axis)
        return R.ramp(STRAP * 0.5 - abs(along - 0.004))
    return R.panels(obj, strap, None, None, thickness=0.0016)


# ----------------------------------------------------------------- bag ---
def build_bag(b, body):
    j = b.j
    parts = []
    axis = (BAG_TOP - BAG_BOTTOM).normalized()
    across = axis.cross(C.BACK).normalized()
    sections = 20
    rings = []
    centres = []
    bm = bmesh.new()
    for i in range(sections + 1):
        t = i / sections
        p = BAG_BOTTOM.lerp(BAG_TOP, t)
        p.y = C.back_y(b, p.x, p.z) + BAG_OFF
        centres.append(p)
        # Rounded base, straight body, a slightly wider collar at the mouth.
        r = BAG_RADIUS * (0.82 + 0.18 * min(1.0, t * 8.0)) * (1.06 if t > 0.9 else 1.0)
        ring = []
        for k in range(24):
            a = 2.0 * math.pi * k / 24
            ring.append(bm.verts.new(p + across * math.cos(a) * r + C.BACK * math.sin(a) * r * 0.9))
        rings.append(ring)
    for r1, r2 in zip(rings, rings[1:]):
        for k in range(24):
            bm.faces.new((r1[k], r1[(k + 1) % 24], r2[(k + 1) % 24], r2[k]))
    bm.faces.new(rings[0])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bag = kit.new_object("Bolsa", bm)
    base.apply_modifier(bag, "SUBSURF", levels=1)
    length = (BAG_TOP - BAG_BOTTOM).length

    def along(p):
        return (p - centres[0]).dot(axis) / length
    C.role(bag, second=lambda p: max(C.base_ramp((0.12 - along(p)) * length), C.base_ramp((along(p) - 0.86) * length)),
           shade=lambda p: C.SEAM if abs(along(p) - 0.12) < 0.006 or abs(along(p) - 0.86) < 0.006 else 1.0)
    parts.append(bag)
    # A side pocket along the bag, on the outside.
    pocket_pts = [centres[i] + C.BACK * BAG_RADIUS * 0.92 for i in range(5, 13)]
    parts.append(C.role(kit.tube(pocket_pts, 0.018, sides=10, name="Bolso"), second=1.0))
    # Three club heads out of the mouth: short shafts, then a head each.
    mouth = centres[-1]
    for k, (dx, lift, kind) in enumerate([(-0.022, 0.05, 0), (0.0, 0.07, 1), (0.024, 0.045, 2)]):
        root = mouth + across * dx
        tip = root + axis * lift + C.BACK * 0.006 * (k - 1)
        parts.append(C.role(kit.tube([root - axis * 0.02, tip], 0.0035, sides=6, name="Haste"), third=1.0))
        if kind == 1:
            # A wood: a round head, under a knitted cover (second color).
            head = C.rounded_box("Capa", tip + axis * 0.018, Vector((0.034, 0.03, 0.04)), 0.012)
            parts.append(C.role(head, second=1.0))
        else:
            head = C.rounded_box("Cabeca", tip + axis * 0.008 - across * 0.01, Vector((0.034, 0.01, 0.018)), 0.003, segments=2)
            parts.append(C.role(head, third=1.0))
    # The strap: round the torso, high over the left shoulder, low at the right hip.
    hips, shoulder = j["Hips"].z + 0.03, j["Head"].z - 0.04
    strap_pts = C.around_torso(b, lambda a: (hips + shoulder) * 0.5 + (shoulder - hips) * 0.5 * math.cos(a + math.pi * 0.25), STRAP_GAP)
    parts.append(C.role(C.ribbon(strap_pts, 0.024, 0.006, C.torso_normal(b), closed=True, name="Tira"), second=1.0))
    obj = kit.join(parts[0], *parts[1:])
    obj.name = "Item__golf_bag"
    # Every vertex on the Chest bone, the other groups present and empty.
    for group in body.vertex_groups:
        obj.vertex_groups.new(name=group.name)
    obj.vertex_groups["Chest"].add(range(len(obj.data.vertices)), 1.0, "REPLACE")
    return obj


# ---------------------------------------------------------------- main ---
def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    b, arm, kept = R.load_body(src)
    body = b.obj
    R.BODY = b
    made = [build_shoes(kept), build_glove(b, body), build_bag(b, body)]
    for obj in made:
        obj.data.name = obj.name
        obj.parent = arm
        obj.matrix_parent_inverse = arm.matrix_world.inverted()
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
        print("GOLFE", obj.name, len(obj.data.polygons), "faces", len(obj.vertex_groups), "grupos")
    for o in list(bpy.context.scene.objects):
        if o not in made and o != arm:
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    try:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE", export_skins=True)
    except TypeError:
        # Blender before 4.2 names the vertex color option export_colors.
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_colors=True, export_skins=True)
    print("GOLFE_EXPORTED", out)


if __name__ == "__main__":
    main()
