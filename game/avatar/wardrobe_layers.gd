extends RefCounted
## Clearance for fitted accessories over another shop layer.
const ARM := preload("res://game/avatar/arm_lengthen.gd")
const NECK := ["chain", "whistle"]
const WRIST := ["gloves", "gloves_keeper", "wristbands", "glove_sinuca", "glove_golf", "watch", "watch_round"]
const BACK := ["backpack", "duffel", "mochila_natal_presente", "mochila_natal_pinheiro", "mochila_natal_papai"]
const COATS := ["top_hoodie", "top_bomber", "top_varsity", "top_puffer", "top_windbreaker", "top_crewneck", "top_natal_sueter"]
const LEFT_WRIST := ["glove_sinuca", "glove_golf", "watch", "watch_round"]
const LONG_PANTS := ["bottom_pants", "pants_cargo", "pants_jogger", "pants_jeans", "pants_track"]
static var _cache: Dictionary = {}


static func apply(avatar: Node3D, rig: Skeleton3D, parts: Dictionary) -> void:
	var top := ""
	for part in parts:
		if String(part).begins_with("top_"):
			top = part
	var thick := top in COATS
	var covered_wrists := thick or top == "top_long"
	var covered_knees := false
	for pants in LONG_PANTS:
		covered_knees = covered_knees or parts.has(pants)
	for part in NECK + WRIST + BACK + ["kneepads"]:
		if not parts.has(part):
			continue
		var item := avatar.find_child("Item__" + part, true, false) as MeshInstance3D
		if item == null or not item.mesh is ArrayMesh:
			continue
		var clearance := 0.0
		var layer := ""
		if part in NECK and top != "top_tank" and not top.is_empty():
			layer = "neck"
			clearance = 0.052 if thick else 0.028
		elif part in WRIST and (covered_wrists or (parts.has("sleeve_arm") and part not in LEFT_WRIST)):
			layer = "both_wrists" if covered_wrists else "right_wrist"
			clearance = 0.010 if thick else 0.008
		elif part in BACK and thick:
			layer = "back"
			clearance = 0.014
		elif part == "kneepads" and (covered_knees or parts.has("leg_sleeve")):
			layer = "both_knees" if covered_knees else "left_knee"
			clearance = 0.025 if covered_knees else 0.009
		_fit(item, rig, layer, clearance)


static func _fit(item: MeshInstance3D, rig: Skeleton3D, layer: String, clearance: float) -> void:
	var source := item.get_meta("wardrobe_base_mesh", item.mesh) as ArrayMesh
	if clearance <= 0.0:
		_swap(item, source)
		return
	item.set_meta("wardrobe_base_mesh", source)
	var key := "%d:%s:%.3f" % [source.get_instance_id(), layer, clearance]
	if not _cache.has(key):
		var adjusted := ArrayMesh.new()
		adjusted.resource_name = source.resource_name
		var wrists := {}
		for side in ARM.SIDES:
			if layer == "right_wrist" and side != ".R":
				continue
			var hand := rig.find_bone("Hand" + side)
			var forearm := rig.find_bone("Forearm" + side)
			if hand >= 0 and forearm >= 0:
				var at := rig.get_bone_global_rest(hand).origin
				wrists[side] = [at, rig.get_bone_global_rest(forearm).origin.direction_to(at)]
		for i in source.get_surface_count():
			var arrays := source.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in vertices.size():
				vertices[v] = _raise(vertices[v], layer, clearance, wrists)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			var format := source.surface_get_format(i)
			var flags := format & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			for custom in 4:
				flags |= format & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM_BASE + custom * Mesh.ARRAY_FORMAT_CUSTOM_BITS))
			adjusted.add_surface_from_arrays(source.surface_get_primitive_type(i), arrays, [], {}, flags)
			adjusted.surface_set_material(i, source.surface_get_material(i))
			adjusted.surface_set_name(i, source.surface_get_name(i))
		_cache[key] = adjusted
	_swap(item, _cache[key])


static func _swap(item: MeshInstance3D, mesh: ArrayMesh) -> void:
	if item.mesh == mesh:
		return
	var materials: Array[Material] = []
	for index in item.get_surface_override_material_count():
		materials.append(item.get_surface_override_material(index))
	item.mesh = mesh
	for index in materials.size():
		item.set_surface_override_material(index, materials[index])


static func _raise(point: Vector3, layer: String, clearance: float, wrists: Dictionary) -> Vector3:
	match layer:
		"neck":
			# Move the dangling front over the cloth, while the back of the
			# chain stays seated around the neck.
			point.z += clearance * smoothstep(-0.015, 0.065, point.z)
		"back":
			point.z += clearance * lerpf(-1.0, 1.0, smoothstep(-0.030, 0.045, point.z))
		"left_knee", "both_knees":
			if point.x < 0.0 or layer == "both_knees":
				var radial := Vector3(point.x - signf(point.x) * 0.105, 0.0, point.z).normalized()
				point += radial * clearance
		_:
			var side := ".R" if point.x > 0.0 else ".L"
			if wrists.has(side):
				var offset: Vector3 = point - wrists[side][0]
				var axis: Vector3 = wrists[side][1]
				var along := offset.dot(axis)
				var round_wrist := (offset - along * axis).normalized()
				point += round_wrist * clearance * (1.0 - smoothstep(0.010, 0.040, along))
	return point
