"""Builds the hair cuts for the base athlete (game/avatar/atleta_corpo.glb) from scratch.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_cabelos_corpo.py -- game/avatar/atleta_corpo.glb game/avatar/cabelos/cabelos_corpo.glb

Every cut is a union of soft shapes (metaballs) placed on the real head
surface: a ray from the skull center finds the scalp, so each lock sits on
this head and none floats or enters the face. One mesh per cut, named after
the cut; tools/importar_cabelos_corpo.gd turns them into skinned meshes.
Coordinates: Blender, Z up, -Y is the face. Design: design/atleta-chibi-plano.md.
"""

import math
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# Skull from tools/blender/rig_atleta_corpo.py (CORPO_SKULL), Blender axes.
CENTER = Vector((0.0, 0.0467, 0.8848))
RADII = Vector((0.2313, 0.1944, 0.2298))
# Hairline heights at the forehead, over the ears and at the nape; the same
# line as the hair cap in game/avatar/spatial_athlete_face.gdshader.
LINE_FRONT, LINE_SIDE, LINE_BACK = 0.955, 0.925, 0.76
RESOLUTION = 0.004
TRIS_PER_CUT = 7000
CAP_SAMPLES = 3500
GOLDEN = math.pi * (3.0 - math.sqrt(5.0))

# HAIR_STYLES index -> mesh name; index 0 is the sculpted afro of the base body.
CUTS = ["", "curto_classico", "raspado", "afro_arredondado", "afro_alto", "moicano", "topete_lateral",
        "franja_reta", "chanel", "coque_alto", "rabo_de_cavalo", "trancas_duplas", "trancas_rentes",
        "cachos_curtos", "cachos_compridos", "espetado", "coque_duplo", "franja_diagonal", "undercut",
        "dreads_curtos"]


class Blob:
    """Metaball builder; sizes are the visible surface (0.575 / 0.644 of the
    field radius at stiffness 2 / 3, measured on Blender 5.3)."""

    SURFACE = {2.0: 0.575, 3.0: 0.644}

    def __init__(self, name):
        self.data = bpy.data.metaballs.new(name)
        self.data.resolution = RESOLUTION
        self.data.render_resolution = RESOLUTION
        self.data.threshold = 0.6
        self.obj = bpy.data.objects.new(name, self.data)
        bpy.context.scene.collection.objects.link(self.obj)

    def ball(self, at, radius, stiffness=2.0):
        e = self.data.elements.new(type="BALL")
        e.co = Vector(at)
        e.radius = radius / self.SURFACE[stiffness]
        e.stiffness = stiffness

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

    def to_mesh(self, name):
        dg = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(self.obj.evaluated_get(dg))
        mesh.name = name
        bpy.data.objects.remove(self.obj)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


class Head:
    def __init__(self, body):
        dg = bpy.context.evaluated_depsgraph_get()
        self.tree = BVHTree.FromObject(body, dg)
        # Copies: the body is deleted from the scene once the tree is built.
        self.mw = body.matrix_world.copy()
        self.inv = self.mw.inverted()

    def surface(self, direction):
        """Scalp point and outward normal along a direction from the skull center."""
        d = Vector(direction).normalized()
        hit, normal, _i, _dist = self.tree.ray_cast(self.inv @ CENTER, (self.inv.to_3x3() @ d).normalized())
        if hit is None:
            p = CENTER + Vector((d.x * RADII.x, d.y * RADII.y, d.z * RADII.z))
            return p, d
        n = (self.mw.to_3x3() @ normal).normalized()
        if n.dot(d) < 0:
            n = -n
        return self.mw @ hit, n

    def at(self, azimuth, elevation):
        """azimuth 0 = face, 90 = character's left (-x), 180 = back; degrees."""
        a, e = math.radians(azimuth), math.radians(elevation)
        return self.surface((-math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))

    def outside(self, p, margin):
        """Pushes p out of the skull ellipsoid grown by margin."""
        q = p - CENTER
        r = RADII + Vector((margin, margin, margin))
        k = math.sqrt((q.x / r.x) ** 2 + (q.y / r.y) ** 2 + (q.z / r.z) ** 2)
        return CENTER + q / k if 0.0 < k < 1.0 else p


def hairline(p):
    """Height of the hairline at the scalp point p (Blender coords)."""
    f = max(-1.0, min(1.0, -(p.y - CENTER.y) / RADII.y))
    return LINE_SIDE + (LINE_FRONT - LINE_SIDE) * f if f > 0 else LINE_SIDE + (LINE_BACK - LINE_SIDE) * -f


def directions(count):
    for i in range(count):
        z = 1.0 - (i + 0.5) / count * 2.0
        r = math.sqrt(max(0.0, 1.0 - z * z))
        yield Vector((math.cos(GOLDEN * i) * r, math.sin(GOLDEN * i) * r, z))


