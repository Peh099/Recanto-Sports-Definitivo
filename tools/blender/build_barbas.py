"""Build tapered facial-hair strands on the athlete's front face."""
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_roupas as clothes
import itens_atleta as items


STYLES = ("por_fazer", "bigode", "cavanhaque", "bigode_cavanhaque", "rente", "cheia", "costeletas", "longa")
DOWN = Vector((0, 0, -1))


def region(x, z, style):
    """Return the growth direction and strength at a point on the face."""
    a = abs(x)
    sign = 1 if x >= 0 else -1
    # Keep the center gap over the philtrum and leave the mouth unobstructed.
    mx = (a - 0.027) / 0.023
    mustache = 1.0 - mx * mx - ((z - (0.727 - 0.009 * mx)) / 0.008) ** 2
    gx = a / 0.038
    goatee = 1.0 - gx * gx - ((z - 0.680) / 0.016) ** 2
    jaw_low = 0.663 + 0.047 * min(1.0, (a / 0.171) ** 1.65)
    jaw_high = 0.700 + 0.057 * min(1.0, (a / 0.172) ** 1.55)
    if style in ("cheia", "longa"):
        jaw_low -= 0.008
        jaw_high += 0.009 * min(1.0, a / 0.10)
    jaw = min((z - jaw_low) / 0.010, (jaw_high - z) / 0.010, (0.178 - a) / 0.015)
    if a < 0.069 and z > 0.693:
        jaw = min(jaw, max((a - 0.064) / 0.009, (0.695 - z) / 0.008))
    if style in ("bigode", "bigode_cavanhaque", "por_fazer", "rente", "cheia", "longa") and mustache > 0:
        return Vector((sign * 0.70, 0, -0.42)), mustache
    if style in ("cavanhaque", "bigode_cavanhaque"):
        return DOWN, goatee
    if style in ("por_fazer", "rente", "cheia", "longa"):
        return Vector((-sign * 0.28, 0, -1)), jaw
    return DOWN, 0.0


def roots(style, density, rng, tree):
    if style != "costeletas":
        for row in range(math.ceil(0.182 / density)):
            for column in range(math.ceil(0.405 / density)):
                x = -0.2025 + (column + rng.uniform(0.10, 0.90)) * density
                z = 0.651 + (row + rng.uniform(0.10, 0.90)) * density
                flow, coverage = region(x, z, style)
                if coverage <= 0 or rng.random() > min(1.0, coverage * 3.0):
                    continue
                point, normal, triangle, _ = tree.ray_cast(Vector((x, -0.48, z)), Vector((0, 1, 0)))
                if point is not None and point.y < -0.039 and normal.y < -0.15:
                    yield point, normal, triangle, flow, coverage
    if style not in ("cheia", "costeletas", "longa"):
        return
    # Cast from the side onto the strip directly in front of the ear.
    # Frontal rays hit the cheek closer to the eye or strike the ear itself.
    for sign in (-1, 1):
        for row in range(math.ceil(0.205 / density)):
            for column in range(math.ceil(0.052 / density)):
                y = -0.053 + (column + rng.uniform(0.10, 0.90)) * density
                z = 0.731 + (row + rng.uniform(0.10, 0.90)) * density
                center = -0.016 - 0.18 * max(0.0, 0.787 - z) - 0.09 * max(0.0, z - 0.846)
                sideburn = 1.0 - ((y - center) / 0.012) ** 2 - ((z - 0.845) / 0.086) ** 2
                blend = 1.0 - ((y + 0.035) / 0.018) ** 2 - ((z - 0.752) / 0.025) ** 2
                coverage = max(sideburn, blend) if style != "costeletas" else sideburn
                if coverage <= 0 or rng.random() > min(1.0, coverage * 3.0):
                    continue
                point, normal, triangle, _ = tree.ray_cast(Vector((0.45 * sign, y, z)), Vector((-sign, 0, 0)))
                temple_limit = 0.215 if z > 0.85 else 0.206
                if point is not None and 0.15 < abs(point.x) < temple_limit and normal.x * sign > 0.74:
                    yield point, normal, triangle, Vector((0, -0.18, -1)), coverage


