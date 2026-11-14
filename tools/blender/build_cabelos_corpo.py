"""Builds the hair cuts of the base athlete, lock by lock.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_cabelos_corpo.py -- game/avatar/atleta_corpo.glb game/avatar/cabelos/cabelos_corpo.glb [cut ...]

Real haircuts in chibi proportions: every cut is made of locks (flattened,
tapered strands) that grow from roots on the scalp, follow the cut's comb
direction, fall with gravity and slide over the head and body instead of
passing through them. Curls are helical locks, braids are chains of
alternating lobes, afros are clusters of coils. A thin cap under the locks
closes the scalp. Every vertex gets a color from its distance to the body
(darker at the roots), which the game multiplies by the chosen hair color.

One mesh per cut, named after it; tools/importar_cabelos_corpo.gd turns them
into skinned meshes. Coordinates: Blender, Z up, -Y is the face.
Design: design/atleta-chibi-plano.md.
"""

import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

# Skull from tools/blender/rig_atleta_corpo.py (CORPO_SKULL), Blender axes.
CENTER = Vector((0.0, 0.0467, 0.8848))
RADII = Vector((0.2313, 0.1944, 0.2298))
# Hairline heights at the forehead, over the ears and at the nape; the same
# line as the hair cap of game/avatar/spatial_athlete_face.gdshader.
LINE_FRONT, LINE_SIDE, LINE_BACK = 0.955, 0.925, 0.76
RESOLUTION = 0.0042
FACES_PER_CUT = 14000
GOLDEN = math.pi * (3.0 - math.sqrt(5.0))
UP, DOWN, FRONT, BACK = Vector((0, 0, 1)), Vector((0, 0, -1)), Vector((0, -1, 0)), Vector((0, 1, 0))

# HAIR_STYLES index -> mesh name; index 0 is the sculpted afro of the base body.
CUTS = ["", "curto_classico", "raspado", "afro_arredondado", "afro_alto", "moicano", "topete_lateral",
        "franja_reta", "chanel", "coque_alto", "rabo_de_cavalo", "trancas_duplas", "trancas_rentes",
        "cachos_curtos", "cachos_compridos", "espetado", "coque_duplo", "franja_diagonal", "undercut",
        "dreads_curtos"]


def rnd(i, salt=0):
    """Deterministic pseudo-random number in [0, 1)."""
    v = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
    return v - math.floor(v)


def tangent(d, n):
    t = d - n * d.dot(n)
    return t.normalized() if t.length > 1e-6 else n.orthogonal().normalized()


# ------------------------------------------------------------------ head ---
class Head:
    def __init__(self, body):
        dg = bpy.context.evaluated_depsgraph_get()
        self.tree = BVHTree.FromObject(body, dg)
        # Copies: the body is deleted from the scene once the tree is built.
        self.mw = body.matrix_world.copy()
        self.inv = self.mw.inverted()
        self.rot = self.mw.to_3x3()
        self.top = max((self.mw @ v.co).z for v in body.data.vertices)

    def surface(self, direction):
        """Scalp point and outward normal along a direction from the skull center."""
        d = Vector(direction).normalized()
        hit, normal, _i, _dist = self.tree.ray_cast(self.inv @ CENTER, (self.inv.to_3x3() @ d).normalized())
        if hit is None:
            return CENTER + Vector((d.x * RADII.x, d.y * RADII.y, d.z * RADII.z)), d
        n = (self.rot @ normal).normalized()
        return self.mw @ hit, (n if n.dot(d) > 0 else -n)

    def at(self, azimuth, elevation):
        """azimuth 0 = face, 90 = -x side, 180 = back; degrees."""
        a, e = math.radians(azimuth), math.radians(elevation)
        return self.surface((-math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))

    def nearest(self, p):
        loc, normal, _i, _d = self.tree.find_nearest(self.inv @ p)
        return self.mw @ loc, (self.rot @ normal).normalized()


def hairline(p):
    f = max(-1.0, min(1.0, -(p.y - CENTER.y) / RADII.y))
    return LINE_SIDE + (LINE_FRONT - LINE_SIDE) * f if f > 0 else LINE_SIDE + (LINE_BACK - LINE_SIDE) * -f


def front(p):
    """1 at the face, -1 at the back of the head."""
    return -(p.y - CENTER.y) / RADII.y


