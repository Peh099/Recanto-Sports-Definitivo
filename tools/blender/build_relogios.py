"""Build fitted digital and analogue watches on the left wrist."""
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_costas as shapes
import build_itens_cabeca as kit
import build_roupas as clothes
from build_natal import oval
from rig_atleta_corpo import bind, rigid_weights
import tenis


def watch(body, name, digital):
    wrist = body.j["Hand.L"]
    axis = (wrist - body.j["Forearm.L"]).normalized()
    across = axis.cross(Vector((0, 0, 1))).normalized()
    top = across.cross(axis).normalized()
    # Leave clearance for the palm and the wrist crease when the hand bends.
    center = wrist - axis * 0.050
    frame = Matrix((across, axis, top)).transposed().to_4x4()
    frame.translation = center

    def mount(obj):
        obj.data.transform(frame)
        return obj

    points = []
    for i in range(64):
        angle = math.tau * i / 64
        radial = across * math.cos(angle) + top * math.sin(angle)
        hit, _ = body.cast(center + radial * 0.085, -radial)
        radius = max(0.017, min(0.047, (hit - center).dot(radial))) if hit is not None else 0.030
        radius += 0.0028
        points.append(Vector((math.cos(angle) * radius, 0, math.sin(angle) * radius)))
    for _ in range(3):
        points = [point * 0.5 + (points[i - 1] + points[(i + 1) % len(points)]) * 0.25
                  for i, point in enumerate(points)]
    # A wide, flattened strap with a closed cross section.
    band = shapes.role(tenis._obj("Pulseira", tenis.tube(points, 0.0038, closed=True, sides=12,
                      flat=2.55, up_hint=lambda _p: Vector((0, 1, 0)))))
    z = points[16].z + 0.0035

    def face(label, base, dimensions, bezel=False):
        if digital:
            part = shapes.rounded_box(label, Vector(base), Vector(dimensions), 0.005 if bezel else 0.002)
        else:
            part = oval(label, base, tuple(value / 2 for value in dimensions))
        return shapes.role(part, second=float(bezel),
                           shade=None if bezel else lambda _p: 0.14)

    parts = [band, face("Caixa", (0, 0, z), (0.043, 0.041, 0.013), True),
             face("Visor", (0, 0, z + 0.007), (0.036, 0.036, 0.006))]
    parts.append(shapes.role(oval("Coroa", (0.021, 0, z), (0.006, 0.004, 0.004)), second=1))

    def mark(a, b, radius=0.00125):
        points = [Vector((x, y, z + 0.011)) for x, y in (a, b)]
        parts.append(shapes.role(tenis._obj("Marcador", tenis.tube(points, radius, sides=8)), third=1))

    if digital:
        for x in (-0.007, 0.007):
            for y in (-0.006, 0, 0.006):
                mark((x - 0.003, y), (x + 0.003, y))
            mark((x - 0.004, -0.006), (x - 0.004, 0.006))
            mark((x + 0.004, 0.001), (x + 0.004, 0.006))
        mark((-0.009, -0.011), (0.009, -0.011), 0.0009)
    else:
        for i in range(12):
            angle = math.tau * i / 12
            x, y = math.cos(angle), math.sin(angle)
            mark((x * 0.0135, y * 0.0135), (x * 0.016, y * 0.016), 0.0009)
        mark((0, 0), (0.008, 0.003))
        mark((0, 0), (-0.004, 0.011))
    obj = kit.join(mount(parts[0]), *(mount(part) for part in parts[1:]))
    obj.name = "Item__" + name
    obj.data.name = obj.name
    rigid_weights(obj, lambda _p: "Forearm.L")
    return obj


def main():
    src, out = sys.argv[sys.argv.index("--") + 1:]
    body, rig, kept = clothes.load_body(src)
    for name, digital in (("watch", True), ("watch_round", False)):
        bind(watch(body, name, digital), rig)
    for obj in kept.values():
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE")


if __name__ == "__main__":
    main()
