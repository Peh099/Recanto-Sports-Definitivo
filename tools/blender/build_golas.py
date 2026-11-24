"""The uniform's sleeved jerseys rebuilt with a round crew neck.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_golas.py -- \
        game/avatar/atleta_corpo.glb game/avatar/golas/golas.glb

Then import (Godot):
    godot --headless --path . --import
    godot --headless --path . -s tools/importar_roupas.gd -- \
        res://game/avatar/golas/golas.glb res://game/avatar/golas res://game/avatar/golas/golas.json

The base body's t-shirt, long sleeve and polo (tools/blender/itens_atleta.py,
build_garments) open at the neck with a square notch 15 cm wide cut by one
slanted plane: on the athlete it reads as a deep boat neck with corners.
These are the same garments (same gap, thickness, sleeves and hem, the
polo's folded collar) with a crew neck: a level cut round the base of the
neck (where the sloping shoulders meet it) and a shallow, narrow scoop at
the front. They keep the uniform's material (Recanto_Uniform) and its two UV
layers (rest x, height; rest y, distance to the nearest opening: the trims
of game/avatar/chibi/spatial_chibi_cloth.gdshader), and the body's skin
weights. game/avatar/avatar_look.gd puts them in place of the body's own
parts of the same name.

Coordinates: Blender, Z up, -Y is the face. Design: design/atleta-chibi-plano.md.
"""

import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_roupas as R  # noqa: E402  (load_body, copy_weights)
import itens_atleta as base  # noqa: E402  (garment, neck_ring, Blob...)

# The crew neck: the top cut round the neck (m above the Head bone, the
# neck's base: the sloping shoulders meet the neck there), and a shallow
# scoop at the front only, this deep and this wide (half width, m).
NECK_TOP = 0.03
SCOOP_DEPTH = 0.016
SCOOP_HALF = 0.05
# How steeply the scoop rises toward the sides (its plane's tilt).
SCOOP_TILT = 0.6


def crew_cuts(b, sleeve, hem_drop=0.005):
    """Hem, a level cut round the base of the neck, a shallow front scoop
    (the old neckline was a notch 15 cm wide and deep), sleeves of length
    sleeve."""
    j = b.j
    cuts = [((0, 0, j["Hips"].z - hem_drop), (0, 0, 1), None),
            ((0, 0, j["Head"].z + NECK_TOP), (0, 0, -1), None),
            (Vector(j["Head"]) + Vector((0, 0, NECK_TOP - SCOOP_DEPTH)), Vector((0, -SCOOP_TILT, -1)),
             lambda p: abs(p.x) < SCOOP_HALF and p.y < j["Head"].y and p.z > j["Chest"].z)]
    for side in ("L", "R"):
        a, axis, _tip = b.arm(side)
        cuts.append((a + axis * sleeve, -axis, lambda p, s=side: b.near_arm(p, s)))
    return [(Vector(c[0]), Vector(c[1]).normalized(), c[2]) for c in cuts]


def set_uvs(obj, trim):
    """UV0 = rest (x, height), UV1 = (rest Blender y, distance to the nearest
    opening), as tools/blender/rig_atleta_corpo.py set_uvs (glTF flips V)."""
    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    xz = mesh.uv_layers.new(name="RestXZ")
    second = mesh.uv_layers.new(name="RestY")
    for loop in mesh.loops:
        p = obj.matrix_world @ mesh.vertices[loop.vertex_index].co
        xz.data[loop.index].uv = (p.x, 1.0 - p.z)
        second.data[loop.index].uv = (p.y, 1.0 - trim(p))


def build_jerseys(b, body):
    j = b.j
    not_hands = lambda p: abs(p.x) < 0.2 or any(b.along_arm(p, s) < base.arm_length(b, s) - 0.005 for s in ("L", "R") if b.near_arm(p, s))  # noqa: E731
    torso = lambda p: p.z > j["Hips"].z - 0.06 and p.z < j["Head"].z + 0.05  # noqa: E731
    made = []
    for name, sleeve, gap in (("top_tshirt", 0.075, 0.012), ("top_long", None, 0.008), ("top_polo", 0.06, 0.012)):
        length = sleeve if sleeve else base.arm_length(b, "L") - 0.004
        obj, trim = R.cut_body(b, name, lambda p: torso(p) and not_hands(p), crew_cuts(b, length))
        R.inflate(obj, lambda p, g=gap: g)
        R.kit.solidify(obj, 0.004, offset=-1.0)
        if name == "top_polo":
            # The folded collar round the neck (as the base body's polo).
            collar = base.Blob("Gola")
            ring = base.neck_ring(b, j["Head"].z - 0.004, 0.035, 0.014)
            collar.polyline(ring, 0.011, 3.0)
            front = ring[0]
            for sign in (-1.0, 1.0):
                tip = front + Vector((sign * 0.04, -0.012, -0.045))
                collar.capsule(front + Vector((sign * 0.012, -0.004, 0.0)), tip, 0.012, 3.0)
            collar_obj = collar.to_mesh("Gola")
            base.decimate(collar_obj, 1500)
            base.merge_into(obj, collar_obj)
        base.materials_for(obj, ["Recanto_Uniform"])
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
        set_uvs(obj, trim)
        R.copy_weights(obj, body)
        made.append(obj)
    return made


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    b, arm, kept = R.load_body(src)
    body = b.obj
    R.BODY = b
    made = build_jerseys(b, body)
    for obj in made:
        obj.data.name = obj.name
        obj.parent = arm
        obj.matrix_parent_inverse = arm.matrix_world.inverted()
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
        print("GOLA", obj.name, len(obj.data.polygons), "faces")
    for o in list(bpy.context.scene.objects):
        if o not in made and o != arm:
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    try:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_skins=True, export_texcoords=True)
    except TypeError:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_skins=True)
    print("GOLAS_EXPORTED", out)


if __name__ == "__main__":
    main()