def roots(head, count, keep=lambda p, n: True, drop=0.0):
    """Root points spread evenly over the scalp above the hairline."""
    out = []
    for i in range(count * 2):
        z = 1.0 - (i + 0.5) / (count * 2) * 2.0
        r = math.sqrt(max(0.0, 1.0 - z * z))
        p, n = head.surface(Vector((math.cos(GOLDEN * i) * r, math.sin(GOLDEN * i) * r, z)))
        if p.z >= hairline(p) - drop and keep(p, n):
            out.append((p, n, i))
    return out


# ------------------------------------------------------------------ mesh ---
class Builder:
    """Accumulates locks (swept tubes), lobes and metaball shapes for one cut."""

    SURFACE = {2.0: 0.575, 3.0: 0.644}

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.meta = bpy.data.metaballs.new(name)
        self.meta.resolution = RESOLUTION
        self.meta.render_resolution = RESOLUTION
        self.meta.threshold = 0.6
        self.meta_obj = bpy.data.objects.new(name + "_meta", self.meta)
        bpy.context.scene.collection.objects.link(self.meta_obj)

    # Soft shapes (caps, puffs, coils).
    def ball(self, at, radius, stiffness=2.0):
        e = self.meta.elements.new(type="BALL")
        e.co = Vector(at)
        e.radius = radius / self.SURFACE[stiffness]
        e.stiffness = stiffness

    # Swept lock along points: flattened ellipse that tapers to a tip.
    def tube(self, pts, normals, widths, thicks, sides=6):
        if len(pts) < 2:
            return
        rings = []
        across_prev = None
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            across = t.cross(normals[i])
            if across.length < 1e-5:
                across = across_prev.copy() if across_prev is not None else t.orthogonal()
            across.normalize()
            if across_prev is not None and across.dot(across_prev) < 0:
                across = -across
            across_prev = across
            up = across.cross(t).normalized()
            ring = [self.bm.verts.new(p + across * (math.cos(a) * widths[i]) + up * (math.sin(a) * thicks[i]))
                    for a in (2 * math.pi * k / sides for k in range(sides))]
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for k in range(sides):
                self.bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
        tip = self.bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * thicks[-1])
        for k in range(sides):
            self.bm.faces.new((rings[-1][k], rings[-1][(k + 1) % sides], tip))
        root = self.bm.verts.new(pts[0] - (pts[1] - pts[0]).normalized() * 0.002)
        for k in range(sides):
            self.bm.faces.new((rings[0][(k + 1) % sides], rings[0][k], root))

    def lobe(self, at, along, normal, length, width, thick):
        """One braid lobe: a small ellipsoid lying along `along`."""
        across = along.cross(normal).normalized()
        up = across.cross(along).normalized()
        m = Matrix((across * width, along * length, up * thick)).transposed().to_4x4()
        m.translation = at
        bmesh.ops.create_uvsphere(self.bm, u_segments=8, v_segments=6, radius=1.0, matrix=m)

    def finish(self, head):
        dg = bpy.context.evaluated_depsgraph_get()
        meta_mesh = bpy.data.meshes.new_from_object(self.meta_obj.evaluated_get(dg))
        bpy.data.objects.remove(self.meta_obj)
        self.bm.from_mesh(meta_mesh)
        bpy.data.meshes.remove(meta_mesh)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        if len(mesh.polygons) > FACES_PER_CUT:
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            mod = obj.modifiers.new("Decimate", "DECIMATE")
            mod.ratio = FACES_PER_CUT / len(mesh.polygons)
            bpy.ops.object.modifier_apply(modifier=mod.name)
            obj.select_set(False)
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
        shade_by_depth(obj, head)
        return obj


def shade_by_depth(obj, head):
    """Vertex color: dark close to the body (inside the hair), light outside."""
    mesh = obj.data
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for v in mesh.vertices:
        loc, n = head.nearest(v.co)
        depth = max(0.0, (v.co - loc).dot(n))
        c = 0.42 + 0.58 * min(1.0, depth / 0.035)
        layer.data[v.index].color = (c, c, c, 1.0)
    mesh.color_attributes.active_color = layer


# ------------------------------------------------------------------ grow ---
def grow(head, root, normal, direction, length, steps=9, lift=0.012, flow=None, gravity=0.0,
         hug=0.9, stop=None, lift_end=None, stand=False):
    """Path of one lock. flow(p, n, t) -> wanted direction; hug: how much it
    stays pressed to the head while close; never enters the body. stand: the
    lock leaves the scalp along `direction` instead of lying on it."""
    seg = length / steps
    p = root + normal * lift
    pts, nrms = [root - normal * 0.006, p], [normal, normal]
    d = direction.normalized() if stand else tangent(direction, normal)
    n = normal
    for i in range(steps):
        t = (i + 1) / steps
        want = flow(p, n, t) if flow else d
        want = want + DOWN * (gravity * t)
        if want.length > 1e-6:
            d = (d * 0.45 + want.normalized() * 0.55).normalized()
        q = p + d * seg
        loc, nrm = head.nearest(q)
        h = lift if lift_end is None else lift + (lift_end - lift) * t
        dist = (q - loc).dot(nrm)
        if dist < h:
            q = loc + nrm * h
        elif dist < h + 0.05 and hug > 0.0:
            q = q.lerp(loc + nrm * h, hug)
        if stop is not None and stop(q):
            break
        if (q - p).length > 1e-6:
            d = (q - p).normalized()
        pts.append(q)
        nrms.append(nrm)
        p, n = q, nrm
    return pts, nrms


def curl(pts, nrms, amplitude, turns, phase=0.0):
    """Wraps a path into a helix around itself (curls, coils, twists)."""
    out = [pts[0]]
    count = len(pts) - 1
    for i in range(1, len(pts)):
        t = i / count
        tan = (pts[min(i + 1, count)] - pts[i - 1]).normalized()
        a = tan.cross(nrms[i])
        if a.length < 1e-6:
            a = tan.orthogonal()
        a.normalize()
        b = a.cross(tan).normalized()
        ang = phase + 2 * math.pi * turns * t
        out.append(pts[i] + (a * math.cos(ang) + b * math.sin(ang)) * amplitude * min(1.0, t * 3.0))
    return out


def lock(b, head, root, normal, direction, length, width, thick, taper=0.8, sides=6, curl_amp=0.0,
         turns=0.0, seed=0, **grow_args):
    pts, nrms = grow(head, root, normal, direction, length, **grow_args)
    if len(pts) < 3:
        return pts
    if curl_amp > 0.0:
        pts = curl(pts, nrms, curl_amp, turns, phase=rnd(seed, 3) * 6.28)
    count = len(pts) - 1
    widths = [width * (1.0 - taper * (i / count) ** 1.6) for i in range(len(pts))]
    thicks = [thick * (1.0 - taper * 0.7 * (i / count) ** 1.6) for i in range(len(pts))]
    b.tube(pts, nrms, widths, thicks, sides)
    return pts


def cap(b, head, thickness, drop=0.0, keep=lambda p: True, ball=0.016, count=3500):
    """Continuous shell over the scalp above the hairline."""
    for i in range(count):
        z = 1.0 - (i + 0.5) / count * 2.0
        r = math.sqrt(max(0.0, 1.0 - z * z))
        p, n = head.surface(Vector((math.cos(GOLDEN * i) * r, math.sin(GOLDEN * i) * r, z)))
        if p.z < hairline(p) - drop or not keep(p):
            continue
        rad = max(ball, thickness)
        b.ball(p + n * (thickness - rad), rad)


def braid(b, head, start, normal, direction, length, size=0.02, gravity=1.2, steps=14):
    """Three-strand braid: lobes alternating left and right along a path."""
    pts, nrms = grow(head, start, normal, direction, length, steps=steps, lift=size, gravity=gravity, hug=0.0)
    for i in range(1, len(pts) - 1):
        along = (pts[i + 1] - pts[i - 1]).normalized()
        side = along.cross(nrms[i]).normalized()
        tilt = 0.7 if i % 2 else -0.7
        lobe_dir = (along * math.cos(tilt) + side * math.sin(tilt)).normalized()
        b.lobe(pts[i], lobe_dir, nrms[i], size * 1.25, size * 0.75, size * 0.6)
    return pts