def cap(blob, head, thickness, drop=0.0, keep=lambda p: True, ball=0.016):
    """Continuous shell over the scalp above the hairline (lowered by drop)."""
    for d in directions(CAP_SAMPLES):
        p, n = head.surface(d)
        if p.z < hairline(p) - drop or not keep(p):
            continue
        r = max(ball, thickness)
        blob.ball(p + n * (thickness - r), r)


def scalp_points(head, count, drop=0.0, keep=lambda p: True):
    for d in directions(count):
        p, n = head.surface(d)
        if p.z >= hairline(p) - drop and keep(p):
            yield p, n


def strand(blob, head, start, direction, length, r0, r1, steps=6, margin=0.02, gravity=0.0):
    """Tapered lock: a chain of balls that bends down and never enters the head."""
    p = Vector(start)
    d = Vector(direction).normalized()
    prev = p
    for i in range(1, steps + 1):
        t = i / steps
        d = (d + Vector((0, 0, -gravity / steps))).normalized()
        p = head.outside(p + d * (length / steps), margin)
        blob.capsule(prev, p, r0 + (r1 - r0) * t)
        prev = p


def front(p):
    return -(p.y - CENTER.y) / RADII.y


# ------------------------------------------------------------------ cuts ---
def curto_classico(b, h):
    cap(b, h, 0.026)
    for az in range(-40, 45, 10):
        p, n = h.at(az, 42)
        b.ball(p + n * 0.02 + Vector((0, -0.01, 0.005)), 0.034)


def raspado(b, h):
    cap(b, h, 0.006, drop=-0.01, ball=0.014)


def afro_arredondado(b, h):
    cap(b, h, 0.03, drop=0.02)
    for p, n in scalp_points(h, 420, drop=0.015):
        q = CENTER + (p - CENTER) * 1.18
        b.ball(h.outside(q, 0.04), 0.052, 3.0)


def afro_alto(b, h):
    cap(b, h, 0.012)
    top = max(h.at(0, el)[0].z for el in (70, 80, 90))
    for i in range(-4, 5):
        for j in range(-4, 5):
            x, y = i * 0.04, CENTER.y + j * 0.038
            if (x / (RADII.x * 0.92)) ** 2 + ((y - CENTER.y) / (RADII.y * 0.95)) ** 2 > 1.0:
                continue
            base, _ = h.surface(Vector((x, y - CENTER.y, 0.6)))
            # A solid column from the scalp up to the flat top, no gaps.
            z = base.z
            while z < top + 0.15:
                b.ball((x, y, z), 0.045)
                z += 0.03


def moicano(b, h):
    cap(b, h, 0.006, ball=0.014)
    for el in range(30, 181, 12):
        az = 0 if el <= 90 else 180
        e = el if el <= 90 else 180 - el
        p, n = h.at(az, e)
        if p.z < hairline(p) - 0.02:
            continue
        b.ball(p + n * 0.01, 0.03)
        strand(b, h, p + n * 0.02, n + Vector((0, 0.35, 0.5)), 0.09, 0.028, 0.008, steps=4)


def topete_lateral(b, h):
    cap(b, h, 0.02)
    # A big swoop rising from one temple across the front, highest on the far side.
    for k, az in enumerate(range(-60, 51, 6)):
        p, n = h.at(az, 38 + k * 1.2)
        lift = 0.028 + 0.0018 * k
        b.ball(p + n * lift + Vector((0.0, -0.02, 0.012 + 0.0012 * k)), 0.042 + 0.001 * k)


def franja_reta(b, h):
    cap(b, h, 0.022, drop=0.12, keep=lambda p: front(p) < 0.55)
    cap(b, h, 0.022)
    for i in range(-8, 9):
        x = i * 0.021
        top, n = h.surface(Vector((x, -0.9, 0.55)))
        bottom = Vector((x, top.y, 0.872))
        b.capsule(h.outside(top + n * 0.012, 0.012), h.outside(bottom, 0.016), 0.016)


def chanel(b, h):
    cap(b, h, 0.024)
    for az in range(55, 306, 9):
        p, n = h.at(az, 25)
        bottom = h.outside(Vector((p.x * 1.15, p.y + (p.y - CENTER.y) * 0.15, 0.70)), 0.03)
        b.capsule(p + n * 0.02, bottom, 0.03)
    for i in range(-7, 8):
        x = i * 0.022
        top, n = h.surface(Vector((x, -0.9, 0.6)))
        b.capsule(h.outside(top + n * 0.012, 0.012), h.outside(Vector((x, top.y, 0.885)), 0.016), 0.016)


def coque_alto(b, h):
    cap(b, h, 0.018)
    p, n = h.at(180, 62)
    b.ball(p + n * 0.07, 0.07, 3.0)
    b.ball(p + n * 0.025, 0.035)