def build(style, face, triangles, tree, keys):
    density, length, radius = {
        "por_fazer": (0.0041, 0.0039, 0.0009),
        "bigode": (0.0030, 0.0160, 0.0018),
        "cavanhaque": (0.0034, 0.0220, 0.0020),
        "bigode_cavanhaque": (0.0033, 0.0190, 0.0019),
        "rente": (0.0042, 0.0110, 0.0020),
        "cheia": (0.0046, 0.0280, 0.0027),
        "costeletas": (0.0036, 0.0130, 0.0019),
        "longa": (0.0042, 0.0300, 0.0034),
    }[style]
    rng = random.Random(48)
    vertices, faces, shade, root_offsets = [], [], [], []
    for point, normal, triangle, flow, coverage in roots(style, density, rng, tree):
        ids = triangles[triangle]
        original = [face[index] for index in ids]
        offsets = [barycentric_transform(point, *original, *(key.data[index].co for index in ids)) - point
                   for key in keys]
        tangent = (flow - normal * flow.dot(normal)).normalized()
        if tangent.length_squared < 0.5:
            tangent = normal.orthogonal().normalized()
        across = tangent.cross(normal).normalized()
        size = length * rng.uniform(0.76, 1.23) * (0.63 + 0.37 * min(1.0, coverage))
        width = radius * rng.uniform(0.80, 1.20)
        sweep = ((0.0, -0.0005, 0.73), (0.44, size * 0.31, 1.0),
                 (1.0, size * 0.18, 0.14))
        if style == "longa":
            if point.z < 0.701 and point.y < -0.066:
                # Beard follows the chin and hangs longest towards the center.
                side = min(1.0, abs(point.x) / 0.13)
                size *= 1.2 + 2.2 * (1.0 - side * side)
                sweep = ((0.0, -0.0005, 0.78), (0.26, size * 0.15, 1.0),
                         (0.59, size * 0.18, 0.69), (1.0, size * 0.18, 0.09))
            else:
                size *= 0.65 if point.z > 0.745 else 0.82
        # Sink the roots into the skin and taper towards the direction of growth.
        start = len(vertices)
        tone = rng.uniform(0.78, 1.0)
        for t, lift, taper in sweep:
            center = point + tangent * (size * t) + normal * lift
            for side in range(5):
                angle = math.tau * side / 5
                vertices.append(center + width * taper *
                                (across * math.cos(angle) + normal * math.sin(angle)))
                shade.append(tone * (0.66 + 0.34 * t))
                root_offsets.append(offsets)
        for ring in range(len(sweep) - 1):
            for side in range(5):
                a, b = start + ring * 5 + side, start + ring * 5 + (side + 1) % 5
                faces.append((a, a + 5, b + 5, b))
        tip = start + 5 * (len(sweep) - 1)
        faces.append(tuple(tip + i for i in reversed(range(5))))
    if not vertices:
        raise ValueError(f"No strands on the front surface for {style}")
    mesh = bpy.data.meshes.new(style)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    obj = items.link(style, mesh)
    colors = mesh.color_attributes.new("HairTone", "FLOAT_COLOR", "POINT")
    colors.data.foreach_set("color", [value for c in shade for value in (c, c, c, 1.0)])
    mesh.color_attributes.active_color = colors
    if keys:
        obj.shape_key_add(name="Basis")
        for index, source in enumerate(keys):
            key = obj.shape_key_add(name=source.name)
            for i, point in enumerate(vertices):
                key.data[i].co = point + root_offsets[i][index]
    print("BARBA", style, len(vertices), "vertices")
    return obj


def main():
    src, out = sys.argv[sys.argv.index("--") + 1:]
    body, rig, kept = clothes.load_body(src)
    mesh = body.obj.data
    mesh.calc_loop_triangles()
    face = [v.co.copy() for v in mesh.vertices]
    triangles = [tuple(t.vertices) for t in mesh.loop_triangles]
    tree = BVHTree.FromPolygons(face, triangles, all_triangles=True)
    keys = [key for key in mesh.shape_keys.key_blocks if key.name in ("Rosto_Largo", "Rosto_Fino", "Nariz")] if mesh.shape_keys else []
    for style in STYLES:
        build(style, face, triangles, tree, keys)
    for obj in list(kept.values()) + [rig]:
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE")


if __name__ == "__main__":
    main()