def bun(b, center, radius):
    """Wrapped bun: a core plus strands spiralling around it."""
    b.ball(center, radius * 0.92, 2.0)
    for s in range(3):
        pts, nrms = [], []
        for i in range(30):
            t = i / 29.0
            a = 2 * math.pi * (2.2 * t) + s * 2.1
            z = (t - 0.5) * 1.5
            r = math.sqrt(max(0.0, 1.0 - z * z)) * radius
            p = center + Vector((math.cos(a) * r, math.sin(a) * r, z * radius))
            pts.append(p)
            nrms.append((p - center).normalized())
        b.tube(pts, nrms, [radius * 0.45] * 30, [radius * 0.22] * 30, 6)


def toward(target):
    return lambda p, n, t: tangent(target - p, n)


# ------------------------------------------------------------------ cuts ---
def curto_classico(b, h):
    """Short side part, combed over and back."""
    cap(b, h, 0.010)
    part = 0.07
    for p, n, i in roots(h, 120):
        big_side = p.x < part
        if front(p) > 0.5 and big_side:
            d = Vector((-1.0, -0.15, -0.25))
        elif big_side:
            d = Vector((-0.7, 0.8, -0.35))
        else:
            d = Vector((0.9, 0.5, -0.6))
        lock(b, h, p, n, d, 0.075 + rnd(i) * 0.02, 0.024, 0.010, seed=i, lift=0.012, hug=0.85, lift_end=0.016)


def raspado(b, h):
    """Buzz cut: a close, even layer with a soft fade at the hairline."""
    cap(b, h, 0.005, drop=-0.008, ball=0.013)


def afro_arredondado(b, h):
    """Round afro: a full mass covered in small outward coils."""
    cap(b, h, 0.03, drop=0.02)
    for p, n, i in roots(h, 300, drop=0.015):
        q = CENTER + (p - CENTER) * 1.12
        loc, nrm = h.nearest(q)
        if (q - loc).dot(nrm) < 0.03:
            q = loc + nrm * 0.03
        b.ball(q, 0.042)
    for p, n, i in roots(h, 430, drop=0.015):
        out = (p - CENTER).normalized() + Vector((rnd(i) - 0.5, rnd(i, 1) - 0.5, rnd(i, 2) - 0.3)) * 0.4
        lock(b, h, p, n, out, 0.085 + rnd(i, 4) * 0.02, 0.013, 0.012, taper=0.3, seed=i, lift=0.03, hug=0.0,
             steps=7, curl_amp=0.007, turns=2.0, stand=True)


def afro_alto(b, h):
    """High-top fade: faded sides and a tall flat-topped block of tight coils,
    a little wider at the top and leaning slightly forward."""
    cap(b, h, 0.006)
    # Faded sides: short, bumpy texture instead of a smooth cap.
    for p, n, i in roots(h, 1400):
        if p.z < CENTER.z + 0.11:
            b.ball(p + n * 0.004, 0.0085, 3.0)
    rx, ry = 0.205, 0.178           # footprint half-sizes: out to the temples
    cy = CENTER.y + 0.005
    top = h.top + 0.12
    lean = 0.035                    # the top sits this much further forward

    def footprint(z):
        """Half-sizes and center of the block's cross-section at height z."""
        t = max(0.0, min(1.0, (z - (CENTER.z + 0.05)) / (top - CENTER.z - 0.05)))
        grow = 1.0 + 0.08 * t
        return rx * grow, ry * grow, cy - lean * t

    # Solid core: columns from the scalp to the flat top.
    step = 0.03
    for i in range(-6, 7):
        for k in range(-6, 7):
            u, v = i / 6.0, k / 6.0
            if u * u + v * v > 1.0:
                continue
            # Column bottom: the scalp right under it, but never lower than the
            # temples, so the block's sides continue the sides of the head.
            hit, _n, _i, _d = h.tree.ray_cast(h.inv @ Vector((u * rx, cy + v * ry, top + 0.2)), (h.inv.to_3x3() @ DOWN).normalized())
            floor_z = (h.mw @ hit).z - 0.01 if hit is not None else CENTER.z
            z = max(floor_z, CENTER.z + 0.075)
            while z < top - 0.03:
                ax, ay, c = footprint(z)
                b.ball((u * ax * 0.84, c + v * ay * 0.84, z), 0.042)   # core stays inside the coil layer
                z += step
    # Coils over the top...
    for i in range(-12, 13):
        for k in range(-12, 13):
            u, v = i / 12.0, k / 12.0
            if u * u + v * v > 1.0:
                continue
            ax, ay, c = footprint(top)
            p = Vector((u * ax, c + v * ay, top - 0.012))
            seed = (i + 30) * 53 + k
            jitter = Vector((rnd(seed) - 0.5, rnd(seed, 1) - 0.5, 0.0)) * 0.01
            lock(b, h, p + jitter, UP, UP + jitter * 20, 0.03, 0.011, 0.011, taper=0.3, seed=seed, lift=0.0,
                 hug=0.0, steps=5, curl_amp=0.006, turns=1.8, stand=True)
    # ...and around the sides, from the fade line to the top edge.
    rows = 15
    for r in range(rows):
        z = CENTER.z + 0.07 + (top - 0.02 - (CENTER.z + 0.07)) * r / (rows - 1)
        ax, ay, c = footprint(z)
        count = 70
        for k in range(count):
            a = 2 * math.pi * (k + 0.5 * (r % 2)) / count
            out = Vector((math.cos(a), math.sin(a), 0.0))
            p = Vector((math.cos(a) * ax, c + math.sin(a) * ay, z))
            loc, nrm = h.nearest(p)
            if (p - loc).dot(nrm) < 0.0:
                continue          # inside the head (low at the back): no coil
            lock(b, h, p, out, out + UP * 0.2, 0.026, 0.011, 0.011, taper=0.3, seed=r * 97 + k, lift=0.0,
                 hug=0.0, steps=4, curl_amp=0.005, turns=1.6, stand=True)


