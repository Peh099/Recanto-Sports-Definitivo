extends RefCounted
## Clearance and tucking rules so fitted accessories and layered clothes never
## poke through or z-fight with outer/inner garments.
const ARM := preload("res://game/avatar/arm_lengthen.gd")
const NECK := ["chain", "whistle", "headphones"]
const WRIST := ["gloves", "gloves_keeper", "wristbands", "glove_sinuca", "glove_golf", "watch", "watch_round"]
const BACK := ["backpack", "backpack_tech", "duffel", "skateboard", "golf_bag", "racket_back",
	"mochila_natal_presente", "mochila_natal_pinheiro", "mochila_natal_papai",
	"wings_feather", "wings_bat"]
const COATS := ["top_hoodie", "top_bomber", "top_varsity", "top_puffer", "top_windbreaker", "top_crewneck", "top_natal_sueter", "top_jaqueta_track"]
const LONG_SLEEVES := ["top_hoodie", "top_bomber", "top_varsity", "top_puffer", "top_windbreaker",
	"top_crewneck", "top_natal_sueter", "top_long", "top_sinuca_torneio", "top_jaqueta_track"]
const WIDE_SLEEVES := ["top_oversized", "top_sinuca_street", "top_sinuca_torneio", "top_sinuca", "top_sinuca_casual",
	"top_natal_papai", "top_natal_pinheiro"]
const OUTER_TOPS := ["top_hoodie", "top_bomber", "top_varsity", "top_puffer", "top_windbreaker",
	"top_crewneck", "top_oversized", "top_sinuca", "top_sinuca_torneio", "top_sinuca_casual",
	"top_sinuca_street", "top_natal_sueter", "top_natal_papai", "top_natal_pinheiro",
	"top_colete_tech", "top_jaqueta_track"]
const LEFT_WRIST := ["glove_sinuca", "glove_golf", "watch", "watch_round"]
const LONG_PANTS := ["bottom_pants", "pants_cargo", "pants_jogger", "pants_jeans", "pants_track"]
const KNEE_SHORTS := ["bottom_baggy", "shorts_mesh", "shorts_sinuca", "shorts_tech"]
const SHOP_BOTTOMS := ["pants_cargo", "pants_jogger", "pants_jeans", "pants_track", "shorts_mesh", "shorts_sinuca", "shorts_tech"]
static var _cache: Dictionary = {}


static func apply(avatar: Node3D, rig: Skeleton3D, parts: Dictionary) -> void:
	var top := ""
	for part in parts:
		if String(part).begins_with("top_"):
			top = part
	var thick := top in COATS
	var covered_wrists := top in LONG_SLEEVES
	var wide_sleeve := top in WIDE_SLEEVES
	var covered_knees := false
	for pants in LONG_PANTS:
		covered_knees = covered_knees or parts.has(pants)
	var knee_shorts := false
	for sh in KNEE_SHORTS:
		knee_shorts = knee_shorts or parts.has(sh)
	# Outer top hem height so shop pants/shorts tuck their waistband cleanly under it.
	var outer_hem := _outer_top_hem(avatar, top)
	for bottom in SHOP_BOTTOMS:
		if not parts.has(bottom):
			continue
		var item := avatar.find_child("Item__" + bottom, true, false) as MeshInstance3D
		if item == null or not item.mesh is ArrayMesh:
			continue
		_fit(item, rig, "waist_tuck", outer_hem if outer_hem < 10.0 else 0.0)
	for part in NECK + WRIST + BACK + ["kneepads", "shin_guards", "armband_captain"]:
		if not parts.has(part):
			continue
		var item := avatar.find_child("Item__" + part, true, false) as MeshInstance3D
		if item == null or not item.mesh is ArrayMesh:
			continue
		var clearance := 0.0
		var layer := ""
		if part == "headphones" and not top.is_empty() and top != "top_tank":
			layer = "collar"
			clearance = 0.026 if thick else 0.012
		elif part in NECK and top != "top_tank" and not top.is_empty():
			layer = "neck"
			clearance = 0.056 if thick else 0.030
		elif part in WRIST and (covered_wrists or (parts.has("sleeve_arm") and part not in LEFT_WRIST)):
			layer = "both_wrists" if covered_wrists else "right_wrist"
			clearance = 0.013 if thick else 0.010
		elif part == "armband_captain" and not top.is_empty() and top != "top_tank":
			layer = "left_arm"
			clearance = 0.044 if top == "top_puffer" else (0.026 if thick else (0.012 if wide_sleeve else 0.008))
		elif part in BACK and (thick or wide_sleeve):
			layer = "back"
			clearance = 0.020 if thick else 0.010
		elif part == "kneepads" and (covered_knees or knee_shorts or parts.has("leg_sleeve")):
			layer = "both_knees" if (covered_knees or knee_shorts) else "left_knee"
			clearance = 0.026 if covered_knees else (0.016 if knee_shorts else 0.010)
		elif part == "shin_guards" and (covered_knees or parts.has("socks_knee") or parts.has("leg_sleeve")):
			layer = "both_shins"
			clearance = 0.024 if covered_knees else 0.009
		_fit(item, rig, layer, clearance)


