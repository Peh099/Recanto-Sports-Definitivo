"""Streetwear clothing and sneakers for the base athlete's shop.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_roupas.py -- \
        game/avatar/atleta_corpo.glb game/avatar/roupas/roupas.glb

Builds on the finished base body (it does not rebuild it), keeping its
skeleton so every piece bends with the body:

- Tops: bomber jacket, varsity jacket, quilted puffer, windbreaker, crewneck
  sweatshirt, oversized tee. Pants and shorts: cargo pants with side
  pockets, tapered joggers, baggy jeans, striped track pants, long mesh
  basketball shorts. Each is the body surface cut by planes (as the
  original garments, tools/blender/itens_atleta.py) and pushed out by a fit
  that varies over the piece (cinched ribbed cuffs and hems, puffer baffles,
  wide straight legs, tapered ankles), with thickness. Weights are copied
  from the body (nearest surface), so they deform with it.
- Sneakers: a retro high-top, a low court shoe and a chunky runner,
  modelled from scratch in tools/blender/tenis.py (sole, upper, padded
  collar, laces, color panels).

No brand marks. Materials for the game's tinting (game/avatar/avatar_look.gd):
Item_A main color, Item_B second (ribbing, sole, panels), Item_C third
(zippers, overlays), Item_D satin (puffer shell, first color). Vertex colors
darken seams, quilting and stitching. tools/importar_roupas.gd turns the
pieces into skinned meshes. Coordinates: Blender, Z up, -Y is the face.
Design: design/atleta-chibi-plano.md.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import itens_atleta as base  # noqa: E402
import build_itens_cabeca as kit  # noqa: E402  (paint, finish, solidify...)

SEAM = 0.6
GARMENT_FACES = 10000
# Pants are denser: their stripes and panels are narrow.
BOTTOM_FACES = 12000
# The measured body (set in main), for the sneakers sized on the foot.
BODY = None
# Track pants stripes: centers out from the thigh's center line and half
# width (m); the mesh shorts' side panel starts this far out.
STRIPES = (0.052, 0.066)
STRIPE_HALF = 0.0055
SHORTS_PANEL = 0.066
# Where a sleeve meets the body (|x|, m): the shoulder seam of set-in sleeves.
SHOULDER_SEAM_X = 0.118


# ------------------------------------------------------------ the body ---
def load_body(src):
    """The body copy to measure and cut (world transform applied, skin
    groups kept), the armature, joints, and the base body's shoes."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    j = {bone.name: arm.matrix_world @ bone.head_local for bone in arm.data.bones}
    for side in ("L", "R"):
        j["_tip." + side] = arm.matrix_world @ arm.data.bones["Hand." + side].tail_local
    kept = {}
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and (o.name.startswith("Corpo") or o.name in ("Item__shoes_high", "Item__shoes_low")):
            copy = o.copy()
            copy.data = o.data.copy()
            bpy.context.scene.collection.objects.link(copy)
            copy.parent = None
            for m in list(copy.modifiers):
                copy.modifiers.remove(m)
            copy.data.transform(o.matrix_world)
            copy.matrix_world = Matrix.Identity(4)
            kept["Corpo" if o.name.startswith("Corpo") else o.name] = copy
    for o in list(bpy.context.scene.objects):
        if o != arm and o not in kept.values():
            bpy.data.objects.remove(o)
    body = kept["Corpo"]
    body.name = "CorpoMedida"
    return base.Body(body, j), arm, kept


def copy_weights(target, body):
    """Skin weights from the nearest point of the body surface (as the
    original garments, tools/blender/rig_atleta_corpo.py)."""
    target.vertex_groups.clear()
    for group in body.vertex_groups:
        target.vertex_groups.new(name=group.name)
    kit.base.select_only(target)
    mod = target.modifiers.new("Pesos", "DATA_TRANSFER")
    mod.object = body
    mod.use_vert_data = True
    mod.data_types_verts = {"VGROUP_WEIGHTS"}
    mod.vert_mapping = "POLYINTERP_NEAREST"
    bpy.ops.object.datalayout_transfer(modifier=mod.name)
    bpy.ops.object.modifier_apply(modifier=mod.name)


