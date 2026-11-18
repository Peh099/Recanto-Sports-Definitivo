extends SceneTree
## Round-trip bone weights through Blender while preserving Godot's materials,
## blend shapes, mesh attributes and existing bone indices.
## Export an original model: godot --path . -s tools/adaptar_rig_multiesporte.gd
## Run tools/blender/adaptar_rig_multiesporte.py, then use -- apply to install.
## Rebuilding starts from the model and clothing before this adaptation.

const MODEL := "res://game/avatar/atleta_corpo.scn"
const EXCHANGE := "res://tools/blender/atleta_rig_exchange.json"

func _initialize() -> void:
	run.call_deferred()

func vec(value: Vector3) -> Array:
	return [value.x, value.y, value.z]

func run() -> void:
	var scene := (load(MODEL) as PackedScene).instantiate()
	root.add_child(scene)
	var rig: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var args := OS.get_cmdline_user_args()
	var importing := args.has("apply")
	var report: Dictionary
	if importing:
		report = JSON.parse_string(FileAccess.get_file_as_string(EXCHANGE))
		for bone in report.added:
			assert(rig.find_bone(bone.name) < 0, "Rig already upgraded")
			var index := rig.add_bone(bone.name)
			var parent := rig.find_bone(bone.parent)
			rig.set_bone_parent(index, parent)
			var origin := Vector3(bone.origin[0], bone.origin[1], bone.origin[2])
			rig.set_bone_rest(index, Transform3D(Basis(), origin - rig.get_bone_global_rest(parent).origin))
			rig.reset_bone_pose(index)
	else:
		assert(rig.find_bone("NeckSupport") < 0, "Export the original model before applying this adaptation.")
		report = {"bones": [], "parts": []}
		for index in rig.get_bone_count():
			var parent := rig.get_bone_parent(index)
			report.bones.append({"name": rig.get_bone_name(index), "parent": rig.get_bone_name(parent) if parent >= 0 else "", "origin": vec(rig.get_bone_global_rest(index).origin)})
	_add_clothing(scene, rig)
	var parts := scene.find_children("*", "MeshInstance3D", true, false)
	for part: MeshInstance3D in parts:
		if part.skin == null or not part.mesh is ArrayMesh:
			continue
		if importing:
			apply_part(part, rig, report)
		else:
			var entry := {"name": str(part.name), "surfaces": []}
			for surface in part.mesh.get_surface_count():
				var arrays: Array = part.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var raw_bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var raw_weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				assert(raw_bones.size() == vertices.size() * 4)
				var points := []
				var weights := []
				var bind_to_rig := rig.global_transform.affine_inverse() * part.global_transform
				for vertex in vertices.size():
					points.append(vec(bind_to_rig * vertices[vertex]))
					var influences := {}
					for k in 4:
						var bind := raw_bones[vertex * 4 + k]
						if raw_weights[vertex * 4 + k] > 0:
							influences[str(part.skin.get_bind_name(bind))] = raw_weights[vertex * 4 + k]
					weights.append(influences)
				var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				entry.surfaces.append({"points": points, "weights": weights, "faces": Array(faces)})
			report.parts.append(entry)
	if importing:
		var wardrobe := {}
		for part: MeshInstance3D in parts:
			if not str(part.name).begins_with("Wardrobe__"):
				continue
			var name := str(part.name).trim_prefix("Wardrobe__")
			var names := []
			for bind in part.skin.get_bind_count():
				names.append(str(part.skin.get_bind_name(bind)))
			wardrobe[name] = names
			assert(ResourceSaver.save(part.mesh, "res://game/avatar/roupas/%s.res" % name, ResourceSaver.FLAG_COMPRESS) == OK)
			part.get_parent().remove_child(part)
			part.free()
		var clothing_file := FileAccess.open("res://game/avatar/roupas/roupas.json", FileAccess.WRITE)
		clothing_file.store_string(JSON.stringify(wardrobe, "	"))
		clothing_file.close()
		var packed := PackedScene.new()
		assert(packed.pack(scene) == OK)
		assert(ResourceSaver.save(packed, MODEL, ResourceSaver.FLAG_COMPRESS) == OK)
		print("MULTISPORT applied ", report.added.size(), " bones to ", parts.size(), " parts")
	else:
		var file := FileAccess.open(EXCHANGE, FileAccess.WRITE)
		file.store_string(JSON.stringify(report))
		print("MULTISPORT exported ", report.bones.size(), " bones and ", report.parts.size(), " parts")
	scene.free()
	quit()

