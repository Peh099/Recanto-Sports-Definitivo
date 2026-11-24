"""Futebol gear for the base athlete's shop.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_futebol.py -- \
        game/avatar/atleta_corpo.glb game/avatar/futebol/futebol.glb

Then import (Godot):
    godot --headless --path . --import
    godot --headless --path . -s tools/importar_roupas.gd -- \
        res://game/avatar/futebol/futebol.glb res://game/avatar/futebol res://game/avatar/futebol/futebol.json

Builds on the finished base body with the streetwear tools
(tools/blender/build_roupas.py), keeping its skeleton:

- shoes_cleats: a low boot from the base body's low shoe (as the court
  shoe), a side stripe, and twelve studs under the sole in the stripe's
  color (eight on the forefoot, four on the heel), bound to the foot.
- gloves_keeper: padded goalkeeper gloves: the hand's own surface pushed
  out (thick fingers, a palm), with a wide cuff over the wrist.
- shin_guards: a curved guard over the front of each shin, between the
  ankle and the knee, with a rim and a middle stripe.
- armband_captain: a band around the left upper arm with a "C" on the
  outside.

Materials as the streetwear (game/avatar/spatial_item_panels.gdshader): one
Item_P material; per-vertex R = second color weight, G = third color
weight, B = shading. No brand marks. Coordinates: Blender, Z up, -Y is the
face, L side at -X. Design: design/atleta-chibi-plano.md.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_roupas as R  # noqa: E402  (load_body, shoes, cuts, panels...)

base = R.base

# Studs: radius, height (m), and where they sit along the sole
# (u 0 toe .. 1 heel, across -1..1 of the half width).
# Twelve per boot, big and tall enough to read from the camera, in the
# third color (the stripe's) so they stand out from the sole.
STUD_RADIUS = 0.0058
STUD_HEIGHT = 0.0105
STUDS = [(0.08, 0.0), (0.16, -0.55), (0.16, 0.55), (0.27, -0.6), (0.27, 0.6), (0.38, -0.55), (0.38, 0.55),
         (0.49, 0.0), (0.74, -0.5), (0.74, 0.5), (0.88, -0.45), (0.88, 0.45)]
# Gloves: gap over the hand, extra on the cuff, how far the cuff goes up the forearm.
GLOVE_GAP = 0.0055
CUFF_EXTRA = 0.0045
CUFF_LENGTH = 0.032
# Shin guards: gap over the sock, top and bottom margins from knee and ankle.
GUARD_GAP = 0.0105
GUARD_TOP = 0.03
GUARD_BOTTOM = 0.04
# Armband: where along the upper arm (0 shoulder .. 1 elbow), width, gap (over a
# short sleeve, as a real armband).
BAND_AT = 0.52
BAND_HALF = 0.021
BAND_GAP = 0.018


def side_of(p):
    return "L" if p.x < 0 else "R"


def densify(obj, cuts):
    """Subdivides every edge [cuts] times: color bands as narrow as the
    armband's "C" need vertices closer than the body's own."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    bm.to_mesh(obj.data)
    bm.free()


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


# ------------------------------------------------------------- cleats ---
def build_cleats(kept, body):
    obj = R.shoe_from(kept["Item__shoes_low"], "shoes_cleats")
    f = R.frames(obj)
    sole_z = min(v.co.z for v in obj.data.vertices)
    # Studs: small cylinders under the sole, weighted to the foot.
    studs_mesh = bpy.data.meshes.new("Travas")
    bm = bmesh.new()
    deform = bm.verts.layers.deform.verify()
    groups = [g.name for g in obj.vertex_groups]
    for sign in (-1.0, 1.0):
        side = f[sign]
        length = side["heel"] - side["toe"]
        foot = groups.index("Foot.L" if sign < 0 else "Foot.R")
        for u, across in STUDS:
            centre = Vector((side["cx"] + across * side["half"] * 0.8, side["toe"] + u * length, sole_z))
            made = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=10,
                                         radius1=STUD_RADIUS * 0.8, radius2=STUD_RADIUS, depth=STUD_HEIGHT)
            for v in made["verts"]:
                v.co += centre + Vector((0.0, 0.0, -STUD_HEIGHT * 0.5 + 0.0015))
                v[deform][foot] = 1.0
    bm.to_mesh(studs_mesh)
    bm.free()
    studs = base.link("Travas", studs_mesh)
    for name in groups:
        studs.vertex_groups.new(name=name)
    base.merge_into(obj, studs)

    def stud(p):
        return p.z < sole_z - 0.0008

    def sole(p):
        return 0.0 if stud(p) else R.sramp(R.SOLE - p.z)

    def stripe(p):
        # A swept stripe along the outer side, from the laces to the heel.
        u, out_, z, _top, length = R.measure(f, p)
        centre = 0.028 + 0.022 * u
        return R.sramp(min(0.007 - abs(z - centre), (out_ - 0.55) * 0.04, (u - 0.3) * length, (0.92 - u) * length))
    return R.panels(obj, sole, lambda p: 1.0 if stud(p) else min(stripe(p), 1.0 - sole(p)), None, thickness=0.0)