def moicano(b, h):
    """Mohawk: a strip of standing locks from the forehead to the nape."""
    cap(b, h, 0.004, ball=0.013)
    for p, n, i in roots(h, 900, keep=lambda p, n: abs(p.x) < 0.035):
        f = front(p)
        length = 0.07 + 0.05 * max(0.0, f)
        lock(b, h, p, n, n * 1.2 + BACK * 0.5 + UP * 0.3, length, 0.026, 0.012, taper=0.95, seed=i,
             lift=0.008, hug=0.0, steps=6, stand=True)


def topete_lateral(b, h):
    """Quiff: front locks rise and roll back; the rest combed back."""
    cap(b, h, 0.008)
    quiff = lambda p, n, t: (n * (1.0 - t) * 1.4 + BACK * (0.3 + t) + UP * (0.4 - t * 0.6))
    for p, n, i in roots(h, 130):
        if front(p) > 0.25 and p.z > 0.97:
            lock(b, h, p, n, n + UP, 0.13 + rnd(i) * 0.02, 0.030, 0.013, seed=i, lift=0.016, hug=0.15,
                 flow=quiff, steps=10)
        else:
            lock(b, h, p, n, BACK + DOWN * 0.3, 0.06, 0.022, 0.009, seed=i, lift=0.010, hug=0.9)


def franja_reta(b, h):
    """Straight hair to the ears with blunt bangs at the brows."""
    cap(b, h, 0.010)
    for p, n, i in roots(h, 140):
        if front(p) > 0.45:
            lock(b, h, p, n, FRONT * 0.5 + DOWN, 0.15, 0.028, 0.009, taper=0.15, seed=i, lift=0.012, hug=0.9,
                 stop=lambda q: q.z < 0.905, steps=11)
        else:
            radial = Vector((p.x, p.y - CENTER.y, 0.0)).normalized() * 0.15
            lock(b, h, p, n, DOWN + radial, 0.24, 0.028, 0.009, taper=0.2, seed=i, lift=0.012, hug=0.9,
                 stop=lambda q: q.z < 0.79, steps=12)


def chanel(b, h):
    """Chin-length bob with a side part; the ends turn under."""
    cap(b, h, 0.010)
    part = -0.06

    def bob(p, n, t):
        radial = Vector((p.x, p.y - CENTER.y, 0.0)).normalized()
        return DOWN + radial * (0.2 if t < 0.8 else -0.8)

    for p, n, i in roots(h, 150):
        if front(p) > 0.5:
            lock(b, h, p, n, Vector((1.0 if p.x > part else -1.0, -0.2, -0.6)), 0.14, 0.03, 0.010, taper=0.4,
                 seed=i, lift=0.012, hug=0.85, steps=10)
        else:
            lock(b, h, p, n, DOWN, 0.34, 0.032, 0.010, taper=0.3, seed=i, lift=0.013, hug=0.85, flow=bob,
                 stop=lambda q: q.z < 0.69, steps=14)


