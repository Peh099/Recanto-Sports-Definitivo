"""Adapt the current Recanto mesh in Blender, preserving surface vertex order.

Run the Godot exchange exporter first, then:
blender --background --python tools/blender/adaptar_rig_multiesporte.py -- <exchange.json> <output.blend>
Finally run the Godot exchange importer with -- apply.
"""
import bpy
import json
import sys
from mathutils import Vector

exchange, blend_path = sys.argv[sys.argv.index("--") + 1:]
with open(exchange, encoding="utf-8-sig") as source:
    data = json.load(source)
bpy.ops.wm.read_factory_settings(use_empty=True)
bones = {b["name"]: b for b in data["bones"]}
pos = {n: Vector(b["origin"]) for n, b in bones.items()}
added = []


def add(name, parent, origin):
    entry = {"name": name, "parent": parent, "origin": list(origin)}
    added.append(entry)
    pos[name] = Vector(origin)


add("NeckSupport", "Chest", pos["Head"])
for side in (".L", ".R"):
    add("ShoulderSupport" + side, "Chest", pos["UpperArm" + side])
    add("UpperArmTwist" + side, "Chest", pos["UpperArm" + side])
    add("ForearmTwist" + side, "UpperArm" + side, pos["Forearm" + side])
    add("KneeSupport" + side, "Thigh" + side, pos["Shin" + side])
    add("Toes" + side, "Foot" + side, pos["Foot" + side] + Vector((0, -0.025, 0.060)))


def clamp(x):
    return max(0.0, min(1.0, x))


def smooth(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def transfer(weights, source, target, fraction):
    weight = weights.get(source, 0.0) * fraction
    if weight > 0.00001:
        weights[source] -= weight
        weights[target] = weights.get(target, 0.0) + weight


def along(point, a, b):
    axis = b - a
    return (point - a).dot(axis) / axis.length_squared


def convert(point):
    # Godot Y up, +Z forward -> Blender Z up, -Y forward.
    return Vector((point[0], -point[2], point[1]))


arm_data = bpy.data.armatures.new("RecantoMultiSport")
arm = bpy.data.objects.new("RecantoMultiSport", arm_data)
bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
arm.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
for bone in data["bones"] + added:
    edit = arm_data.edit_bones.new(bone["name"])
    edit.head = convert(bone["origin"])
    edit.tail = edit.head + Vector((0, 0, 0.025))
for bone in data["bones"] + added:
    if bone["parent"]:
        arm_data.edit_bones[bone["name"]].parent = arm_data.edit_bones[bone["parent"]]
bpy.ops.object.mode_set(mode="OBJECT")
arm.show_in_front = True
counts = {bone["name"]: 0 for bone in added}
for part in data["parts"]:
    for surface_index, surface in enumerate(part["surfaces"]):
        mesh = bpy.data.meshes.new(part["name"] + "_" + str(surface_index))
        vertices = [convert(p) for p in surface["points"]]
        indices = surface["faces"]
        mesh.from_pydata(vertices, [], [indices[i:i+3] for i in range(0, len(indices), 3)])
        mesh.update()
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = arm
        modifier = obj.modifiers.new("Recanto skin", "ARMATURE")
        modifier.object = arm
        groups = {name: obj.vertex_groups.new(name=name) for name in pos}
        for i, (point, original) in enumerate(zip(surface["points"], surface["weights"])):
            p = Vector(point)
            weights = dict(original)
            neck_zone = 1.0 - smooth(pos["Head"].y + 0.006, pos["Head"].y + 0.045, p.y)
            transfer(weights, "Head", "NeckSupport", neck_zone * 0.65)
            for suffix in (".L", ".R"):
                arm_t = along(p, pos["UpperArm"+suffix], pos["Forearm"+suffix])
                transfer(weights, "UpperArm"+suffix, "ShoulderSupport"+suffix,
                         (1-smooth(0.0, 0.4, arm_t))*0.28)
                transfer(weights, "UpperArm"+suffix, "UpperArmTwist"+suffix,
                         smooth(0.15, 0.8, arm_t)*0.45)
                forearm_t = along(p, pos["Forearm"+suffix], pos["Hand"+suffix])
                transfer(weights, "Forearm"+suffix, "ForearmTwist"+suffix,
                         (1-smooth(0.25, 0.90, forearm_t))*0.52)
                shin_t = along(p, pos["Shin"+suffix], pos["Foot"+suffix])
                transfer(weights, "Shin"+suffix, "KneeSupport"+suffix,
                         (1-smooth(0.0, 0.38, shin_t))*0.40)
                toe_t = along(p, pos["Foot"+suffix], pos["Toes"+suffix])
                transfer(weights, "Foot"+suffix, "Toes"+suffix,
                         smooth(0.6, 1.65, toe_t)*0.72)
            weights = dict(sorted(weights.items(), key=lambda item: item[1], reverse=True)[:4])
            total = sum(weights.values())
            weights = {name: value/total for name, value in weights.items() if value > 0.00001}
            total = sum(weights.values())
            weights = {name: value/total for name, value in weights.items()}
            surface["weights"][i] = weights
            for name, weight in weights.items():
                groups[name].add([i], weight, "REPLACE")
                if name in counts:
                    counts[name] += 1
        for face in mesh.polygons:
            face.use_smooth = True
data["added"] = added
data["weighted_vertices"] = counts
with open(exchange, "w", encoding="utf-8") as target:
    json.dump(data, target, separators=(",", ":"))
def preview_setup():
    arm = next(obj for obj in bpy.data.objects if obj.type == "ARMATURE")
    core = arm.data.collections.get("Articulacoes") or arm.data.collections.new("Articulacoes")
    support = arm.data.collections.get("Suportes de deformacao") or arm.data.collections.new("Suportes de deformacao")
    for bone in arm.data.bones:
        collection = support if any(t in bone.name for t in ("Support", "Twist", "Blend")) else core
        collection.assign(bone)
        bone.color.palette = "THEME04" if collection == support else "THEME03"
    visible = {"Corpo", "CabeloAfro", "Item__top_tank", "Item__bottom_shorts", "Item__socks_high", "Item__shoes_high"}
    palette = {"Corpo": (0.60, 0.31, 0.17, 1), "CabeloAfro": (0.035, 0.025, 0.03, 1)}
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        name = obj.name.rsplit("_", 1)[0]
        obj.hide_set(name not in visible)
        obj.hide_render = name not in visible
        material = bpy.data.materials.get(name)
        if material is None:
            material = bpy.data.materials.new(name)
            material.diffuse_color = palette.get(name, (0.08, 0.46, 0.44, 1))
            material.roughness = 0.75
        obj.data.materials.clear()
        obj.data.materials.append(material)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_distance = 1.9
                area.spaces.active.region_3d.view_location = Vector((0, 0, 0.55))
                area.spaces.active.shading.type = "SOLID"
                area.spaces.active.shading.color_type = "MATERIAL"

preview_setup()

bpy.ops.wm.save_as_mainfile(filepath=blend_path)
print("MULTISPORT_BLENDER", json.dumps(counts))
