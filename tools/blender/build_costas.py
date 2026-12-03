"""Back items of the base athlete's shop: backpack, sling bag and wings.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_costas.py -- \
        game/avatar/atleta_corpo.glb game/avatar/itens/itens_costas.glb

Builds on the finished base body (it does not rebuild it), in crisp
geometry instead of metaballs:

- backpack: a structured rounded pack, a front pocket, zippers with pulls,
  a grab handle, a contrasting bottom and padded straps that follow the
  shoulders and chest;
- sling bag (part "duffel"): a bean-shaped pouch across the upper back with
  a zipper along its top, its strap crossing the chest to the other hip,
  with a buckle;
- feather wings: primaries, secondaries and two rows of coverts, every
  feather a curved blade with a shaft;
- bat wings: arm and finger bones with a scalloped membrane between them
  and a claw at the wrist.

All follow the Chest bone. Material Item_P (game/avatar/spatial_item_panels.
gdshader): per-vertex R = second color, G = third color (metal), B =
shading. tools/importar_itens_cabeca.gd turns them into skinned meshes.
Coordinates: Blender, Z up, -Y is the face (+Y the back), meters.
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
import build_itens_cabeca as kit  # noqa: E402

UP = Vector((0.0, 0.0, 1.0))
BACK = Vector((0.0, 1.0, 0.0))
SEAM = 0.6
# Torso heights (m): where packs sit on the back.
PACK_CENTER_Z = 0.49
PACK_SIZE = Vector((0.2, 0.09, 0.22))       # width, depth, height
STRAP_WIDTH = 0.03
STRAP_GAP = 0.012
# Backpack straps: how far out from the middle (m) and how low they reach
# on the chest (m).
STRAP_X = 0.07
STRAP_FRONT_LOW = 0.42


# --------------------------------------------------------------- helpers ---
def role(obj, second=0.0, third=0.0, shade=None):
    """Per-vertex colors for spatial_item_panels: R second, G third, B shade
    (a constant role per piece, shade(p) for seams)."""
    base.materials_for(obj, ["Item_P"])
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    mesh = obj.data
    while mesh.color_attributes:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in mesh.vertices:
        p = obj.matrix_world @ v.co
        r = second(p) if callable(second) else second
        g = third(p) if callable(third) else third
        layer.data[v.index].color = (r, g, shade(p) if shade else 1.0, 1.0)
    mesh.color_attributes.active_color = layer
    return obj


def rounded_box(name, centre, size, radius, segments=4):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size.x, v.co.y * size.y, v.co.z * size.z)) + centre
    obj = kit.new_object(name, bm)
    base.apply_modifier(obj, "BEVEL", width=radius, segments=segments, affect="EDGES")
    base.apply_modifier(obj, "SUBSURF", levels=1)
    return obj


def back_y(b, x, z):
    hit, _n = b.back_point(x, z)
    return hit.y if hit is not None else b.j["Chest"].y + 0.09


def around_torso(b, z_of, gap, count=64):
    """A closed path round the torso at heights z_of(angle), on the skin
    plus gap. Angle 0 is the front."""
    pts = []
    axis_y = b.j["Chest"].y
    for k in range(count):
        a = 2.0 * math.pi * k / count
        d = Vector((math.sin(a), -math.cos(a), 0.0))
        z = z_of(a)
        origin = Vector((0.0, axis_y, z))
        pts.append(skin_out(b, origin, d, gap))
    return pts


def skin_out(b, origin, d, gap, reach=0.3):
    """The torso's skin from inside: a ray from origin (inside the body)
    along d, so the arms outside never catch it; pushed out by gap. A hit
    farther than reach (the head above a shoulder) counts as reach."""
    d = d.normalized()
    hit, _n = b.cast(origin, d)
    if hit is None or (hit - origin).length > reach:
        return origin + d * (reach + gap)
    return hit + d * gap


def shoulder_outline(b, x, back_low, front_low, gap, bins=48):
    """Points over the torso in the side section at x: by angle round a
    center inside the chest, the farthest skin point in each angle bin
    (vertices near x only, below the jaw), from the back at back_low over the
    shoulder to the front at front_low; smoothed and pushed out by gap."""
    j = b.j
    centre = Vector((x, j["Chest"].y, j["Chest"].z))
    jaw = j["Head"].z + 0.012
    slab = [v for v in b.verts if abs(v.x - x) < 0.008 and v.z < jaw and v.z > j["Hips"].z]
    radius = {}
    for v in slab:
        d = Vector((0.0, v.y - centre.y, v.z - centre.z))
        a = math.atan2(d.y, d.z)                      # 0 up, + back, - front
        k = int((a + math.pi) / (2.0 * math.pi) * bins) % bins
        radius[k] = max(radius.get(k, 0.0), d.length)
    pts = []
    for k in range(bins):
        if k not in radius:
            continue
        a = -math.pi + (k + 0.5) * 2.0 * math.pi / bins
        d = Vector((0.0, math.sin(a), math.cos(a)))
        p = centre + d * (radius[k] + gap)
        if (a > 0 and p.z >= back_low) or (a <= 0 and p.z >= front_low):
            pts.append((a, p))
    pts.sort(key=lambda e: -e[0])                     # back -> over -> front
    path = [p for _a, p in pts]
    # Smooth the path (skin bumps), keeping the ends.
    for _ in range(3):
        path = [path[0]] + [(path[i - 1] + path[i] * 2.0 + path[i + 1]) / 4.0 for i in range(1, len(path) - 1)] + [path[-1]]
    return path


def ribbon(points, width, thickness, normal_of, closed=False, name="Tira"):
    """A flat strap along points, lying on the surface (normal_of(p))."""
    bm = bmesh.new()
    rows = []
    count = len(points)
    for i, p in enumerate(points):
        a = points[(i - 1) % count] if (closed or i > 0) else p
        c = points[(i + 1) % count] if (closed or i < count - 1) else p
        t = (c - a).normalized()
        across = t.cross(normal_of(p)).normalized() * (width * 0.5)
        rows.append((bm.verts.new(p - across), bm.verts.new(p + across)))
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if closed else [])
    for (a0, a1), (b0, b1) in pairs:
        bm.faces.new((a0, a1, b1, b0))
    obj = kit.new_object(name, bm)
    kit.solidify(obj, thickness, offset=0.0)
    base.apply_modifier(obj, "BEVEL", width=thickness * 0.4, segments=2, affect="EDGES")
    return obj


def torso_normal(b):
    def normal(p):
        d = Vector((p.x, p.y - b.j["Chest"].y, 0.0))
        return d.normalized() if d.length > 1e-6 else BACK
    return normal


# -------------------------------------------------------------- backpack ---
def build_backpack(b, strap_gap=STRAP_GAP):
    j = b.j
    z = PACK_CENTER_Z
    y0 = back_y(b, 0.0, z)
    centre = Vector((0.0, y0 + PACK_SIZE.y * 0.5 + 0.012, z))
    body = rounded_box("Mochila", centre, PACK_SIZE, 0.03)
    bottom = centre.z - PACK_SIZE.z * 0.5
    role(body, second=lambda p: base_ramp(bottom + 0.035 - p.z),
         shade=lambda p: SEAM if abs(p.z - (bottom + 0.035)) < 0.0015 else 1.0)
    parts = [body]
    # Front pocket, lower half of the outer face.
    pocket_c = Vector((0.0, centre.y + PACK_SIZE.y * 0.5 + 0.008, z - 0.04))
    pocket = rounded_box("Bolso", pocket_c, Vector((0.15, 0.03, 0.1)), 0.012)
    role(pocket, second=1.0, shade=lambda p: SEAM if p.z > pocket_c.z + 0.042 else 1.0)
    parts.append(pocket)
    # Zippers: round the main compartment's top and along the pocket's top, with pulls.
    top_z = centre.z + PACK_SIZE.z * 0.5
    zip_main = [Vector((x, centre.y + PACK_SIZE.y * 0.5 - 0.004, top_z - 0.018 - 0.05 * (abs(x) / 0.1) ** 3)) for x in [-0.095 + 0.19 * k / 16 for k in range(17)]]
    parts.append(role(kit.tube(zip_main, 0.0025, sides=6, name="Ziper"), third=1.0))
    zip_pocket = [Vector((x, pocket_c.y + 0.015, pocket_c.z + 0.04)) for x in [-0.065 + 0.13 * k / 10 for k in range(11)]]
    parts.append(role(kit.tube(zip_pocket, 0.0022, sides=6, name="Ziper"), third=1.0))
    for at in (zip_main[11], zip_pocket[7]):
        parts.append(role(kit.tube([at, at + Vector((0.0, 0.004, -0.02))], 0.0035, sides=6, name="Puxador"), third=1.0))
    # Grab handle on top.
    handle = [Vector((0.03 * math.cos(a), y0 + 0.02, top_z + 0.004 + 0.018 * math.sin(a))) for a in [math.pi * k / 10 for k in range(11)]]
    parts.append(role(kit.tube(handle, 0.005, sides=8, name="Alca"), second=1.0))
    # Shoulder straps: the torso's outline in the side section at the
    # strap's x (measured on the skin, neck and jaw left out), from the
    # pack's top up the back, over the shoulder and down the chest.
    normal = torso_normal(b)
    for sign in (-1.0, 1.0):
        pts = shoulder_outline(b, sign * STRAP_X, top_z - 0.02, STRAP_FRONT_LOW, strap_gap)
        strap = ribbon(pts, STRAP_WIDTH, 0.008, normal, name="Alca")
        parts.append(role(strap, second=1.0, shade=lambda p: 0.85 if (int(p.z * 400) % 2 == 0) else 1.0))
    obj = kit.join(parts[0], *parts[1:])
    obj.name = "Item__backpack"
    return obj


def base_ramp(d, soft=0.004):
    return max(0.0, min(1.0, 0.5 + d / soft))


# --------------------------------------------------------------- sling bag ---
def build_sling(b):
    j = b.j
    parts = []
    # Pouch: a bean along a diagonal on the upper back.
    start = Vector((-0.085, 0.0, 0.57))
    end = Vector((0.09, 0.0, 0.44))
    sections = 24
    rings = []
    bm = bmesh.new()
    for i in range(sections + 1):
        t = i / sections
        p = start.lerp(end, t)
        p.y = back_y(b, p.x, p.z) + 0.036
        taper = math.sin(math.pi * (0.06 + 0.88 * t)) ** 0.55
        axis = (end - start).normalized()
        across = axis.cross(BACK).normalized()
        ring = []
        for k in range(24):
            a = 2.0 * math.pi * k / 24
            ring.append(bm.verts.new(p + across * math.cos(a) * 0.052 * taper + BACK * math.sin(a) * 0.034 * taper))
        rings.append(ring)
    for r1, r2 in zip(rings, rings[1:]):
        for k in range(24):
            bm.faces.new((r1[k], r1[(k + 1) % 24], r2[(k + 1) % 24], r2[k]))
    for ring in (rings[0], rings[-1]):
        bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    pouch = kit.new_object("Bolsa", bm)
    base.apply_modifier(pouch, "SUBSURF", levels=1)
    role(pouch, second=lambda p: base_ramp(-0.012 - (p - start).dot((end - start).cross(BACK).normalized())))
    parts.append(pouch)
    # Zipper along the top of the pouch.
    axis = (end - start).normalized()
    across = axis.cross(BACK).normalized()
    zip_pts = []
    for i in range(1, sections):
        t = i / sections
        p = start.lerp(end, t)
        p.y = back_y(b, p.x, p.z) + 0.036
        taper = math.sin(math.pi * (0.06 + 0.88 * t)) ** 0.55
        zip_pts.append(p + across * 0.045 * taper + BACK * 0.018 * taper)
    parts.append(role(kit.tube(zip_pts, 0.0025, sides=6, name="Ziper"), third=1.0))
    parts.append(role(kit.tube([zip_pts[6], zip_pts[6] + Vector((0.0, 0.006, -0.02))], 0.0035, sides=6, name="Puxador"), third=1.0))
    # Strap: round the torso, high over the left shoulder, low at the right hip.
    hips, shoulder = j["Hips"].z + 0.02, j["Head"].z - 0.035
    strap_pts = around_torso(b, lambda a: (hips + shoulder) * 0.5 + (shoulder - hips) * 0.5 * math.cos(a + math.pi * 0.25), STRAP_GAP)
    strap = ribbon(strap_pts, 0.026, 0.006, torso_normal(b), closed=True, name="Tira")
    parts.append(role(strap, second=1.0))
    buckle_at = strap_pts[len(strap_pts) // 8]
    buckle = rounded_box("Fivela", buckle_at + (buckle_at - Vector((0.0, j["Chest"].y, buckle_at.z))).normalized() * 0.006,
                         Vector((0.034, 0.012, 0.024)), 0.004, segments=2)
    parts.append(role(buckle, third=1.0))
    obj = kit.join(parts[0], *parts[1:])
    obj.name = "Item__duffel"
    return obj


# ------------------------------------------------------------------ wings ---
def wing_frame(b, sign):
    """Shoulder, elbow, wrist and tip of one wing (raised, spread back and out)."""
    z = b.j["Chest"].z + 0.03
    y = back_y(b, sign * 0.05, z) + 0.02
    shoulder = Vector((sign * 0.05, y, z))
    elbow = Vector((sign * 0.2, y + 0.05, z + 0.12))
    wrist = Vector((sign * 0.37, y + 0.09, z + 0.1))
    tip = Vector((sign * 0.55, y + 0.12, z - 0.06))
    return shoulder, elbow, wrist, tip


def feather(root, direction, length, width, side, curl=0.12, name="Pena"):
    """A curved blade with a shaft: rows across a spine bending back."""
    bm = bmesh.new()
    rows = []
    steps = 8
    direction = direction.normalized()
    back = BACK
    across = direction.cross(back).normalized()
    for k in range(steps + 1):
        t = k / steps
        spine = root + direction * (length * t) + back * (curl * length * t * t)
        w = width * (math.sin(math.pi * min(1.0, t * 1.05)) ** 0.55 if t < 0.95 else 0.35 * (1.0 - t) / 0.05)
        rows.append([bm.verts.new(spine + across * (w * u) + back * (0.004 * (1.0 - abs(u)))) for u in (-1.0, -0.4, 0.0, 0.4, 1.0)])
    for r1, r2 in zip(rows, rows[1:]):
        for i in range(4):
            bm.faces.new((r1[i], r1[i + 1], r2[i + 1], r2[i]))
    obj = kit.new_object(name, bm)
    kit.solidify(obj, 0.0025, offset=0.0)
    return obj


def build_feather_wings(b):
    parts = []
    for sign in (-1.0, 1.0):
        shoulder, elbow, wrist, tip = wing_frame(b, sign)
        down = Vector((sign * 0.25, 0.15, -1.0))
        # Primaries fan from the wrist to the tip, longest outside.
        for k in range(9):
            t = k / 8
            root = wrist.lerp(tip, t * 0.55)
            direction = down.lerp(Vector((sign * 1.0, 0.2, -0.35)), t)
            f = feather(root, direction, 0.2 + 0.12 * t, 0.034, sign)
            parts.append(role(f, shade=lambda p, t=t: 0.9 - 0.12 * t))
        # Secondaries along the forearm.
        for k in range(9):
            t = k / 8
            root = elbow.lerp(wrist, t)
            f = feather(root, down + Vector((sign * 0.1 * t, 0, 0)), 0.17 + 0.03 * t, 0.034, sign)
            parts.append(role(f, shade=lambda p: 0.95))
        # Two rows of coverts over the leading edge, shorter and lighter.
        for row, (length, drop) in enumerate(((0.11, 0.0), (0.075, 0.035))):
            for k in range(14):
                t = k / 13
                along = shoulder.lerp(elbow, t * 2) if t < 0.5 else elbow.lerp(wrist, (t - 0.5) * 2)
                root = along + Vector((0, 0.01 + 0.006 * row, -drop))
                parts.append(role(feather(root, down, length, 0.026, sign, curl=0.05), shade=lambda p, r=row: 1.0 + 0.0 * r))
        # The wing's arm: a soft bone under the coverts.
        parts.append(role(kit.tube([shoulder, elbow, wrist], 0.012, sides=10, name="Braco"), shade=lambda p: 0.95))
    obj = kit.join(parts[0], *parts[1:])
    obj.name = "Item__wings_feather"
    return obj


def build_bat_wings(b):
    parts = []
    for sign in (-1.0, 1.0):
        shoulder, elbow, wrist, tip = wing_frame(b, sign)
        fingers = [wrist + Vector((sign * dx, 0.03 + 0.01 * k, dz)) for k, (dx, dz) in
                   enumerate(((0.24, 0.08), (0.26, -0.08), (0.18, -0.2), (0.06, -0.27)))]
        # Membrane: from the body down the side, out to each finger tip,
        # scalloped between them (the edge dips toward the wrist).
        anchors = [shoulder + Vector((0, 0, -0.16))] + list(reversed(fingers))
        bm = bmesh.new()
        centre = bm.verts.new(wrist)
        edge = []
        for a, c in zip(anchors, anchors[1:]):
            for k in range(8):
                t = k / 8
                p = a.lerp(c, t)
                dip = math.sin(math.pi * t) * 0.22
                edge.append(p.lerp(wrist, dip))
        edge.append(anchors[-1])
        verts = [bm.verts.new(p) for p in edge]
        inner = [bm.verts.new(shoulder.lerp(elbow, k / 6)) for k in range(7)]
        for v1, v2 in zip(verts, verts[1:]):
            bm.faces.new((centre, v1, v2))
        ring = [verts[0]] + inner
        for v1, v2 in zip(ring, ring[1:]):
            bm.faces.new((centre, v1, v2))
        membrane = kit.new_object("Membrana", bm)
        kit.solidify(membrane, 0.003, offset=0.0)
        parts.append(role(membrane, shade=lambda p: 0.9 + 0.1 * math.sin(p.x * 60.0)))
        for f in fingers:
            parts.append(role(kit.tube([wrist, wrist.lerp(f, 0.5) + Vector((0, 0.01, 0.01)), f], lambda t: 0.007 * (1.0 - 0.6 * t), sides=8, name="Dedo"), second=1.0))
        parts.append(role(kit.tube([shoulder, elbow, wrist], lambda t: 0.012 - 0.003 * t, sides=10, name="Braco"), second=1.0))
        claw_dir = Vector((sign * 0.3, 0.1, 1.0)).normalized()
        parts.append(role(kit.tube([wrist, wrist + claw_dir * 0.035], lambda t: 0.007 * (1.0 - t) + 0.0005, sides=6, name="Garra"), second=1.0))
    obj = kit.join(parts[0], *parts[1:])
    obj.name = "Item__wings_bat"
    return obj


# ------------------------------------------------------------------- main ---
def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    j = {bone.name: arm.matrix_world @ bone.head_local for bone in arm.data.bones}
    for side in ("L", "R"):
        j["_tip." + side] = arm.matrix_world @ arm.data.bones["Hand." + side].tail_local
    source = next(o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Corpo"))
    mesh = source.data.copy()
    mesh.transform(source.matrix_world)
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o)
    body = base.link("CorpoMedida", mesh)
    b = base.Body(body, j)
    made = [build_backpack(b), build_sling(b), build_feather_wings(b), build_bat_wings(b)]
    bpy.data.objects.remove(body)
    for obj in made:
        obj.data.name = obj.name
        print("COSTAS", obj.name, len(obj.data.polygons), "faces")
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE")
    print("COSTAS_EXPORTED", out)


if __name__ == "__main__":
    main()
