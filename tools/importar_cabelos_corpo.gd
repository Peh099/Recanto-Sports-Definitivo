extends SceneTree
## Turns the hair cuts built by tools/blender/build_cabelos_corpo.py into
## skinned meshes the game loads: game/avatar/cabelos/<cut>.res, every vertex
## weighted to bone 0 (Head) of the base athlete's skeleton.
##
## The cuts are modelled on the base body in its rest pose, so their vertices
## are already in skeleton space (game/avatar/avatar_look.gd binds them with the
## Head bone's inverse rest).
##
## Usage: godot --headless --path . -s tools/importar_cabelos_corpo.gd
## Design record: design/atleta-chibi-plano.md.

const SOURCE := "res://game/avatar/cabelos/cabelos_corpo.glb"
const TARGET_DIR := "res://game/avatar/cabelos"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var source := args[0] if args.size() == 2 else SOURCE
	var target := args[1] if args.size() == 2 else TARGET_DIR
	var root := (load(source) as PackedScene).instantiate()
	var failed := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var xform := _to_root(mi, root)
		var out := ArrayMesh.new()
		out.blend_shape_mode = mi.mesh.blend_shape_mode
		for i in mi.mesh.get_blend_shape_count():
			out.add_blend_shape(mi.mesh.get_blend_shape_name(i))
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
			# Root-to-tip shading baked by build_cabelos_corpo.py (multiplied by the hair color).
			clean[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
			# Rest position for the hair shader (game/avatar/spatial_athlete_hair.gdshader):
			# UV = (x, height), UV2 = (forward, 0). Headwear cuts the hair above its brim line.
			var rest_uv := PackedVector2Array()
			var rest_uv2 := PackedVector2Array()
			for vertex in verts:
				rest_uv.append(Vector2(vertex.x, vertex.y))
				rest_uv2.append(Vector2(vertex.z, 0.0))
			clean[Mesh.ARRAY_TEX_UV] = rest_uv
			clean[Mesh.ARRAY_TEX_UV2] = rest_uv2
			clean[Mesh.ARRAY_BONES] = bones
			clean[Mesh.ARRAY_WEIGHTS] = weights
			var blends := mi.mesh.surface_get_blend_shape_arrays(s)
			for shape in blends:
				var shape_vertices: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
				var shape_normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
				for i in shape_vertices.size():
					shape_vertices[i] = xform * shape_vertices[i]
				for i in shape_normals.size():
					shape_normals[i] = (xform.basis * shape_normals[i]).normalized()
				shape[Mesh.ARRAY_VERTEX] = shape_vertices
				shape[Mesh.ARRAY_NORMAL] = shape_normals
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clean, blends)
		var path := target.path_join(String(mi.name) + ".res")
		var err := ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
		print("CABELO %s bounds=%s save=%s" % [mi.name, out.get_aabb(), error_string(err)])
		failed += int(err != OK)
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
