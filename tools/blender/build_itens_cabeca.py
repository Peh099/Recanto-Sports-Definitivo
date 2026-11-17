"""Head and face shop items of the base athlete, in a streetwear style.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_itens_cabeca.py -- \
        game/avatar/atleta_corpo.glb game/avatar/itens/itens_cabeca.glb

Builds on the finished base body (it does not rebuild the body): structured
six-panel caps (dad cap, backwards cap, flat-brim snapback) with panel seams,
eyelets, a top button and a stitched pre-curved brim; a ribbed cuffed beanie;
a stitched nylon bucket hat; a sport visor and a terry headband; a satin
durag with tails; a slim crown; thin metal round glasses, thick acetate
square frames, a wraparound sport shield and aviators; diamond studs and thin
hoops; and headphones worn around the neck. No brand marks.

Crisp geometry (swept tubes, grids with thickness and bevels) instead of
metaballs. Headwear is shaped on a smooth, symmetric stand-in of the head
(SmoothHead: the skull ellipsoid scaled to enclose the sculpt), so crowns
and brims are regular ovals instead of copying every bump of the sculpt. Every mesh is "Item__<part>" with materials named for the game's
tinting (game/avatar/avatar_look.gd): Item_A first color, Item_B second,
Item_C metal (last color), Item_D satin (first color), Item_E lens (dark
tinted glass). Vertex colors darken seams and stitching (the game multiplies
them with the tint). tools/importar_itens_cabeca.gd turns them into skinned
meshes. Coordinates: Blender, Z up, -Y is the face, meters, full-size head.
Design: design/atleta-chibi-plano.md.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import itens_atleta as base  # noqa: E402  (shared measuring helpers)

FRONT = Vector((0.0, -1.0, 0.0))
UP = Vector((0.0, 0.0, 1.0))
SEAM = 0.55          # vertex color on seams and stitching
EYELET = 0.25
# Bone each item follows (tools/importar_itens_cabeca.gd).
BONES = {"headphones": "Chest"}
# Height the headphones sit at on the neck (just under the jaw; the neck runs
# from about 0.65 to 0.69, measured on atleta_corpo.glb).
NECK_HEADPHONES_Z = 0.655
# Skull center of tools/blender/rig_atleta_corpo.py (CORPO_SKULL), on the
# middle line; the head's smooth stand-in is the skull ellipsoid
# (base.SKULL_RADII) around it, scaled to enclose the head.
SMOOTH_CENTER = Vector((0.0, 0.0467, 0.8848))
# Lowest line any headwear reaches (forehead, nape): the stand-in encloses
# all of the head above it (ears and face below it left out).
ENCLOSE_LINE = (0.93, 0.80)
EAR_X = 0.205


class SmoothHead:
    """A regular, symmetric stand-in for the head the headwear is built on:
    real hats are rigid ovals, not wrapped on every bump of the sculpt. The
    skull ellipsoid, scaled just enough that the sculpted head above the
    lowest brim line stays inside it (so nothing pokes through)."""

    def __init__(self, b):
        point, normal = base.head_plane(b, ENCLOSE_LINE[0], ENCLOSE_LINE[1])
        self.scale = 1.0
        for v in b.verts:
            if abs(v.x) > EAR_X or (v - point).dot(normal) < 0.0:
                continue
            d = v - SMOOTH_CENTER
            if d.length > 1e-6:
                self.scale = max(self.scale, d.length / self.reach(d))
        print("CABECA_LISA escala %.4f raios %s" % (self.scale, tuple(round(r * self.scale, 4) for r in base.SKULL_RADII)))

    @staticmethod
    def reach(d):
        d = d.normalized()
        r = base.SKULL_RADII
        return 1.0 / math.sqrt((d.x / r.x) ** 2 + (d.y / r.y) ** 2 + (d.z / r.z) ** 2)

    def point(self, d):
        return SMOOTH_CENTER + d.normalized() * self.reach(d) * self.scale

    def rim(self, az, point, normal):
        """Elevation where the smooth head crosses the plane, at this azimuth."""
        lo, hi = -1.2, 1.5
        for _ in range(30):
            mid = (lo + hi) * 0.5
            if (self.point(base.direction(az, mid)) - point).dot(normal) < 0.0:
                lo = mid
            else:
                hi = mid
        return hi


SMOOTH = None


# ------------------------------------------------------------- utilities ---
def new_object(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    return base.link(name, mesh)


def paint(obj, shade):
    """Vertex colors: shade(point) -> gray level, 1 = untouched tint."""
    mesh = obj.data
    while mesh.color_attributes:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in mesh.vertices:
        g = shade(obj.matrix_world @ v.co)
        layer.data[v.index].color = (g, g, g, 1.0)
    mesh.color_attributes.active_color = layer


def finish(obj, materials, index_of=None, shade=None, smooth=True):
    base.materials_for(obj, materials, index_of)
    obj.data.polygons.foreach_set("use_smooth", [smooth] * len(obj.data.polygons))
    paint(obj, shade or (lambda p: 1.0))
    return obj


def join(target, *others):
    """Joins meshes keeping material slots by name and vertex colors."""
    for other in others:
        base.merge_keep_materials(target, other)
    return target


def solidify(obj, thickness, offset=-1.0, bevel=0.0):
    base.apply_modifier(obj, "SOLIDIFY", thickness=thickness, offset=offset)
    if bevel > 0.0:
        base.apply_modifier(obj, "BEVEL", width=bevel, segments=2, affect="EDGES", limit_method="ANGLE")


def azimuth(b, p):
    """Azimuth around the skull (0 = front, + toward +x... as base.direction)."""
    d = p - SMOOTH_CENTER
    return math.atan2(-d.x, -d.y)


def angle_gap(a, c):
    return abs((a - c + math.pi) % (2 * math.pi) - math.pi)


def tube(points, radius, sides=10, closed=False, name="Tubo"):
    """Swept circle along a polyline: a clean round wire."""
    bm = bmesh.new()
    rings = []
    count = len(points)
    for i, p in enumerate(points):
        a = points[(i - 1) % count] if (closed or i > 0) else points[i]
        c = points[(i + 1) % count] if (closed or i < count - 1) else points[i]
        t = (c - a).normalized()
        side = t.cross(UP if abs(t.dot(UP)) < 0.9 else FRONT).normalized()
        up = side.cross(t).normalized()
        r = radius(i / max(count - 1, 1)) if callable(radius) else radius
        rings.append([bm.verts.new(p + (side * math.cos(2 * math.pi * k / sides) + up * math.sin(2 * math.pi * k / sides)) * r)
                      for k in range(sides)])
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for r1, r2 in pairs:
        for k in range(sides):
            bm.faces.new((r1[k], r1[(k + 1) % sides], r2[(k + 1) % sides], r2[k]))
    if not closed:
        for ring, flip in ((rings[0], True), (rings[-1], False)):
            bm.faces.new(list(reversed(ring)) if flip else ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return new_object(name, bm)


def sheet(grid, name="Folha"):
    """Quad grid from rows of points (one-sided; solidify after)."""
    bm = bmesh.new()
    verts = [[bm.verts.new(p) for p in row] for row in grid]
    for r1, r2 in zip(verts, verts[1:]):
        for k in range(len(r1) - 1):
            bm.faces.new((r1[k], r1[k + 1], r2[k + 1], r2[k]))
    return new_object(name, bm)


def disc(points, name="Disco"):
    """A flat face filling a closed outline (lenses)."""
    bm = bmesh.new()
    ring = [bm.verts.new(p) for p in points]
    bm.faces.new(ring)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    return new_object(name, bm)


def frame_axes(normal):
    right = UP.cross(normal).normalized()
    up = normal.cross(right).normalized()
    return right, up


def outline(center, normal, rx, ry, count=40, squareness=0.0, drop=0.0):
    """Ellipse / rounded rectangle / teardrop (drop > 0 widens the bottom)."""
    right, up = frame_axes(normal)
    pts = []
    for i in range(count):
        a = 2 * math.pi * i / count
        c, s = math.cos(a), math.sin(a)
        if squareness:
            k = 1.0 / max(abs(c), abs(s)) ** squareness
            c, s = c * k, s * k
        ry_here = ry * (1.0 + drop * max(0.0, -s))
        rx_here = rx * (1.0 + drop * 0.35 * max(0.0, -s))
        pts.append(center + right * (c * rx_here) + up * (s * ry_here))
    return pts


# ----------------------------------------------------------------- shells ---
def shell(b, name, front_z, back_z, gap, rows=28, azimuths=144, below=None, shape=None):
    """Smooth shell over the skull above a tilted plane (and under `below`):
    rows of rings following the head, pushed out by gap. shape(az, t, p) may
    return extra outward offset (t: 0 rim .. 1 top). Returns (obj, grid
    of vertex rows, plane point, plane normal)."""
    point, normal = base.head_plane(b, front_z, back_z)
    bm = bmesh.new()
    grid = []
    for r in range(rows + 1):
        # A full shell stops its last ring short of the pole (closed by one
        # top vertex): a ring on the pole would make zero-area faces, which
        # thickness and bevel turn into stray vertices.
        t = r / rows if below is not None else r / (rows + 1)
        ring = []
        for k in range(azimuths):
            az = 2 * math.pi * k / azimuths
            low = SMOOTH.rim(az, point, normal)
            high = math.pi / 2 if below is None else SMOOTH.rim(az, below[0], -below[1])
            el = low + (high - low) * (1.0 - (1.0 - t) ** 1.5 if below is None else t)
            p = SMOOTH.point(base.direction(az, el))
            out = (p - SMOOTH_CENTER).normalized()
            extra = shape(az, t, p) if shape else 0.0
            ring.append(bm.verts.new(p + out * (gap + extra)))
        grid.append(ring)
    for a, c in zip(grid, grid[1:]):
        for k in range(azimuths):
            bm.faces.new((a[k], a[(k + 1) % azimuths], c[(k + 1) % azimuths], c[k]))
    if below is None:
        top = bm.verts.new(SMOOTH.point(UP) + UP * (gap + (shape(0.0, 1.0, SMOOTH_CENTER) if shape else 0.0)))
        last = grid[-1]
        for k in range(azimuths):
            bm.faces.new((last[k], last[(k + 1) % azimuths], top))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = new_object(name, bm)
    poly = obj.data.polygons[0]
    if poly.normal.dot(poly.center - SMOOTH_CENTER) < 0:
        obj.data.flip_normals()
    return obj, point, normal


def rim_point(b, az, point, normal, gap, shape=None):
    el = SMOOTH.rim(az, point, normal)
    p = SMOOTH.point(base.direction(az, el))
    extra = shape(az, 0.0, p) if shape else 0.0
    return p + (p - SMOOTH_CENTER).normalized() * (gap + extra)


def delete_faces(obj, test):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if test(f.calc_center_median())], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


# -------------------------------------------------------------------- caps ---
def structured(b, height, front_flat):
    """Crown shape of a structured cap: taller toward the top, front panels
    stiff and upright (pushed forward and up more at the front)."""
    def shape(az, t, p):
        front = max(0.0, math.cos(az)) ** 3
        return height * math.sin(t * math.pi * 0.5) ** 1.2 + front_flat * front * math.sin(t * math.pi) ** 0.7
    return shape


def cap_brim(b, point, normal, gap, front_az, half=1.3, depth=0.15, tilt=0.16, curve=0.05, shape=None):
    """Pre-curved brim (curve > 0 bends the sides down) rooted on the cap's
    rim around front_az, reaching depth ahead. Grid rows for the stitching."""
    across, out_rows = 33, 12
    ahead = base.direction(front_az, 0.0)
    ahead.z = 0.0
    ahead.normalize()
    side = Vector((-ahead.y, ahead.x, 0.0))
    roots = [rim_point(b, front_az + (-half + 2 * half * i / (across - 1)), point, normal, gap, shape) for i in range(across)]
    centre = roots[across // 2]
    width = (roots[-1] - roots[0]).dot(side) * 0.5
    grid = []
    for k in range(out_rows):
        v = k / (out_rows - 1)
        row = []
        for i, root in enumerate(roots):
            u = -1.0 + 2.0 * i / (across - 1)
            tip = centre + side * (u * width * 0.96) + ahead * (depth * math.sqrt(max(0.0, 1.0 - u * u)) ** 0.9)
            p = root.lerp(Vector((tip.x, tip.y, root.z)), v)
            reach = (p - root).length
            p.z -= reach * math.tan(tilt) + curve * u * u * v
            row.append(p - normal * 0.004)
        grid.append(row)
    obj = sheet(grid, "Aba")
    solidify(obj, 0.009, offset=0.0, bevel=0.0025)
    stitch = lambda p: SEAM if any(abs(((p - centre).dot(ahead) / max(depth, 1e-4)) - s) < 0.02 for s in (0.45, 0.62, 0.79)) else 1.0
    return obj, stitch


def six_panel(b, name, front_z, back_z, gap, height, front_flat, front_az=0.0, open_back=True):
    """Six-panel crown: seams, eyelets, top button, strap opening opposite
    front_az. Returns (obj, plane point, normal, shape)."""
    shape = structured(b, height, front_flat)
    crown, point, normal = shell(b, name, front_z, back_z, gap, shape=lambda az, t, p: shape(az - front_az, t, p))
    seams = [front_az + k * math.pi / 3 for k in range(6)]
    eyelets = []
    for k in range(6):
        az = front_az + math.pi / 6 + k * math.pi / 3
        el = math.radians(52)
        q = SMOOTH.point(base.direction(az, el))
        eyelets.append(q + (q - SMOOTH_CENTER).normalized() * (gap + shape(az - front_az, 0.72, q)))
    if open_back:
        back = front_az + math.pi
        rim_z = lambda p: (p - point).dot(normal)
        delete_faces(crown, lambda c: angle_gap(azimuth(b, c), back) < 0.36 * max(0.0, 1.0 - rim_z(c) / 0.085) and rim_z(c) < 0.085)
    solidify(crown, 0.006, bevel=0.0018)

    def shade(p):
        if (p - SMOOTH_CENTER).length < 0.05:
            return 1.0
        az = azimuth(b, p)
        top = (p - point).dot(normal)
        g = 1.0
        if top > 0.01 and min(angle_gap(az, s) for s in seams) < 0.022 * (1.0 + top * 4.0):
            g = SEAM
        if any((p - e).length < 0.008 for e in eyelets):
            g = EYELET
        if top < 0.012:
            g = min(g, 0.8)  # sweatband edge
        return g
    return crown, point, normal, shape, shade


def build_cap(b, name, front_az=0.0, flat=False):
    gap = 0.02
    height, front_flat = (0.03, 0.03) if flat else (0.016, 0.012)
    crown, point, normal, shape, shade = six_panel(b, name, 0.975, 0.86, gap, height, front_flat, front_az)
    finish(crown, ["Item_A"], shade=shade)
    rim_shape = lambda az, t, p: shape(az - front_az, t, p)
    brim, stitch = cap_brim(b, point, normal, gap, front_az, depth=0.16 if flat else 0.15,
                            tilt=0.03 if flat else 0.16, curve=0.0 if flat else 0.055, shape=rim_shape)
    finish(brim, ["Item_B"], shade=stitch)
    top = SMOOTH.point(UP)
    button = tube([top + UP * (gap + height + 0.004), top + UP * (gap + height + 0.012)], 0.012, sides=14, name="Botao")
    finish(button, ["Item_A"])
    parts = [brim, button]
    # Strap across the bottom of the back opening, with a metal slider.
    back = front_az + math.pi
    strap = [rim_point(b, back + a, point, normal, gap + 0.004, rim_shape) + UP * 0.012 for a in [x * 0.06 for x in range(-7, 8)]]
    band = tube(strap, 0.006, sides=6, name="Tira")
    finish(band, ["Item_B"])
    slider = tube([strap[9] - Vector((0.008, 0, 0)), strap[9] + Vector((0.008, 0, 0))], 0.0085, sides=6, name="Fivela")
    finish(slider, ["Item_C"])
    parts += [band, slider]
    return join(crown, *parts)


# ----------------------------------------------------------------- others ---
def build_beanie(b):
    """Ribbed knit with a folded cuff and a small woven label; no pompom."""
    def shape(az, t, p):
        rib = 0.0016 * (0.5 + 0.5 * math.cos(az * 56))
        cuff = 0.009 if t < 0.24 else 0.0
        return 0.026 * math.sin(t * math.pi * 0.5) + rib + cuff
    beanie, point, normal = shell(b, "Item__beanie", 0.965, 0.84, 0.024, rows=34, azimuths=224, shape=shape)
    solidify(beanie, 0.007, bevel=0.0)
    cuff_top = lambda p: (p - point).dot(normal)

    def shade(p):
        h = cuff_top(p)
        g = 0.82 + 0.18 * (0.5 + 0.5 * math.cos(azimuth(b, p) * 56))
        if 0.05 < h < 0.058:
            g *= 0.75  # fold line
        return g
    finish(beanie, ["Item_A"], shade=shade)
    # Label on the cuff, front-left.
    az = -0.55
    c = rim_point(b, az, point, normal, 0.024 + 0.0105) + normal * 0.026
    n = (c - SMOOTH_CENTER)
    n.z = 0.0
    n.normalize()
    right, up = frame_axes(n)
    label = disc([c + right * x + up * y for x, y in ((-0.016, -0.009), (0.016, -0.009), (0.016, 0.009), (-0.016, 0.009))], "Etiqueta")
    solidify(label, 0.002)
    finish(label, ["Item_B"], smooth=False)
    return join(beanie, label)


def build_bucket(b):
    """Nylon bucket hat: soft crown with a flat top seam, sloped brim with
    rows of stitching all around."""
    top_z = SMOOTH.point(UP).z + 0.012

    def shape(az, t, p):
        return 0.02 * math.sin(t * math.pi * 0.5)
    hat, point, normal = shell(b, "Item__bucket_hat", 0.985, 0.885, 0.026, shape=shape)
    bm = bmesh.new()
    bm.from_mesh(hat.data)
    for v in bm.verts:
        v.co.z = min(v.co.z, top_z)
    rim = [e for e in bm.edges if e.is_boundary]
    for step in range(5):
        ret = bmesh.ops.extrude_edge_only(bm, edges=rim)
        new = [g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)]
        for v in new:
            radial = Vector((v.co.x - SMOOTH_CENTER.x, v.co.y - SMOOTH_CENTER.y, 0.0)).normalized()
            v.co += radial * 0.016 + Vector((0, 0, -0.0085))
        rim = [g for g in ret["geom"] if isinstance(g, bmesh.types.BMEdge) and all(v in new for v in g.verts)]
    bm.to_mesh(hat.data)
    bm.free()
    solidify(hat, 0.006, offset=0.0, bevel=0.0015)

    def shade(p):
        if abs(p.z - top_z) < 0.0035:
            return SEAM
        radial = Vector((p.x - SMOOTH_CENTER.x, p.y - SMOOTH_CENTER.y, 0.0)).length
        under = (p - point).dot(normal)
        if under < -0.004 and any(abs(under + s) < 0.0025 for s in (0.012, 0.024, 0.036)):
            return SEAM
        return 1.0
    return finish(hat, ["Item_A"], shade=shade)


def band(b, name, low, high, gap, rib=0.0, ribs=0):
    def shape(az, t, p):
        return rib * (0.5 + 0.5 * math.cos(az * ribs)) if ribs else 0.0
    # As the original dome(): the upper plane goes in with its normal flipped.
    top_point, top_normal = base.head_plane(b, high[0], high[1])
    obj, point, normal = shell(b, name, low[0], low[1], gap, rows=8, azimuths=180,
                               below=(top_point, -top_normal), shape=shape)
    return obj, point, normal


def build_visor(b):
    obj, point, normal = band(b, "Item__visor", (0.94, 0.85), (0.978, 0.89), 0.026)
    solidify(obj, 0.008, offset=0.0, bevel=0.002)
    finish(obj, ["Item_A"], shade=lambda p: 0.8 if angle_gap(azimuth(b, p), math.pi) < 0.6 else 1.0)
    brim, stitch = cap_brim(b, point, normal, 0.03, 0.0, half=1.2, depth=0.16, tilt=0.2, curve=0.05)
    finish(brim, ["Item_B"], shade=stitch)
    return join(obj, brim)


def build_headband(b):
    obj, point, normal = band(b, "Item__headband", (0.93, 0.85), (0.975, 0.893), 0.026, rib=0.0022, ribs=120)
    solidify(obj, 0.011, offset=0.0, bevel=0.003)
    return finish(obj, ["Item_A"], shade=lambda p: 0.85 + 0.15 * (0.5 + 0.5 * math.cos(azimuth(b, p) * 120)))


def build_durag(b):
    """Satin durag: tight over the head, a seam ridge front to back, a wider
    forehead band, and two long tails falling down the back."""
    def shape(az, t, p):
        ridge = 0.004 * max(0.0, 1.0 - abs(p.x) / 0.01)
        return ridge + (0.004 if t < 0.12 else 0.0)
    durag, point, normal = shell(b, "Item__bandana", 0.955, 0.80, 0.011, rows=30, azimuths=180, shape=shape)
    solidify(durag, 0.004, bevel=0.0)
    finish(durag, ["Item_D"], shade=lambda p: SEAM if abs(p.x) < 0.004 and p.z > 0.9 else 1.0)
    tails = []
    knot = rim_point(b, math.pi, point, normal, 0.014) + UP * 0.02
    for sign in (-1.0, 1.0):
        rows = []
        for k in range(14):
            v = k / 13
            spine = knot + Vector((sign * (0.02 + 0.03 * v), 0.05 * math.sin(v * 1.4) + 0.02 * v, -0.36 * v))
            spine = b.push_out(spine, 0.02, center=Vector((0.0, b.skull.y, spine.z)))
            w = 0.03 + 0.012 * v
            rows.append([spine + Vector((-w * 0.5, 0.0, 0.0)), spine + Vector((w * 0.5, 0.0, 0.0))])
        tail = sheet(rows, "Cauda")
        solidify(tail, 0.003, offset=0.0)
        finish(tail, ["Item_D"])
        tails.append(tail)
    return join(durag, *tails)


def build_crown(b):
    """Slim crown: a thin metal band with low points and small stones, a
    velvet cap inside (the hair under it is cut like under a hat)."""
    gap = 0.02
    cap, point, normal = shell(b, "Item__crown_gold", 0.975, 0.875, gap - 0.004)
    solidify(cap, 0.004)
    finish(cap, ["Item_B"])
    ring = [rim_point(b, 2 * math.pi * k / 96, point, normal, gap + 0.004) for k in range(96)]
    pts = []
    for k, p in enumerate(ring):
        spike = max(0.0, math.cos(k / 96 * 2 * math.pi * 8)) ** 6
        pts.append([p, p + normal * (0.022 + 0.03 * spike)])
    grid = [[r[0] for r in pts] + [pts[0][0]], [r[1] for r in pts] + [pts[0][1]]]
    metal = sheet(grid, "Aro")
    solidify(metal, 0.004, offset=0.0, bevel=0.001)
    finish(metal, ["Item_C"])
    stones = []
    for k in range(8):
        p = ring[k * 12] + normal * 0.012
        n = (p - SMOOTH_CENTER).normalized()
        stones.append(finish(tube([p, p + n * 0.006], 0.007, sides=8, name="Pedra"), ["Item_E"], smooth=False))
    return join(cap, metal, *stones)


# ---------------------------------------------------------------- glasses ---
def eyes(b):
    out = {}
    for side in ("L", "R"):
        hit, _n = base.eye_frame(b, side)
        out[side] = hit
    return out


def temple_path(b, start, sign):
    end = b.push_out(Vector((sign * 0.214, b.skull.y - 0.01, 0.855)), 0.006)
    hook = end + Vector((0.0, 0.035, -0.035))
    mid = b.push_out(start.lerp(end, 0.5) + Vector((sign * 0.015, 0, 0.004)), 0.007)
    return [start, mid, end, hook]


def build_glasses_set(b):
    out = []
    e = eyes(b)
    face = FRONT

    # Thin metal round frames: wire rims, keyhole bridge, nose pads, clear-ish lenses.
    parts = []
    centers = {s: e[s] + face * 0.03 + UP * 0.004 for s in e}
    for side in ("L", "R"):
        ring = outline(centers[side], face, 0.07, 0.066, count=44)
        parts.append(finish(tube(ring, 0.0035, sides=8, closed=True, name="Aro"), ["Item_C"]))
        parts.append(finish(disc(outline(centers[side], face, 0.068, 0.064, count=44), "Lente"), ["Item_E"], smooth=False))
        start = centers[side] + Vector((b.side[side] * 0.07, 0, 0.012))
        parts.append(finish(tube(temple_path(b, start, b.side[side]), 0.003, sides=6, name="Haste"), ["Item_C"]))
    l, r = centers["L"] + Vector((0.068, 0, 0.01)), centers["R"] + Vector((-0.068, 0, 0.01))
    arch = [l.lerp(r, t) + UP * (0.012 * math.sin(math.pi * t)) + face * 0.004 for t in [i / 10 for i in range(11)]]
    parts.append(finish(tube(arch, 0.003, sides=6, name="Ponte"), ["Item_C"]))
    obj = join(parts[0], *parts[1:])
    obj.name = "Item__glasses_round"
    out.append(obj)

    # Thick acetate square frames: a solid front with rounded rectangular eyes.
    parts = []
    for side in ("L", "R"):
        c = e[side] + face * 0.032
        outer = outline(c, face, 0.086, 0.064, count=48, squareness=0.85)
        inner = outline(c, face, 0.07, 0.048, count=48, squareness=0.85)
        bm = bmesh.new()
        vo = [bm.verts.new(p) for p in outer]
        vi = [bm.verts.new(p) for p in inner]
        for k in range(len(outer)):
            bm.faces.new((vo[k], vo[(k + 1) % len(vo)], vi[(k + 1) % len(vi)], vi[k]))
        rim = new_object("Moldura", bm)
        solidify(rim, 0.012, offset=0.0, bevel=0.002)
        parts.append(finish(rim, ["Item_A"]))
        parts.append(finish(disc(outline(c, face, 0.071, 0.049, count=48, squareness=0.85), "Lente"), ["Item_E"], smooth=False))
        start = c + Vector((b.side[side] * 0.086, 0.004, 0.018))
        parts.append(finish(tube(temple_path(b, start, b.side[side]), lambda t: 0.0055 - 0.002 * t, sides=6, name="Haste"), ["Item_A"]))
    l, r = e["L"] + face * 0.032 + Vector((0.07, 0, 0.012)), e["R"] + face * 0.032 + Vector((-0.07, 0, 0.012))
    parts.append(finish(tube([l, (l + r) * 0.5 + UP * 0.004, r], 0.006, sides=8, name="Ponte"), ["Item_A"]))
    obj = join(parts[0], *parts[1:])
    obj.name = "Item__glasses_square"
    out.append(obj)

    # Wraparound sport shield: one lens over both eyes curving round to the
    # temples, a straight top edge, a curved bottom with a cut for the nose,
    # a mirror that fades lighter toward the top; a thin top bar and arms.
    z = (e["L"].z + e["R"].z) * 0.5
    half = 0.205
    columns = 41
    rows = []
    for k in range(10):
        v = k / 9.0                       # 0 top edge .. 1 bottom edge
        row = []
        for i in range(columns):
            u = -1.0 + 2.0 * i / (columns - 1)
            x = u * half
            hit, n = b.front_point(x, z)
            if hit is None:
                hit, n = Vector((x, b.skull.y - 0.17, z)), FRONT
            top = z + 0.05 - 0.012 * u * u
            bottom = z - 0.045 + 0.02 * u * u + 0.032 * max(0.0, 1.0 - abs(x) / 0.04) ** 1.5
            depth = 0.034 + 0.01 * (1.0 - u * u)
            p = Vector((hit.x, hit.y, 0.0)) + Vector((n.x, n.y, 0.0)).normalized() * depth
            p.z = top + (bottom - top) * v
            row.append(p)
        rows.append(row)
    shield = sheet(rows, "Viseira")
    solidify(shield, 0.004, offset=0.0, bevel=0.001)
    top_z = z + 0.05
    finish(shield, ["Item_E"], shade=lambda p: 0.75 + 0.6 * max(0.0, min(1.0, (p.z - (top_z - 0.1)) / 0.1)))
    top = tube(rows[0], 0.0045, sides=8, name="Barra")
    finish(top, ["Item_A"])
    arms = []
    for sign, end in ((-1.0, rows[0][0]), (1.0, rows[0][-1])):
        arms.append(finish(tube(temple_path(b, end, sign), lambda t: 0.0055 - 0.0015 * t, sides=6, name="Haste"), ["Item_A"]))
    obj = join(shield, top, *arms)
    obj.name = "Item__glasses_sport"
    out.append(obj)

    # Aviators: teardrop lenses in thin metal rims, a double bridge.
    parts = []
    for side in ("L", "R"):
        c = e[side] + face * 0.03 + Vector((b.side[side] * 0.006, 0, -0.004))
        ring = outline(c, face, 0.074, 0.06, count=48, drop=0.28)
        parts.append(finish(tube(ring, 0.0028, sides=6, closed=True, name="Aro"), ["Item_C"]))
        parts.append(finish(disc(outline(c, face, 0.072, 0.058, count=48, drop=0.28), "Lente"), ["Item_E"], smooth=False))
        start = c + Vector((b.side[side] * 0.074, 0, 0.03))
        parts.append(finish(tube(temple_path(b, start, b.side[side]), 0.0028, sides=6, name="Haste"), ["Item_C"]))
    for dz, curve in ((0.045, 0.002), (0.022, 0.008)):
        l = e["L"] + face * 0.03 + Vector((0.07, 0, dz))
        r = e["R"] + face * 0.03 + Vector((-0.07, 0, dz))
        pts = [l.lerp(r, t) + UP * (curve * math.sin(math.pi * t)) for t in [i / 8 for i in range(9)]]
        parts.append(finish(tube(pts, 0.0026, sides=6, name="Ponte"), ["Item_C"]))
    obj = join(parts[0], *parts[1:])
    obj.name = "Item__glasses_aviator"
    out.append(obj)
    return out


# ------------------------------------------------------------- ears, neck ---
def build_ear_set(b):
    out = []
    lobes = base.ears(b)
    studs = []
    hoops = []
    for side, sign in (("L", -1.0), ("R", 1.0)):
        lobe, _center, _tip = lobes[side]
        at = lobe + Vector((sign * 0.008, -0.004, -0.012))
        n = Vector((sign, -0.25, 0.0)).normalized()
        # Diamond stud: a pointed stone on a metal cup.
        bm = bmesh.new()
        right, up = frame_axes(n)
        ring = [bm.verts.new(at + (right * math.cos(a) + up * math.sin(a)) * 0.017) for a in [i * math.pi / 4 for i in range(8)]]
        tip = bm.verts.new(at + n * 0.018)
        back = bm.verts.new(at - n * 0.005)
        for k in range(8):
            bm.faces.new((ring[k], ring[(k + 1) % 8], tip))
            bm.faces.new((ring[(k + 1) % 8], ring[k], back))
        stone = new_object("Pedra", bm)
        studs.append(finish(stone, ["Item_E"], smooth=False))
        studs.append(finish(tube(outline(at, n, 0.0175, 0.0175, count=16), 0.0024, sides=5, closed=True, name="Garra"), ["Item_C"]))
        # Thin hoop hanging from the lobe.
        centre = at + Vector((0.0, 0.0, -0.026))
        hoops.append(finish(tube(outline(centre, Vector((sign, 0.0, 0.0)), 0.026, 0.026, count=36), 0.0028, sides=8, closed=True, name="Argola"), ["Item_C"]))
    obj = join(studs[0], *studs[1:])
    obj.name = "Item__earrings"
    out.append(obj)
    obj = join(hoops[0], *hoops[1:])
    obj.name = "Item__earrings_hoop"
    out.append(obj)
    return out


def neck_section(b, z):
    """Center (x 0) and half sizes (x, y) of the neck at height z, measured on
    the body (the chibi neck is short: shoulders to jaw)."""
    ring = [v for v in b.verts if abs(v.z - z) < 0.004 and abs(v.x) < 0.09]
    xs = [v.x for v in ring]
    ys = [v.y for v in ring]
    return Vector((0.0, (max(ys) + min(ys)) * 0.5, z)), Vector(((max(xs) - min(xs)) * 0.5, (max(ys) - min(ys)) * 0.5, 0.0))


def build_headphones(b):
    """Over-ear headphones worn around the neck: the cups against the sides of
    the neck just under the jaw, facing out and a little up, the band hugging
    the back of the neck."""
    centre, half = neck_section(b, NECK_HEADPHONES_Z)
    parts = []
    cups = {}
    for sign in (-1.0, 1.0):
        n = Vector((sign, -0.35, 0.6)).normalized()
        c = centre + Vector((sign * (half.x + 0.014), -0.012, 0.0))
        cups[sign] = c + n * 0.008
        bm = bmesh.new()
        ring = [bm.verts.new(p) for p in outline(c, n, 0.035, 0.041, count=32)]
        face = bm.faces.new(ring)
        ret = bmesh.ops.extrude_face_region(bm, geom=[face])
        for v in [g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)]:
            v.co += n * 0.02
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        cup = new_object("Concha", bm)
        base.apply_modifier(cup, "BEVEL", width=0.006, segments=3, affect="EDGES")
        parts.append(finish(cup, ["Item_A"]))
        cushion = tube(outline(c - n * 0.001, n, 0.03, 0.036, count=28), 0.008, sides=10, closed=True, name="Almofada")
        parts.append(finish(cushion, ["Item_B"]))
    arc = []
    for k in range(25):
        a = math.pi * k / 24
        p = centre + Vector((-math.cos(a) * (half.x + 0.018), math.sin(a) * (half.y + 0.022), 0.012 * math.sin(a)))
        arc.append(p)
    arc[0] = cups[-1] + Vector((0.0, 0.012, 0.0))
    arc[-1] = cups[1] + Vector((0.0, 0.012, 0.0))
    parts.append(finish(tube(arc, 0.0065, sides=10, name="Arco"), ["Item_A"]))
    obj = join(parts[0], *parts[1:])
    obj.name = "Item__headphones"
    return obj


# ------------------------------------------------------------------- main ---
def joints():
    arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    return {bone.name: arm.matrix_world @ bone.head_local for bone in arm.data.bones}


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    only = args[2:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    j = joints()
    source = next(o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Corpo"))
    mesh = source.data.copy()
    mesh.transform(source.matrix_world)
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o)
    body = base.link("CorpoMedida", mesh)
    b = base.Body(body, j)
    global SMOOTH
    SMOOTH = SmoothHead(b)
    builders = {
        "cap": lambda: build_cap(b, "Item__cap"),
        "cap_back": lambda: build_cap(b, "Item__cap_back", front_az=math.pi),
        "snapback": lambda: build_cap(b, "Item__snapback", flat=True),
        "beanie": lambda: build_beanie(b),
        "bucket_hat": lambda: build_bucket(b),
        "visor": lambda: build_visor(b),
        "headband": lambda: build_headband(b),
        "bandana": lambda: build_durag(b),
        "crown_gold": lambda: build_crown(b),
        "glasses": lambda: build_glasses_set(b),
        "ears": lambda: build_ear_set(b),
        "headphones": lambda: build_headphones(b),
    }
    made = []
    for name, build in builders.items():
        if only and name not in only:
            continue
        result = build()
        made += result if isinstance(result, list) else [result]
    bpy.data.objects.remove(body)
    for obj in made:
        obj.data.name = obj.name
        bone = BONES.get(obj.name.split("__", 1)[1], "Head")
        obj["bone"] = bone
        print("ITEM", obj.name, len(obj.data.polygons), "faces ->", bone)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE", export_extras=True)
    print("ITENS_EXPORTED", out)


if __name__ == "__main__":
    main()
