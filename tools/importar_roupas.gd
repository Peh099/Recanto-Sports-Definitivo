extends SceneTree
## Turns the clothing and sneakers built by tools/blender/build_roupas.py into
## skinned meshes the game loads: game/avatar/roupas/<part>.res, and
## game/avatar/roupas/roupas.json listing each part and the bones its
## vertices follow (in the order of the vertices' bone indices).
##
## Each vertex is taken to its rest position in the skeleton's space (the
## base athlete's, as the hair cuts and head items), so the game binds every
## bone with its inverse rest (game/avatar/avatar_look.gd). Surfaces keep
## their material names (Item_A..Item_D, which the game tints) and the vertex
## colors (seams, quilting, stitching).
##
## Usage: godot --headless --path . -s tools/importar_roupas.gd [-- <fonte.glb> <pasta> <lista.json>]
## (after `godot --headless --path . --import` has imported the .glb). With
## arguments it imports another set built the same way, e.g. the futebol
## gear: -- res://game/avatar/futebol/futebol.glb res://game/avatar/futebol res://game/avatar/futebol/futebol.json
## Design record: design/atleta-chibi-plano.md.

var SOURCE := "res://game/avatar/roupas/roupas.glb"
var TARGET_DIR := "res://game/avatar/roupas"
var LIST := "res://game/avatar/roupas/roupas.json"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3:
		SOURCE = args[0]
		TARGET_DIR = args[1]
		LIST = args[2]
	var root := (load(SOURCE) as PackedScene).instantiate()
	var failed := 0
	var listed := {}
	for node in root.find_children("Item__*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var part := String(mi.name).trim_prefix("Item__")
		var skeleton := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if skeleton == null or mi.skin == null:
			push_error("%s sem esqueleto ou pele" % part)
			failed += 1
			continue
		var to_root := _to_root(skeleton, root)
		# Skin bind -> bone name, and the rest transform of each bind.
		var names: Array[String] = []
		var rest: Array[Transform3D] = []
		for i in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(i)
			var bone_name := String(mi.skin.get_bind_name(i))
			if bone_name.is_empty() and bone >= 0:
				bone_name = skeleton.get_bone_name(bone)
			if bone < 0:
				bone = skeleton.find_bone(bone_name)
			names.append(bone_name)
			rest.append(to_root * skeleton.get_bone_global_rest(bone) * mi.skin.get_bind_pose(i))
		var out := ArrayMesh.new()
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / maxi(verts.size(), 1)
			for i in verts.size():
				# Rest pose: the bind of the vertex's strongest bone.
				var strongest := 0
				for k in per:
					if weights[i * per + k] > weights[i * per + strongest]:
						strongest = k
				var xform: Transform3D = rest[bones[i * per + strongest]]
				verts[i] = xform * verts[i]
				normals[i] = (xform.basis * normals[i]).normalized()
			var clean := []
			clean.resize(Mesh.ARRAY_MAX)
			clean[Mesh.ARRAY_VERTEX] = verts
			clean[Mesh.ARRAY_NORMAL] = normals
			clean[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
			clean[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
			clean[Mesh.ARRAY_BONES] = bones
			clean[Mesh.ARRAY_WEIGHTS] = weights
			var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clean, [], {}, flags)
			var source := mi.mesh.surface_get_material(s)
			var material := StandardMaterial3D.new()
			material.resource_name = source.resource_name if source != null else "Item_A"
			out.surface_set_material(s, material)
		var path := TARGET_DIR.path_join(part + ".res")
		var err := ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
		listed[part] = names
		print("ROUPA %s ossos=%d bounds=%s save=%s" % [part, names.size(), out.get_aabb(), error_string(err)])
		failed += int(err != OK)
	var file := FileAccess.open(LIST, FileAccess.WRITE)
	file.store_string(JSON.stringify(listed, "\t", true) + "\n")
	file.close()
	root.free()
	quit(1 if failed > 0 else 0)


func _to_root(node: Node3D, root: Node) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	while current != root and current != null:
		if current is Node3D:
			xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform
