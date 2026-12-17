extends RefCounted
## Longer arms on the imported athlete, baked into the model itself: the
## skinned meshes (body, sleeves, gloves, wristbands...) are stretched evenly
## along the upper arm and the forearm, the hand and the fingers only move
## with the wrist (same size), and the skeleton's elbow and wrist rests move
## out to match, with the skin's bind poses following them. Unlike the old
## joint offset (only the elbow and wrist regions stretched), the whole arm
## grows like the sculpt would.
##
## The factor is the project setting recanto/avatar/comprimento_braco (1 = the
## sculpted arm). Baked meshes and skins are cached per source resource, so
## every athlete after the first only swaps resources.

## Bones whose vertices stretch along the upper arm (shoulder → elbow).
const UPPER := ["UpperArm", "UpperArmTwist", "ShoulderSupport"]
## Bones whose vertices move with the elbow and stretch along the forearm.
const FOREARM := ["Forearm", "ForearmTwist"]
## Bones that only move with the elbow joint.
const ELBOW := ["ElbowBlend"]
## Bones that only move with the wrist (the hand keeps its size).
const HAND := ["Hand", "WristBlend", "Fingers1", "Fingers2", "Thumb"]
## Bones whose rest offset from the parent is lengthened (the joints).
const JOINTS := ["Forearm", "ElbowBlend", "ForearmTwist", "Hand", "WristBlend"]
const SIDES := [".R", ".L"]
## Tops worn over the waistband (wardrobe_layers.gd OUTER_TOPS; listed here
## because that script loads this one).
const OUTER_TOPS := ["top_hoodie", "top_bomber", "top_varsity", "top_puffer", "top_windbreaker",
	"top_crewneck", "top_oversized", "top_sinuca", "top_sinuca_torneio", "top_sinuca_casual",
	"top_sinuca_street", "top_natal_sueter", "top_natal_papai", "top_natal_pinheiro",
	"top_colete_tech", "top_jaqueta_track"]
const BUILD := preload("res://game/avatar/athlete_build.gd")

static var _mesh_cache := {}
static var _skin_cache := {}

## Arm length relative to the sculpted model (project setting).
static func factor() -> float:
	return maxf(1.0, float(ProjectSettings.get_setting("recanto/avatar/comprimento_braco", 1.0)))

## Factor already baked into [param skeleton] (1 = sculpted arm).
static func baked(skeleton: Skeleton3D) -> float:
	return float(skeleton.get_meta("arm_baked", 1.0)) if skeleton != null else 1.0

## Lengthens the skeleton's arm joints once (rest offsets × factor) and bakes
## every visible skinned mesh under [param avatar]. Safe to call again: the
## skeleton is changed only the first time, meshes only once each.
static func apply(avatar: Node3D, skeleton: Skeleton3D, k := -1.0) -> void:
	if skeleton == null:
		return
	if k < 0.0:
		k = factor()
	if not skeleton.has_meta("arm_baked"):
		skeleton.set_meta("arm_sculpt_joints", sculpt_joints(skeleton))
		var rests: Array[Transform3D] = []
		for bone in skeleton.get_bone_count():
			rests.append(skeleton.get_bone_global_rest(bone))
		skeleton.set_meta("arm_sculpt_rests", rests)
		if k > 1.0001:
			for suffix in SIDES:
				for name in JOINTS:
					var bone := skeleton.find_bone(name + suffix)
					if bone < 0:
						continue
					var rest := skeleton.get_bone_rest(bone)
					rest.origin *= k
					skeleton.set_bone_rest(bone, rest)
					skeleton.set_bone_pose_position(bone, rest.origin)
		_move_joints(skeleton, rests, BUILD.amount())
		skeleton.set_meta("arm_baked", k)
	bake_meshes(avatar, skeleton)