def coque_alto(b, h):
    """Hair pulled up into a wrapped bun on the crown."""
    cap(b, h, 0.010)
    top, n_top = h.at(180, 62)
    centre = top + n_top * 0.06
    for p, n, i in roots(h, 130):
        lock(b, h, p, n, centre - p, 0.32, 0.026, 0.009, taper=0.5, seed=i, lift=0.011, hug=0.95,
             flow=toward(centre), stop=lambda q: (q - centre).length < 0.065, steps=12)
    bun(b, centre, 0.058)


def rabo_de_cavalo(b, h):
    """High ponytail: everything pulled to a tie, then a long swinging tail."""
    cap(b, h, 0.010)
    tie, n_tie = h.at(180, 38)
    tie = tie + n_tie * 0.02
    for p, n, i in roots(h, 130):
        lock(b, h, p, n, tie - p, 0.32, 0.026, 0.009, taper=0.5, seed=i, lift=0.011, hug=0.95,
             flow=toward(tie), stop=lambda q: (q - tie).length < 0.03, steps=12)
    for k in range(16):
        ang = 2 * math.pi * k / 16
        spread = Vector((math.cos(ang) * 0.4, 0.0, math.sin(ang) * 0.3))
        start = tie + Vector((math.cos(ang) * 0.012, 0.0, math.sin(ang) * 0.012))
        lock(b, h, start, n_tie, n_tie + UP * 0.3 + spread, 0.32 + rnd(k) * 0.04, 0.028, 0.011, taper=0.9,
             seed=100 + k, lift=0.03, hug=0.0, gravity=1.5, steps=12, curl_amp=0.006, turns=0.8, stand=True)
    for k in range(10):
        a = 2 * math.pi * k / 10
        b.ball(tie + Vector((math.cos(a) * 0.022, -0.004, math.sin(a) * 0.022)), 0.011, 3.0)


def trancas_duplas(b, h):
    """Middle part, two low braids falling in front of the shoulders."""
    cap(b, h, 0.009)
    for sign in (-1.0, 1.0):
        tie, n_tie = h.at(sign * -105, -8)
        tie = tie + n_tie * 0.02
        for p, n, i in roots(h, 130, keep=lambda p, n, s=sign: p.x * s < 0.0):
            lock(b, h, p, n, tie - p, 0.32, 0.024, 0.009, taper=0.5, seed=i, lift=0.011, hug=0.95,
                 flow=toward(tie), stop=lambda q, t=tie: (q - t).length < 0.03, steps=12)
        braid(b, h, tie, n_tie, FRONT * 0.5 + DOWN, 0.30, size=0.027)


def trancas_rentes(b, h):
    """Cornrows: tight braided rows from the hairline to the nape."""
    cap(b, h, 0.004, ball=0.013)
    for row in range(-3, 4):
        x = row * 0.052
        prev = None
        k = 0
        for step in range(46):
            ang = math.radians(-30 + step * 4.6)
            p, n = h.surface(Vector((x / RADII.x * 0.95, -math.cos(ang), math.sin(ang))))
            if p.z < hairline(p) - 0.005 or (prev is not None and (p - prev).length < 0.012):
                continue
            if prev is not None:
                along = (p - prev).normalized()
                side = along.cross(n).normalized()
                tilt = 0.75 if k % 2 else -0.75
                b.lobe(p + n * 0.008, (along * math.cos(tilt) + side * math.sin(tilt)).normalized(), n, 0.017, 0.011, 0.008)
                k += 1
            prev = p


def cachos_curtos(b, h):
    """Short coily hair: twisted coils standing out from the scalp."""
    cap(b, h, 0.014)
    for p, n, i in roots(h, 230):
        lock(b, h, p, n, n + tangent(Vector((rnd(i) - 0.5, rnd(i, 1) - 0.5, 0.3)), n) * 0.6,
             0.048 + rnd(i, 2) * 0.012, 0.012, 0.011, taper=0.4, seed=i, lift=0.010, hug=0.0, steps=8,
             curl_amp=0.006, turns=1.6, stand=True)