func apply_part(part: MeshInstance3D, rig: Skeleton3D, report: Dictionary) -> void:
	var source: Dictionary
	for candidate in report.parts:
		if candidate.name == str(part.name):
			source = candidate
			break
	assert(not source.is_empty())
	var skin: Skin = part.skin.duplicate()
	var binds := {}
	for bind in skin.get_bind_count():
		binds[str(skin.get_bind_name(bind))] = bind
	var transform := rig.global_transform.affine_inverse() * part.global_transform
	for bone in report.added:
		binds[bone.name] = skin.get_bind_count()
		skin.add_named_bind(bone.name, rig.get_bone_global_rest(rig.find_bone(bone.name)).affine_inverse() * transform)
	var mesh: ArrayMesh = part.mesh
	var surfaces: Array = mesh.get("_surfaces")
	for surface in surfaces.size():
		var data: Dictionary = surfaces[surface]
		var skin_data: PackedByteArray = data.skin_data
		var weights: Array = source.surfaces[surface].weights
		assert(skin_data.size() == weights.size() * 16)
		for vertex in weights.size():
			var entries := []
			for name in weights[vertex]:
				entries.append([binds[name], float(weights[vertex][name])])
			entries.sort_custom(func(a, b): return a[1] > b[1])
			assert(entries.size() <= 4)
			var total := 0.0
			for pair in entries:
				total += pair[1]
			assert(total > 0.0)
			var used := 0
			for k in 4:
				var share := roundi(entries[k][1] / total * 65535.0) if k < entries.size() else 0
				used += share
				skin_data.encode_u16(vertex * 16 + k * 2, entries[k][0] if k < entries.size() else 0)
				skin_data.encode_u16(vertex * 16 + 8 + k * 2, share)
			skin_data.encode_u16(vertex * 16 + 8, skin_data.decode_u16(vertex * 16 + 8) + 65535 - used)
		data.skin_data = skin_data
		var aabbs: Array = data.get("bone_aabbs", [])
		var bounds: AABB = mesh.get_aabb().grow(0.05)
		while aabbs.size() < skin.get_bind_count():
			aabbs.append(bounds)
		data.bone_aabbs = aabbs
		surfaces[surface] = data
	var rebuilt := ArrayMesh.new()
	rebuilt.resource_name = mesh.resource_name
	rebuilt.set("_blend_shape_names", mesh.get("_blend_shape_names"))
	rebuilt.blend_shape_mode = mesh.blend_shape_mode
	rebuilt.custom_aabb = mesh.custom_aabb
	rebuilt.lightmap_size_hint = mesh.lightmap_size_hint
	for key in mesh.get_meta_list():
		rebuilt.set_meta(key, mesh.get_meta(key))
	rebuilt.set("_surfaces", surfaces)
	part.mesh = rebuilt
	part.skin = skin


func _add_clothing(scene: Node3D, rig: Skeleton3D) -> void:
	var clothes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/avatar/roupas/roupas.json"))
	for name in clothes:
		var part := MeshInstance3D.new()
		part.name = "Wardrobe__" + str(name)
		part.mesh = load("res://game/avatar/roupas/%s.res" % name)
		part.skin = Skin.new()
		for bone_name in clothes[name]:
			var bone := rig.find_bone(bone_name)
			assert(bone >= 0)
			part.skin.add_named_bind(bone_name, rig.get_bone_global_rest(bone).affine_inverse())
		rig.add_child(part)
		part.skeleton = part.get_path_to(rig)