def rabo_de_cavalo(b, h):
    cap(b, h, 0.018)
    p, n = h.at(180, 22)
    tie = p + n * 0.02
    b.ball(tie, 0.032)
    strand(b, h, tie, n + Vector((0, 0.2, -0.6)), 0.26, 0.042, 0.016, steps=8, margin=0.04, gravity=0.6)


def trancas_duplas(b, h):
    cap(b, h, 0.018)
    for az in (110, -110):
        p, n = h.at(az, 8)
        start = p + n * 0.02
        d = (n * 0.4 + Vector((0, 0.15, -1))).normalized()
        q = start
        for i in range(10):
            q = h.outside(q + d * 0.026, 0.035)
            if q.z < 0.62:
                break
            side = Vector((math.copysign(0.008, -az), 0, 0)) * (1 if i % 2 else -1)
            b.ball(q + side, 0.024)
        b.ball(q + Vector((0, 0, -0.02)), 0.018)


def trancas_rentes(b, h):
    cap(b, h, 0.008, ball=0.014)
    for x in (-0.15, -0.09, -0.03, 0.03, 0.09, 0.15):
        for k in range(0, 34):
            ang = math.radians(-35 + k * 7)       # front of the head over the top to the back
            d = Vector((x / RADII.x, -math.cos(ang), math.sin(ang)))
            p, n = h.surface(d)
            if p.z < hairline(p) - 0.01:
                continue
            b.ball(p + n * 0.012, 0.014 if k % 2 else 0.016)


def cachos_curtos(b, h):
    cap(b, h, 0.02)
    for p, n in scalp_points(h, 300):
        b.ball(p + n * 0.024, 0.028, 3.0)


def cachos_compridos(b, h):
    cachos_curtos(b, h)
    for az in range(60, 301, 20):
        p, n = h.at(az, 10)
        q = p + n * 0.03
        for i in range(5):
            q = h.outside(q + Vector((0, 0.008, -0.03)) + n * 0.006, 0.04)
            if q.z < 0.64:
                break
            b.ball(q, 0.032, 3.0)


def espetado(b, h):
    cap(b, h, 0.02)
    for p, n in scalp_points(h, 34, drop=-0.02):
        direction = n + Vector((0, 0.25, 0.45))
        strand(b, h, p + n * 0.015, direction, 0.12, 0.034, 0.006, steps=5)


def coque_duplo(b, h):
    cap(b, h, 0.018)
    for az in (70, -70):
        p, n = h.at(az, 50)
        b.ball(p + n * 0.075, 0.068, 3.0)
        b.ball(p + n * 0.02, 0.04)


def franja_diagonal(b, h):
    cap(b, h, 0.024)
    for i in range(-8, 9):
        x = i * 0.021
        top, n = h.surface(Vector((x, -0.9, 0.6)))
        bottom_z = 0.905 - (x + 0.17) / 0.34 * 0.04
        bottom = Vector((x + 0.03, top.y, bottom_z))
        b.capsule(h.outside(top + n * 0.012, 0.012), h.outside(bottom, 0.016), 0.017)


def undercut(b, h):
    cap(b, h, 0.007, ball=0.014)
    top_z = CENTER.z + 0.12
    cap(b, h, 0.045, keep=lambda p: p.z > top_z)
    for az in range(-30, 31, 15):
        p, n = h.at(az, 55)
        b.ball(p + n * 0.05 + Vector((0, 0.02, 0.01)), 0.04)


def dreads_curtos(b, h):
    cap(b, h, 0.02)
    for p, n in scalp_points(h, 70):
        if front(p) > 0.6 and p.z < LINE_FRONT + 0.04:
            continue
        strand(b, h, p + n * 0.02, n * 0.5 + Vector((0, 0.1, -1.0)), 0.11, 0.017, 0.014, steps=4, margin=0.03)


BUILDERS = {name: globals()[name] for name in CUTS if name}


def main():
    src, out = sys.argv[sys.argv.index("--") + 1:][:2]
    only = sys.argv[sys.argv.index("--") + 3:] if len(sys.argv) > sys.argv.index("--") + 3 else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    body = next(o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Corpo"))
    head = Head(body)
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o)
    material = bpy.data.materials.new("Recanto_Hair")
    for name, build in BUILDERS.items():
        if only and name not in only:
            continue
        blob = Blob(name)
        build(blob, head)
        obj = blob.to_mesh(name)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        if len(obj.data.polygons) > TRIS_PER_CUT:
            dec = obj.modifiers.new("Decimate", "DECIMATE")
            dec.ratio = TRIS_PER_CUT / len(obj.data.polygons)
            bpy.ops.object.modifier_apply(modifier=dec.name)
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
        obj.data.materials.append(material)
        obj.select_set(False)
        print("CABELO", name, len(obj.data.polygons), "faces")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
    print("CABELOS_EXPORTED", out)


main()
