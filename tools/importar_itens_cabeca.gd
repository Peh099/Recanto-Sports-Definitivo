extends SceneTree
## Turns the head and face items built by tools/blender/build_itens_cabeca.py
## and the back items of tools/blender/build_costas.py (backpack, sling bag,
## wings) into skinned meshes the game loads: game/avatar/itens/<part>.res, every
## vertex on one bone of the base athlete (Head, or the one in BONES), and
## game/avatar/itens/itens.json listing each part and its bone.
##
## The items are modelled on the base body in its rest pose, so their vertices
## are already in skeleton space (game/avatar/avatar_look.gd binds them with
## the bone's inverse rest, as the hair cuts). Surfaces keep their material
## names (Item_A..Item_E, which the game tints) and the vertex colors (seams
## and stitching, multiplied with the tint).
##
## Usage: godot --headless --path . -s tools/importar_itens_cabeca.gd
## (after `godot --headless --path . --import` has imported the .glb).
## Design record: design/atleta-chibi-plano.md.

const SOURCES := ["res://game/avatar/itens/itens_cabeca.glb", "res://game/avatar/itens/itens_costas.glb"]
const TARGET_DIR := "res://game/avatar/itens"
const LIST := "res://game/avatar/itens/itens.json"
## Items that follow another bone than Head (the same as BONES in the script).
const BONES := {"headphones": "Chest", "backpack": "Chest", "duffel": "Chest", "wings_feather": "Chest", "wings_bat": "Chest"}


func _initialize() -> void:
	var failed := 0
	var listed := {}
	for source_path in SOURCES:
		failed += _import(source_path, listed)
	var file := FileAccess.open(LIST, FileAccess.WRITE)
	file.store_string(JSON.stringify(listed, "\t", true) + "\n")
	file.close()
	quit(1 if failed > 0 else 0)


func _import(source_path: String, listed: Dictionary) -> int:
	var root := (load(source_path) as PackedScene).instantiate()
	var failed := 0
	for node in root.find_children("Item__*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var part := String(mi.name).trim_prefix("Item__")
		var xform := _to_root(mi, root)
		var out := ArrayMesh.new()
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var bones := PackedInt32Array()
			var weights := PackedFloat32Array()
			for i in verts.size():
				verts[i] = xform * verts[i]
				normals[i] = (xform.basis * normals[i]).normalized()
				bones.append_array([0, 0, 0, 0])
				weights.append_array([1.0, 0.0, 0.0, 0.0])
			var clean := []
			clean.resize(Mesh.ARRAY_MAX)
			clean[Mesh.ARRAY_VERTEX] = verts
			clean[Mesh.ARRAY_NORMAL] = normals
			clean[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
			clean[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
			clean[Mesh.ARRAY_BONES] = bones
			clean[Mesh.ARRAY_WEIGHTS] = weights
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clean)
			var source := mi.mesh.surface_get_material(s)
			var material := StandardMaterial3D.new()
			material.resource_name = source.resource_name if source != null else "Item_A"
			out.surface_set_material(s, material)
		var path := TARGET_DIR.path_join(part + ".res")
		var err := ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
		listed[part] = BONES.get(part, "Head")
		print("ITEM %s bone=%s surfaces=%d bounds=%s save=%s" % [part, listed[part], out.get_surface_count(), out.get_aabb(), error_string(err)])
		failed += int(err != OK)
	root.free()
	return failed


func _to_root(node: Node3D, root: Node) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	while current != root and current != null:
		if current is Node3D:
			xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform
