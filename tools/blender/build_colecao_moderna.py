"""Modernized legacy accessories/hoodie + brand-new modern streetwear/tech items.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/build_colecao_moderna.py -- \
        game/avatar/atleta_corpo.glb game/avatar/modernos/modernos.glb

Then import (Godot):
    godot4 --headless --path . --import
    godot4 --headless --path . -s tools/importar_roupas.gd -- \
        res://game/avatar/modernos/modernos.glb res://game/avatar/modernos res://game/avatar/modernos/modernos.json

Modernized legacy parts (replacing dated base-body meshes):
  top_hoodie, chain, whistle, wristbands, gloves, sleeve_arm, leg_sleeve,
  kneepads, skateboard, racket_back

Brand-new modern parts:
  top_colete_tech, top_jaqueta_track, shorts_tech, glasses_cyber, backpack_tech
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_costas as C  # noqa: E402
import build_futebol as F  # noqa: E402
import build_itens_cabeca as K  # noqa: E402
import build_roupas as R  # noqa: E402
import itens_atleta as base  # noqa: E402
from rig_atleta_corpo import bind, rigid_weights  # noqa: E402
import tenis  # noqa: E402

UP = Vector((0.0, 0.0, 1.0))
FRONT = Vector((0.0, -1.0, 0.0))


def _mat_transform(obj, mat):
    obj.data.transform(mat)
    return obj


def _sphere_part(name, center, radii, u=16, v=10):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)
    for vert in bm.verts:
        vert.co = Vector((center.x + vert.co.x * radii.x,
                          center.y + vert.co.y * radii.y,
                          center.z + vert.co.z * radii.z))
    return K.new_object(name, bm)


def _cyl_part(name, p0, p1, r0, r1=None, segs=14):
    if r1 is None:
        r1 = r0
    axis = p1 - p0
    length = axis.length
    if length < 1e-5:
        length = 0.001
        axis = UP
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs,
                          radius1=r0, radius2=r1, depth=length)
    rot = UP.rotation_difference(axis.normalized()).to_matrix().to_4x4()
    mid = (p0 + p1) * 0.5
    for vert in bm.verts:
        vert.co = mid + (rot @ vert.co)
    return K.new_object(name, bm)


# --------------------------------------------------------------- 1. HOODIE ---
def build_hoodie(b, body):
    j = b.j
    RIB = 0.025
    hem_drop = j["Hips"].z - (R.crotch_z(b) + R.CREW_HEM_ABOVE_CROTCH)
    obj, trim = R.top(b, "top_hoodie", hem_drop=hem_drop, collar=R.CREW_KEEP_ABOVE, neckline=False)
    R.cut_where(obj, R.crew_neck(b))
    trim = R.with_rim(obj, trim, lambda p: p.z > j["Chest"].z and abs(p.x) < 0.11 and not R.on_arm(b, p))
    waist = j["Hips"].z + 0.055

    def room(p):
        if R.on_arm(b, p):
            return R.rib_gap(trim(p), RIB, 0.014, 0.028)
        if p.z > j["Chest"].z:
            return R.rib_gap(trim(p), RIB, 0.015, 0.026)
        t = max(0.0, min(1.0, (waist + 0.05 - p.z) / 0.05))
        return 0.026 + (R.CREW_HEM_ROOM + 0.004 - 0.026) * t * t * (3.0 - 2.0 * t)

    R.inflate(obj, room)
    chest_z = j["Chest"].z

    def pocket_mask(p):
        if p.y > -0.04 or R.on_arm(b, p):
            return 0.0
        # Classic trapezoidal kangaroo pocket on lower front belly.
        z0 = waist - 0.045
        z1 = waist + 0.055
        if p.z < z0 - 0.01 or p.z > z1 + 0.01:
            return 0.0
        t = max(0.0, min(1.0, (p.z - z0) / (z1 - z0)))
        half_w = 0.095 - 0.030 * t
        return R.ramp(min(half_w - abs(p.x), p.z - z0, z1 - p.z))

    def second(p):
        return max(R.ramp(RIB - trim(p)), pocket_mask(p) * 0.85)

    def shade(p):
        s = R.rib_shade(p, trim, RIB)
        if pocket_mask(p) > 0.15 and pocket_mask(p) < 0.85:
            s = min(s, 0.65)
        return s

    hoodie = R.panels(obj, second, None, shade, thickness=0.0045)
    R.copy_weights(hoodie, body)

    # Sculpted resting hood folded behind the neck/shoulders + twin drawstrings.
    neck_z = j["Chest"].z + 0.070
    back_at = C.back_y(b, 0.0, neck_z - 0.03)
    hood_parts = []
    # Main folded hood cowl sitting behind upper back.
    cowl_pts = []
    for k in range(19):
        a = -math.pi * 0.48 + math.pi * 0.96 * k / 18.0
        x = math.sin(a) * 0.092
        y = back_at + 0.028 + 0.042 * math.cos(a)
        z = neck_z + 0.010 - 0.058 * (math.cos(a) ** 1.4)
        cowl_pts.append(Vector((x, y, z)))
    cowl = C.role(tenis._obj("Capuz", tenis.tube(cowl_pts, 0.036, sides=14, flat=0.72)), second=0.15,
                  shade=lambda p: 0.88 if p.z < neck_z - 0.02 else 1.0)
    hood_parts.append(cowl)
    # Soft collar roll around the neck front/sides.
    collar_pts = []
    for k in range(25):
        a = math.tau * k / 24.0
        x = math.sin(a) * 0.076
        y = math.cos(a) * 0.072 - 0.015
        z = neck_z + 0.005 + 0.014 * math.cos(a)
        collar_pts.append(Vector((x, y, z)))
    collar = C.role(tenis._obj("GolaCapuz", tenis.tube(collar_pts, 0.014, closed=True, sides=10)), second=1.0)
    hood_parts.append(collar)
    # Twin front drawstrings with metal aglet tips (third color).
    front_y = b.front_point(0.0, neck_z - 0.03)[0]
    fy = (front_y.y if front_y is not None else -0.095) - 0.032
    for s in (-1.0, 1.0):
        pts = [
            Vector((s * 0.026, fy + 0.014, neck_z - 0.012)),
            Vector((s * 0.030, fy - 0.004, neck_z - 0.055)),
            Vector((s * 0.028, fy - 0.006, neck_z - 0.105)),
        ]
        cord = C.role(K.tube(pts, 0.0038, sides=8, name="Cordao"), third=1.0)
        tip = C.role(_cyl_part("Ponteira", pts[-1], pts[-1] - UP * 0.016, 0.0048, 0.0042, 8), third=1.0, shade=lambda _p: 0.85)
        hood_parts.extend([cord, tip])

    hood_joined = K.join(hood_parts[0], *hood_parts[1:])
    # Match R.panels' CORNER FLOAT_COLOR "Col" attribute so K.join doesn't create a duplicate.
    hm = hood_joined.data
    old_col = hm.color_attributes.get("Col")
    if old_col is not None and old_col.domain != "CORNER":
        pt_colors = [tuple(old_col.data[i].color) for i in range(len(hm.vertices))]
        hm.color_attributes.remove(old_col)
        new_col = hm.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for poly in hm.polygons:
            for li in poly.loop_indices:
                new_col.data[li].color = pt_colors[hm.loops[li].vertex_index]
        hm.color_attributes.active_color = new_col
    rigid_weights(hood_joined, lambda _p: "Chest")
    out = K.join(hoodie, hood_joined)
    out.name = "Item__top_hoodie"
    return out


# --------------------------------------------------------------- 2. CHAIN ---
def _neck_drape_path(b, n, front_drop, rx=0.066, ry_back=0.062, clearance=0.014):
    """Anatomical necklace/lanyard path hugging the neck base without flaring onto the shoulders."""
    neck_z = b.j["Chest"].z + 0.072
    cy = b.j["Chest"].y - 0.008
    pts = []
    for i in range(n):
        a = math.tau * i / n
        # a = 0 -> back (+Y), a = pi -> front (-Y).
        front_w = max(0.0, -math.cos(a)) ** 1.45
        z = neck_z + 0.004 - front_drop * front_w
        # Taper x inward slightly as it hangs down the front chest into a V/U drape.
        x = math.sin(a) * rx * (1.0 - 0.28 * front_w)
        if math.cos(a) <= 0.15:
            hit, _n = b.front_point(x, z)
            if hit is not None:
                y = hit.y - clearance - 0.006 * front_w
            else:
                y = cy - ry_back - clearance
        else:
            hit, _n = b.back_point(x, z)
            if hit is not None:
                y = min(hit.y + clearance, cy + ry_back + clearance)
            else:
                y = cy + ry_back + clearance
        pts.append(Vector((x, y, z)))
    return pts


def build_chain(b):
    pts = _neck_drape_path(b, n=36, front_drop=0.095, rx=0.068, ry_back=0.062, clearance=0.015)
    parts = []
    # Main chunky Cuban chain tube + interlocking flat link rings along the path.
    base_link = C.role(tenis._obj("CorrenteBase", tenis.tube(pts, 0.0062, closed=True, sides=10, flat=1.45)),
                       third=1.0, shade=lambda p: 0.86 + 0.14 * math.sin(p.x * 220.0 + p.z * 220.0))
    parts.append(base_link)
    for i in range(0, len(pts), 2):
        p0, p1 = pts[i], pts[(i + 1) % len(pts)]
        mid = (p0 + p1) * 0.5
        ring = _sphere_part("Elo", mid, Vector((0.0076, 0.0076, 0.0048)), 10, 6)
        C.role(ring, third=1.0, shade=lambda _p: 0.95)
        parts.append(ring)
    # Faceted octagonal medallion hanging at the front lowest point.
    lowest = min(pts, key=lambda v: v.z)
    bail = C.role(_cyl_part("Argola", lowest, lowest - UP * 0.014, 0.0042, 0.0042, 8), third=1.0)
    med_c = lowest + Vector((0.0, -0.004, -0.025))
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8, radius1=0.022, radius2=0.019, depth=0.007)
    rot = Matrix.Rotation(math.pi * 0.5, 4, 'X')
    for v in bm.verts:
        v.co = med_c + (rot @ v.co)
    med = K.new_object("Medalha", bm)
    base.apply_modifier(med, "BEVEL", width=0.0018, segments=2, affect="EDGES")
    C.role(med, second=lambda p: R.ramp(0.011 - math.hypot(p.x - med_c.x, p.z - med_c.z)),
           third=lambda p: R.ramp(math.hypot(p.x - med_c.x, p.z - med_c.z) - 0.010))
    parts.extend([bail, med])
    obj = K.join(parts[0], *parts[1:])
    obj.name = "Item__chain"
    rigid_weights(obj, lambda _p: "Chest")
    return obj


# ------------------------------------------------------------- 3. WHISTLE ---
def build_whistle(b):
    pts = _neck_drape_path(b, n=40, front_drop=0.118, rx=0.064, ry_back=0.060, clearance=0.014)
    parts = []
    lanyard = C.role(tenis._obj("CordaoApito", tenis.tube(pts, 0.0040, closed=True, sides=8, flat=2.0)), second=1.0)
    parts.append(lanyard)
    low = min(pts, key=lambda v: v.z)
    clip = C.role(_cyl_part("Clipe", low, low - UP * 0.016, 0.0048, 0.0036, 8), third=1.0)
    # Sculpted chrome coach whistle: cylindrical pea chamber + angled mouthpiece.
    wc = low + Vector((0.0, -0.006, -0.027))
    chamber = C.role(_cyl_part("Camara", wc - Vector((0.011, 0, 0)), wc + Vector((0.011, 0, 0)), 0.014, 0.014, 16), third=1.0)
    mouth = C.role(C.rounded_box("Bocal", wc + Vector((0.015, -0.002, 0.007)), Vector((0.022, 0.013, 0.010)), 0.0025, 2), third=1.0)
    slot = C.role(C.rounded_box("Abertura", wc + Vector((0.005, -0.008, 0.011)), Vector((0.008, 0.006, 0.005)), 0.001, 1), second=1.0)
    parts.extend([clip, chamber, mouth, slot])
    obj = K.join(parts[0], *parts[1:])
    obj.name = "Item__whistle"
    rigid_weights(obj, lambda _p: "Chest")
    return obj


# ---------------------------------------------------------- 4. WRISTBANDS ---
def build_wristbands(b, body):
    j = b.j
    arms = {}
    for s in ("L", "R"):
        wrist = j["Hand." + s]
        fore = j["Forearm." + s]
        axis = (wrist - fore).normalized()
        center = wrist - axis * 0.036
        arms[s] = (center, axis)

    def keep(p):
        center, axis = arms[F.side_of(p)]
        along = (p - center).dot(axis)
        radial = (p - center) - axis * along
        return abs(along) < 0.042 and radial.length < 0.085

    cuts = []
    for s, (center, axis) in arms.items():
        reg = (lambda side: lambda p: F.side_of(p) == side)(s)
        cuts.append((center - axis * 0.026, axis, reg))
        cuts.append((center + axis * 0.026, -axis, reg))
    obj, trim = R.cut_body(b, "wristbands", keep, cuts, faces=1600)
    # Razor-sharp central stripe boundary planes.
    for s, (center, axis) in arms.items():
        reg = (lambda side: lambda p: F.side_of(p) == side)(s)
        F.split_at(obj, center - axis * 0.007, axis, reg)
        F.split_at(obj, center + axis * 0.007, axis, reg)
    R.inflate(obj, lambda p: 0.0075 + 0.0016 * math.cos(trim(p) * 140.0))
    R.copy_weights(obj, body)

    def stripe(p):
        center, axis = arms[F.side_of(p)]
        return 1.0 if abs((p - center).dot(axis)) < 0.007 else 0.0

    return R.panels(obj, stripe, None, lambda p: 0.88 + 0.12 * math.sin(trim(p) * 260.0), thickness=0.003)


# -------------------------------------------------------------- 5. GLOVES ---
def build_gloves(b, body):
    j = b.j
    hands = {}
    for s in ("L", "R"):
        wrist = j["Hand." + s]
        axis = (j["_tip." + s] - wrist).normalized()
        hands[s] = (wrist, axis)

    def keep(p):
        wrist, axis = hands[F.side_of(p)]
        along = (p - wrist).dot(axis)
        return -0.045 < along < 0.078 and (p - wrist).length < 0.16

    cuts = []
    for s, (wrist, axis) in hands.items():
        reg = (lambda side: lambda p: F.side_of(p) == side)(s)
        cuts.append((wrist - axis * 0.024, axis, reg))
        # Fingerless cut across the proximal phalanges so fingertips stay bare.
        cuts.append((wrist + axis * 0.056, -axis, reg))
    obj, trim = R.cut_body(b, "gloves", keep, cuts, faces=4200)
    for s, (wrist, axis) in hands.items():
        reg = (lambda side: lambda p: F.side_of(p) == side)(s)
        F.split_at(obj, wrist + axis * 0.002, axis, reg)
        F.split_at(obj, wrist - axis * 0.007, axis, reg)
        F.split_at(obj, wrist - axis * 0.016, axis, reg)

    def is_cuff(p):
        wrist, axis = hands[F.side_of(p)]
        return (p - wrist).dot(axis) < 0.002

    def is_knuckle(p):
        wrist, axis = hands[F.side_of(p)]
        along = (p - wrist).dot(axis)
        return 0.030 < along < 0.048 and p.z > wrist.z - 0.004

    R.inflate(obj, lambda p: 0.0045 + (0.0038 if is_cuff(p) else (0.0032 if is_knuckle(p) else 0.0)))
    R.copy_weights(obj, body)

    def second(p):
        wrist, axis = hands[F.side_of(p)]
        return 1.0 if ((p - wrist).dot(axis) < 0.002 or is_knuckle(p)) else 0.0

    def third(p):
        wrist, axis = hands[F.side_of(p)]
        along = (p - wrist).dot(axis)
        return 1.0 if -0.016 < along < -0.007 else 0.0

    return R.panels(obj, second, third, lambda p: R.line(trim(p) - 0.003, 0.002), thickness=0.0025)


# ---------------------------------------------------------- 6. SLEEVE ARM ---
def _dist_to_segment(p, a, b_pt):
    ab = b_pt - a
    denom = ab.dot(ab)
    if denom < 1e-8:
        return (p - a).length
    t = max(0.0, min(1.0, (p - a).dot(ab) / denom))
    return (p - (a + ab * t)).length


def build_sleeve_arm(b, body):
    j = b.j
    sh, el, wr = j["UpperArm.R"], j["Forearm.R"], j["Hand.R"]
    u_ax = (el - sh).normalized()
    f_ax = (wr - el).normalized()
    top_pt = sh + u_ax * 0.055
    bot_pt = wr - f_ax * 0.018

    def keep(p):
        # Strictly stick to the right arm tube so zero chest/torso vertices survive.
        if p.x < sh.x + 0.028:
            return False
        d = min(_dist_to_segment(p, sh, el), _dist_to_segment(p, el, wr))
        if d > 0.062:
            return False
        if (p - top_pt).dot(u_ax) < -0.02:
            return False
        if (p - bot_pt).dot(f_ax) > 0.02:
            return False
        return True

    cuts = [
        (top_pt, u_ax, lambda p: p.x > sh.x + 0.01),
        (bot_pt, -f_ax, lambda p: p.x > sh.x + 0.01),
    ]
    obj, trim = R.cut_body(b, "sleeve_arm", keep, cuts, faces=2800)
    # Razor-sharp elbow accent stripe planes.
    F.split_at(obj, el - f_ax * 0.012, f_ax, lambda _p: True)
    F.split_at(obj, el + f_ax * 0.002, f_ax, lambda _p: True)
    R.inflate(obj, lambda p: 0.0055 + (0.0020 if trim(p) < 0.014 else 0.0))
    R.copy_weights(obj, body)

    def band(p):
        return R.ramp(0.014 - trim(p))

    def stripe(p):
        along = (p - el).dot(f_ax)
        return 1.0 if (-0.012 < along < 0.002 and band(p) < 0.5) else 0.0

    return R.panels(obj, band, stripe, lambda p: R.line(trim(p) - 0.014, 0.002), thickness=0.0025)


# ---------------------------------------------------------- 7. LEG SLEEVE ---
def build_leg_sleeve(b, body):
    j = b.j
    hip, knee, ankle = j["Thigh.L"], j["Shin.L"], j["Foot.L"]
    z_top = hip.z - 0.045
    z_bot = ankle.z + 0.032

    def keep(p):
        return p.x < -0.015 and z_bot - 0.02 < p.z < z_top + 0.02

    cuts = [
        (Vector((0.0, 0.0, z_top)), -UP, lambda p: p.x < 0.0),
        (Vector((0.0, 0.0, z_bot)), UP, lambda p: p.x < 0.0),
    ]
    obj, trim = R.cut_body(b, "leg_sleeve", keep, cuts, faces=3200)
    # Razor-sharp knee accent stripe & trim planes.
    F.split_at(obj, Vector((0.0, 0.0, knee.z - 0.008)), UP, lambda _p: True)
    F.split_at(obj, Vector((0.0, 0.0, knee.z + 0.008)), UP, lambda _p: True)
    F.split_at(obj, Vector((0.0, 0.0, z_top - 0.015)), UP, lambda _p: True)
    F.split_at(obj, Vector((0.0, 0.0, z_bot + 0.015)), UP, lambda _p: True)
    R.inflate(obj, lambda p: 0.006 + (0.0022 if abs(p.z - knee.z) < 0.026 else 0.0))
    R.copy_weights(obj, body)

    def band(p):
        return 1.0 if (p.z > z_top - 0.015 or p.z < z_bot + 0.015) else 0.0

    def stripe(p):
        return 1.0 if abs(p.z - knee.z) < 0.008 else 0.0

    return R.panels(obj, band, stripe, lambda p: R.line(trim(p) - 0.015, 0.002), thickness=0.0025)


# ------------------------------------------------------------ 8. KNEEPADS ---
def build_kneepads(b, body):
    j = b.j
    knees = {"L": j["Shin.L"], "R": j["Shin.R"]}
    half_h = 0.048

    def keep(p):
        k = knees[F.side_of(p)]
        return abs(p.z - k.z) < half_h + 0.02 and abs(p.x - k.x) < 0.09

    cuts = []
    for s, k in knees.items():
        reg = (lambda side: lambda p: F.side_of(p) == side)(s)
        cuts.append((Vector((0.0, 0.0, k.z - half_h)), UP, reg))
        cuts.append((Vector((0.0, 0.0, k.z + half_h)), -UP, reg))
    obj, trim = R.cut_body(b, "kneepads", keep, cuts, faces=1800)
    # Razor-sharp border & central front stripe planes.
    for s, k in knees.items():
        reg = (lambda side: lambda p: F.side_of(p) == side)(s)
        F.split_at(obj, Vector((0.0, 0.0, k.z + half_h - 0.009)), UP, reg)
        F.split_at(obj, Vector((0.0, 0.0, k.z - half_h + 0.009)), UP, reg)
        F.split_at(obj, Vector((0.0, 0.0, k.z + 0.006)), UP, reg)
        F.split_at(obj, Vector((0.0, 0.0, k.z - 0.006)), UP, reg)

    def pad_front(p):
        k = knees[F.side_of(p)]
        front = max(0.0, (k.y - p.y) / 0.055)
        vert = max(0.0, 1.0 - abs(p.z - k.z) / 0.036)
        return min(1.0, front) * vert

    R.inflate(obj, lambda p: 0.0085 + 0.014 * (pad_front(p) ** 1.3))
    R.copy_weights(obj, body)

    def border(p):
        k = knees[F.side_of(p)]
        return 1.0 if abs(p.z - k.z) > half_h - 0.009 else 0.0

    def accent(p):
        k = knees[F.side_of(p)]
        return 1.0 if (abs(p.z - k.z) < 0.006 and p.y < k.y) else 0.0

    return R.panels(obj, border, accent, lambda p: 0.80 if abs(abs(p.z - knees[F.side_of(p)].z) - 0.022) < 0.0025 and p.y < knees[F.side_of(p)].y else 1.0, thickness=0.0035)


# ---------------------------------------------------------- 9. SKATEBOARD ---
def build_skateboard(b):
    z = C.PACK_CENTER_Z + 0.01
    y0 = C.back_y(b, 0.0, z) + 0.042
    center = Vector((0.0, y0, z))
    # Slung diagonally across the back (-32 deg around Y).
    tilt = Matrix.Translation(center) @ Matrix.Rotation(math.radians(-32.0), 4, 'Y')

    # Concave street deck with kicked nose & tail in local board coords (X=width, Y=depth, Z=length).
    bm = bmesh.new()
    nx, nz = 12, 28
    L, W = 0.56, 0.145
    grid = []
    for iz in range(nz + 1):
        vz = -1.0 + 2.0 * iz / nz  # -1 tail .. +1 nose
        half_w = W * 0.5 * (1.0 if abs(vz) < 0.68 else math.sqrt(max(0.02, 1.0 - ((abs(vz) - 0.68) / 0.32) ** 2)))
        kick = 0.028 * max(0.0, (abs(vz) - 0.62) / 0.38) ** 1.8
        row = []
        for ix in range(nx + 1):
            ux = -1.0 + 2.0 * ix / nx
            concave = 0.007 * (ux * ux)
            p = Vector((ux * half_w, -kick - concave, vz * L * 0.5))
            row.append(bm.verts.new(p))
        grid.append(row)
    for iz in range(nz):
        for ix in range(nx):
            bm.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
    deck = K.new_object("Shape", bm)
    K.solidify(deck, 0.012, offset=0.0, bevel=0.002)
    # Paint: griptape facing body (-Y local = color B dark), graphic stripes on outer face (+Y local = color A + B/C).
    C.role(deck,
           second=lambda p: 1.0 if p.y < -0.002 else R.ramp(0.016 - abs(p.z)) + R.ramp(0.010 - abs(abs(p.z) - 0.065)),
           third=lambda p: 0.0 if p.y < 0.0 else R.ramp(0.014 - abs(p.x)) * R.ramp(0.16 - abs(p.z)),
           shade=lambda p: 0.72 if p.y < -0.002 else 1.0)
    _mat_transform(deck, tilt)
    parts = [deck]

    # Twin metallic trucks + 4 urethane wheels on the outer face (+Y local).
    for tz in (-0.145, 0.145):
        baseplate = C.role(_mat_transform(C.rounded_box("Base", Vector((0.0, 0.012, tz)), Vector((0.044, 0.010, 0.056)), 0.002, 2), tilt), third=1.0)
        hanger = C.role(_mat_transform(_cyl_part("Eixo", Vector((-0.072, 0.036, tz)), Vector((0.072, 0.036, tz)), 0.007, 0.007, 10), tilt), third=1.0)
        king = C.role(_mat_transform(_cyl_part("Pino", Vector((0.0, 0.010, tz)), Vector((0.0, 0.036, tz)), 0.011, 0.009, 10), tilt), second=1.0)
        parts.extend([baseplate, hanger, king])
        for sx in (-1.0, 1.0):
            wheel = C.role(_mat_transform(_cyl_part("Roda", Vector((sx * 0.052, 0.036, tz)), Vector((sx * 0.084, 0.036, tz)), 0.023, 0.023, 16), tilt),
                           second=0.85, third=0.15)
            hub = C.role(_mat_transform(_cyl_part("Rolamento", Vector((sx * 0.049, 0.036, tz)), Vector((sx * 0.086, 0.036, tz)), 0.009, 0.009, 10), tilt), third=1.0)
            parts.extend([wheel, hub])

    # Cross-body carry strap hugging the torso.
    normal = C.torso_normal(b)
    strap_pts = C.around_torso(b, lambda a: C.PACK_CENTER_Z + 0.095 * math.sin(a + 0.35), C.STRAP_GAP, 48)
    parts.append(C.role(C.ribbon(strap_pts, 0.026, 0.007, normal, closed=True, name="AlcaSkate"), second=1.0))

    obj = K.join(parts[0], *parts[1:])
    obj.name = "Item__skateboard"
    rigid_weights(obj, lambda _p: "Chest")
    return obj


# --------------------------------------------------------- 10. RACKET BACK ---
def build_racket_back(b):
    z = C.PACK_CENTER_Z + 0.02
    y0 = C.back_y(b, 0.0, z) + 0.034
    center = Vector((0.0, y0, z))
    tilt = Matrix.Translation(center) @ Matrix.Rotation(math.radians(34.0), 4, 'Y')
    parts = []
    # Oval head frame (local Z=along racket, X=width, Y=thickness).
    head_c = Vector((0.0, 0.0, 0.145))
    rx, rz = 0.112, 0.148
    ring = [head_c + Vector((math.cos(math.tau * i / 40) * rx, 0.0, math.sin(math.tau * i / 40) * rz)) for i in range(40)]
    frame = C.role(_mat_transform(tenis._obj("AroRaquete", tenis.tube(ring, 0.011, closed=True, sides=10, flat=1.35)), tilt),
                   second=lambda p: 1.0 if p.z > z + 0.15 else 0.0)
    parts.append(frame)
    # Real crossed string bed (mains + crosses).
    for i in range(-5, 6):
        x = i * (rx * 0.175)
        span = rz * math.sqrt(max(0.01, 1.0 - (x / rx) ** 2))
        s_line = _cyl_part("CordaV", head_c + Vector((x, 0.0, -span)), head_c + Vector((x, 0.0, span)), 0.0017, 0.0017, 6)
        parts.append(C.role(_mat_transform(s_line, tilt), third=1.0))
    for i in range(-6, 7):
        dz = i * (rz * 0.145)
        span = rx * math.sqrt(max(0.01, 1.0 - (dz / rz) ** 2))
        s_line = _cyl_part("CordaH", head_c + Vector((-span, 0.0, dz)), head_c + Vector((span, 0.0, dz)), 0.0017, 0.0017, 6)
        parts.append(C.role(_mat_transform(s_line, tilt), third=1.0))
    # Open Y-throat arms + bridge.
    for sx in (-1.0, 1.0):
        arm_pts = [head_c + Vector((sx * 0.056, 0.0, -0.125)), Vector((sx * 0.028, 0.0, -0.055)), Vector((sx * 0.010, 0.0, -0.105))]
        parts.append(C.role(_mat_transform(K.tube(arm_pts, 0.0085, sides=8, name="Garganta"), tilt), second=1.0))
    bridge = _cyl_part("PonteRaq", head_c + Vector((-0.044, 0.0, -0.132)), head_c + Vector((0.044, 0.0, -0.132)), 0.006, 0.006, 8)
    parts.append(C.role(_mat_transform(bridge, tilt), second=1.0))
    # Octagonal wrapped handle grip + butt cap.
    grip = _cyl_part("Cabo", Vector((0.0, 0.0, -0.100)), Vector((0.0, 0.0, -0.265)), 0.014, 0.0155, 8)
    parts.append(C.role(_mat_transform(grip, tilt), second=0.0, third=0.0, shade=lambda p: 0.78 if int(p.z * 180) % 2 == 0 else 1.0))
    butt = _cyl_part("TampaCabo", Vector((0.0, 0.0, -0.265)), Vector((0.0, 0.0, -0.280)), 0.017, 0.0175, 8)
    parts.append(C.role(_mat_transform(butt, tilt), second=1.0))
    # Diagonal sling strap around torso.
    normal = C.torso_normal(b)
    strap_pts = C.around_torso(b, lambda a: C.PACK_CENTER_Z - 0.090 * math.sin(a - 0.35), C.STRAP_GAP, 48)
    parts.append(C.role(C.ribbon(strap_pts, 0.024, 0.007, normal, closed=True, name="AlcaRaq"), second=1.0))

    obj = K.join(parts[0], *parts[1:])
    obj.name = "Item__racket_back"
    rigid_weights(obj, lambda _p: "Chest")
    return obj


# ----------------------------------------------- 11. NEW TECH UTILITY VEST ---
def build_tech_vest(b, body):
    j = b.j
    hem = max(j["Hips"].z - 0.018, R.crotch_z(b) + 0.028)
    cuts = R.top_cuts(b, 0.010, j["Hips"].z - hem, 0.048, False)
    keep = lambda p: abs(p.x) < 0.145 and j["Hips"].z - 0.04 < p.z < j["Head"].z + 0.02
    obj, trim = R.cut_body(b, "top_colete_tech", keep, cuts, faces=9000)
    waist = j["Hips"].z + 0.055
    chest = j["Chest"].z

    def vest_room(p):
        # Structured tactical vest with raised chest pockets & stand collar.
        base_r = 0.022
        if p.z < waist + 0.04:
            t = max(0.0, min(1.0, (waist + 0.04 - p.z) / 0.04))
            base_r = 0.022 + 0.010 * t
        # Front chest pockets bump out cleanly.
        if p.y < -0.04 and abs(abs(p.x) - 0.056) < 0.032 and abs(p.z - (chest - 0.025)) < 0.036:
            base_r += 0.011
        if p.y < -0.04 and abs(abs(p.x) - 0.062) < 0.034 and abs(p.z - (waist + 0.015)) < 0.030:
            base_r += 0.012
        return base_r

    R.inflate(obj, vest_room)

    def second(p):
        # Contrast shoulder yoke + pocket flaps + collar trim.
        yoke = R.ramp(p.z - (chest + 0.042))
        flap = R.ramp(min(0.030 - abs(abs(p.x) - 0.056), 0.010 - abs(p.z - (chest + 0.004)))) if p.y < -0.04 else 0.0
        low_flap = R.ramp(min(0.032 - abs(abs(p.x) - 0.062), 0.010 - abs(p.z - (waist + 0.040)))) if p.y < -0.04 else 0.0
        return max(yoke, flap, low_flap, R.ramp(0.012 - trim(p)))

    def third(p):
        return R.zip_weight(b, p)

    vest = R.panels(obj, second, third, lambda p: R.line(trim(p) - 0.012, 0.002), thickness=0.0045)
    R.copy_weights(vest, body)
    return vest


# ---------------------------------------------- 12. NEW ZIP TRACK JACKET ---
def build_track_jacket(b, body):
    j = b.j
    RIB = 0.022
    obj, trim = R.top(b, "top_jaqueta_track", hem_drop=0.014, collar=0.055, neckline=False)
    R.inflate(obj, lambda p: R.rib_gap(trim(p), RIB, 0.013, 0.023 if R.on_arm(b, p) else 0.026))
    chest = j["Chest"].z

    def stripes(p):
        # Iconic twin athletic racing stripes running along the top of both sleeves + collar/cuffs.
        rib = R.ramp(RIB - trim(p))
        if R.on_arm(b, p):
            s = "L" if p.x < 0 else "R"
            sh, wr = j["UpperArm." + s], j["Hand." + s]
            ax = (wr - sh).normalized()
            radial = (p - sh) - ax * (p - sh).dot(ax)
            if radial.length > 1e-4:
                rn = radial.normalized()
                # Twin parallel stripes on top (+Z) of arm.
                if rn.z > 0.55:
                    band = R.ramp(0.0055 - abs(abs(rn.y) - 0.16))
                    return max(rib, band)
        # Subtle chest V-chevron panel.
        if p.y < -0.045:
            chevron = R.ramp(0.010 - abs((p.z - (chest + 0.010)) + abs(p.x) * 0.45))
            return max(rib, chevron)
        return rib

    jacket = R.panels(obj, stripes, lambda p: R.zip_weight(b, p), lambda p: R.rib_shade(p, trim, RIB), thickness=0.004)
    R.copy_weights(jacket, body)
    return jacket


# ------------------------------------------------- 13. NEW TECH SHORTS ---
def build_tech_shorts(b, body):
    j = b.j
    hem_z = j["Shin.L"].z + 0.028
    obj, trim = R.bottom(b, "shorts_tech", hem_z)
    R.inflate(obj, lambda p: 0.017 + 0.004 * max(0.0, (j["Hips"].z - p.z) / 0.18))

    def side_panel(p):
        # Angled modern side athletic panels + waistband accent.
        wb = R.ramp(p.z - (j["Hips"].z + 0.032))
        outer = R.leg_out(b, p)
        if outer > 0.65 and p.z < j["Hips"].z + 0.025:
            return max(wb, R.ramp(outer - 0.68))
        return wb

    def zip_pocket(p):
        if p.y > -0.03:
            return 0.0
        return R.ramp(0.0035 - abs(abs(p.x) - 0.105)) * R.ramp(0.042 - abs(p.z - (j["Hips"].z - 0.025)))

    shorts = R.panels(obj, side_panel, zip_pocket, lambda p: R.line(trim(p) - 0.008, 0.002), thickness=0.004)
    R.copy_weights(shorts, body)
    return shorts


# ---------------------------------------------- 14. NEW CYBER VISOR GLASSES ---
def build_glasses_cyber(b):
    e = K.eyes(b)
    z = (e["L"].z + e["R"].z) * 0.5
    half = 0.212
    columns = 41
    rows = []
    for k in range(10):
        v = k / 9.0
        row = []
        for i in range(columns):
            u = -1.0 + 2.0 * i / (columns - 1)
            x = u * half
            hit, n = b.front_point(x, z)
            if hit is None:
                hit, n = Vector((x, b.skull.y - 0.17, z)), FRONT
            # Angular futuristic wraparound shield: sharp outer wing corners + sculpted nose cut.
            top = z + 0.046 + 0.012 * abs(u)
            bottom = z - 0.048 + 0.026 * (u * u) + 0.036 * max(0.0, 1.0 - abs(x) / 0.042) ** 1.4
            depth = 0.038 + 0.012 * (1.0 - u * u)
            p = Vector((hit.x, hit.y, 0.0)) + Vector((n.x, n.y, 0.0)).normalized() * depth
            p.z = top + (bottom - top) * v
            row.append(p)
        rows.append(row)
    shield = K.sheet(rows, "ViseiraCyber")
    K.solidify(shield, 0.0045, offset=0.0, bevel=0.001)
    top_z = z + 0.058
    K.finish(shield, ["Item_E"], shade=lambda p: 0.80 + 0.55 * max(0.0, min(1.0, (p.z - (top_z - 0.10)) / 0.10)))
    # Top metallic brow bar + futuristic lower cheek rim accents.
    top_bar = K.finish(K.tube(rows[0], 0.0055, sides=8, name="BarraTopo"), ["Item_A"])
    bot_l = K.finish(K.tube(rows[-1][:14], 0.0040, sides=8, name="AroInfL"), ["Item_C"])
    bot_r = K.finish(K.tube(rows[-1][-14:], 0.0040, sides=8, name="AroInfR"), ["Item_C"])
    arms = []
    for sign, end in ((-1.0, rows[0][0]), (1.0, rows[0][-1])):
        arms.append(K.finish(K.tube(K.temple_path(b, end, sign), lambda t: 0.0065 - 0.0020 * t, sides=6, name="HasteCyber"), ["Item_A"]))
    obj = K.join(shield, top_bar, bot_l, bot_r, *arms)
    obj.name = "Item__glasses_cyber"
    rigid_weights(obj, lambda _p: "Head")
    return obj


# -------------------------------------------- 15. NEW TECH HARDSHELL PACK ---
def build_backpack_tech(b):
    z = C.PACK_CENTER_Z + 0.01
    y0 = C.back_y(b, 0.0, z)
    size = Vector((0.19, 0.085, 0.24))
    centre = Vector((0.0, y0 + size.y * 0.5 + 0.012, z))
    # Aerodynamic hardshell pack with central accent/reflective strip & chamfered outer armor plate.
    shell = C.rounded_box("CascoTech", centre, size, 0.036, 4)
    C.role(shell, second=lambda p: R.ramp(0.012 - abs(p.x)) * R.ramp(0.095 - abs(p.z - z)) if p.y > centre.y else 0.0,
           shade=lambda p: C.SEAM if abs(abs(p.x) - 0.048) < 0.002 and p.y > centre.y else 1.0)
    plate = C.rounded_box("PlacaTech", centre + Vector((0.0, size.y * 0.48, 0.01)), Vector((0.125, 0.022, 0.175)), 0.018, 3)
    C.role(plate, second=0.15, third=lambda p: R.ramp(0.007 - abs(p.x)) * R.ramp(0.072 - abs(p.z - (z + 0.01))),
           shade=lambda p: 0.88 if p.z < z - 0.05 else 1.0)
    parts = [shell, plate]
    # Top aerodynamic grab handle + metallic chest buckle clips.
    top_z = centre.z + size.z * 0.5
    handle = [Vector((0.032 * math.cos(a), y0 + 0.022, top_z + 0.003 + 0.016 * math.sin(a))) for a in [math.pi * k / 10 for k in range(11)]]
    parts.append(C.role(K.tube(handle, 0.0055, sides=8, name="AlcaTopo"), third=1.0))
    normal = C.torso_normal(b)
    for sign in (-1.0, 1.0):
        pts = C.shoulder_outline(b, sign * C.STRAP_X, top_z - 0.02, C.STRAP_FRONT_LOW, C.STRAP_GAP)
        parts.append(C.role(C.ribbon(pts, 0.028, 0.008, normal, name="AlcaTech"), second=1.0))
    # Horizontal sternum buckle bar across chest.
    chest_y = b.front_point(0.0, z + 0.01)[0]
    cy = (chest_y.y if chest_y is not None else -0.095) - 0.022
    bar = _cyl_part("TravaPeito", Vector((-C.STRAP_X, cy, z + 0.005)), Vector((C.STRAP_X, cy, z + 0.005)), 0.005, 0.005, 8)
    buckle = C.rounded_box("FivelaPeito", Vector((0.0, cy - 0.003, z + 0.005)), Vector((0.022, 0.010, 0.016)), 0.002, 2)
    parts.extend([C.role(bar, second=1.0), C.role(buckle, third=1.0)])
    obj = K.join(parts[0], *parts[1:])
    obj.name = "Item__backpack_tech"
    rigid_weights(obj, lambda _p: "Chest")
    return obj


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[:2]
    b, arm, kept = R.load_body(src)
    body = b.obj
    R.BODY = b
    made = [
        build_hoodie(b, body),
        build_chain(b),
        build_whistle(b),
        build_wristbands(b, body),
        build_gloves(b, body),
        build_sleeve_arm(b, body),
        build_leg_sleeve(b, body),
        build_kneepads(b, body),
        build_skateboard(b),
        build_racket_back(b),
        build_tech_vest(b, body),
        build_track_jacket(b, body),
        build_tech_shorts(b, body),
        build_glasses_cyber(b),
        build_backpack_tech(b),
    ]
    for obj in made:
        obj.data.name = obj.name
        bind(obj, arm)
        print("MODERNO", obj.name, len(obj.data.polygons), "faces", len(obj.vertex_groups), "grupos")
    for o in list(bpy.context.scene.objects):
        if o not in made and o != arm:
            bpy.data.objects.remove(o, do_unlink=True)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    try:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_vertex_color="ACTIVE", export_skins=True)
    except TypeError:
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_colors=True, export_skins=True)
    print("MODERNO_EXPORTED", out)


if __name__ == "__main__":
    main()
