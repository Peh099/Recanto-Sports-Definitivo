"""Build the pool wardrobe pieces on the existing athlete's rest rig."""
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_roupas as clothes
import itens_atleta as items
from rig_atleta_corpo import bind, rigid_weights
import tenis


def shirt(body):
    # End the shirt on the torso, before the base body splits into two legs.
    hem = max(body.j["Hips"].z - 0.036, clothes.crotch_z(body) + 0.022)
    cuts = clothes.top_cuts(body, 0.084, body.j["Hips"].z - hem, 0.012, False)
    for sign in (-1, 1):
        cuts.append((Vector((0, 0, body.j["Chest"].z - 0.065)),
                     Vector((sign, 0, -0.48)).normalized(),
                     lambda p, sign=sign: p.x * sign >= 0 and p.y < -0.022))
    keep = lambda p: abs(p.x) < 0.24 and body.j["Hips"].z - 0.05 < p.z < body.j["Head"].z + 0.02
    obj, _ = clothes.cut_body(body, "top_sinuca", keep, cuts)
    clothes.inflate(obj, lambda _p: 0.012)

    def pocket(p):
        if p.y > -0.045:
            return 0.0
        return clothes.ramp(min(0.026 - abs(p.x - 0.070), 0.023 - abs(p.z - 0.505)))

    return clothes.panels(obj, pocket, shade=lambda p: 0.78 if p.y < -0.045 and abs(p.x) < 0.004 else 1.0)


def shorts(body):
    obj, trim = clothes.bottom(body, "shorts_sinuca", body.j["Shin.L"].z + 0.012)
    clothes.inflate(obj, lambda _p: 0.018)
    return clothes.panels(obj, lambda p: clothes.ramp(0.020 - trim(p)))


def formal(body):
    obj, trim = clothes.top(body, "top_sinuca_torneio", sleeve_share=0.76,
                            hem_drop=0.030, collar=0.004)
    clothes.inflate(obj, lambda _p: 0.014)
    chest = body.j["Chest"].z

    def vest(p):
        if abs(p.x) > 0.126 or clothes.on_arm(body, p) and abs(p.x) > 0.095:
            return False
        opening = 0.64 * max(0.0, p.z - chest + 0.028)
        return p.y >= -0.038 or abs(p.x) > opening

    def buttons(p):
        return p.y < -0.035 and any(math.hypot(p.x, p.z - z) < 0.0042
                                  for z in (chest - 0.045, chest - 0.065, chest - 0.085))

    def shade(p):
        if vest(p) and p.y < -0.038:
            return min(clothes.line(p.x, 0.006), clothes.line(trim(p), 0.004))
        return 1.0

    return clothes.panels(obj, lambda p: float(vest(p)), lambda p: float(buttons(p)), shade)


def casual_tee(body):
    obj, trim = clothes.top(body, "top_sinuca_casual", sleeve_share=0.43,
                            hem_drop=0.038, collar=0.006)
    clothes.inflate(obj, lambda _p: 0.014)
    return clothes.panels(obj, shade=lambda p: clothes.line(trim(p) - 0.005, 0.002))


def street_tee(body):
    obj, trim = clothes.top(body, "top_sinuca_street", sleeve_share=0.55,
                            hem_drop=0.025, collar=0.006)
    clothes.inflate(obj, lambda p: 0.023 if clothes.on_arm(body, p) else 0.027)
    center = body.j["Chest"].z - 0.025

    def badge(p):
        return p.y < -0.055 and math.hypot(p.x, p.z - center) < 0.039

    def eight(p):
        if p.y >= -0.055:
            return False
        z = p.z - center
        return any(0.008 <= math.hypot(p.x, z - offset) <= 0.014
                   for offset in (-0.012, 0.012))

    return clothes.panels(obj, lambda p: float(badge(p)), lambda p: float(eight(p)),
                          lambda p: clothes.line(trim(p) - 0.005, 0.002))


def glove(body):
    wrist = body.j["Hand.L"]
    axis = (body.j["_tip.L"] - wrist).normalized()
    # Leave the outer fingers uncovered; the cue rests against the covered
    # thumb/index side of the bridge hand.
    outer = Vector((0, 1, 0))
    cuts = [(wrist - axis * 0.013, axis, None),
            (wrist + axis * 0.045, -axis, lambda p: (p - wrist).dot(outer) > 0.004)]
    keep = lambda p: p.x < 0 and (p - wrist).length < 0.13
    obj, _ = clothes.cut_body(body, "glove_sinuca", keep, cuts, faces=6000)
    clothes.inflate(obj, lambda _p: 0.0038)
    return clothes.panels(obj, lambda p: clothes.ramp(0.007 - abs((p - wrist).dot(axis) + 0.004)),
                          thickness=0.0012)


def sandal():
    center = tenis.CENTER_X
    base = tenis.sole(0.015, cx=center)
    items.materials_for(base, ["Item_A"])
    for start, end in ((-0.097, -0.053), (-0.057, -0.097)):
        points = [Vector((center + 0.046 * (2 * t - 1), start + (end - start) * t,
                          0.020 + 0.052 * math.sin(math.pi * t))) for t in (i / 18 for i in range(19))]
        strap = tenis._obj("Tira", tenis.tube(points, 0.011, sides=12, flat=0.34))
        items.materials_for(strap, ["Item_B"])
        items.merge_keep_materials(base, strap)
    # The athlete's hidden foot was cut away for closed shoes. Fill that
    # section with a skin-colored foot carried by the same foot bone.
    foot = bmesh.new()
    for location, scale in [
        ((center, -0.038, 0.039), (0.041, 0.080, 0.023)),
        ((center, -0.007, 0.051), (0.031, 0.036, 0.034)),
        *((((center + x), y, 0.030), (width, 0.019, 0.012)) for x, y, width in
          [(-0.025, -0.119, 0.014), (-0.005, -0.126, 0.011),
           (0.013, -0.120, 0.010), (0.028, -0.111, 0.009), (0.038, -0.100, 0.008)]),
    ]:
        sphere = bmesh.ops.create_uvsphere(foot, u_segments=18, v_segments=10, radius=1.0)
        for vertex in sphere["verts"]:
            vertex.co = Vector(tuple(location[i] + scale[i] * vertex.co[i] for i in range(3)))
    skin = tenis._obj("Pé", foot)
    items.materials_for(skin, ["Sinuca_Foot"])
    items.merge_keep_materials(base, skin)
    items.merge_keep_materials(base, tenis.mirrored(base))
    base.name = "Item__sandal_sinuca"
    rigid_weights(base, lambda p: "Foot.L" if p.x < 0 else "Foot.R")
    return base


def main():
    src, out = sys.argv[sys.argv.index("--") + 1:]
    body, rig, kept = clothes.load_body(src)
    garments = [shirt(body), shorts(body), glove(body), formal(body), casual_tee(body), street_tee(body)]
    for obj in garments:
        clothes.copy_weights(obj, body.obj)
    for obj in garments + [sandal()]:
        obj.data.name = obj.name
        bind(obj, rig)
    for obj in kept.values():
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE")


if __name__ == "__main__":
    main()
