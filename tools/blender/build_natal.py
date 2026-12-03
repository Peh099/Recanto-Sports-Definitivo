"""Build the Christmas wardrobe set from the athlete's existing rest rig."""
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_costas as packs
import build_itens_cabeca as headwear
import build_roupas as clothes
from rig_atleta_corpo import bind, rigid_weights
import tenis


def oval(name, center, radii):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=16, radius=1.0)
    for vertex in bm.verts:
        vertex.co = Vector([center[i] + vertex.co[i] * radii[i] for i in range(3)])
    return tenis._obj(name, bm)


def sweater(body):
    obj, trim = clothes.top(body, "top_natal_sueter", sleeve_share=0.90,
                            hem_drop=-0.004, collar=0.006)
    clothes.inflate(obj, lambda p: 0.023 if clothes.on_arm(body, p) else 0.028)
    chest = body.j["Chest"].z

    def red(p):
        row = (p.z - chest + 0.09) % 0.079
        x = (p.x + 0.025) % 0.05 - 0.025
        tree = 0.023 < row < 0.064 and abs(x) < (0.064 - row) * 0.51
        return float(trim(p) < 0.016 or (tree and chest - 0.075 < p.z < chest + 0.080))

    def snow(p):
        row = (p.z - chest + 0.09) % 0.079
        x = abs((p.x + 0.016) % 0.032 - 0.016)
        return float(trim(p) >= 0.016 and chest - 0.090 < p.z < chest + 0.095 and (abs(row - 0.012 - x * 0.5) < 0.0025
                     or x < 0.0027 and 0.068 < row < 0.076))

    return clothes.panels(obj, red, snow, lambda p: 0.91 + 0.09 * math.cos(p.z * 1250))


def graphic_tee(body, santa):
    name = "top_natal_papai" if santa else "top_natal_pinheiro"
    obj, trim = clothes.top(body, name, sleeve_share=0.48, hem_drop=-0.004, collar=0.006)
    clothes.inflate(obj, lambda p: 0.021 if clothes.on_arm(body, p) else 0.028)
    center = body.j["Chest"].z - 0.026

    def light(p):
        if p.y >= -0.048:
            return 0.0
        h = p.z - center
        if abs(h + 0.086) < 0.005 and abs(p.x - 0.074) < 0.018:
            return 1.0
        if santa:
            beard = math.hypot(p.x / 0.040, (h + 0.018) / 0.032) < 1.0 and h < -0.007 + 0.26 * abs(p.x)
            brim = abs(p.x) < 0.042 and 0.019 < h < 0.029
            pompom = math.hypot(p.x - 0.036, h - 0.044) < 0.010
            return float(beard or brim or pompom)
        star = abs(p.x) + abs(h - 0.053) < 0.012
        return float(star or (abs(p.x) < 0.007 and -0.050 < h < -0.034))

    def accent(p):
        if p.y >= -0.048:
            return 0.0
        h = p.z - center
        if santa:
            hat = 0.025 <= h < 0.059 and abs(p.x - 0.16 * h) < (0.061 - h) * 1.18
            return float(hat)
        return float(any(bottom < h < top and abs(p.x) < (top - h) * 0.88
                         for bottom, top in [(-0.038, 0.013), (-0.014, 0.029), (0.011, 0.045)]))

    def shade(p):
        h = p.z - center
        if santa and p.y < -0.048 and math.hypot(abs(p.x) - 0.013, h - 0.004) < 0.004:
            return 0.23
        return clothes.line(trim(p) - 0.004, 0.002)

    return clothes.panels(obj, light, accent, shade)


def santa_hat():
    rings = [
        (0.919, 0.0, 0.244, 0.208), (0.953, 0.0, 0.251, 0.215),
        (1.018, 0.004, 0.237, 0.204), (1.081, 0.014, 0.193, 0.166),
        (1.138, 0.033, 0.136, 0.113), (1.179, 0.068, 0.084, 0.073),
        (1.197, 0.109, 0.047, 0.046), (1.183, 0.149, 0.023, 0.026),
        (1.151, 0.180, 0.008, 0.009),
    ]
    bm = bmesh.new()
    loops = []
    for z, x, rx, ry in rings:
        loops.append([bm.verts.new((x + rx * math.cos(a), 0.0467 + ry * math.sin(a), z))
                      for a in (math.tau * i / 64 for i in range(64))])
    for lower, upper in zip(loops, loops[1:]):
        for i in range(64):
            j = (i + 1) % 64
            bm.faces.new((lower[i], lower[j], upper[j], upper[i]))
    bm.faces.new(loops[-1])
    fabric = packs.role(tenis._obj("Gorro", bm))
    headwear.solidify(fabric, 0.004)
    points = [Vector((0.248 * math.cos(a), 0.0467 + 0.211 * math.sin(a), 0.935))
              for a in (math.tau * i / 80 for i in range(80))]
    cuff = packs.role(tenis._obj("Barra", tenis.tube(points, 0.018, closed=True, sides=12)), second=1)
    pom = packs.role(oval("Pompom", (0.183, 0.047, 1.145), (0.037, 0.036, 0.037)), second=1)
    obj = headwear.join(fabric, cuff, pom)
    obj.name = "Item__gorro_natal"
    rigid_weights(obj, lambda _p: "Head")
    return obj