# ------------------------------------------------------------- gloves ---
def build_gloves(b, body):
    j = b.j
    hands = {}
    for s in ("L", "R"):
        wrist = j["Hand." + s]
        axis = (j["_tip." + s] - wrist).normalized()
        hands[s] = (wrist, axis)

    def keep(p):
        wrist, axis = hands[side_of(p)]
        return (p - wrist).dot(axis) > -CUFF_LENGTH - 0.03 and (p - wrist).length < 0.26
    cuts = []
    for s, (wrist, axis) in hands.items():
        cuts.append((wrist - axis * CUFF_LENGTH, axis, (lambda side: lambda p: side_of(p) == side)(s)))
    obj, trim = R.cut_body(b, "gloves_keeper", keep, cuts, faces=4500)

    def cuff(p):
        wrist, axis = hands[side_of(p)]
        return (p - wrist).dot(axis) < 0.004

    for s, (wrist, axis) in hands.items():
        split_at(obj, wrist + axis * 0.004, axis, (lambda side: lambda p: side_of(p) == side)(s))

    R.inflate(obj, lambda p: GLOVE_GAP + (CUFF_EXTRA if cuff(p) else 0.0))
    R.copy_weights(obj, body)

    def second(p):
        # The cuff in the second color.
        wrist, axis = hands[side_of(p)]
        return R.ramp(0.004 - (p - wrist).dot(axis))

    return R.panels(obj, second, None, None, thickness=0.003)


# ---------------------------------------------------------- shin guards ---
def build_shin_guards(b, body):
    j = b.j
    legs = {}
    for s in ("L", "R"):
        knee, ankle = j["Shin." + s], j["Foot." + s]
        legs[s] = (knee, ankle)

    def centre_y(p):
        knee, ankle = legs[side_of(p)]
        t = (p.z - ankle.z) / max(knee.z - ankle.z, 1e-4)
        return ankle.y + (knee.y - ankle.y) * t

    def keep(p):
        knee, ankle = legs[side_of(p)]
        return ankle.z + GUARD_BOTTOM - 0.02 < p.z < knee.z - GUARD_TOP + 0.02 and p.y < centre_y(p) + 0.02 \
            and abs(p.x - (knee.x + ankle.x) * 0.5) < 0.09
    cuts = []
    for s, (knee, ankle) in legs.items():
        region = (lambda side: lambda p: side_of(p) == side)(s)
        cuts.append((Vector((0.0, 0.0, ankle.z + GUARD_BOTTOM)), Vector((0.0, 0.0, 1.0)), region))
        cuts.append((Vector((0.0, 0.0, knee.z - GUARD_TOP)), Vector((0.0, 0.0, -1.0)), region))
        mid = (knee + ankle) * 0.5
        cuts.append((Vector((0.0, mid.y - 0.004, 0.0)), Vector((0.0, -1.0, 0.0)), region))
    obj, trim = R.cut_body(b, "shin_guards", keep, cuts, faces=3000)
    densify(obj, 2)
    R.inflate(obj, lambda p: GUARD_GAP)
    R.copy_weights(obj, body)

    def rim(p):
        return R.ramp(0.0045 - trim(p))

    def stripe(p):
        knee, ankle = legs[side_of(p)]
        mid = (knee.z + ankle.z) * 0.5
        return min(R.ramp(0.006 - abs(p.z - mid)), 1.0 - rim(p))
    return R.panels(obj, rim, stripe, None, thickness=0.004)


# -------------------------------------------------------------- armband ---
def build_armband(b, body):
    j = b.j
    shoulder, elbow = j["UpperArm.L"], j["Forearm.L"]
    axis = (elbow - shoulder).normalized()
    centre = shoulder + (elbow - shoulder) * BAND_AT

    def keep(p):
        if p.x > -0.05:
            return False
        along = (p - centre).dot(axis)
        radial = (p - centre) - axis * along
        return abs(along) < BAND_HALF + 0.02 and radial.length < 0.09
    region = lambda p: p.x < -0.05  # noqa: E731
    cuts = [(centre - axis * BAND_HALF, axis, region), (centre + axis * BAND_HALF, -axis, region)]
    obj, trim = R.cut_body(b, "armband_captain", keep, cuts, faces=1500)
    densify(obj, 3)
    R.inflate(obj, lambda p: BAND_GAP)
    R.copy_weights(obj, body)
    # The "C" on the outside of the arm: a ring segment in the band's
    # (around, along) plane, open toward the front.
    outward = Vector((-1.0, 0.0, 0.0))
    outward = (outward - axis * outward.dot(axis)).normalized()
    forward = axis.cross(outward).normalized()

    def letter(p):
        along = (p - centre).dot(axis)
        radial = (p - centre) - axis * along
        if radial.length < 1e-5 or radial.normalized().dot(outward) < 0.2:
            return 0.0
        angle = math.atan2(radial.normalized().dot(forward), radial.normalized().dot(outward))
        around = angle * radial.length
        r = math.hypot(around, along)
        ring = R.ramp(0.0032 - abs(r - 0.0105))
        opening = around > 0.0 and abs(along) < 0.0075
        return 0.0 if opening else ring

    def edges(p):
        return R.ramp(0.0035 - trim(p))
    return R.panels(obj, edges, letter, None, thickness=0.003)


# ---------------------------------------------------------------- main ---
def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    b, arm, kept = R.load_body(src)
    body = b.obj
    R.BODY = b
    made = [build_cleats(kept, body), build_gloves(b, body), build_shin_guards(b, body), build_armband(b, body)]
    for obj in made:
        obj.data.name = obj.name
        obj.parent = arm
        obj.matrix_parent_inverse = arm.matrix_world.inverted()
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
        print("FUTEBOL", obj.name, len(obj.data.polygons), "faces", len(obj.vertex_groups), "grupos")
    for o in list(bpy.context.scene.objects):
        if o not in made and o != arm:
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    try:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE", export_skins=True)
    except TypeError:
        # Blender before 4.2 names the vertex color option export_colors.
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_colors=True, export_skins=True)
    print("FUTEBOL_EXPORTED", out)


if __name__ == "__main__":
    main()
