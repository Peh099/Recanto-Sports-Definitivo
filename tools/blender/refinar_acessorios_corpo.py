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



def main():
    source, destination, *options = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(Path(source).resolve()))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    if options == ["shoes"]:
        refit_shoes()
        bpy.ops.export_scene.gltf(filepath=str(Path(destination).resolve()), export_format="GLB",
                                  export_vertex_color="ACTIVE")
        return
    skin = bpy.data.objects["Corpo"]
    joints = {bone.name: bone.head_local.copy() for bone in rig.data.bones}
    joints.update({"_tip." + side: rig.data.bones["Hand." + side].tail_local.copy() for side in "LR"})
    body = items.Body(skin, joints)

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
