extends SceneTree
## Rebuilds the chibi athlete's skeleton to match the current athlete rig, then
## saves it as a standalone scene.
##
## game/avatar/athlete_motion.gd rotates bones in model space and assumes every
## bone rest has an identity rotation, the old rig's 20 bones in their order.
## The Blender exporter writes bone-aligned rests instead, so this tool:
##   1. reads each bone's global rest position from the imported GLB,
##   2. builds a new Skeleton3D with identity rests in the old rig's order,
##   3. recomputes skin binds so the mesh is unchanged at rest,
##   4. saves res://game/avatar/atleta_chibi.scn.
##
## Usage: godot --headless --path . -s tools/normalize_atleta_chibi.gd [-- <source.glb> <target.scn>]
## Without arguments it normalizes the procedural chibi.
## Design record: design/atleta-chibi-plano.md, Etapa 1.

const DEFAULT_SOURCE := "res://game/avatar/atleta_chibi.glb"
const DEFAULT_TARGET := "res://game/avatar/atleta_chibi.scn"
## Bone order and parents of the old rig (atleta_experimental.glb).
const BONES := [
	["Hips", ""], ["Spine", "Hips"], ["Chest", "Spine"], ["Head", "Chest"],
	["UpperArm.L", "Chest"], ["Forearm.L", "UpperArm.L"], ["Hand.L", "Forearm.L"],
	["WristBlend.L", "Forearm.L"], ["ElbowBlend.L", "UpperArm.L"],
	["UpperArm.R", "Chest"], ["Forearm.R", "UpperArm.R"], ["Hand.R", "Forearm.R"],
	["WristBlend.R", "Forearm.R"], ["ElbowBlend.R", "UpperArm.R"],
	["Thigh.L", "Hips"], ["Shin.L", "Thigh.L"], ["Foot.L", "Shin.L"],
	["Thigh.R", "Hips"], ["Shin.R", "Thigh.R"], ["Foot.R", "Shin.R"],
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var source_path: String = args[0] if args.size() > 0 else DEFAULT_SOURCE
	var target_path: String = args[1] if args.size() > 1 else DEFAULT_TARGET
	var source := (load(source_path) as PackedScene).instantiate() as Node3D
	var old := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# Skeleton space of the import, expressed in the scene root.
	var to_root := _transform_to(old, source)

	var root := Node3D.new()
	root.name = "AtletaChibi"
	var rig := Skeleton3D.new()
	rig.name = "Skeleton3D"
	root.add_child(rig)
	rig.owner = root

	var global_rest := {}
	for entry in BONES:
		var index := old.find_bone(entry[0])
		if index < 0:
			push_error("missing bone %s" % entry[0])
			quit(1)
			return
		global_rest[entry[0]] = to_root * old.get_bone_global_rest(index).origin
	for entry in BONES:
		var bone := rig.add_bone(entry[0])
		var parent_name: String = entry[1]
		var origin: Vector3 = global_rest[entry[0]]
		if parent_name != "":
			rig.set_bone_parent(bone, rig.find_bone(parent_name))
			origin -= global_rest[parent_name]
		rig.set_bone_rest(bone, Transform3D(Basis(), origin))
	rig.reset_bone_poses()

	var report := []
	for node in old.find_children("*", "MeshInstance3D", true, false):
		var source_mesh := node as MeshInstance3D
		if source_mesh.skin == null:
			push_error("%s is not skinned" % source_mesh.name)
			quit(1)
			return
		var skin := Skin.new()
		for b in source_mesh.skin.get_bind_count():
			var name := String(source_mesh.skin.get_bind_name(b))
			if name.is_empty():
				name = old.get_bone_name(source_mesh.skin.get_bind_bone(b))
			var old_index := old.find_bone(name)
			# Rest result of this bind in the old skeleton: G_old * B_old.
			var rest_result := old.get_bone_global_rest(old_index) * source_mesh.skin.get_bind_pose(b)
			var new_global := Transform3D(Basis(), global_rest[name])
			skin.add_named_bind(name, new_global.affine_inverse() * to_root * rest_result)
		var part := MeshInstance3D.new()
		part.name = _clean_name(source_mesh.name)
		part.mesh = source_mesh.mesh
		part.skin = skin
		rig.add_child(part)
		part.owner = root
		part.skeleton = part.get_path_to(rig)
		report.append("%s(%d binds)" % [part.name, skin.get_bind_count()])

	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, target_path, ResourceSaver.FLAG_COMPRESS)
	print("NORMALIZED bones=%d parts=%s save=%s" % [rig.get_bone_count(), report, error_string(err)])
	for entry in BONES:
		var i := rig.find_bone(entry[0])
		print("  %s rest=%s" % [entry[0], rig.get_bone_rest(i).origin.snapped(Vector3.ONE * 0.001)])
	root.free()
	source.free()
	quit(0 if err == OK else 1)


func _transform_to(node: Node3D, ancestor: Node) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	while current != ancestor and current != null:
		if current is Node3D:
			xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform


func _clean_name(value: StringName) -> String:
	var text := String(value)
	var dot := text.find(".")
	return text.substr(0, dot) if dot > 0 else text
