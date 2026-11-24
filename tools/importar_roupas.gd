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
## Vertices over a hand also follow the finger bones the game's athlete has
## (Fingers1, Fingers2, Thumb: tools/adicionar_dedos_atleta.gd), so a glove
## bends with the fingers.
##
## Usage: godot --headless --path . -s tools/importar_roupas.gd [-- <fonte.glb> <pasta> <lista.json>]
## (after `godot --headless --path . --import` has imported the .glb). With
## arguments it imports another set built the same way, e.g. the futebol
## gear: -- res://game/avatar/futebol/futebol.glb res://game/avatar/futebol res://game/avatar/futebol/futebol.json
## Design record: design/atleta-chibi-plano.md.

## The finger bones the game's athlete has (tools/adicionar_dedos_atleta.gd):
## a piece over the hand (a glove, a cuff) follows them as the body does.
const FINGERS := preload("res://tools/adicionar_dedos_atleta.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")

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
			var hands := {}
			for side in [1.0, -1.0]:
				var suffix := ".R" if side > 0.0 else ".L"
				var hand := names.find("Hand" + suffix)
				if hand >= 0:
					hands[side] = {"hand": hand, "forearm": names.find("Forearm" + suffix),
						"at": (to_root * skeleton.get_bone_global_rest(skeleton.find_bone("Hand" + suffix))).origin}
			# Only a piece over the fingers follows them (a glove): a sleeve's cuff
			# near the thumb would be dragged by it into frayed points.
			if not _covers_fingers(verts, bones, weights, per, rest, hands):
				hands = {}
			for i in verts.size():
				# Rest pose: the bind of the vertex's strongest bone.
				var strongest := 0
				for k in per:
					if weights[i * per + k] > weights[i * per + strongest]:
						strongest = k
				var xform: Transform3D = rest[bones[i * per + strongest]]
				verts[i] = xform * verts[i]
				normals[i] = (xform.basis * normals[i]).normalized()
				_finger_weights(i, per, verts[i], bones, weights, names, hands)
			var clean := []
			clean.resize(Mesh.ARRAY_MAX)
			clean[Mesh.ARRAY_VERTEX] = verts
			clean[Mesh.ARRAY_NORMAL] = normals
			clean[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
			clean[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
			clean[Mesh.ARRAY_BONES] = bones
			clean[Mesh.ARRAY_WEIGHTS] = weights
			# The uniform's jerseys carry their rest position in two UV layers
			# (tools/blender/build_golas.py): kept for its cloth shader.
			for layer in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				if arrays[layer] != null and not (arrays[layer] as PackedVector2Array).is_empty():
					clean[layer] = arrays[layer]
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


## How far past the wrist (m, along the fingers) a piece must reach to be
## over the fingers.
const FINGERS_REACH := 0.025

## Whether some vertex of the surface lies past the wrist toward the
## fingertips ([param verts] in the glTF's bind space, as read).
func _covers_fingers(verts: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array,
		per: int, rest: Array[Transform3D], hands: Dictionary) -> bool:
	for i in verts.size():
		var strongest := 0
		for k in per:
			if weights[i * per + k] > weights[i * per + strongest]:
				strongest = k
		var at: Vector3 = rest[bones[i * per + strongest]] * verts[i]
		for side in hands:
			var local: Vector3 = at - hands[side].at
			if side < 0.0:
				local.x = -local.x
			if local.dot(MOTION.HAND_FINGERS) > FINGERS_REACH:
				return true
	return false

## Splits the hand weight of vertex [param i] onto the finger bones (and the
## thumb, which also takes part of the forearm's), with the rules of
## tools/adicionar_dedos_atleta.gd; new bone names are appended to
## [param names]. [param at]: the vertex in the skeleton's rest space.
func _finger_weights(i: int, per: int, at: Vector3, bones: PackedInt32Array, weights: PackedFloat32Array,
		names: Array[String], hands: Dictionary) -> void:
	var influences := {}
	for k in per:
		if weights[i * per + k] > 0.0:
			influences[bones[i * per + k]] = float(influences.get(bones[i * per + k], 0.0)) + weights[i * per + k]
	var modified := false
	for side in hands:
		var hand: int = hands[side].hand
		var forearm: int = hands[side].forearm
		if not influences.has(hand) and not influences.has(forearm):
			continue
		var local: Vector3 = at - hands[side].at
		if side < 0.0:
			local.x = -local.x
		var along := local.dot(MOTION.HAND_FINGERS)
		var across := local.dot(MOTION.HAND_ACROSS)
		var hand_weight: float = influences.get(hand, 0.0)
		var forearm_weight: float = influences.get(forearm, 0.0)
		var thumb := smoothstep(FINGERS.THUMB_ACROSS - FINGERS.THUMB_BLEND, FINGERS.THUMB_ACROSS + FINGERS.THUMB_BLEND, across) \
			* (1.0 - smoothstep(FINGERS.THUMB_REACH - FINGERS.BLEND, FINGERS.THUMB_REACH + FINGERS.BLEND, along))
		var thumb_from_forearm := thumb * smoothstep(FINGERS.THUMB_WRIST - FINGERS.BLEND, FINGERS.THUMB_WRIST + FINGERS.BLEND, along)
		var thumb_weight := thumb * hand_weight + thumb_from_forearm * forearm_weight
		var rest := hand_weight * (1.0 - thumb)
		var second := smoothstep(FINGERS.MIDDLE - FINGERS.BLEND, FINGERS.MIDDLE + FINGERS.BLEND, along)
		var first := smoothstep(FINGERS.KNUCKLE - FINGERS.BLEND, FINGERS.KNUCKLE + FINGERS.BLEND, along) * (1.0 - second)
		if is_zero_approx(thumb_weight) and is_zero_approx(rest * (first + second)):
			continue
		var suffix := ".R" if side > 0.0 else ".L"
		var split := {hand: rest * (1.0 - first - second)}
		for pair in [["Fingers1", rest * first], ["Fingers2", rest * second], ["Thumb", thumb_weight]]:
			var name: String = pair[0] + suffix
			if names.find(name) < 0:
				names.append(name)
			split[names.find(name)] = pair[1]
		influences.erase(hand)
		if forearm_weight > 0.0:
			influences[forearm] = forearm_weight * (1.0 - thumb_from_forearm)
		for bone in split:
			if split[bone] > 0.0001:
				influences[bone] = float(influences.get(bone, 0.0)) + split[bone]
		modified = true
	if not modified:
		return
	var pairs := []
	for bone in influences:
		pairs.append([bone, influences[bone]])
	pairs.sort_custom(func(a, b): return a[1] > b[1])
	pairs = pairs.slice(0, per)
	var total := 0.0
	for pair in pairs:
		total += pair[1]
	for k in per:
		bones[i * per + k] = int(pairs[k][0]) if k < pairs.size() else 0
		weights[i * per + k] = float(pairs[k][1]) / total if k < pairs.size() and total > 0.0 else 0.0

func _to_root(node: Node3D, root: Node) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	while current != root and current != null:
		if current is Node3D:
			xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform
