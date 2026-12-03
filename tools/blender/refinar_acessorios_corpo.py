"""Refit the compression accessories and discard superseded embedded meshes.

Run from the repository root with:
    blender --background --python tools/blender/refinar_acessorios_corpo.py -- input.glb output.glb
"""

import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import itens_atleta as items
from rig_atleta_corpo import bind, copy_weights, set_uvs

RELAXED_CLOTH = (
    "gloves", "socks_low", "socks_high", "socks_knee", "top_tank", "top_hoodie",
    "bottom_shorts", "bottom_short_short", "bottom_baggy", "bottom_pants",
)


def curve_point(points, phase):
    if len(points) == 2:
        return points[0].lerp(points[1], phase)
    start, elbow, end = points
    before, after = (elbow - start).length, (end - elbow).length
    split = before / (before + after)
    return start.lerp(elbow, phase / split) if phase < split else elbow.lerp(end, (phase - split) / (1.0 - split))


def fitted_cuffs(body, name, sections, gap, thickness):
    """Sample closed cross-sections of the skin with circular sewn ends."""
    sides = 36
    vertices, faces = [], []
    for points, start, end, rows in sections:
        origin = len(vertices)
        for row in range(rows + 1):
            phase = start + (end - start) * row / rows
            center = curve_point(points, phase)
            axis = (curve_point(points, min(1.0, phase + 0.025)) -
                    curve_point(points, max(0.0, phase - 0.025))).normalized()
            across = axis.cross(Vector((0, 1, 0))).normalized()
            upward = axis.cross(across).normalized()
            directions, radii = [], []
            for side in range(sides):
                angle = math.tau * side / sides
                radial = across * math.cos(angle) + upward * math.sin(angle)
                hit, _ = body.cast(center, radial)
                if hit is None or (hit - center).length > 0.10:
                    hit, _ = body.cast(center + radial * 0.092, -radial)
                distance = (hit - center).dot(radial) if hit is not None else 0.0
                directions.append(radial)
                radii.append(distance if 0.002 < distance < 0.085 else None)
            good = [radius for radius in radii if radius is not None]
            if len(good) < sides * 0.65:
                raise ValueError(f"{name}: section {row} is outside the limb ({len(good)}/{sides})")
            for side, radial in enumerate(directions):
                radius = radii[side]
                if radius is None:
                    left = next(radii[(side-d) % sides] for d in range(1, sides) if radii[(side-d) % sides] is not None)
                    right = next(radii[(side+d) % sides] for d in range(1, sides) if radii[(side+d) % sides] is not None)
                    radius = (left + right) * 0.5
                rim = 0.0015 if row in (1, rows - 1) else 0.0
                vertices.append(center + radial * (radius + gap + rim))
            if row:
                for side in range(sides):
                    other = (side + 1) % sides
                    low = origin + (row - 1) * sides
                    high = low + sides
                    faces.append((low + side, low + other, high + other, high + side))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = items.link("Item__" + name, mesh)
    items.thicken(obj, thickness)
    return obj


def replacements(root, rig):
    manifests = ("itens/itens", "roupas/roupas", "futebol/futebol", "golfe/golfe", "golas/golas")
    parts = set()
    for stem in manifests:
        manifest = root / (stem + ".json")
        for name, bones in json.loads(manifest.read_text(encoding="utf-8-sig")).items():
            bones = bones if isinstance(bones, list) else [bones]
            if bones and all(bone in rig.data.bones for bone in bones):
                if manifest.with_name(name + ".res").is_file():
                    parts.add(name)
    return parts


def relax_cloth(mesh, limit):
    """Soften jagged cuts while keeping the fitted silhouette and skin weights."""
    neighbors = [set() for _ in mesh.vertices]
    for edge in mesh.edges:
        left, right = edge.vertices
        neighbors[left].add(right)
        neighbors[right].add(left)
    points = [vertex.co.copy() for vertex in mesh.vertices]
    for vertex, adjacent in zip(mesh.vertices, neighbors):
        if not adjacent:
            continue
        mean = sum((points[index] for index in adjacent), Vector()) / len(adjacent)
        delta = (mean - points[vertex.index]) * 0.4
        if delta.length > limit:
            delta.length = limit
        vertex.co += delta
    mesh.update()


def finish_shoe_details(fitted, points, rims, high):
    for side in (-1, 1):
        rim = sorted(key for key, edge in rims.items()
                     if edge and key[0] * side > 0
                     and key[2] > (0.10 if high else 0.068)
                     and key[1] > (-0.055 if high else -0.095))
        center = sum((points[key] for key in rim), Vector()) / len(rim)
        if high:
            low_x, high_x = min(key[0] for key in rim), max(key[0] for key in rim)
            low_y, high_y = min(key[1] for key in rim), max(key[1] for key in rim)
            center.x = (low_x + high_x) * 0.5
            center.y = (low_y + high_y) * 0.5
            radius_x = (high_x - low_x) * 0.47
            radius_y = (high_y - low_y) * 0.47
        # Remove small teeth along the opening while retaining its front dip.
        targets = {}
        for key in rim:
            nearby = sorted(rim, key=lambda other: (points[other] - points[key]).length_squared)[:9]
            mean = sum((fitted[other] for other in nearby), Vector()) / len(nearby)
            radial = Vector((key[0] - center.x, key[1] - center.y, 0.0)).normalized()
            change = mean - fitted[key]
            targets[key] = radial * change.dot(radial) * 0.55 + Vector((0, 0, change.z * 0.9))
            if high:
                point = fitted[key]
                angle = math.atan2((point.y - center.y) / radius_y, (point.x - center.x) / radius_x)
                rounded = Vector((center.x + radius_x * math.cos(angle),
                                  center.y + radius_y * math.sin(angle),
                                  center.z + 0.006 * math.sin(angle)))
                targets[key] = (rounded - point) * 0.9
        for key, point in points.items():
            if key[0] * side <= 0:
                continue
            if key[2] > (0.087 if high else 0.057) and key[1] > -0.105:
                nearest = min(rim, key=lambda other: (point - points[other]).length_squared)
                distance = (point - points[nearest]).length
                if high:
                    # Carry the opening smoothly into the lining, leaving the
                    # exterior beyond the collar transition in its original shape.
                    distance = math.hypot(distance, 0.75 * max(0.0, point.z - points[nearest].z))
                influence = max(0.0, 1.0 - distance / (0.018 if high else 0.014))
                fitted[key] += targets[nearest] * influence

            # A shallow rounded lip follows the original toe overlay.
            if key[1] < -0.082 and 0.025 < key[2] < 0.062:
                x = (abs(key[0]) - 0.124) / 0.039
                y = (key[1] + 0.087) / 0.038
                distance = math.hypot(x, y) - 1.0
                height = max(0.0, min(1.0, (key[2] - 0.025) / 0.014))
                fitted[key].z += 0.0017 * height * math.exp(-((distance / 0.11) ** 2))


def refit_shoes():
    # Work on the sculpted pair in place, retaining its atlas and skin weights.
    for name, min_z in (("shoes_high", 0.052), ("shoes_low", 0.043)):
        mesh = bpy.data.objects["Item__" + name].data
        # glTF splits positions at UV seams. Move coincident copies together.
        keys = [tuple(round(value, 5) for value in v.co) for v in mesh.vertices]
        points = {key: Vector(key) for key in keys}
        edge_faces = {}
        neighbors = {key: set() for key in points}
        for face in mesh.polygons:
            for a, b in face.edge_keys:
                left, right = keys[a], keys[b]
                if left == right:
                    continue
                neighbors[left].add(right)
                neighbors[right].add(left)
                edge = tuple(sorted((left, right)))
                edge_faces[edge] = edge_faces.get(edge, 0) + 1
        rims = {key: set() for key in points}
        for (left, right), count in edge_faces.items():
            if count == 1:
                rims[left].add(right)
                rims[right].add(left)
        fitted = {key: point.copy() for key, point in points.items()}
        for strength in (0.46, -0.32) * 5:
            updated = fitted.copy()
            for key, nearby in neighbors.items():
                if key[2] < 0.017 or len(nearby) < 2:
                    continue
                # The open collar follows its own contour. The adjacent shell
                # and raised details relax with a smaller displacement budget.
                collar = key[2] >= min_z and key[1] > -0.075
                edge = rims[key]
                if collar and len(edge) >= 2:
                    nearby = edge
                limit = 0.008 if collar and edge else 0.0035
                ordered = sorted(nearby)
                center = sum((fitted[other] for other in ordered), Vector()) / len(ordered)
                change = fitted[key] + (center - fitted[key]) * strength - points[key]
                if change.length > limit:
                    change.length = limit
                updated[key] = points[key] + change
            fitted = updated
        finish_shoe_details(fitted, points, rims, name == "shoes_high")
        delta = {key: fitted[key] - point for key, point in points.items()
                 if (fitted[key] - point).length > 0.00015}
        for vertex, key in zip(mesh.vertices, keys):
            if key in delta:
                vertex.co += delta[key]
        mesh.update()
        # Refresh the shading across UV splits using the repaired surfaces.
        normals = {key: Vector() for key in points}
        for face in mesh.polygons:
            for index in face.vertices:
                normals[keys[index]] += face.normal * face.area
        original = [normal.vector.copy() for normal in mesh.corner_normals]
        mesh.normals_split_custom_set([
            original[loop.index].lerp(normals[keys[loop.vertex_index]].normalized(), 0.8).normalized()
            if keys[loop.vertex_index] in delta else original[loop.index]
            for loop in mesh.loops
        ])
        print("BORDAS TENIS", name, len(delta), "pontos suavizados")



def shoe_paint_coordinates(names=("Item__shoes_high", "Item__shoes_low")):
    """Store each vertex's rest position for the shader's analytic panels, so
    their outlines stay fixed on the leather during animation.

    Godot keeps vertex colors in 8 bits (0.8 mm steps of height), so both UV
    sets carry them at full precision; the shoes do not use the baked atlas:
      UV  = (height, 1 - high-top flag)  -> Godot (height, flag)
      UV2 = (|x|, 1 + y)                 -> Godot (|x|, -y)
    """
    for name in names:
        mesh = bpy.data.objects[name].data
        while len(mesh.uv_layers) > 1:
            mesh.uv_layers.remove(mesh.uv_layers[-1])
        for attribute in list(mesh.color_attributes):
            mesh.color_attributes.remove(attribute)
        level = mesh.uv_layers[0]
        rest = mesh.uv_layers.new(name="ShoePaint")
        flag = 1.0 if name.endswith("high") else 0.0
        for loop in mesh.loops:
            point = mesh.vertices[loop.vertex_index].co
            level.data[loop.index].uv = (point.z, 1.0 - flag)
            rest.data[loop.index].uv = (abs(point.x), 1.0 + point.y)


# Overlay layout of the default sneakers, in rest space (m). Mirrored by
# shoe_layout() in game/avatar/spatial_athlete_reference.gdshader: change both.
SHOE_SOLE_TOP = 0.031
SHOE_RELIEF = 0.0013
SHOE_COLLAR_CUT = 0.110
SHOE_SOLE_STEP = 0.0014


def shoe_centre(y):
    """Centre line of the right foot's shoe (the last curves inward at the heel)."""
    return min(0.13, max(0.10, 0.106 - 0.25 * (y - 0.005)))


def shoe_layout(x, y, z):
    """Signed distances (negative inside) of the toe cap, side panel and heel counter."""
    s = abs(x) - shoe_centre(y)
    toe = y - (-0.116 + 10.0 * s * s)
    qy, qz = abs(y + 0.030) - 0.024 + 0.008, abs(z - 0.040) - 0.022 + 0.008
    panel = math.hypot(max(qy, 0.0), max(qz, 0.0)) + min(max(qy, qz), 0.0) - 0.008
    # The side panel covers the quarters only, clear of the instep and laces.
    panel = max(panel, 0.028 - abs(s))
    heel = math.hypot(y - 0.045, z + 0.005) - 0.058
    return toe, panel, heel


def smooth_step(low, high, value):
    t = min(1.0, max(0.0, (value - low) / (high - low)))
    return t * t * (3.0 - 2.0 * t)


def shoe_relief(x, y, z):
    """Raised height of the stitched overlays above the base leather."""
    upper = smooth_step(SHOE_SOLE_TOP + 0.0005, SHOE_SOLE_TOP + 0.0025, z)
    return SHOE_RELIEF * upper * max(1.0 - smooth_step(-0.0012, 0.0012, distance)
                                     for distance in shoe_layout(x, y, z))


def padded_collar(mesh, cut):
    """Trim the opening level (optionally at height `cut`) and roll a padded lip
    over it into the lining, so the rim reads as one even edge."""
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(mesh)
    if cut is not None:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, dist=0.0002, plane_co=(0, 0, cut),
                               plane_no=(0, 0, 1), clear_outer=True)
        # The folded flaps leave scraps under the cut: keep the two shoes only.
        islands, seen = [], set()
        for face in bm.faces:
            if face in seen:
                continue
            stack, island = [face], []
            seen.add(face)
            while stack:
                current = stack.pop()
                island.append(current)
                for edge in current.edges:
                    for other in edge.link_faces:
                        if other not in seen:
                            seen.add(other)
                            stack.append(other)
            islands.append(island)
        islands.sort(key=len, reverse=True)
        scraps = [face for island in islands[2:] for face in island]
        bmesh.ops.delete(bm, geom=scraps, context="FACES")
    # Pinholes in the sculpt are filled; only the openings get the lip.
    bmesh.ops.holes_fill(bm, edges=[edge for edge in bm.edges if edge.is_boundary], sides=8)
    edges = [edge for edge in bm.edges if edge.is_boundary]
    ring_verts = {vert for edge in edges for vert in edge.verts}
    along = {vert: [other.other_vert(vert) for other in vert.link_edges if other.is_boundary]
             for vert in ring_verts}
    # Level the opening and even its outline, then point each lip inward,
    # against the leather's own normal.
    inward = {}
    for vert in ring_verts:
        if cut is not None:
            vert.co.z = cut
        normal = sum((face.normal for face in vert.link_faces), Vector())
        inward[vert] = -Vector((normal.x, normal.y, 0.0)).normalized()
    for _ in range(6):
        moved = {vert: vert.co.lerp(sum((other.co for other in along[vert]), Vector()) / len(along[vert]), 0.5)
                 for vert in ring_verts if len(along[vert]) == 2}
        for vert, point in moved.items():
            vert.co = point
        inward = {vert: (inward[vert] + sum((inward[other] for other in along[vert]), Vector())).normalized()
                  for vert in ring_verts}
    centre = {vert: vert.co + inward[vert] for vert in ring_verts}

    def winding(face, edge):
        loop = next(loop for loop in face.loops if loop.edge == edge)
        return loop.vert

    # Lip: up and over, then down the inside as the lining.
    for depth, rise in ((0.0028, 0.0024), (0.0055, -0.007)):
        made = bmesh.ops.extrude_edge_only(bm, edges=edges)
        # Wind each new face against the face it was extruded from.
        for face in (item for item in made["geom"] if isinstance(item, bmesh.types.BMFace)):
            for edge in face.edges:
                others = [other for other in edge.link_faces if other is not face]
                if others and edge in edges:
                    if winding(face, edge) == winding(others[0], edge):
                        face.normal_flip()
                    break
        new_verts = [item for item in made["geom"] if isinstance(item, bmesh.types.BMVert)]
        for vert in new_verts:
            source = min(centre, key=lambda old: (old.co - vert.co).length_squared)
            towards = centre[source] - source.co
            towards.z = 0.0
            vert.co = source.co + towards.normalized() * depth + Vector((0, 0, rise))
            centre[vert] = vert.co + towards.normalized()
        edges = [item for item in made["geom"] if isinstance(item, bmesh.types.BMEdge) and item.is_boundary]
        centre = {vert: centre[vert] for vert in new_verts}
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.update()


def lace_zone(x, y, z):
    s = abs(x) - shoe_centre(y)
    return abs(s) < 0.02 and -0.09 < y < 0.0 and z > 0.045


def regular_shoes():
    """Even out the sculpted sneakers: weld, relax the noise, subdivide once and
    raise regular overlays whose outlines the shader paints (shoe_layout).

    Run it once on the unsubdivided pair in game/avatar/atleta_corpo.glb (not
    on its own output: the smoothing and the collar lip would stack), then copy
    the result into the scene:
        blender --background --python tools/blender/refinar_acessorios_corpo.py -- \\
            game/avatar/atleta_corpo.glb out.glb shoes-regular
        godot --headless -s res://tools/aplicar_acessorios_corpo.gd -- out.glb \\
            res://game/avatar/atleta_corpo.scn shoes
    """
    import bmesh
    for name in ("Item__shoes_high", "Item__shoes_low"):
        obj = bpy.data.objects[name]
        high = name.endswith("high")
        mesh = obj.data
        # glTF splits positions at UV seams; weld them so smoothing and
        # subdivision cannot open cracks. UVs stay per corner.
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00002)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        verts = mesh.vertices
        original = [v.co.copy() for v in verts]
        neighbors = [set() for _ in verts]
        face_count = {}
        for poly in mesh.polygons:
            for a, b in poly.edge_keys:
                neighbors[a].add(b)
                neighbors[b].add(a)
                face_count[(a, b)] = face_count.get((a, b), 0) + 1
        rim = [set() for _ in verts]
        for (a, b), count in face_count.items():
            if count == 1:
                rim[a].add(b)
                rim[b].add(a)
        # Fold stray spikes back into the surface before the gentle smoothing.
        for _ in range(4):
            for index, point in enumerate(original):
                if len(neighbors[index]) >= 2 and not rim[index]:
                    centre = sum((original[other] for other in neighbors[index]), Vector()) / len(neighbors[index])
                    if (centre - point).length > 0.0035:
                        original[index] = centre
        limits = []
        for index, point in enumerate(original):
            if lace_zone(*point):
                limits.append(0.0015)  # keep the lace ridges
            elif abs(point.z - SHOE_SOLE_TOP) < 0.007:
                limits.append(0.005)   # the wavy fold where the upper meets the sole
            else:
                limits.append(0.004)
        # Taubin smoothing removes the sculpt noise without shrinking the shoe.
        current = [p.copy() for p in original]
        for step in range(40):
            factor = 0.5 if step % 2 == 0 else -0.53
            updated = []
            for index, point in enumerate(current):
                ring = rim[index] if len(rim[index]) >= 2 else neighbors[index]
                if not ring:
                    updated.append(point)
                    continue
                centre = sum((current[other] for other in ring), Vector()) / len(ring)
                moved = point + (centre - point) * factor
                if original[index].z < 0.003:
                    moved.z = original[index].z
                change = moved - original[index]
                if change.length > limits[index]:
                    change.length = limits[index]
                updated.append(original[index] + change)
            current = updated
        for vertex, point in zip(verts, current):
            vertex.co = point
        mesh.update()
        for poly in mesh.polygons:
            poly.use_smooth = True
        mesh.update()
        padded_collar(mesh, SHOE_COLLAR_CUT if high else None)
        # One Catmull-Clark level before the armature, applied in place.
        modifier = obj.modifiers.new("Regular", "SUBSURF")
        modifier.levels = modifier.render_levels = 1
        modifier.boundary_smooth = "PRESERVE_CORNERS"
        while obj.modifiers[0] != modifier:
            with bpy.context.temp_override(object=obj, active_object=obj):
                bpy.ops.object.modifier_move_up(modifier=modifier.name)
        with bpy.context.temp_override(object=obj, active_object=obj):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        mesh = obj.data
        if hasattr(mesh, "free_normals_split"):
            mesh.free_normals_split()
        elif mesh.has_custom_normals:
            with bpy.context.temp_override(object=obj, active_object=obj):
                bpy.ops.mesh.customdata_custom_splitnormals_clear()
        mesh.update()
        shoe_paint_coordinates([name])
        normals = [v.normal.copy() for v in mesh.vertices]
        for vertex, normal in zip(mesh.vertices, normals):
            point = vertex.co.copy()
            vertex.co += normal * shoe_relief(*point)
            # The midsole wall stands proud of the upper with one level edge.
            across = Vector((normal.x, normal.y, 0.0))
            if across.length > 0.4 and point.z > 0.004:
                ledge = 1.0 - smooth_step(SHOE_SOLE_TOP - 0.0009, SHOE_SOLE_TOP + 0.0003, point.z)
                crease = math.exp(-(((point.z - SHOE_SOLE_TOP - 0.0012) / 0.0007) ** 2))
                vertex.co += across.normalized() * (SHOE_SOLE_STEP * ledge - 0.0004 * crease) * across.length
        mesh.update()
        print("TENIS REGULAR", name, len(mesh.vertices), "vertices")


