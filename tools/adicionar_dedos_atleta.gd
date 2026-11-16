extends SceneTree
## Adds finger bones to the athlete body (game/avatar/atleta_corpo.scn) so the
## hand can curve around the ball instead of staying a rigid block:
## Fingers1.<side> (knuckles), Fingers2.<side> (middle joints) and
## Thumb.<side>, children of Hand.<side>. The vertices of every skinned mesh of
## the model (body, gloves, sleeves...) are re-weighted to them with soft
## blends, from the measured hand frame in athlete_motion.gd (HAND_*).
##
##   godot --path . --windowed -s res://tools/adicionar_dedos_atleta.gd
##
## Run it with a window: the mesh data is read back from the renderer. It only
## rewrites the skin data (bone indices and weights) of each surface, so blend
## shapes, LODs and compression stay as they are. It does nothing when the
## bones already exist. Existing bones keep their indices (new ones go last).
##
## Also moves the thumb, half weighted to the forearm by the original rig, onto
## its own bone under the hand, so it follows the wrist.

const MOTION := preload("res://game/avatar/athlete_motion.gd")
const MODEL := "res://game/avatar/atleta_corpo.scn"
## Joints along the finger axis (meters from the wrist, model scale) and the
## half width of each weight blend.
const KNUCKLE := 0.040
const MIDDLE := 0.060
const BLEND := 0.006
## Thumb: vertices past this across-palm distance (toward the thumb), up to
## THUMB_REACH along the fingers, belong to the thumb; THUMB_BLEND softens it.
const THUMB_ACROSS := 0.016
const THUMB_BLEND := 0.005
const THUMB_REACH := 0.032
const THUMB_ROOT := 0.005
## The thumb takes the forearm's weight too only past this distance toward
## the wrist (the wrist itself stays with the forearm).
const THUMB_WRIST := -0.045

func _initialize() -> void:
	var packed: PackedScene = load(MODEL)
	var scene: Node3D = packed.instantiate()
	root.add_child(scene)
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	if skeleton.find_bone("Fingers1.R") >= 0:
		print("adicionar_dedos_atleta: os ossos de dedo já existem; nada a fazer.")
		quit(0)
		return
	var added := {}
	for side in [1.0, -1.0]:
		added[side] = _add_bones(skeleton, side)
	var changed := 0
	for mesh_instance: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mesh_instance.skin == null or not (mesh_instance.mesh is ArrayMesh):
			continue
		changed += _reweight(mesh_instance, added)
	var out := PackedScene.new()
	var error := out.pack(scene)
	if error == OK:
		error = ResourceSaver.save(out, MODEL, ResourceSaver.FLAG_COMPRESS)
	print("adicionar_dedos_atleta: %d superfícies alteradas, %d ossos no esqueleto, salvar = %s" % [changed, skeleton.get_bone_count(), error_string(error)])
	quit(0 if error == OK else 1)

## Adds the three bones of one hand; returns {name: local rest under the hand}.
func _add_bones(skeleton: Skeleton3D, side: float) -> Dictionary:
	var suffix := ".R" if side > 0.0 else ".L"
	var hand := skeleton.find_bone("Hand" + suffix)
	assert(skeleton.get_bone_global_rest(hand).basis.is_equal_approx(Basis()), "Hand rest must be unrotated")
	var fingers := MOTION._hand_axis(MOTION.HAND_FINGERS, side)
	var across := MOTION._hand_axis(MOTION.HAND_ACROSS, side)
	var back := MOTION._hand_axis(MOTION.HAND_BACK, side)
	# Joint centers: the middle of the hand's width and thickness.
	var middle := across * -0.034 + back * 0.015
	var rests := {
		"Fingers1": Transform3D(Basis(), fingers * KNUCKLE + middle),
		"Fingers2": Transform3D(Basis(), fingers * (MIDDLE - KNUCKLE)),
		"Thumb": Transform3D(Basis(), fingers * THUMB_ROOT + across * 0.012 + back * 0.004),
	}
	var parents := {"Fingers1": hand, "Thumb": hand}
	var locals := {}
	for name in ["Fingers1", "Fingers2", "Thumb"]:
		var index := skeleton.get_bone_count()
		skeleton.add_bone(name + suffix)
		var parent: int = parents.get(name, skeleton.find_bone("Fingers1" + suffix))
		skeleton.set_bone_parent(index, parent)
		skeleton.set_bone_rest(index, rests[name])
		skeleton.reset_bone_pose(index)
		# Rest of the new bone relative to the hand (for the skin bind poses).
		locals[name] = rests[name] if parent == hand else rests["Fingers1"] * rests[name]
	return locals