## Moves every joint with the athlete's build (athlete_build.gd), so the skin
## baked with the same map stays on its bones.
static func _move_joints(skeleton: Skeleton3D, sculpt: Array[Transform3D], weight: float) -> void:
	if weight <= 0.0:
		return
	var moved: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		var rest := skeleton.get_bone_global_rest(bone)
		rest.origin += BUILD.shift(BUILD.region(skeleton.get_bone_name(bone)), sculpt[bone].origin, weight)
		moved.append(rest)
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		var local := moved[bone] if parent < 0 else moved[parent].affine_inverse() * moved[bone]
		skeleton.set_bone_rest(bone, local)
		skeleton.set_bone_pose_position(bone, local.origin)

## Separate wardrobe meshes are authored against the sculpted rest, even when
## they are installed after the avatar skeleton has already been lengthened.
static func sculpt_rest(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var rests: Array = skeleton.get_meta("arm_sculpt_rests", [])
	return rests[bone] if bone < rests.size() else skeleton.get_bone_global_rest(bone)

## The mesh of [param instance] as sculpted (before any bake): heights read
## from it are the rest heights the shaders compare with.
static func sculpt_mesh(instance: MeshInstance3D) -> Mesh:
	return instance.get_meta("sculpt_mesh", instance.mesh) as Mesh

## Bakes the visible skinned meshes of [param avatar] that are not baked yet
## (hidden wardrobe pieces are baked when they first show up). Returns how
## many meshes were baked now.
static func bake_meshes(avatar: Node3D, skeleton: Skeleton3D) -> int:
	if avatar == null or skeleton == null or not skeleton.has_meta("arm_baked"):
		return 0
	var k := baked(skeleton)
	var count := 0
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.has_meta("arm_baked") or not _shown(instance, avatar):
			continue
		instance.set_meta("arm_baked", k)
		if (k <= 1.0001 and BUILD.amount() <= 0.0) or instance.skin == null or not instance.mesh is ArrayMesh:
			continue
		if _bake_instance(instance, skeleton, k):
			count += 1
	return count

## Visible up to [param avatar] (works before the avatar enters the tree).
static func _shown(node: Node3D, avatar: Node3D) -> bool:
	var at: Node = node
	while at != null:
		if at is Node3D and not (at as Node3D).visible:
			return false
		if at == avatar:
			return true
		at = at.get_parent()
	return true

## World-free joint positions of the sculpted arms in skeleton space:
## {".R": [shoulder, elbow, wrist], ".L": [...]}.
static func sculpt_joints(skeleton: Skeleton3D) -> Dictionary:
	var out := {}
	for suffix in SIDES:
		var upper := skeleton.find_bone("UpperArm" + suffix)
		var lower := skeleton.find_bone("Forearm" + suffix)
		var hand := skeleton.find_bone("Hand" + suffix)
		if mini(upper, mini(lower, hand)) < 0:
			continue
		out[suffix] = [skeleton.get_bone_global_rest(upper).origin,
			skeleton.get_bone_global_rest(lower).origin, skeleton.get_bone_global_rest(hand).origin]
	return out

## Displacement (mesh space) that the bake gives a point skinned only to a
## bone of [param kind] ("upper", "forearm", "elbow", "hand"), for the arm
## [param joints] = [shoulder, elbow, wrist] (mesh space) and factor [param k].
## Pure, so the tests can check the shape of the stretch.
static func displacement(kind: String, point: Vector3, joints: Array, k: float) -> Vector3:
	var shoulder: Vector3 = joints[0]
	var elbow: Vector3 = joints[1]
	var wrist: Vector3 = joints[2]
	var grow := k - 1.0
	match kind:
		"upper":
			var length := shoulder.distance_to(elbow)
			var along := shoulder.direction_to(elbow)
			return along * clampf((point - shoulder).dot(along), 0.0, length) * grow
		"forearm":
			var length := elbow.distance_to(wrist)
			var along := elbow.direction_to(wrist)
			return (elbow - shoulder) * grow + along * clampf((point - elbow).dot(along), 0.0, length) * grow
		"elbow":
			return (elbow - shoulder) * grow
		"hand":
			return (wrist - shoulder) * grow
	return Vector3.ZERO

## Kind of [param bone_name] for displacement() and the arm side suffix, or
## ["", ""] for a bone the bake leaves alone.
static func classify(bone_name: String) -> Array:
	for suffix in SIDES:
		if not bone_name.ends_with(suffix):
			continue
		var base := bone_name.trim_suffix(suffix)
		if base in UPPER:
			return ["upper", suffix]
		if base in FOREARM:
			return ["forearm", suffix]
		if base in ELBOW:
			return ["elbow", suffix]
		if base in HAND:
			return ["hand", suffix]
	return ["", ""]

static func _bind_bone_name(skin: Skin, skeleton: Skeleton3D, index: int) -> String:
	var name := String(skin.get_bind_name(index))
	if name.is_empty():
		var bone := skin.get_bind_bone(index)
		if bone >= 0 and bone < skeleton.get_bone_count():
			name = skeleton.get_bone_name(bone)
	return name

static func _bake_instance(instance: MeshInstance3D, skeleton: Skeleton3D, k: float) -> bool:
	var skin := instance.skin
	var mesh := instance.mesh as ArrayMesh
	# Per bind: its kind and side; the mesh ↔ skeleton relation from any bind.
	var kinds: Array = []
	var bind_bones: Array[int] = []
	var any_arm := false
	var mesh_from_skeleton := Transform3D.IDENTITY
	var found_relation := false
	for i in skin.get_bind_count():
		var name := _bind_bone_name(skin, skeleton, i)
		var kind := classify(name)
		kind.append(BUILD.region(name))
		kinds.append(kind)
		if kind[0] != "":
			any_arm = true
		var bone := skeleton.find_bone(name)
		bind_bones.append(bone)
		if bone >= 0 and not found_relation and kind[0] == "":
			mesh_from_skeleton = (sculpt_rest(skeleton, bone) * skin.get_bind_pose(i)).affine_inverse()
			found_relation = true
	if not any_arm and BUILD.amount() <= 0.0:
		return false
	if not found_relation:
		for i in bind_bones.size():
			var bone := bind_bones[i]
			if bone >= 0:
				mesh_from_skeleton = (sculpt_rest(skeleton, bone) * skin.get_bind_pose(i)).affine_inverse()
				found_relation = true
				break
	if not found_relation:
		return false
	var sculpt: Dictionary = skeleton.get_meta("arm_sculpt_joints", {})
	var joints := {}
	for suffix in sculpt:
		var list: Array = []
		for p in sculpt[suffix]:
			list.append(mesh_from_skeleton * (p as Vector3))
		joints[suffix] = list
	var skin_key := "%d:%d:%.4f" % [skin.get_instance_id(), mesh_from_skeleton.origin.length() * 1000.0, k]
	var mesh_key := "%d:%d:%.4f" % [mesh.get_instance_id(), skin.get_instance_id(), k]
	if not _skin_cache.has(skin_key):
		_skin_cache[skin_key] = _baked_skin(skin, bind_bones, skeleton)
	if not _mesh_cache.has(mesh_key):
		_mesh_cache[mesh_key] = _baked_mesh(mesh, kinds, joints, k, mesh_from_skeleton, String(instance.name).trim_prefix("Item__"))
	instance.set_meta("sculpt_mesh", mesh)
	instance.skin = _skin_cache[skin_key]
	instance.mesh = _mesh_cache[mesh_key]
	return true

static func _baked_skin(skin: Skin, bind_bones: Array[int], skeleton: Skeleton3D) -> Skin:
	var out := skin.duplicate() as Skin
	for i in out.get_bind_count():
		var bone := bind_bones[i]
		if bone < 0:
			continue
		var original := sculpt_rest(skeleton, bone)
		var current := skeleton.get_bone_global_rest(bone)
		if not current.is_equal_approx(original):
			# Preserve the bind's rest-space relation even for helper and finger
			# bones whose displacement depends on their full parent chain.
			out.set_bind_pose(i, current.affine_inverse() * original * skin.get_bind_pose(i))
	return out

static func _displace(vertices: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, per: int, kinds: Array, joints: Dictionary, k: float, out: PackedVector3Array, mesh_from_skeleton: Transform3D, piece := "") -> void:
	var build := BUILD.amount()
	var outer_top := piece in OUTER_TOPS
	var to_skeleton := mesh_from_skeleton.affine_inverse()
	for v in out.size():
		var p := vertices[v]
		var shift := Vector3.ZERO
		# One shift per region of the build, whatever the number of bones.
		var regions := {}
		for slot in per:
			var w := weights[v * per + slot]
			if w <= 0.0:
				continue
			var bind := bones[v * per + slot]
			if bind < 0 or bind >= kinds.size():
				continue
			var kind: Array = kinds[bind]
			if build > 0.0:
				regions[kind[2]] = float(regions.get(kind[2], 0.0)) + w
			if kind[0] == "" or not joints.has(kind[1]):
				continue
			shift += displacement(kind[0], p, joints[kind[1]], k) * w
		for where: String in regions:
			shift += mesh_from_skeleton.basis * BUILD.shift(where, to_skeleton * p, build) * float(regions[where])
		if outer_top and regions.has("body"):
			shift += mesh_from_skeleton.basis * Vector3(0.0, BUILD.hem_drop((to_skeleton * p).y) * float(regions["body"]), 0.0)
		if piece == "top_tank":
			shift += mesh_from_skeleton.basis * Vector3(0.0, BUILD.strap_drop(to_skeleton * p), 0.0)
		out[v] = out[v] + shift

static func _baked_mesh(mesh: ArrayMesh, kinds: Array, joints: Dictionary, k: float, mesh_from_skeleton: Transform3D, piece := "") -> ArrayMesh:
	var out := ArrayMesh.new()
	out.blend_shape_mode = mesh.blend_shape_mode
	for b in mesh.get_blend_shape_count():
		out.add_blend_shape(mesh.get_blend_shape_name(b))
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var blends := mesh.surface_get_blend_shape_arrays(s)
		var format := mesh.surface_get_format(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_BONES] != null and arrays[Mesh.ARRAY_WEIGHTS] != null:
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / maxi(vertices.size(), 1)
			var moved := vertices.duplicate()
			_displace(vertices, bones, weights, per, kinds, joints, k, moved, mesh_from_skeleton, piece)
			arrays[Mesh.ARRAY_VERTEX] = moved
			if piece == "top_hoodie" and arrays[Mesh.ARRAY_COLOR] != null:
				var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
				var to_skeleton := mesh_from_skeleton.affine_inverse()
				for v in colors.size():
					colors[v].r = minf(colors[v].r, BUILD.rib_limit(to_skeleton * vertices[v]))
				arrays[Mesh.ARRAY_COLOR] = colors
			# Blend shapes hold absolute positions: they move the same way.
			for b in blends.size():
				var shape: Array = blends[b]
				var shape_vertices: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
				if shape_vertices.size() == vertices.size():
					var shape_moved := shape_vertices.duplicate()
					_displace(vertices, bones, weights, per, kinds, joints, k, shape_moved, mesh_from_skeleton, piece)
					shape[Mesh.ARRAY_VERTEX] = shape_moved
		var flags := format & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_USES_EMPTY_VERTEX_ARRAY)
		for custom in 4:
			flags |= format & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM_BASE + custom * Mesh.ARRAY_FORMAT_CUSTOM_BITS))
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arrays, blends, {}, flags)
		out.surface_set_material(s, mesh.surface_get_material(s))
		out.surface_set_name(s, mesh.surface_get_name(s))
	for meta in mesh.get_meta_list():
		out.set_meta(meta, mesh.get_meta(meta))
	out.resource_name = mesh.resource_name
	return out