def refit_gloves(body, rig):
    import build_roupas as clothes

    hands = []
    cuts = []
    for side in "LR":
        wrist = body.j["Hand." + side]
        axis = (body.j["_tip." + side] - wrist).normalized()
        sign = 1 if wrist.x > 0 else -1
        region = lambda point, sign=sign: point.x * sign > 0
        cuts.extend([(wrist - axis * 0.018, axis, region), (wrist + axis * 0.049, -axis, region)])
        hands.append((wrist, axis))

    def keep(point):
        for wrist, axis in hands:
            offset = point - wrist
            along = offset.dot(axis)
            if -0.033 < along < 0.067 and (offset - along * axis).length < 0.047:
                return True
        return False

    bpy.data.objects.remove(bpy.data.objects["Item__gloves"], do_unlink=True)
    glove, trim = clothes.cut_body(body, "gloves", keep, cuts, faces=4200)
    clothes.inflate(glove, lambda _point: 0.0045)
    glove = clothes.panels(glove, shade=lambda point: 0.86 + 0.14 * clothes.ramp(trim(point) - 0.006),
                           thickness=0.0018, refine=0)
    copy_weights(glove, body.obj)
    bind(glove, rig)
    assert all(vertex.groups for vertex in glove.data.vertices)
    assert all(min((vertex.co - wrist).length for wrist, _axis in hands) < 0.09
               for vertex in glove.data.vertices)


def main():
    source, destination, *options = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(Path(source).resolve()))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    if options in (["shoes"], ["shoe-paint"], ["shoes-regular"]):
        if options == ["shoes"]:
            refit_shoes()
        if options == ["shoes-regular"]:
            regular_shoes()
        else:
            shoe_paint_coordinates()
        bpy.ops.export_scene.gltf(filepath=str(Path(destination).resolve()), export_format="GLB",
                                  export_vertex_color="ACTIVE")
        return
    skin = bpy.data.objects["Corpo"]
    joints = {bone.name: bone.head_local.copy() for bone in rig.data.bones}
    joints.update({"_tip." + side: rig.data.bones["Hand." + side].tail_local.copy() for side in "LR"})
    body = items.Body(skin, joints)
    if options == ["gloves"]:
        refit_gloves(body, rig)
        bpy.ops.export_scene.gltf(filepath=str(Path(destination).resolve()), export_format="GLB",
                                  export_vertex_color="ACTIVE")
        return

    def limb(names, side):
        return tuple(joints[name + "." + side] for name in names)

    arms = {side: limb(("UpperArm", "Forearm", "Hand"), side) for side in "LR"}
    legs = {side: limb(("Thigh", "Shin", "Foot"), side) for side in "LR"}
    work = {
        "sleeve_arm": ([(arms["R"], 0.25, 0.94, 25)], 0.006, 0.0028),
        "wristbands": ([(arms[side], 0.82, 0.95, 8) for side in "LR"], 0.008, 0.005),
        "kneepads": ([(legs[side], 0.39, 0.63, 13) for side in "LR"], 0.010, 0.007),
        "leg_sleeve": ([(legs["L"], 0.31, 0.92, 24)], 0.006, 0.0028),
    }
    avatar = Path(__file__).resolve().parents[2] / "game" / "avatar"
    for name in sorted(replacements(avatar, rig)):
        old = bpy.data.objects.get("Item__" + name)
        if old is not None:
            bpy.data.objects.remove(old, do_unlink=True)
            print("REMOVIDO", name)
    for name, (sections, gap, thickness) in work.items():
        old = bpy.data.objects["Item__" + name]
        material = old.data.materials[0]
        bpy.data.objects.remove(old, do_unlink=True)
        obj = fitted_cuffs(body, name, sections, gap, thickness)
        obj.data.materials.append(material)
        for face in obj.data.polygons:
            face.use_smooth = True
        set_uvs(obj, lambda _point: 0.0)
        copy_weights(obj, skin)
        bind(obj, rig)
        if any(not vertex.groups for vertex in obj.data.vertices):
            raise ValueError(f"{name}: unweighted vertices")
        print("REFEITO", name, len(obj.data.vertices))
    for name in RELAXED_CLOTH:
        obj = bpy.data.objects.get("Item__" + name)
        if obj is not None:
            relax_cloth(obj.data, 0.0022 if name == "gloves" else 0.0012)
            print("ACABAMENTO", name)
    bpy.ops.export_scene.gltf(filepath=str(Path(destination).resolve()), export_format="GLB")


if __name__ == "__main__":
    main()