static func _outer_top_hem(avatar: Node3D, top: String) -> float:
	if top.is_empty() or not (top in OUTER_TOPS):
		return 10.0
	var node := avatar.find_child("Item__" + top, true, false) as MeshInstance3D
	if node == null or node.mesh == null or node.mesh.get_surface_count() == 0:
		return 10.0
	if node.has_meta("torso_hem"):
		return float(node.get_meta("torso_hem"))
	var hem := 10.0
	for surface in node.mesh.get_surface_count():
		for point: Vector3 in node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if absf(point.x) < 0.09:
				hem = minf(hem, point.y)
	node.set_meta("torso_hem", hem)
	return hem


static func _fit(item: MeshInstance3D, rig: Skeleton3D, layer: String, clearance: float) -> void:
	var source := item.get_meta("wardrobe_base_mesh", item.mesh) as ArrayMesh
	if clearance <= 0.0 or layer.is_empty():
		_swap(item, source)
		return
	item.set_meta("wardrobe_base_mesh", source)
	var key := "%d:%s:%.3f" % [source.get_instance_id(), layer, clearance]
	if not _cache.has(key):
		var adjusted := ArrayMesh.new()
		adjusted.resource_name = source.resource_name
		var limbs := {}
		if layer in ["both_wrists", "right_wrist"]:
			for side in ARM.SIDES:
				if layer == "right_wrist" and side != ".R":
					continue
				var hand := rig.find_bone("Hand" + side)
				var forearm := rig.find_bone("Forearm" + side)
				if hand >= 0 and forearm >= 0:
					var at := rig.get_bone_global_rest(hand).origin
					limbs[side] = [at, rig.get_bone_global_rest(forearm).origin.direction_to(at)]
		elif layer == "left_arm":
			var upper := rig.find_bone("UpperArm.L")
			var elbow := rig.find_bone("Forearm.L")
			if upper >= 0 and elbow >= 0:
				var at := rig.get_bone_global_rest(upper).origin
				limbs[".L"] = [at, at.direction_to(rig.get_bone_global_rest(elbow).origin)]
		for i in source.get_surface_count():
			var arrays := source.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in vertices.size():
				vertices[v] = _raise(vertices[v], layer, clearance, limbs)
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


static func _raise(point: Vector3, layer: String, clearance: float, limbs: Dictionary) -> Vector3:
	match layer:
		"waist_tuck":
			# Clearance carries the outer top's hem height (m): pull the covered
			# waistband radially inward toward the pelvis centerline so bottoms
			# never z-fight or poke through untucked tops, vests, or hoodies.
			var hem := clearance
			var under := smoothstep(hem - 0.018, hem + 0.010, point.y)
			if under > 0.001:
				var radial := Vector2(point.x, point.z)
				var radius := radial.length()
				if radius > 0.025:
					var shrink := minf(0.022 * under, radius - 0.022)
					var dir := radial / radius
					point.x -= dir.x * shrink
					point.z -= dir.y * shrink
		"neck":
			# Move the dangling front over the cloth, while the back of the
			# chain stays seated around the neck.
			point.z += clearance * smoothstep(-0.015, 0.065, point.z)
		"collar":
			# Lift and expand neck-resting headphones slightly over thick collars.
			var radial := Vector2(point.x, point.z)
			var r := radial.length()
			if r > 0.005:
				var dir := radial / r
				point.x += dir.x * clearance * 0.65
				point.z += dir.y * clearance * 0.85
			point.y += clearance * 0.55
		"back":
			point.z += clearance * lerpf(-1.0, 1.0, smoothstep(-0.030, 0.045, point.z))
		"left_knee", "both_knees":
			if point.x < 0.0 or layer == "both_knees":
				var radial := Vector3(point.x - signf(point.x) * 0.105, 0.0, point.z).normalized()
				point += radial * clearance
		"both_shins":
			var radial := Vector3(point.x - signf(point.x) * 0.105, 0.0, point.z).normalized()
			point += radial * clearance
		"left_arm":
			if limbs.has(".L"):
				var offset: Vector3 = point - limbs[".L"][0]
				var axis: Vector3 = limbs[".L"][1]
				var round_arm := (offset - offset.dot(axis) * axis).normalized()
				point += round_arm * clearance
		_:
			var side := ".R" if point.x > 0.0 else ".L"
			if limbs.has(side):
				var offset: Vector3 = point - limbs[side][0]
				var axis: Vector3 = limbs[side][1]
				var along := offset.dot(axis)
				var round_wrist := (offset - along * axis).normalized()
				point += round_wrist * clearance * (1.0 - smoothstep(0.010, 0.040, along))
	return point