# ----------------------------------------------------------- garments ---
def cut_body(b, name, keep, cuts, faces=GARMENT_FACES):
    """The body surface kept by keep(p) and the (point, normal, region) cuts,
    as base.garment() but without pushing it out. Returns (obj, trim):
    trim(p) is the distance to the nearest cut (0 at a hem or cuff)."""
    def inside(p, margin=0.0):
        return all((p - pt).dot(n) >= margin for pt, n, r in cuts if r is None or r(p))

    mesh = b.obj.data.copy()
    obj = base.link("Item__" + name, mesh)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not (keep(f.calc_center_median()) and inside(f.calc_center_median(), -base.CUT_MARGIN))], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    if mesh.shape_keys:
        obj.shape_key_clear()
    # Reduced before the cuts, not after: decimating a cut edge collapses it
    # into teeth (a jacket's hem, a cuff), and what is under shows between them.
    base.decimate(obj, faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    for point, normal, region in cuts:
        touched = [f for f in bm.faces if region is None or any(region(v.co) for v in f.verts)]
        geom = list({e for f in touched for e in f.edges}) + touched + list({v for f in touched for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=point, plane_no=normal)
        doomed = [f for f in bm.faces if (region is None or region(f.calc_center_median())) and (f.calc_center_median() - point).dot(normal) < 0.0]
        bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(mesh)
    bm.free()

    def trim(p):
        ds = [(p - pt).dot(n) for pt, n, r in cuts if r is None or r(p)]
        return max(0.0, min(ds)) if ds else 0.0
    return obj, trim


def inflate(obj, gap_of, rounds=4):
    """Pushes each vertex out along a smoothed normal by gap_of(point)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0006, edges=bm.edges[:])
    bm.normal_update()
    normals = {v: v.normal.copy() for v in bm.verts}
    for _ in range(rounds):
        normals = {v: (normals[v] + sum((normals[e.other_vert(v)] for e in v.link_edges), Vector())).normalized() for v in bm.verts}
    origin = {v: v.co.copy() for v in bm.verts}
    for v in bm.verts:
        v.co += normals[v] * gap_of(origin[v])
    bm.to_mesh(obj.data)
    bm.free()


def top_cuts(b, sleeve, hem_drop=0.005, collar=0.035, neckline=True):
    """A top's cuts: hem below the hips, collar (collar above the Head bone,
    the base of the neck), a crew neckline at the front, sleeves of length
    sleeve along the arm."""
    j = b.j
    cuts = [((0, 0, j["Hips"].z - hem_drop), (0, 0, 1), None),
            ((0, 0, j["Head"].z + collar), (0, 0, -1), None)]
    if neckline:
        cuts.append((Vector(j["Head"]) - Vector((0, 0, 0.004)), Vector((0, -0.3, -1)), lambda p: abs(p.x) < 0.075 and p.z > j["Chest"].z))
    for side in ("L", "R"):
        a, axis, _tip = b.arm(side)
        cuts.append((a + axis * sleeve, -axis, lambda p, s=side: b.near_arm(p, s)))
    return [(Vector(c[0]), Vector(c[1]).normalized(), c[2]) for c in cuts]


def arm_length(b, side):
    return base.arm_length(b, side)


SLEEVE_SHORT_OF_WRIST = 0.018


def top(b, name, sleeve_share=1.0, hem_drop=0.005, collar=0.035, neckline=True):
    j = b.j
    not_hands = lambda p: abs(p.x) < 0.2 or any(b.along_arm(p, s) < arm_length(b, s) - 0.005 for s in ("L", "R") if b.near_arm(p, s))
    torso = lambda p: p.z > j["Hips"].z - 0.09 and p.z < j["Head"].z + 0.08
    # Long sleeves end a little before the wrist: reaching it, the cuff runs
    # over the thumb's root and breaks up around it.
    sleeve = (arm_length(b, "L") - SLEEVE_SHORT_OF_WRIST) * sleeve_share
    return cut_body(b, name, lambda p: torso(p) and not_hands(p), top_cuts(b, sleeve, hem_drop, collar, neckline))


def on_arm(b, p):
    return b.near_arm(p, "L") or b.near_arm(p, "R")


# Width (m) of the ramp painted across a panel edge (see panels()).
RAMP = 0.006


def ramp(d):
    """Panel weight from a signed distance d (m, > 0 inside the panel): a
    smooth ramp across the edge, 0.5 exactly on it (the game's shader splits
    there, game/avatar/spatial_item_panels.gdshader)."""
    return max(0.0, min(1.0, 0.5 + d / RAMP))


# Panel edges: how many times the faces an edge crosses are subdivided
# first (rounder circles, straighter lines), and the bisection steps that
# find where along a mesh edge the panel changes.
EDGE_REFINE = 1
EDGE_STEPS = 10


def panel_class(second, third, shade):
    """The panel a point belongs to: (second, third, seam), the colors read
    as a step (the game's shader splits the ramps at their middle) and the
    shading as a stitched line only where it is exactly SEAM (line()):
    continuous shading (ribs, quilting) is not cut, it stays smooth."""
    def classify(p):
        return (bool(second and second(p) > 0.5), bool(third and third(p) > 0.5),
                bool(shade and abs(shade(p) - SEAM) < 1e-6))
    return classify


def cut_panel_edges(obj, classify, refine=EDGE_REFINE):
    """Cuts the mesh along every panel edge: each mesh edge whose ends lie in
    different panels is split where the panel changes (found by bisection),
    and the split points of a face are joined. Faces the edges cross are
    subdivided first ([param refine] times), so a stripe is a straight line of edges
    and a circle a fine polygon instead of a zigzag across big triangles."""
    mw = obj.matrix_world
    inv = mw.inverted()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for _ in range(refine):
        crossing = [e for e in bm.edges if classify(mw @ e.verts[0].co) != classify(mw @ e.verts[1].co)]
        faces = {f for e in crossing for f in e.link_faces}
        edges = list({e for f in faces for e in f.edges})
        if edges:
            bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1, use_grid_fill=True)
    made = set()
    for e in [e for e in bm.edges if classify(mw @ e.verts[0].co) != classify(mw @ e.verts[1].co)]:
        a, b = e.verts
        pa, pb = mw @ a.co, mw @ b.co
        ca = classify(pa)
        lo, hi = 0.0, 1.0
        for _ in range(EDGE_STEPS):
            mid = (lo + hi) * 0.5
            if classify(pa.lerp(pb, mid)) == ca:
                lo = mid
            else:
                hi = mid
        fac = (lo + hi) * 0.5
        _edge, vert = bmesh.utils.edge_split(e, a, fac)
        vert.co = inv @ pa.lerp(pb, fac)
        made.add(vert)
    for f in list({f for v in made for f in v.link_faces}):
        if not f.is_valid:
            continue
        ends = [v for v in f.verts if v in made]
        if len(ends) >= 2:
            try:
                bmesh.ops.connect_verts(bm, verts=ends, check_degenerate=True)
            except Exception:
                pass
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(obj.data)
    bm.free()


# Open edges (hems, cuffs, collars, waistbands): after the cut the garment is
# pushed out along its normals by varying amounts, and the edge's vertices
# went each their own way, in teeth. They are evened out along the edge
# (and the row inside it), then finished with a rounded lip.
EDGE_SMOOTH_ROUNDS = 8
# A lip shorter than this (m) is a stray hole, not an edge to finish.
LIP_MIN_LENGTH = 0.03
LIP_SIDES = 8


def boundary_loops(obj):
    """The mesh's open edges as closed lists of vertex indices."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    left = {v for v in bm.verts if v.is_boundary}
    loops = []
    while left:
        start = left.pop()
        loop = [start.index]
        prev, cur = None, start
        while True:
            nxt = [e.other_vert(cur) for e in cur.link_edges if e.is_boundary and e.other_vert(cur) is not prev]
            nxt = [v for v in nxt if v in left or v is start]
            if not nxt or nxt[0] is start:
                break
            prev, cur = cur, nxt[0]
            left.discard(cur)
            loop.append(cur.index)
        if len(loop) > 2:
            loops.append(loop)
    bm.free()
    return loops


def smooth_edges(obj, rounds=EDGE_SMOOTH_ROUNDS):
    """Evens out every open edge: each edge vertex moves toward the middle
    of its two edge neighbours, and the vertices next to the edge follow
    half as much, so the edge is a smooth line and the cloth eases into it."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    edge = [v for v in bm.verts if v.is_boundary]
    inner = {n for v in edge for e in v.link_edges for n in [e.other_vert(v)] if not n.is_boundary}
    for _ in range(rounds):
        moved = {}
        for v in edge:
            near = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(near) == 2:
                moved[v] = v.co.lerp((near[0].co + near[1].co) * 0.5, 0.5)
        for v in inner:
            ring = [e.other_vert(v).co for e in v.link_edges]
            if ring:
                moved[v] = v.co.lerp(sum(ring, Vector()) / len(ring), 0.25)
        for v, co in moved.items():
            v.co = co
    bm.to_mesh(obj.data)
    bm.free()


def lip(points, radius, color):
    """A rounded lip swept along a closed edge (points), colored (r, g, b)."""
    n = len(points)
    bm = bmesh.new()
    rings = []
    for k, p in enumerate(points):
        t = (points[(k + 1) % n] - points[k - 1])
        if t.length < 1e-9:
            t = Vector((1, 0, 0))
        t.normalize()
        side = t.cross(Vector((0, 0, 1)))
        if side.length < 1e-3:
            side = t.cross(Vector((1, 0, 0)))
        side.normalize()
        up = side.cross(t).normalized()
        rings.append([bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * radius)
                      for a in (2 * math.pi * j / LIP_SIDES for j in range(LIP_SIDES))])
    for k in range(n):
        a, b = rings[k], rings[(k + 1) % n]
        for j in range(LIP_SIDES):
            bm.faces.new((a[j], a[(j + 1) % LIP_SIDES], b[(j + 1) % LIP_SIDES], b[j]))
    mesh = bpy.data.meshes.new("Barra")
    bm.to_mesh(mesh)
    bm.free()
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for c in layer.data:
        c.color = (*color, 1.0)
    return base.link("Barra", mesh)


def edge_points(obj, loop, spacing):
    """A closed edge's points, smoothed by corner cutting and evenly spaced."""
    mw = obj.matrix_world
    pts = [mw @ obj.data.vertices[i].co for i in loop]
    for _ in range(2):
        pts = [q for a, b in zip(pts, pts[1:] + pts[:1]) for q in (a.lerp(b, 0.25), a.lerp(b, 0.75))]
    total = sum((b - a).length for a, b in zip(pts, pts[1:] + pts[:1]))
    if total < LIP_MIN_LENGTH:
        return []
    count = max(12, int(total / spacing))
    step = total / count
    out, acc, pos = [], 0.0, 0.0
    for a, b in zip(pts, pts[1:] + pts[:1]):
        length = (b - a).length
        while pos <= acc + length and len(out) < count:
            out.append(a.lerp(b, (pos - acc) / max(length, 1e-9)))
            pos += step
        acc += length
    return out


def panels(obj, second=None, third=None, shade=None, thickness=0.004, refine=EDGE_REFINE):
    """Panel edges cut into the mesh, thickness, then colors per face
    corner: R = second color, G = third color, B = shading (1 plain), each
    face whole in its panel, so every edge is a straight line of mesh edges.
    One material, Item_P. Open edges are evened out first and, with a
    thickness, finished with a rounded lip in their panel's color."""
    classify = panel_class(second, third, shade)
    smooth_edges(obj)
    radius = thickness * 0.8 + 0.0008
    edges = [edge_points(obj, loop, radius * 1.4) for loop in boundary_loops(obj)] if thickness > 0.0 else []
    cut_panel_edges(obj, classify, refine)
    if thickness > 0.0:
        kit.solidify(obj, thickness, offset=-1.0)
    base.materials_for(obj, ["Item_P"])
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    mesh = obj.data
    while mesh.color_attributes:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    mw = obj.matrix_world
    for poly in mesh.polygons:
        r, g, seam = classify(mw @ poly.center)
        for loop in poly.loop_indices:
            # A stitched line is the face's; other shading follows each corner.
            if seam:
                b = SEAM
            else:
                b = shade(mw @ mesh.vertices[mesh.loops[loop].vertex_index].co) if shade else 1.0
                b = 1.0 if abs(b - SEAM) < 1e-6 else b
            layer.data[loop].color = (float(r), float(g), b, 1.0)
    mesh.color_attributes.active_color = layer
    # Garments weighted already (the sport sets copy weights before this)
    # give each lip vertex the weights of the nearest vertex: a vertex with
    # none makes the glTF export add a "neutral_bone" the game's skeleton
    # lacks, and then no piece of that file is put on the athlete.
    weighted = bool(obj.vertex_groups)
    if weighted and edges:
        from mathutils.kdtree import KDTree
        tree = KDTree(len(mesh.vertices))
        for v in mesh.vertices:
            tree.insert(v.co, v.index)
        tree.balance()
        weights_of = {v.index: [(g.group, g.weight) for g in v.groups] for v in mesh.vertices}
    for points in edges:
        if not points:
            continue
        r, g, _seam = classify(points[0])
        piece = lip(points, radius, (float(r), float(g), 1.0))
        piece.data.materials.append(bpy.data.materials["Item_P"])
        first = len(mesh.vertices)
        base.merge_into(obj, piece)
        if weighted:
            for v in list(mesh.vertices)[first:]:
                _co, near, _d = tree.find(v.co)
                for group, weight in weights_of[near]:
                    obj.vertex_groups[group].add([v.index], weight, "REPLACE")
    if edges:
        mesh.color_attributes.active_color = mesh.color_attributes["Col"]
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    return obj


# Stitched lines narrower than this (half width, m) are left out: they fell
# between the mesh's faces and showed as broken dashes, like scratches.
LINE_MIN = 0.004


def line(d, width):
    """Shading of a stitched line at signed distance d (0 on it)."""
    if width < LINE_MIN:
        return 1.0
    return SEAM if abs(d) < width else 1.0


# How far past a ribbed band (m) the garment eases out to its full room.
RIB_EASE = 0.025


def rib_gap(d, width, band_gap, room):
    """Room over the skin at distance d from the hem or cuff: the ribbed band
    of the given width hugs (band_gap), then the cloth eases out to its room.
    A step there followed the mesh's vertices and tore the hem into teeth."""
    t = max(0.0, min(1.0, (d - width) / RIB_EASE))
    return band_gap + (room - band_gap) * t * t * (3.0 - 2.0 * t)


def rib_shade(p, trim, width):
    """Fine ribs on a band near a hem or cuff."""
    return 0.82 + 0.18 * (0.5 + 0.5 * math.cos((p.x + p.y + p.z) * 900)) if trim(p) < width else 1.0


def zip_weight(b, p):
    """Center-front zipper: a thin metal line down the front."""
    front = p.y < b.j["Chest"].y - 0.02 and p.z < b.j["Head"].z + 0.03
    return ramp(0.004 - abs(p.x)) if front else 0.0


# Crewneck: the hem this far (m) above the crotch (below it the body is two
# legs, and the hem made them two short tubes); the torso kept this far
# above the Head bone before the neck is cut; the crew neck (crew_neck()).
CREW_HEM_ABOVE_CROTCH = 0.03
# Room (m) of the sweatshirt over the skin at its hem: outside the pants'
# waistband (the widest pants stand 0.03 off the skin there).
CREW_HEM_ROOM = 0.032
CREW_KEEP_ABOVE = 0.075
# The neck hole: an upturned elliptic bowl around the neck (half widths
# across and front to back, m; how fast it widens upward, m), cut where it
# meets the body. Its floor (above the Head bone, m) is higher at the back
# than at the front: the back closes up the neck, the front dips into a crew.
CREW_NECK_HALF = (0.03, 0.036)
CREW_NECK_WIDEN = 0.009
CREW_NECK_BACK = 0.034
CREW_NECK_FRONT = 0.014
# Above this (over the Head bone, m) everything is the head: removed.
CREW_HEAD_FROM = 0.05


def crotch_z(b):
    """Height (m) of the crotch: the lowest body point on the middle line
    above the knees (below it the body is two legs)."""
    mid = [v.co.z for v in b.obj.data.vertices if abs(v.co.x) < 0.006 and b.j["Shin.L"].z < v.co.z < b.j["Hips"].z + 0.1]
    return min(mid) if mid else b.j["Hips"].z


def crew_neck(b):
    """removed(p): True inside the crew neck's hole (around the neck, above
    the neckline) or on the head."""
    head = b.j["Head"].z
    ring = [v.co for v in b.obj.data.vertices if abs(v.co.z - (head + 0.045)) < 0.004 and abs(v.co.x) < 0.05]
    cy = (min(p.y for p in ring) + max(p.y for p in ring)) * 0.5 if ring else b.j["Head"].y
    ax, ay = CREW_NECK_HALF

    def floor(y):
        t = max(0.0, min(1.0, (y - (cy - 0.04)) / 0.06))
        t = t * t * (3.0 - 2.0 * t)
        return head + CREW_NECK_FRONT + (CREW_NECK_BACK - CREW_NECK_FRONT) * t

    def removed(p):
        if p.z > head + CREW_HEAD_FROM:
            return True
        q = (p.x / ax) ** 2 + ((p.y - cy) / ay) ** 2 - 1.0
        return q < (p.z - floor(p.y)) / CREW_NECK_WIDEN
    return removed


def cut_where(obj, removed, steps=12):
    """Cuts the mesh where removed(p) changes (each crossing edge split at
    the change, found by bisection; the split points of a face joined) and
    deletes the removed side: a clean edge along any curved boundary."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    made = set()
    for e in [e for e in bm.edges if removed(e.verts[0].co) != removed(e.verts[1].co)]:
        a, c = e.verts
        pa, pc = a.co.copy(), c.co.copy()
        ra = removed(pa)
        lo, hi = 0.0, 1.0
        for _ in range(steps):
            mid = (lo + hi) * 0.5
            if removed(pa.lerp(pc, mid)) == ra:
                lo = mid
            else:
                hi = mid
        _e, v = bmesh.utils.edge_split(e, a, (lo + hi) * 0.5)
        v.co = pa.lerp(pc, (lo + hi) * 0.5)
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
    doomed = [f for f in bm.faces if removed(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.to_mesh(obj.data)
    bm.free()


def with_rim(obj, trim, region):
    """trim(p) extended with the distance to the open edges in region (a cut
    that is not a plane, as the crew neck), so the ribbed band follows it."""
    from mathutils.kdtree import KDTree
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    rim = [v.co.copy() for v in bm.verts if v.is_boundary and region(v.co)]
    bm.free()
    if not rim:
        return trim
    tree = KDTree(len(rim))
    for i, co in enumerate(rim):
        tree.insert(co, i)
    tree.balance()
    return lambda p: min(trim(p), tree.find(p)[2])


def build_tops(b):
    j = b.j
    out = []
    RIB = 0.024

    # Bomber: boxy, ribbed collar, cuffs and hem (second color), metal zipper.
    obj, trim = top(b, "top_bomber", hem_drop=0.012, collar=0.045, neckline=False)
    inflate(obj, lambda p: rib_gap(trim(p), RIB, 0.012, 0.026 if on_arm(b, p) else 0.03))
    out.append(panels(obj, lambda p: ramp(RIB - trim(p)), lambda p: zip_weight(b, p), lambda p: rib_shade(p, trim, RIB)))

    # Varsity: body first color, sleeves and ribbing second.
    obj, trim = top(b, "top_varsity", hem_drop=0.012, collar=0.045, neckline=False)
    inflate(obj, lambda p: rib_gap(trim(p), RIB, 0.012, 0.026))
    sleeve = lambda p: max(ramp(RIB - trim(p)), ramp(abs(p.x) - SHOULDER_SEAM_X))
    # (No stripe in the rib: the gathered hem waves, and a thin stripe on it
    # read as a broken zigzag.)
    out.append(panels(obj, sleeve, lambda p: zip_weight(b, p), lambda p: rib_shade(p, trim, RIB)))

    # Puffer: thick, quilted in horizontal baffles, high collar, satin shell.
    obj, trim = top(b, "top_puffer", hem_drop=0.015, collar=0.065, neckline=False)
    hips = j["Hips"].z

    def baffle(p):
        if on_arm(b, p):
            return b.along_arm(p, "L" if p.x < 0 else "R") * math.pi / 0.06
        return (p.z - hips) * math.pi / 0.065
    inflate(obj, lambda p: rib_gap(trim(p), 0.015, 0.02, 0.036 + 0.016 * abs(math.sin(baffle(p)))))
    # No stitched line between the baffles: the shape already shows them,
    # and the line broke into teeth where the baffles meet the cuffs.
    out.append(panels(obj, None, lambda p: zip_weight(b, p), None, thickness=0.005))

    # Windbreaker: light, color-blocked chest band all round, zipper.
    obj, trim = top(b, "top_windbreaker", hem_drop=0.01, collar=0.05, neckline=False)
    inflate(obj, lambda p: rib_gap(trim(p), 0.015, 0.014, 0.022))
    low, high = j["Chest"].z - 0.005, j["Chest"].z + 0.05
    band = lambda p: ramp(min(p.z - low, high - p.z, SHOULDER_SEAM_X - abs(p.x)))
    out.append(panels(obj, band, lambda p: zip_weight(b, p), lambda p: min(line(p.z - low, 0.002), line(p.z - high, 0.002))))

    # Crewneck sweatshirt: ribbed neck, cuffs and hem in the second color.
    # A round crew neck around the base of the neck (the back closed up to
    # it, the front dipping a little lower), not a flat cut across the
    # shoulders; the hem just above the crotch, so the body is one tube.
    obj, trim = top(b, "top_crewneck", hem_drop=j["Hips"].z - (crotch_z(b) + CREW_HEM_ABOVE_CROTCH),
                    collar=CREW_KEEP_ABOVE, neckline=False)
    removed = crew_neck(b)
    cut_where(obj, removed)
    trim = with_rim(obj, trim, lambda p: p.z > j["Chest"].z and abs(p.x) < 0.1 and not on_arm(b, p))
    waist = j["Hips"].z + 0.055

    def crew_room(p):
        if on_arm(b, p) or p.z > j["Chest"].z:
            return rib_gap(trim(p), RIB, 0.012, 0.022)
        # Over the pants' waistband (room up to 0.03 m): the hem and the
        # body above it stand off enough to stay outside it.
        t = max(0.0, min(1.0, (waist + 0.05 - p.z) / 0.05))
        return 0.022 + (CREW_HEM_ROOM - 0.022) * t * t * (3.0 - 2.0 * t)
    inflate(obj, crew_room)
    out.append(panels(obj, lambda p: ramp(RIB - trim(p)), None, lambda p: rib_shade(p, trim, RIB)))

    # Oversized tee: wide half sleeves to the elbow, a little longer, ribbed collar.
    # The same round crew neck as the sweatshirt (the back closed up to the
    # neck) and its hem just above the crotch, standing off over the pants.
    obj, trim = top(b, "top_oversized", sleeve_share=0.55, hem_drop=j["Hips"].z - (crotch_z(b) + CREW_HEM_ABOVE_CROTCH),
                    collar=CREW_KEEP_ABOVE, neckline=False)
    cut_where(obj, crew_neck(b))

    def tee_room(p):
        if on_arm(b, p):
            return 0.024
        t = max(0.0, min(1.0, (waist + 0.05 - p.z) / 0.05))
        return 0.022 + (CREW_HEM_ROOM - 0.022) * t * t * (3.0 - 2.0 * t)
    inflate(obj, tee_room)
    # The neck's edge measured where the cloth now is (the collar band is
    # narrower than the room the tee stands off the skin).
    trim = with_rim(obj, trim, lambda p: p.z > j["Chest"].z and abs(p.x) < 0.12 and not on_arm(b, p))
    collar = lambda p: ramp(0.012 - trim(p)) if p.z > j["Chest"].z + 0.01 and not on_arm(b, p) else 0.0
    out.append(panels(obj, collar, None, lambda p: line(trim(p) - 0.006, 0.0015)))
    return out


def legs_of(b):
    j = b.j
    return lambda p: p.z < j["Hips"].z + 0.1 and abs(p.x) < 0.2


def bottom(b, name, hem_z):
    j = b.j
    waist = j["Hips"].z + 0.055
    cuts = [(Vector((0, 0, waist)), Vector((0, 0, -1)), None), (Vector((0, 0, hem_z)), Vector((0, 0, 1)), None)]
    return cut_body(b, name, legs_of(b), cuts, faces=BOTTOM_FACES)


def leg_side(b, p):
    """How far toward the outside of its leg p is (-1 inside .. 1 outside)."""
    centre = b.j["Thigh.L" if p.x < 0 else "Thigh.R"].x
    return max(-1.0, min(1.0, (abs(p.x) - abs(centre)) / 0.06))


def leg_out(b, p):
    """How far out from its thigh's center line p is, sideways (m)."""
    return abs(p.x) - abs(b.j["Thigh.L" if p.x < 0 else "Thigh.R"].x)


def build_bottoms(b):
    j = b.j
    out = []
    knee = j["Shin.L"].z
    hips = j["Hips"].z

    def drop(p, low, high):
        """low at the hips .. high at the floor."""
        return max(0.0, min(1.0, (hips - p.z) / max(hips - 0.05, 0.01))) * (high - low) + low

    # Cargo: wide straight legs, a flapped pocket on each thigh's outside.
    obj, trim = bottom(b, "pants_cargo", 0.075)
    top_p, bottom_p = hips - 0.05, knee + 0.03
    pocket = lambda p: leg_side(b, p) > 0.45 and bottom_p < p.z < top_p
    inflate(obj, lambda p: drop(p, 0.02, 0.04) + (0.012 if pocket(p) else 0.0))

    def cargo_shade(p):
        if leg_side(b, p) > 0.4 and bottom_p - 0.004 < p.z < top_p + 0.004:
            return min(line(p.z - top_p, 0.003), line(p.z - bottom_p, 0.003), line(p.z - (top_p - 0.022), 0.002))
        return line(abs(leg_side(b, p)) - 1.0, 0.04)
    out.append(panels(obj, None, None, cargo_shade))

    # Joggers: tapered, ribbed cuffs at the ankles and a ribbed waist.
    obj, trim = bottom(b, "pants_jogger", 0.085)
    inflate(obj, lambda p: rib_gap(trim(p), 0.03, 0.01, drop(p, 0.022, 0.012)))
    out.append(panels(obj, lambda p: ramp(0.03 - trim(p)), None, lambda p: rib_shade(p, trim, 0.03)))

    # Baggy jeans: wide, stitched side seams, a turned-up hem in a lighter wash.
    obj, trim = bottom(b, "pants_jeans", 0.075)
    inflate(obj, lambda p: drop(p, 0.022, 0.034))
    hem = lambda p: ramp(0.03 - trim(p)) if p.z < 0.2 else 0.0
    out.append(panels(obj, hem, None, lambda p: min(line(abs(leg_side(b, p)) - 1.0, 0.035), line(trim(p) - 0.03, 0.002))))

    # Track pants: two stripes down the outside of each leg.
    obj, trim = bottom(b, "pants_track", 0.085)
    inflate(obj, lambda p: drop(p, 0.02, 0.016))
    stripes = lambda p: max(ramp(STRIPE_HALF - abs(leg_out(b, p) - c)) for c in STRIPES)
    out.append(panels(obj, lambda p: stripes(p) if p.z < hips + 0.03 else 0.0))

    # Long mesh basketball shorts: past the knee, wide, a side panel.
    obj, trim = bottom(b, "shorts_mesh", knee - 0.035)
    inflate(obj, lambda p: drop(p, 0.026, 0.04))
    side = lambda p: max(ramp(leg_out(b, p) - SHORTS_PANEL), ramp(0.016 - trim(p)) if p.z < hips else 0.0)
    out.append(panels(obj, side, None, lambda p: 0.86 + 0.14 * (0.5 + 0.5 * math.cos(p.x * 1400) * math.cos(p.z * 1400))))
    return out


# ------------------------------------------------------------- shoes ---
# Sneakers are modelled from scratch (tools/blender/tenis.py): clean closed
# parts instead of the base body's sculpted shoes, whose overlapping shells
# broke into hundreds of loose shards.
def build_shoes(_kept=None):
    import tenis
    return [tenis.retro(), tenis.court(), tenis.runner()]


# ---------------------------------------------------------------- main ---
def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    only = args[2:]
    b, arm, kept = load_body(src)
    body = b.obj
    made = []
    if not only or "tops" in only:
        made += build_tops(b)
    if not only or "bottoms" in only:
        made += build_bottoms(b)
    for obj in made:
        copy_weights(obj, body)
    global BODY
    BODY = b
    shoes = build_shoes(kept) if not only or "shoes" in only else []
    for obj in made + shoes:
        obj.data.name = obj.name
        obj.parent = arm
        obj.matrix_parent_inverse = arm.matrix_world.inverted()
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
        print("ROUPA", obj.name, len(obj.data.polygons), "faces", len(obj.vertex_groups), "grupos")
    for o in list(bpy.context.scene.objects):
        if o not in made + shoes and o != arm:
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    try:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE", export_skins=True)
    except TypeError:
        # Blender before 4.2 names the vertex color option export_colors.
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_colors=True, export_skins=True)
    print("ROUPAS_EXPORTED", out)


if __name__ == "__main__":
    main()
