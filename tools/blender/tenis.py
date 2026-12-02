"""Sneakers modelled from scratch, in a realistic style.

Every shoe is built as a few clean closed parts, shaped as a real shoe
(not the rounded cartoon shoe of the first version):

- footprint: a shoe last's outline (outline()): widest at the ball of the
  foot, a straight inner side and a curved outer side, a narrower heel and
  a rounded toe set toward the big toe; about 2.3 times as long as wide;
- sole: the footprint extruded with crisp edges, a recessed groove line
  around it between the outsole and the midsole;
- upper: one smooth surface following the footprint in plan, with a low
  toe box rising along the vamp to the instep (TOP_LOW / TOP_HIGH); the
  opening cut as a rounded oval around the ankle (collar_cut), rising to a
  heel tab at the back; a wall thickness with the inside as lining;
- a thin padded collar along the opening; a tongue down the vamp, rising
  above the opening in front; thin criss-cross laces between two rows of
  eyelets; studs or spikes under the sole of the cleats and the golf shoe;
- toe spring: the front of the shoe curves up off the ground.

Colors for game/avatar/spatial_item_panels.gdshader (material Item_P): per
face corner R = second color (soles, laces), G = third color (overlays,
studs), B = shading (lining inside, groove line). Each face lies in one
panel; panel edges are cut into the mesh (split_panels) so they are
straight, clean lines.

The body's foot (Corpo, the leg's end: x 0.073-0.146, y -0.09 to 0.03, from
z 0.041) stays inside; the collar sits at the heights the game expects
(game/avatar/avatar_look.gd SHOE_TOPS: 0.118 high, 0.062 low).

Weights: Foot.L/R; a high-top's ankle column also follows Shin.L/R.
Coordinates: Blender, Z up, -Y is the toe, the right foot at +X.
"""

import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

# Footprint of one shoe (right foot; the left is its mirror): the middle of
# the leg in x, the toe and heel in y (m).
CENTER_X = 0.11
TOE_Y = -0.172
HEEL_Y = 0.041
# The last's outline: (offset from CENTER_X, y) control points, counter-
# clockwise from above starting at the toe; + is the outer (little toe)
# side. Smoothed through (Catmull-Rom) and resampled evenly.
LAST = [
    (-0.007, -0.172), (0.012, -0.169), (0.029, -0.158), (0.041, -0.138), (0.047, -0.112),
    (0.047, -0.085), (0.044, -0.055), (0.043, -0.025), (0.040, 0.004), (0.033, 0.026),
    (0.017, 0.039), (0.0, 0.041), (-0.017, 0.039), (-0.031, 0.027), (-0.041, 0.006),
    (-0.044, -0.025), (-0.044, -0.06), (-0.046, -0.095), (-0.045, -0.125), (-0.037, -0.152),
    (-0.023, -0.168),
]
OUTLINE_SIDES = 96
# Centre of the plan (the upper's grid is laid out around it).
PLAN_Y = -0.066

WALL = 0.0028
# Radius (m) of the padded collar tube along the opening.
COLLAR_TUBE = 0.003
# Collar heights (m): the game's SHOE_TOPS (+ a little).
COLLAR_HIGH = 0.122
COLLAR_LOW = 0.064
# The opening in plan (right foot): centre x offset from CENTER_X, centre y,
# half widths (m); outside it the cut rises by OPENING_RISE per unit of
# normalized distance squared. The heel tab: how much higher (m) the collar
# rises at the back.
OPENING = (0.0, -0.013, 0.043, 0.05)
OPENING_RISE = 0.6
HEEL_RISE = 0.011
# Toe spring: the front rises (m) at the tip, from this y forward.
TOE_SPRING = 0.011
TOE_SPRING_FROM = -0.105
# Laces: eyelet rows this far (m) each side of the middle; how many
# eyelets; where the lacing starts (y, m) and how far short of the opening
# it ends (along the vamp, m); lace thickness (m).
EYELET_SIDE = 0.015
EYELETS = 6
LACE_FROM_Y = -0.135
LACE_SHORT = 0.005
LACE_RADIUS = 0.0016
# Tongue: half width (m), thickness (m), how far (m) it rises above the
# opening in front.
TONGUE_HALF = 0.017
TONGUE_THICK = 0.0024
TONGUE_RISE = 0.02
# Shading values (B channel).
LINING = 0.55
GROOVE = 0.72

# Parts (face attribute "peca").
SOLE, UPPER, INSIDE, GROOVE_PART, LACES, HARD, COLLAR, TONGUE = 1, 2, 3, 4, 5, 6, 7, 8


