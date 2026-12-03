extends SceneTree
## Applies the updated Blender accessories to the production rig, retaining its
## additional bones, face shapes and existing skin weights on the other parts.
## godot --headless -s res://tools/aplicar_acessorios_corpo.gd -- <new.glb> <out.scn>

const MODEL := "res://game/avatar/atleta_corpo.scn"
const REFIT := ["sleeve_arm", "wristbands", "kneepads", "leg_sleeve"]
const CLOTH := ["gloves", "socks_low", "socks_high", "socks_knee", "top_tank", "top_hoodie",
	"bottom_shorts", "bottom_short_short", "bottom_baggy", "bottom_pants"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 and not (args.size() == 3 and args[2] in ["shoes", "gloves"]):
		quit(2)
		return
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(args[0], state) != OK:
		quit(1)
		return
	var source := document.generate_scene(state) as Node3D
	var output := (load(MODEL) as PackedScene).instantiate() as Node3D
	var old_rig: Skeleton3D = source.find_children("*", "Skeleton3D", true, false)[0]
	var rig: Skeleton3D = output.find_children("*", "Skeleton3D", true, false)[0]
	var partial := args.size() == 3
	var refitted: Array = REFIT
	if partial:
		refitted = ["gloves"] if args[2] == "gloves" else ["shoes_high", "shoes_low"]
	var look := load("res://game/avatar/avatar_look.gd")
	var retired: Array[String] = []
	for entry in ([] if partial else look.PIECE_SETS):
		var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(entry[0]))
		if not manifest is Dictionary:
			continue
		for key in manifest:
			var bones: Array = manifest[key] if manifest[key] is Array else [manifest[key]]
			if bones.is_empty() or not bones.all(func(bone): return rig.find_bone(bone) >= 0):
				continue
			if not load("%s/%s.res" % [entry[1], key]) is Mesh:
				continue
			var part := rig.find_child("Item__" + key, false, false)
			if part != null and old_rig.find_child("Item__" + key, true, false) == null:
				part.free()
				retired.append(key)
	for key in refitted:
		var part_name := "Item__" + String(key)
		var updated := old_rig.find_child(part_name, true, false) as MeshInstance3D
		var existing := rig.find_child(part_name, false, false) as MeshInstance3D
		if updated == null or existing == null or not _copy_skin(updated, existing, old_rig, rig):
			push_error("Não foi possível importar " + part_name)
			source.free()
			output.free()
			quit(1)
			return
	for key in ([] if partial else CLOTH):
		var part := rig.find_child("Item__" + key, false, false) as MeshInstance3D
		if part != null:
			part.mesh = _relax(part.mesh, 0.0022 if key == "gloves" else 0.0012)
	var packed := PackedScene.new()
	var result := packed.pack(output)
	if result == OK:
		result = ResourceSaver.save(packed, args[1], ResourceSaver.FLAG_COMPRESS)
	print("ACESSORIOS_CORPO ossos=", rig.get_bone_count(), " refeitos=", refitted, " retirados=", retired)
	source.free()
	output.free()
	quit(0 if result == OK else 1)

func _copy_skin(source: MeshInstance3D, target: MeshInstance3D, old: Skeleton3D, rig: Skeleton3D) -> bool:
	if source.skin == null:
		return false
	var skin := Skin.new()
	for index in source.skin.get_bind_count():
		var bone := source.skin.get_bind_name(index)
		if bone.is_empty():
			bone = old.get_bone_name(source.skin.get_bind_bone(index))
		var previous := old.find_bone(bone)
		var current := rig.find_bone(bone)
		if previous < 0 or current < 0:
			return false
		var rest := old.get_bone_global_rest(previous) * source.skin.get_bind_pose(index)
		skin.add_named_bind(bone, rig.get_bone_global_rest(current).affine_inverse() * rest)
	target.mesh = source.mesh
	target.skin = skin
	return true

func _relax(original: ArrayMesh, limit: float) -> ArrayMesh:
	# These pieces have no morphs. Keep their live bone indices and weights.
	if original.get_blend_shape_count() != 0:
		return original
	var mesh := ArrayMesh.new()
	mesh.resource_name = original.resource_name
	for surface in original.get_surface_count():
		var arrays := original.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if not indices.is_empty() and original.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES:
			var neighbors: Array[Dictionary] = []
			for vertex in points.size():
				neighbors.append({})
			for index in range(0, indices.size(), 3):
				var a := indices[index]
				var b := indices[index + 1]
				var c := indices[index + 2]
				neighbors[a][b] = true
				neighbors[a][c] = true
				neighbors[b][a] = true
				neighbors[b][c] = true
				neighbors[c][a] = true
				neighbors[c][b] = true
			var relaxed := points.duplicate()
			for vertex in points.size():
				if neighbors[vertex].is_empty():
					continue
				var center := Vector3.ZERO
				for neighbor in neighbors[vertex]:
					center += points[neighbor]
				var delta := (center / neighbors[vertex].size() - points[vertex]) * 0.4
				relaxed[vertex] += delta.limit_length(limit)
			arrays[Mesh.ARRAY_VERTEX] = relaxed
		mesh.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays,
			[], {}, original.surface_get_format(surface))
		mesh.surface_set_material(surface, original.surface_get_material(surface))
		mesh.surface_set_name(surface, original.surface_get_name(surface))
	return mesh