## Re-weights the hand vertices of every surface of [param mesh_instance];
## returns how many surfaces changed.
func _reweight(mesh_instance: MeshInstance3D, added: Dictionary) -> int:
	var skin := mesh_instance.skin
	var mesh: ArrayMesh = mesh_instance.mesh
	var binds := {}
	for bind in skin.get_bind_count():
		binds[String(skin.get_bind_name(bind))] = bind
	# New binds: the hand's bind pose followed by each bone's offset under the hand.
	for side in [1.0, -1.0]:
		var suffix := ".R" if side > 0.0 else ".L"
		var hand_bind := skin.get_bind_pose(binds["Hand" + suffix])
		for name: String in added[side]:
			binds[name + suffix] = skin.get_bind_count()
			skin.add_named_bind(name + suffix, (added[side][name] as Transform3D).affine_inverse() * hand_bind)
	var hand_of_bind := {}
	for side in [1.0, -1.0]:
		var suffix := ".R" if side > 0.0 else ".L"
		for name: String in added[side]:
			hand_of_bind[binds[name + suffix]] = binds["Hand" + suffix]
	var surfaces: Array = mesh.get("_surfaces")
	var changed := 0
	for surface in surfaces.size():
		var data: Dictionary = surfaces[surface]
		var skin_data: PackedByteArray = data["skin_data"]
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		if skin_data.size() != vertices.size() * 16:
			push_warning("%s: superfície %d sem pele de 4 ossos; ignorada" % [mesh_instance.name, surface])
			continue
		var touched := false
		for vertex in vertices.size():
			var modified := false
			var influences := {}
			for k in 4:
				var weight := skin_data.decode_u16(vertex * 16 + 8 + k * 2) / 65535.0
				if weight > 0.0:
					var bone := skin_data.decode_u16(vertex * 16 + k * 2)
					influences[bone] = float(influences.get(bone, 0.0)) + weight
			for side in [1.0, -1.0]:
				var suffix := ".R" if side > 0.0 else ".L"
				var hand_bind: int = binds["Hand" + suffix]
				var forearm_bind: int = binds["Forearm" + suffix]
				if not influences.has(hand_bind) and not influences.has(forearm_bind):
					continue
				var local := skin.get_bind_pose(hand_bind) * vertices[vertex]
				if side < 0.0:
					local.x = -local.x
				var along := local.dot(MOTION.HAND_FINGERS)
				var across := local.dot(MOTION.HAND_ACROSS)
				var hand_weight: float = influences.get(hand_bind, 0.0)
				var forearm_weight: float = influences.get(forearm_bind, 0.0)
				var thumb := smoothstep(THUMB_ACROSS - THUMB_BLEND, THUMB_ACROSS + THUMB_BLEND, across) \
					* (1.0 - smoothstep(THUMB_REACH - BLEND, THUMB_REACH + BLEND, along))
				var thumb_from_forearm := thumb * smoothstep(THUMB_WRIST - BLEND, THUMB_WRIST + BLEND, along)
				var thumb_weight := thumb * hand_weight + thumb_from_forearm * forearm_weight
				var rest := hand_weight * (1.0 - thumb)
				var second := smoothstep(MIDDLE - BLEND, MIDDLE + BLEND, along)
				var first := smoothstep(KNUCKLE - BLEND, KNUCKLE + BLEND, along) * (1.0 - second)
				var split := {
					hand_bind: rest * (1.0 - first - second),
					binds["Fingers1" + suffix]: rest * first,
					binds["Fingers2" + suffix]: rest * second,
					binds["Thumb" + suffix]: thumb_weight,
				}
				if is_zero_approx(thumb_weight) and is_zero_approx(rest * (first + second)):
					continue
				influences.erase(hand_bind)
				if forearm_weight > 0.0:
					influences[forearm_bind] = forearm_weight * (1.0 - thumb_from_forearm)
				for bone in split:
					if split[bone] > 0.0001:
						influences[bone] = float(influences.get(bone, 0.0)) + split[bone]
				modified = true
			if modified:
				_write(skin_data, vertex, influences)
				touched = true
		if touched:
			data["skin_data"] = skin_data
			var aabbs: Array = data.get("bone_aabbs", [])
			while aabbs.size() < skin.get_bind_count():
				# Culling box of a new bone: its hand's, a little larger.
				var hand: int = hand_of_bind.get(aabbs.size(), -1)
				aabbs.append((aabbs[hand] as AABB).grow(0.02) if hand >= 0 and hand < aabbs.size() else AABB())
			data["bone_aabbs"] = aabbs
			changed += 1
		surfaces[surface] = data
	var rebuilt := ArrayMesh.new()
	rebuilt.resource_name = mesh.resource_name
	rebuilt.set("_blend_shape_names", mesh.get("_blend_shape_names"))
	rebuilt.blend_shape_mode = mesh.blend_shape_mode
	rebuilt.custom_aabb = mesh.custom_aabb
	rebuilt.shadow_mesh = mesh.shadow_mesh
	rebuilt.lightmap_size_hint = mesh.lightmap_size_hint
	for meta in mesh.get_meta_list():
		rebuilt.set_meta(meta, mesh.get_meta(meta))
	rebuilt.set("_surfaces", surfaces)
	mesh_instance.mesh = rebuilt
	return changed

## Keeps the four largest influences, normalized, as 16-bit indices and weights.
func _write(skin_data: PackedByteArray, vertex: int, influences: Dictionary) -> void:
	var pairs := []
	for bone in influences:
		pairs.append([bone, influences[bone]])
	pairs.sort_custom(func(a, b): return a[1] > b[1])
	pairs = pairs.slice(0, 4)
	var total := 0.0
	for pair in pairs:
		total += pair[1]
	var units := []
	var used := 0
	for k in 4:
		var share := 0
		if k < pairs.size() and total > 0.0:
			share = int(round(pairs[k][1] / total * 65535.0))
		units.append(share)
		used += share
	if pairs.size() > 0:
		units[0] += 65535 - used
	for k in 4:
		skin_data.encode_u16(vertex * 16 + k * 2, int(pairs[k][0]) if k < pairs.size() else 0)
		skin_data.encode_u16(vertex * 16 + 8 + k * 2, units[k])