def tree_badge(y, z):
    outline = [(-0.077, -0.055), (0.077, -0.055), (0.043, -0.014),
               (0.058, -0.014), (0.027, 0.028), (0.038, 0.028),
               (0.0, 0.090), (-0.038, 0.028), (-0.027, 0.028),
               (-0.058, -0.014), (-0.043, -0.014)]
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, y, z + offset)) for x, offset in outline])
    obj = tenis._obj("Pinheiro", bm)
    headwear.solidify(obj, 0.013, offset=0.0)
    return packs.role(obj, second=1)


def backpack(body, style):
    obj = packs.build_backpack(body, strap_gap=0.030)
    z = packs.PACK_CENTER_Z
    y = packs.back_y(body, 0.0, z) + packs.PACK_SIZE.y + 0.039
    overlays = [packs.role(packs.rounded_box("Painel estruturado", Vector((0, y - 0.010, z - 0.007)),
                                             Vector((0.187, 0.028, 0.197)), 0.023),
                           shade=lambda _p: 0.91)]
    for side in (-1, 1):
        overlays.append(packs.role(packs.rounded_box("Bolso lateral", Vector((side * 0.093, y - 0.040, z - 0.045)),
                                                    Vector((0.032, 0.070, 0.078)), 0.013), second=1,
                                   shade=lambda _p: 0.80))
    zipper = [Vector((x, y + 0.007, z - 0.082 + 0.012 * (abs(x) / 0.076) ** 2))
              for x in (-0.076, -0.057, -0.038, -0.019, 0, 0.019, 0.038, 0.057, 0.076)]
    overlays.append(packs.role(tenis._obj("Zíper do bolso", tenis.tube(zipper, 0.0025, sides=8)), third=1))
    if style == "presente":
        overlays.append(packs.role(packs.rounded_box("Presente", Vector((0, y, z)),
                                                    Vector((0.164, 0.023, 0.155)), 0.019)))
        for size in [(0.021, 0.009, 0.148), (0.159, 0.009, 0.021)]:
            overlays.append(packs.role(packs.rounded_box("Fita", Vector((0, y + 0.018, z)),
                                                        Vector(size), 0.004), third=1))
        for sign in (-1, 1):
            overlays.append(packs.role(oval("Laço", (sign * 0.031, y + 0.021, z + 0.088),
                                           (0.035, 0.014, 0.024)), third=1))
    elif style == "pinheiro":
        overlays.append(tree_badge(y + 0.005, z))
        for x, dz in [(-0.042, -0.038), (0.037, -0.030), (0.015, 0.013), (-0.019, 0.042), (0, 0.089)]:
            overlays.append(packs.role(oval("Enfeite", (x, y + 0.017, z + dz),
                                           (0.010, 0.009, 0.010)), third=1))
    else:
        overlays.append(packs.role(oval("Rosto", (0, y, z + 0.008), (0.074, 0.023, 0.065)), third=1))
        overlays.append(packs.role(oval("Barba", (0, y + 0.017, z - 0.033), (0.077, 0.020, 0.046)), second=1))
        overlays.append(packs.role(oval("Gorro", (-0.015, y + 0.003, z + 0.066), (0.064, 0.021, 0.042))))
        overlays.append(packs.role(oval("Pompom", (-0.070, y + 0.010, z + 0.087), (0.019, 0.014, 0.019)), second=1))
        for x in (-0.025, 0.025):
            overlays.append(packs.role(oval("Olho", (x, y + 0.023, z + 0.025), (0.008, 0.007, 0.009)),
                                       shade=lambda _p: 0.12))
        overlays.append(packs.role(oval("Nariz", (0, y + 0.031, z + 0.011), (0.013, 0.011, 0.012)), third=1))
    obj = headwear.join(obj, *overlays)
    obj.name = "Item__mochila_natal_" + style
    rigid_weights(obj, lambda _p: "Chest")
    return obj


def main():
    src, out = sys.argv[sys.argv.index("--") + 1:]
    body, rig, kept = clothes.load_body(src)
    clothes_items = [sweater(body), graphic_tee(body, True), graphic_tee(body, False)]
    for obj in clothes_items:
        clothes.copy_weights(obj, body.obj)
    parts = clothes_items + [santa_hat()] + [backpack(body, theme) for theme in ("presente", "pinheiro", "papai")]
    for obj in parts:
        obj.data.name = obj.name
        bind(obj, rig)
    for obj in kept.values():
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE")


if __name__ == "__main__":
    main()