# ---------------------------------------------------------------- utils ---
def _obj(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _select(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def _apply(obj, kind, **settings):
    _select(obj)
    mod = obj.modifiers.new(kind, kind)
    for k, v in settings.items():
        setattr(mod, k, v)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def _part(obj, piece):
    """Tags every face of obj with its part (an int face attribute), kept
    through joins, read when coloring."""
    attr = obj.data.attributes.get("peca") or obj.data.attributes.new("peca", "INT", "FACE")
    attr.data.foreach_set("value", [piece] * len(obj.data.polygons))


def _join(objs):
    main = objs[0]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = main
    bpy.ops.object.join()
    return main


def _smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def tube(points, radius, closed=False, sides=8, flat=1.0, up_hint=None):
    """A round (or flattened: flat < 1 squashes it along up_hint) tube
    swept along points; open ends capped."""
    n = len(points)
    bm = bmesh.new()
    rings = []
    for k, p in enumerate(points):
        if closed:
            t = points[(k + 1) % n] - points[k - 1]
        else:
            t = points[min(k + 1, n - 1)] - points[max(k - 1, 0)]
        t = t.normalized() if t.length > 1e-9 else Vector((1, 0, 0))
        hint = up_hint(p) if up_hint else Vector((0, 0, 1))
        side = t.cross(hint)
        if side.length < 1e-6:
            side = t.cross(Vector((1, 0, 0)))
        side.normalize()
        up = side.cross(t).normalized()
        rings.append([bm.verts.new(p + side * math.cos(a) * radius + up * math.sin(a) * radius * flat)
                      for a in (2 * math.pi * j / sides for j in range(sides))])
    for k in range(n if closed else n - 1):
        a, b = rings[k], rings[(k + 1) % n]
        for j in range(sides):
            bm.faces.new((a[j], a[(j + 1) % sides], b[(j + 1) % sides], b[j]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def resample(points, count=None, spacing=None, closed=True):
    """Points evenly spaced along a polyline (count of them, or spacing m)."""
    segs = list(zip(points, points[1:] + points[:1])) if closed else list(zip(points, points[1:]))
    total = sum((b - a).length for a, b in segs)
    if count is None:
        count = max(4, int(total / spacing))
    step = total / (count if closed else max(count - 1, 1))
    out, acc, pos = [], 0.0, 0.0
    for a, b in segs:
        length = (b - a).length
        while pos <= acc + length + 1e-9 and len(out) < count:
            out.append(a.lerp(b, (pos - acc) / max(length, 1e-9)))
            pos += step
        acc += length
    while len(out) < count:
        out.append(segs[-1][1].copy())
    return out


# --------------------------------------------------------- the footprint ---
def _catmull(points, per=8):
    n = len(points)
    out = []
    for i in range(n):
        p0, p1, p2, p3 = points[i - 1], points[i], points[(i + 1) % n], points[(i + 2) % n]
        for s in range(per):
            t = s / per
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    return out


def _normals2d(pts):
    """Outward normals (z 0) of a closed counter-clockwise outline."""
    n = len(pts)
    out = []
    for i in range(n):
        t = pts[(i + 1) % n] - pts[i - 1]
        out.append(Vector((t.y, -t.x, 0.0)).normalized())
    return out


_OUTLINE = None


def outline(cx=CENTER_X, inset=0.0, flare=0.0):
    """Points of the footprint at z 0 (right foot), counter-clockwise from
    above, moved inset (m) inside it or flare (m) outside."""
    global _OUTLINE
    if _OUTLINE is None:
        ctrl = [Vector((dx, y, 0.0)) for dx, y in LAST]
        pts = _catmull(ctrl)
        # Counter-clockwise from above.
        area = sum(a.x * b.y - b.x * a.y for a, b in zip(pts, pts[1:] + pts[:1]))
        if area < 0:
            pts.reverse()
        _OUTLINE = resample(pts, count=OUTLINE_SIDES)
    pts = [p + Vector((cx, 0.0, 0.0)) for p in _OUTLINE]
    move = flare - inset
    if move:
        pts = [p + n * move for p, n in zip(pts, _normals2d(pts))]
    return pts


def plan_radius(cx=CENTER_X, inset=0.0):
    """radius(angle): the outline's distance from the plan's centre in a
    direction (radians, from +x, counter-clockwise), interpolated."""
    centre = Vector((cx, PLAN_Y, 0.0))
    table = sorted((math.atan2(p.y - centre.y, p.x - centre.x), (p - centre).length) for p in outline(cx, inset))
    table = [(a - 2 * math.pi, r) for a, r in table[-2:]] + table + [(a + 2 * math.pi, r) for a, r in table[:2]]

    def radius(angle):
        angle = math.atan2(math.sin(angle), math.cos(angle))
        for (a0, r0), (a1, r1) in zip(table, table[1:]):
            if a0 <= angle <= a1:
                return r0 + (r1 - r0) * (angle - a0) / max(a1 - a0, 1e-9)
        return table[0][1]
    return radius, centre


def half_widths(y, cx=CENTER_X):
    """(inner, outer) half widths (m) of the footprint at y."""
    pts = outline(cx)
    inner = outer = 0.0
    for a, b in zip(pts, pts[1:] + pts[:1]):
        if (a.y - y) * (b.y - y) <= 0 and abs(b.y - a.y) > 1e-9:
            x = a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y)
            if x < cx:
                inner = max(inner, cx - x)
            else:
                outer = max(outer, x - cx)
    return inner, outer


# ---------------------------------------------------------------- sole ---
# The groove: from/to this share of the sole's height, and how deep (m).
GROOVE_AT = (0.36, 0.46)
GROOVE_DEPTH = 0.0008


def sole(height, flare=0.0, cx=CENTER_X):
    """A closed sole: the footprint extruded, its bottom edge slightly
    rounded and its top edge crisp, a recessed groove line around it.
    Returns the object; its faces are part SOLE (the groove GROOVE_PART)."""
    r = min(0.0025, height * 0.2)
    g0, g1 = height * GROOVE_AT[0], height * GROOVE_AT[1]
    # (z, inset, groove) rings from the bottom up.
    rings = [(0.0, r * 0.9, False), (r * 0.35, r * 0.3, False), (r, 0.0, False),
             (g0, 0.0, False), (g0 + 0.0003, GROOVE_DEPTH, True), (g1 - 0.0003, GROOVE_DEPTH, False),
             (g1, 0.0, False)]
    wall_top = height - 0.0008
    for k in range(1, 4):
        rings.append((g1 + (wall_top - g1) * k / 3.0, 0.0, False))
    rings.append((height, 0.0006, False))
    bm = bmesh.new()
    loops = []
    groove_rows = []
    for z, inset, groove in rings:
        loops.append([bm.verts.new(p + Vector((0, 0, z))) for p in outline(cx, inset, flare)])
        groove_rows.append(groove)
    faces_groove = []
    for k, (a, b) in enumerate(zip(loops, loops[1:])):
        n = len(a)
        for i in range(n):
            f = bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
            if groove_rows[k]:
                faces_groove.append(f)
    bottom = bm.faces.new(list(reversed(loops[0])))
    top = bm.faces.new(loops[-1])
    bmesh.ops.triangulate(bm, faces=[bottom, top], quad_method="BEAUTY", ngon_method="BEAUTY")
    # The flat caps and the crisp top edge keep their own normals.
    rims = []
    for ring in (loops[0], loops[-2], loops[-1]):
        n = len(ring)
        rims += [bm.edges.get((ring[i], ring[(i + 1) % n])) for i in range(n)]
    bmesh.ops.split_edges(bm, edges=[e for e in rims if e is not None])
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    layer = bm.faces.layers.int.new("peca")
    groove_set = set(faces_groove)
    for f in bm.faces:
        f[layer] = GROOVE_PART if f in groove_set else SOLE
    return _obj("Sola", bm)


# --------------------------------------------------------------- upper ---
def _spow(c, e):
    return math.copysign(abs(c) ** e, c)


def _profile(points, y):
    """Smooth height (m) at y through (y, z) key points (smoothstep between
    neighbours: no kinks)."""
    if y <= points[0][0]:
        return points[0][1]
    for (y0, z0), (y1, z1) in zip(points, points[1:]):
        if y <= y1:
            t = (y - y0) / (y1 - y0)
            return z0 + (z1 - z0) * t * t * (3.0 - 2.0 * t)
    return points[-1][1]


# Height (m) of the upper's top along the foot, toe to heel (key points):
# a low toe box rising along the vamp to the instep.
TOP_LOW = [(-0.172, 0.04), (-0.155, 0.05), (-0.13, 0.059), (-0.1, 0.069), (-0.075, 0.079),
           (-0.05, 0.09), (-0.02, 0.094), (0.015, 0.094), (0.041, 0.09)]
TOP_HIGH = [(-0.172, 0.04), (-0.155, 0.05), (-0.13, 0.059), (-0.1, 0.07), (-0.08, 0.083),
            (-0.06, 0.106), (-0.035, 0.138), (0.0, 0.146), (0.041, 0.146)]
# Superellipsoid exponent up the side (lower = boxier, a real shoe's side
# walls stand up straight and round over at the top).
SIDE_ROUND = 0.55
# A high-top's ankle column narrows toward its top by this share, from
# this height (m) over that rise (m).
COLUMN_NARROW = 0.14
COLUMN_FROM = 0.09
COLUMN_RISE = 0.045
UPPER_INSET = 0.0022


def upper_surface(high, cx=CENTER_X, sole_h=0.024, lon=96, lat=44):
    """The upper as one smooth closed surface (right foot): the footprint's
    outline in plan, rounded up the sides, the top following TOP_LOW /
    TOP_HIGH along the foot. Its regular grid gives the cut opening a clean
    edge."""
    radius, centre = plan_radius(cx, UPPER_INSET)
    base = sole_h - 0.004
    top = TOP_HIGH if high else TOP_LOW
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=lon, v_segments=lat, radius=1.0)
    for v in bm.verts:
        sx, sy, sz = v.co
        eta = math.asin(max(-1.0, min(1.0, sz)))
        omega = math.atan2(sy, sx)
        ring = _spow(math.cos(eta), SIDE_ROUND)
        r = radius(omega) * ring
        x = centre.x + math.cos(omega) * r
        y = centre.y + math.sin(omega) * r
        up = _spow(math.sin(eta), SIDE_ROUND)
        z = base + up * (_profile(top, y) - base) if up > 0 else base + up * 0.006
        if high and z > COLUMN_FROM:
            t = _smooth((z - COLUMN_FROM) / COLUMN_RISE)
            # Only round the ankle: the vamp in front keeps its shape.
            w = _smooth((y + 0.075) / 0.04)
            k = 1.0 - COLUMN_NARROW * t * w
            x = cx + (x - cx) * k
            y = -0.012 + (y + 0.012) * (0.5 + 0.5 * k)
        v.co = Vector((x, y, z))
    return _obj("Cabedal", bm)


def collar_cut(high, cx=CENTER_X):
    """The height (m) of the opening's edge at a point (x, y): an oval in
    plan around the ankle at the collar's height, rising to a heel tab at
    the back and smoothly outside the oval, so the opening is a rounded
    oval and never runs forward along the vamp in a square slot."""
    base = COLLAR_HIGH if high else COLLAR_LOW
    ox, oy, rx, ry = cx + OPENING[0], OPENING[1], OPENING[2], OPENING[3]
    if high:
        rx, ry = rx + 0.004, ry + 0.004

    def z_at(p):
        d = math.sqrt(((p.x - ox) / rx) ** 2 + ((p.y - oy) / ry) ** 2)
        z = base + HEEL_RISE * _smooth((p.y - 0.0) / 0.04)
        return z + OPENING_RISE * max(0.0, d - 1.0) ** 2
    return z_at


def relax_rim(bm, z_at, rounds=4):
    """Evens out the opening's edge: each rim vertex moves toward the middle
    of its two rim neighbours (then back onto the cut)."""
    rim = [v for v in bm.verts if v.is_boundary and abs(v.co.z - z_at(v.co)) < 1e-4]
    on_rim = set(rim)
    for _ in range(rounds):
        moved = {}
        for v in rim:
            near = [e.other_vert(v) for e in v.link_edges if e.is_boundary and e.other_vert(v) in on_rim]
            if len(near) == 2:
                moved[v] = v.co.lerp((near[0].co + near[1].co) * 0.5, 0.5)
        for v, co in moved.items():
            v.co = co
            v.co.z = z_at(v.co)


def cut_above(obj, z_at, steps=10):
    """Cuts the mesh along the surface z = z_at(x, y) (edges split where
    they cross it, found by bisection) and deletes everything above."""
    above = lambda p: p.z > z_at(p)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    made = set()
    for e in [e for e in bm.edges if above(e.verts[0].co) != above(e.verts[1].co)]:
        a, b = e.verts
        pa, pb = a.co.copy(), b.co.copy()
        lo, hi = 0.0, 1.0
        for _ in range(steps):
            mid = (lo + hi) * 0.5
            if above(pa.lerp(pb, mid)) == above(pa):
                lo = mid
            else:
                hi = mid
        _e, v = bmesh.utils.edge_split(e, a, (lo + hi) * 0.5)
        v.co = pa.lerp(pb, (lo + hi) * 0.5)
        v.co.z = z_at(v.co)
        made.add(v)
    for f in list({f for v in made for f in v.link_faces}):
        if not f.is_valid:
            continue
        ends = [v for v in f.verts if v in made]
        if len(ends) >= 2:
            try:
                bmesh.ops.connect_verts(bm, verts=ends, check_degenerate=True)
            except Exception:
                pass
    doomed = [f for f in bm.faces if above(f.calc_center_median())
              and all(v in made or above(v.co) for v in f.verts)]
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # A face the cut could not split keeps a corner above it: brought down.
    for v in bm.verts:
        if above(v.co):
            v.co.z = z_at(v.co)
    relax_rim(bm, z_at)
    bm.to_mesh(obj.data)
    bm.free()


def rim_loop(obj, z_at):
    """The opening's edge as an ordered closed list of points."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    rim = {v for v in bm.verts if v.is_boundary and abs(v.co.z - z_at(v.co)) < 1e-4}
    loops = []
    while rim:
        start = rim.pop()
        loop = [start.co.copy()]
        prev, cur = None, start
        while True:
            nxt = [e.other_vert(cur) for e in cur.link_edges if e.is_boundary and e.other_vert(cur) is not prev
                   and (e.other_vert(cur) in rim or e.other_vert(cur) is start)]
            if not nxt or nxt[0] is start:
                break
            prev, cur = cur, nxt[0]
            rim.discard(cur)
            loop.append(cur.co.copy())
        loops.append(loop)
    bm.free()
    return max(loops, key=len) if loops else []


def upper(high, sole_h, cx=CENTER_X):
    obj = upper_surface(high, cx, sole_h)
    # Hidden inside the sole: nothing below its top is needed.
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(v.co.z for v in f.verts) < sole_h - 0.006], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    cut = collar_cut(high, cx)
    cut_above(obj, cut)
    rim = rim_loop(obj, cut)
    # Wall thickness, the inside tagged as lining.
    obj.data.materials.clear()
    obj.data.materials.append(bpy.data.materials.get("Fora") or bpy.data.materials.new("Fora"))
    obj.data.materials.append(bpy.data.materials.get("Dentro") or bpy.data.materials.new("Dentro"))
    _apply(obj, "SOLIDIFY", thickness=WALL, offset=-1.0, material_offset=1, material_offset_rim=1, use_rim=True)
    attr = obj.data.attributes.new("peca", "INT", "FACE")
    attr.data.foreach_set("value", [UPPER if p.material_index == 0 else INSIDE for p in obj.data.polygons])
    obj.data.materials.clear()
    return obj, rim


def collar_tube(points, radius=COLLAR_TUBE, sides=10, smooth=3):
    """A padded collar: a round tube swept along the closed rim (smoothed by
    corner cutting first), covering the cut edge."""
    for _ in range(smooth):
        out = []
        for a, b in zip(points, points[1:] + points[:1]):
            out += [a.lerp(b, 0.25), a.lerp(b, 0.75)]
        points = out
    even = resample(points, spacing=radius * 1.2)
    obj = _obj("Gola", tube(even, radius, closed=True, sides=sides))
    _part(obj, COLLAR)
    return obj


# ------------------------------------------------- tongue and laces ---
class Surface:
    """Rays onto the upper's outside, aimed at a point inside the shoe (in
    the side view), so the steep front of a high-top's ankle is found as
    cleanly as the flat vamp: the point and the outward normal."""

    def __init__(self, obj, high):
        from mathutils.bvhtree import BVHTree
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.normal_update()
        self.tree = BVHTree.FromBMesh(bm)
        bm.free()
        self.core = Vector((0.0, -0.01, 0.06 if high else 0.03))

    def at(self, x, y, z=None):
        """The surface over (x, y, z) seen from outside, along the line from
        the core (in the y-z plane) through it. Without z: from above."""
        if z is None:
            d = Vector((0.0, 0.0, 1.0))
        else:
            d = Vector((0.0, y - self.core.y, z - self.core.z))
            d = d.normalized() if d.length > 1e-6 else Vector((0.0, 0.0, 1.0))
        base = Vector((x, y, z if z is not None else 0.0)) if z is not None else Vector((x, y, 0.0))
        start = base + d * 0.3
        hit = self.tree.ray_cast(start, -d)
        if hit[0] is None:
            return None, None
        n = hit[1]
        if n.dot(d) < 0:
            n = -n
        return hit[0], n

    def angle_point(self, x, angle):
        """The surface in the side view direction angle (0 toward the toe,
        pi/2 straight up) from the core."""
        d = Vector((0.0, -math.cos(angle), math.sin(angle)))
        p = self.core + d * 0.05
        return self.at(x, p.y, p.z)


def front_of_opening(rim, cx=CENTER_X):
    """The opening's front point on the shoe's middle line."""
    near = [p for p in rim if abs(p.x - cx) < 0.012]
    return min(near or rim, key=lambda p: p.y)


def vamp_line(surface, rim, cx=CENTER_X):
    """The vamp's middle line, toe side first, from LACE_FROM_Y up to the
    opening's front: points on the surface and their normals."""
    front = front_of_opening(rim, cx)
    core = surface.core

    def angle_of(y, z):
        return math.atan2(z - core.z, -(y - core.y))
    start, _n = surface.at(cx, LACE_FROM_Y - 0.008)
    a0 = angle_of(start.y, start.z) if start is not None else 0.3
    a1 = angle_of(front.y, front.z) - 0.02
    pts, normals = [], []
    steps = 160
    for k in range(steps + 1):
        p, n = surface.angle_point(cx, a0 + (a1 - a0) * k / steps)
        if p is not None:
            pts.append(p)
            normals.append(n)
    return pts, normals, front


def tongue(surface, rim, cx=CENTER_X):
    """A padded tongue down the vamp, under the laces, rising a little above
    the opening in front (part TONGUE)."""
    line, _normals, front = vamp_line(surface, rim, cx)
    if len(line) < 4:
        return []
    line = resample(line, spacing=0.003, closed=False)
    rows = []
    for k, c in enumerate(line):
        t = k / max(len(line) - 1, 1)
        # Rounded at the toe end.
        half = TONGUE_HALF * (0.55 + 0.45 * _smooth(t * 6.0))
        row = []
        for s in (-1.0, -0.6, -0.2, 0.2, 0.6, 1.0):
            p, n = surface.at(cx + s * half, c.y, c.z)
            if p is None:
                p, n = c + Vector((s * half, 0, 0)), Vector((0, 0, 1))
            row.append(p + n * 0.0008)
        rows.append(row)
    # Above the opening: straight up, leaning a little forward, rounded top.
    last = rows[-1]
    for k in range(1, 5):
        lift = TONGUE_RISE * k / 4.0
        shrink = 1.0 - 0.35 * (k / 4.0) ** 3
        mid = (last[2] + last[3]) * 0.5
        rows.append([mid + (p - mid) * Vector((shrink, 1.0, 1.0)) + Vector((0.0, -0.04 * lift, lift)) for p in last])
    bm = bmesh.new()
    grid = [[bm.verts.new(p) for p in row] for row in rows]
    for a, b in zip(grid, grid[1:]):
        for i in range(len(a) - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bm.normal_update()
    if sum((f.normal.z for f in bm.faces), 0.0) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    obj = _obj("Lingua", bm)
    _apply(obj, "SOLIDIFY", thickness=TONGUE_THICK, offset=1.0, use_even_offset=True)
    _part(obj, TONGUE)
    return [obj]


def laces(surface, rim, cx=CENTER_X):
    """Eyelets in two rows each side of the tongue and thin laces
    criss-crossing between them, lying on the vamp (part LACES)."""
    line, _normals, front = vamp_line(surface, rim, cx)
    if len(line) < 4:
        return []
    # Eyelets evenly along the vamp's middle line, short of the opening.
    line = [p for p in line if (front - p).length > LACE_SHORT] or line[:2]
    marks = resample(line, count=EYELETS, closed=False) if len(line) > 1 else line
    lift = TONGUE_THICK + 0.0012
    holes = []
    for m in marks:
        pair = []
        for s in (-1.0, 1.0):
            p, n = surface.at(cx + s * EYELET_SIDE, m.y, m.z)
            if p is None:
                continue
            pair.append((p, n))
        if len(pair) == 2:
            holes.append(pair)
    objs = []

    def strand(a, b):
        pts = []
        for k in range(9):
            q = a.lerp(b, k / 8.0)
            p, n = surface.at(q.x, q.y, q.z)
            if p is None:
                continue
            # Over the tongue in the middle, down at the eyelets.
            mid = 1.0 - abs(k / 8.0 - 0.5) * 2.0
            pts.append(p + n * (0.0012 + (lift - 0.0012) * _smooth(mid * 2.0)))
        if len(pts) > 2:
            o = _obj("Cadarco", tube(pts, LACE_RADIUS, sides=6, flat=0.6))
            _part(o, LACES)
            objs.append(o)

    for i in range(len(holes) - 1):
        (l0, _), (r0, _) = holes[i]
        (l1, _), (r1, _) = holes[i + 1]
        strand(l0, r1)
        strand(r0, l1)
    if holes:
        (l0, _), (r0, _) = holes[-1]
        strand(l0, r0)
        (l0, _), (r0, _) = holes[0]
        strand(l0, r0)
    # The eyelets: small rings on the eyestay.
    for pair in holes:
        for p, n in pair:
            bm = bmesh.new()
            bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.0022, radius2=0.0022, depth=0.0012)
            rot = n.to_track_quat("Z", "Y").to_matrix().to_4x4()
            bmesh.ops.transform(bm, matrix=Matrix.Translation(p + n * 0.0003) @ rot, verts=bm.verts)
            o = _obj("Ilhos", bm)
            _part(o, HARD)
            objs.append(o)
    return objs


# -------------------------------------------------------------- colors ---
def paint(obj, panel_of):
    """Colors per face corner from panel_of(piece, center) -> (r, g, b)."""
    mesh = obj.data
    pieces = [0] * len(mesh.polygons)
    mesh.attributes["peca"].data.foreach_get("value", pieces)
    while mesh.color_attributes:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for poly, piece in zip(mesh.polygons, pieces):
        r, g, b = panel_of(piece, poly.center)
        for loop in poly.loop_indices:
            layer.data[loop].color = (float(r), float(g), float(b), 1.0)
    mesh.color_attributes.active_color = layer


# Faces a panel edge or seam crosses are subdivided this many times first
# (a seam is narrower than the upper's faces), checking this many points
# along each edge.
PANEL_REFINE = 2
PANEL_SAMPLES = 7


def split_panels(obj, classify, steps=10, refine=PANEL_REFINE):
    """Cuts panel edges into the upper's faces (part UPPER only) where
    classify(p) changes, so each panel ends on a straight line of edges.
    The faces they cross are subdivided first, so thin seams are found and
    cut as clean lines."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    layer = bm.faces.layers.int.get("peca")
    outer = lambda e: any(f[layer] == UPPER for f in e.link_faces)
    for _ in range(refine):
        crossing = [e for e in bm.edges if outer(e) and len({classify(e.verts[0].co.lerp(e.verts[1].co, k / (PANEL_SAMPLES - 1)))
                                                             for k in range(PANEL_SAMPLES)}) > 1]
        faces = {f for e in crossing for f in e.link_faces if f[layer] == UPPER}
        edges = list({e for f in faces for e in f.edges})
        if edges:
            bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1, use_grid_fill=True)
    made = set()
    for e in [e for e in bm.edges if outer(e) and classify(e.verts[0].co) != classify(e.verts[1].co)]:
        a, b = e.verts
        pa, pb = a.co.copy(), b.co.copy()
        ca = classify(pa)
        lo, hi = 0.0, 1.0
        for _ in range(steps):
            mid = (lo + hi) * 0.5
            if classify(pa.lerp(pb, mid)) == ca:
                lo = mid
            else:
                hi = mid
        _e, v = bmesh.utils.edge_split(e, a, (lo + hi) * 0.5)
        v.co = pa.lerp(pb, (lo + hi) * 0.5)
        made.add(v)
    for f in list({f for v in made for f in v.link_faces}):
        if not f.is_valid:
            continue
        ends = [v for v in f.verts if v in made]
        if len(ends) >= 2:
            try:
                bmesh.ops.connect_verts(bm, verts=ends, check_degenerate=True)
            except Exception:
                pass
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.to_mesh(obj.data)
    bm.free()


# ------------------------------------------------------------ assembly ---
def mirrored(obj):
    """A copy of obj mirrored to the left foot (x -> -x)."""
    copy = obj.copy()
    copy.data = obj.data.copy()
    bpy.context.scene.collection.objects.link(copy)
    copy.data.transform(Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0)))
    copy.data.flip_normals()
    return copy


def toe_spring(obj):
    """Curves the front of the shoe up off the ground."""
    span = TOE_SPRING_FROM - TOE_Y
    for v in obj.data.vertices:
        t = (TOE_SPRING_FROM - v.co.y) / span
        if t > 0.0:
            v.co.z += TOE_SPRING * min(t, 1.2) ** 2


def weights(obj, high):
    """Foot.L/R by side; a high-top's ankle column eases onto Shin."""
    obj.vertex_groups.clear()
    groups = {n: obj.vertex_groups.new(name=n) for n in ("Foot.L", "Foot.R", "Shin.L", "Shin.R")}
    for v in obj.data.vertices:
        side = "R" if v.co.x > 0 else "L"
        shin = 0.0
        if high:
            t = max(0.0, min(1.0, (v.co.z - 0.078) / 0.045))
            shin = 0.85 * t * t * (3 - 2 * t)
        if shin > 0.0:
            groups["Shin." + side].add([v.index], shin, "REPLACE")
        groups["Foot." + side].add([v.index], 1.0 - shin, "REPLACE")


# Stitching: a thin darker line (B channel) along the seams a shoe draws
# (lines()); half its width (m).
STITCH = 0.66
SEAM_HALF = 0.0008


def seam(d):
    """On a stitched seam at signed distance d (m) from it."""
    return abs(d) < SEAM_HALF


def stitched(panels, lines=None):
    """full(p) -> (second, third, stitch): the panels and the stitched
    seams of lines(p)."""
    def full(p):
        key = tuple(bool(k) for k in panels(p)) if panels else (False, False)
        return key[0], key[1], bool(lines(p)) if lines else False
    return full


def shoe(name, high=False, sole_h=0.024, sole_flare=0.0, panels=None, extras=None, sole_third=False,
         tongue_third=False, lines=None):
    """One pair: name ("shoes_retro"...), high-top or low, the sole's height
    and flare (m), panels(p) -> (second, third) for the upper (p on the
    right foot, before the toe spring), lines(p) -> on a stitched seam,
    extras() -> [objects] (studs...)
    tagged with their part; sole_third: the sole in the third color (the
    golf shoe: the saddle takes the second); tongue_third: the tongue in
    the third color.
    Returns the joined, colored, weighted object Item__<name>."""
    so = sole(sole_h, sole_flare)
    up, rim = upper(high, sole_h)
    surface = Surface(up, high)
    parts = [up, so, collar_tube(rim)] + tongue(surface, rim) + laces(surface, rim)
    if extras:
        parts += extras()
    right = _join(parts)
    full = stitched(panels, lines) if (panels or lines) else None
    if full:
        split_panels(right, full)
    left = mirrored(right)
    obj = _join([right, left])
    obj.name = "Item__" + name
    obj.data.name = obj.name

    def panel_of(piece, c):
        local = Vector((abs(c.x), c.y, c.z))
        sole_color = (0.0, 1.0) if sole_third else (1.0, 0.0)
        if piece == SOLE:
            return sole_color + (1.0,)
        if piece == GROOVE_PART:
            return sole_color + (GROOVE,)
        if piece == INSIDE:
            return 0.0, 0.0, LINING
        if piece == LACES:
            return 1.0, 0.0, 1.0
        if piece == HARD:
            return 0.0, 1.0, 1.0
        if piece == TONGUE:
            return (0.0, 1.0, 1.0) if tongue_third else (0.0, 0.0, 1.0)
        if piece in (UPPER, COLLAR) and full:
            second, third, stitch = full(local)
            return float(second), float(third), STITCH if (stitch and piece == UPPER) else 1.0
        return 0.0, 0.0, 1.0
    paint(obj, panel_of)
    toe_spring(obj)
    obj.data.materials.clear()
    obj.data.materials.append(bpy.data.materials.get("Item_P") or bpy.data.materials.new("Item_P"))
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    weights(obj, high)
    return obj


# ----------------------------------------------------------- the pairs ---
def _rel(p):
    """(u 0 toe .. 1 heel, lateral distance from the shoe's middle line)."""
    return (p.y - TOE_Y) / (HEEL_Y - TOE_Y), abs(p.x - CENTER_X)


def seams(sole_h, foxing=False, toe_cap=True, eyestay=True, heel=True):
    """lines(p): the usual stitched seams of a sneaker's upper: a foxing line
    just above the sole, a curved toe cap, the eyestay along each side of
    the laces and a heel counter rising toward the back."""
    length = HEEL_Y - TOE_Y

    def lines(p):
        u, side = _rel(p)
        if p.z < sole_h + 0.002:
            return False
        if foxing and seam(p.z - (sole_h + 0.0075)) and u < 0.97:
            return True
        if toe_cap and p.z < 0.066 and seam((u - (0.17 + 28.0 * side * side)) * length):
            return True
        if eyestay and 0.15 < u < 0.6 and p.z > 0.05 and seam(side - (EYELET_SIDE + 0.0065)):
            return True
        if heel and p.z < 0.085 and seam(p.y - (0.006 - (0.08 - p.z) * 0.4)):
            return True
        return False
    return lines


def retro():
    """A retro basketball high-top: toe cap, eyestay, heel counter and a
    swept side panel as overlays (third color), the collar in the second."""
    def panels(p):
        u, side = _rel(p)
        toe_cap = u < 0.17 + 28.0 * side * side and p.z < 0.066
        eyestay = 0.15 < u < 0.52 and side < EYELET_SIDE + 0.009 and p.z > 0.05
        heel = p.y > 0.006 - (0.1 - p.z) * 0.4 and p.z < COLLAR_HIGH - 0.018
        centre = 0.04 + 0.05 * (u - 0.25)
        stripe = 0.25 < u < 0.82 and abs(p.z - centre) < 0.008 and side > 0.026
        collar = p.z > COLLAR_HIGH - 0.018 and u > 0.45
        return collar, toe_cap or heel or stripe or eyestay
    return shoe("shoes_retro", high=True, sole_h=0.024, panels=panels,
                lines=seams(0.024, toe_cap=False, eyestay=False, heel=False))


def court():
    """A clean low court shoe: plain upper stitched in tone (toe cap,
    eyestay, heel counter), cupsole, colored heel tab."""
    def panels(p):
        u, side = _rel(p)
        tab = u > 0.88 and p.z > 0.034 and side < 0.016
        return False, tab
    return shoe("shoes_court", high=False, sole_h=0.024, panels=panels, lines=seams(0.024))


def runner():
    """A chunky runner: a thick flared sole, layered heel and side panels."""
    def panels(p):
        u, side = _rel(p)
        heel = u > 0.78 and p.z < 0.072
        toe = u < 0.14 + 20.0 * side * side and p.z < 0.054
        # A diagonal band down the side, toward the heel.
        band = 0.34 < u < 0.76 and abs(p.z - (0.074 - 0.06 * (u - 0.34))) < 0.007 and side > 0.026
        return False, heel or band or toe
    return shoe("shoes_runner", high=False, sole_h=0.032, sole_flare=0.004, panels=panels,
                lines=seams(0.032, foxing=False, toe_cap=False, heel=False))


# Cleats: twelve studs per boot, in the third color (eight on the forefoot,
# four on the heel): where they sit (u 0 toe .. 1 heel, across -1..1 of the
# half width there), radius and height (m).
STUDS = [(0.09, 0.0), (0.17, -0.55), (0.17, 0.55), (0.28, -0.6), (0.28, 0.6), (0.39, -0.55), (0.39, 0.55),
         (0.5, 0.0), (0.76, -0.5), (0.76, 0.5), (0.9, -0.45), (0.9, 0.45)]
STUD_RADIUS = 0.0048
STUD_HEIGHT = 0.009
# Golf: seven short soft spikes (same layout terms).
SPIKES = [(0.15, -0.4), (0.15, 0.4), (0.3, 0.0), (0.42, -0.45), (0.42, 0.45), (0.8, -0.35), (0.8, 0.35)]
SPIKE_RADIUS = 0.0032
SPIKE_HEIGHT = 0.0026


def pegs(layout, radius, height, cx=CENTER_X):
    """Studs or spikes under the sole (part HARD), at the layout's places."""
    objs = []
    length = HEEL_Y - TOE_Y
    for u, across in layout:
        y = TOE_Y + u * length
        inner, outer = half_widths(y, cx)
        x = cx + across * (outer if across > 0 else inner) * 0.78
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=radius * 0.7, radius2=radius, depth=height)
        bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((x, y, -height * 0.5 + 0.0012)))
        o = _obj("Trava", bm)
        _part(o, HARD)
        objs.append(o)
    return objs


def cleats():
    """A low football boot: thin sole plate, a side stripe, studs."""
    def panels(p):
        u, side = _rel(p)
        stripe = 0.3 < u < 0.8 and abs(p.z - (0.028 + 0.022 * u)) < 0.006 and side > 0.026
        return False, stripe
    return shoe("shoes_cleats", high=False, sole_h=0.013, panels=panels,
                extras=lambda: pegs(STUDS, STUD_RADIUS, STUD_HEIGHT),
                lines=seams(0.013, foxing=False, heel=False))


def golf():
    """A golf shoe: a saddle over the instep (second color), light sole and
    short soft spikes."""
    def panels(p):
        u, _side = _rel(p)
        return 0.3 < u < 0.58, False
    return shoe("shoes_golf", high=False, sole_h=0.02, panels=panels,
                extras=lambda: pegs(SPIKES, SPIKE_RADIUS, SPIKE_HEIGHT), sole_third=True,
                lines=seams(0.02))