def cachos_compridos(b, h):
    """Long curly hair down to the shoulders, parted in the middle."""
    cap(b, h, 0.014)

    def fall(p, n, t):
        radial = Vector((p.x, p.y - CENTER.y, 0.0)).normalized()
        return DOWN + radial * 0.4

    for p, n, i in roots(h, 150):
        if front(p) > 0.6 and abs(p.x) < 0.07:
            continue
        lock(b, h, p, n, DOWN + Vector((p.x, 0, 0)) * 2.0, 0.26 + rnd(i) * 0.05, 0.02, 0.015, taper=0.6, seed=i,
             lift=0.015, hug=0.5, flow=fall, gravity=0.6, steps=14, curl_amp=0.017, turns=2.6)


def espetado(b, h):
    """Spiky: sharp locks pointing up and back."""
    cap(b, h, 0.016)
    for p, n, i in roots(h, 42, drop=-0.02):
        f = front(p)
        d = n * 0.9 + UP * 0.6 + BACK * (0.5 - max(0.0, f) * 0.6) + FRONT * max(0.0, f - 0.6)
        lock(b, h, p, n, d, 0.10 + rnd(i) * 0.04, 0.042, 0.02, taper=1.0, seed=i, lift=0.012, hug=0.0, steps=6, stand=True)


def coque_duplo(b, h):
    """Two buns high on the head, hair pulled to each side."""
    cap(b, h, 0.010)
    for sign in (-1.0, 1.0):
        top, n_top = h.at(sign * -62, 52)
        centre = top + n_top * 0.055
        for p, n, i in roots(h, 130, keep=lambda p, n, s=sign: p.x * s < 0.0):
            lock(b, h, p, n, centre - p, 0.3, 0.024, 0.009, taper=0.5, seed=i, lift=0.011, hug=0.95,
                 flow=toward(centre), stop=lambda q, c=centre: (q - c).length < 0.055, steps=11)
        bun(b, centre, 0.05)


def franja_diagonal(b, h):
    """Side-swept fringe falling across the forehead; short at the back."""
    cap(b, h, 0.010)
    for p, n, i in roots(h, 130):
        if front(p) > 0.35:
            lock(b, h, p, n, Vector((-1.0, -0.35, -0.45)), 0.16 + max(0.0, p.x) * 0.3, 0.03, 0.010, taper=0.75,
                 seed=i, lift=0.013, hug=0.85, steps=11, stop=lambda q: q.z < 0.84)
        else:
            lock(b, h, p, n, BACK + DOWN * 0.4, 0.065, 0.024, 0.009, seed=i, lift=0.011, hug=0.9)


def undercut(b, h):
    """Long top swept back over shaved sides."""
    cap(b, h, 0.004, ball=0.013)
    top_z = CENTER.z + 0.1
    for p, n, i in roots(h, 150, keep=lambda p, n: p.z > top_z):
        lock(b, h, p, n, BACK + UP * 0.2, 0.16, 0.03, 0.012, taper=0.75, seed=i, lift=0.022, hug=0.55,
             flow=lambda q, m, t: BACK + DOWN * 0.45 * t, steps=11, lift_end=0.014)


def dreads_curtos(b, h):
    """Short locs: round ropes hanging to the jaw."""
    cap(b, h, 0.016)
    for p, n, i in roots(h, 80):
        if front(p) > 0.65 and p.z < LINE_FRONT + 0.05:
            continue
        radial = Vector((p.x, p.y - CENTER.y, 0.0)).normalized()
        lock(b, h, p, n, n * 0.5 + radial * 0.4 + DOWN, 0.13 + rnd(i) * 0.03, 0.014, 0.014, taper=0.25, sides=7,
             seed=i, lift=0.016, hug=0.3, gravity=1.0, steps=8)


BUILDERS = {name: globals()[name] for name in CUTS if name}


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    only = args[2:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    body = next(o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Corpo"))
    head = Head(body)   # measured in the neutral shape (shape keys at 0)
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o)
    material = bpy.data.materials.new("Recanto_Hair")
    for name, build in BUILDERS.items():
        if only and name not in only:
            continue
        builder = Builder(name)
        build(builder, head)
        obj = builder.finish(head)
        obj.data.materials.append(material)
        print("CABELO", name, len(obj.data.polygons), "faces")
    try:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE")
    except TypeError:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_colors=True)
    print("CABELOS_EXPORTED", out)


main()
