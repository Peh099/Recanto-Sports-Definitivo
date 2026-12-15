extends RefCounted
## Prepares the avatar's arms for the sculpted hands of hands_3p.gd (pool
## table only): the old mitten hand is cut out of the body mesh (and of the
## clothes and items over it) and the arm, from below the shoulder to the
## wrist, becomes one round, even tube centered on its bones: the upper arm
## keeps about its own width down to the elbow, the forearm starts there at
## the same width and narrows gently to the sculpted hand's wrist (the cartoon
## forearm, wide and flat toward the old mitten, is gone), then, hidden in the
## sculpted wrist, to a thin end. The sculpted wrist comes out of it with no
## step: the surfaces cross there. Across the elbow the skin passes evenly
## from the upper arm's bone to the forearm's, so a bent elbow is a round arc.
##
## Works on the rest mesh (skeleton space, measured at world scale so the tube
## is round in the world), once per mesh resource (cached). Beyond HAND_FREE
## the arm moves with the forearm bone only (the old hand's, wrist helper's,
## fingers' and thumb's weights go to it).

## Share of the upper arm (shoulder 0, elbow 1) from which its skin eases
## into the tube, and where it is fully round (the shoulder keeps its shape).
const UPPER_FROM := 0.22
const UPPER_ROUND := 0.45
## The upper arm's tube radius (m, world): its own mean width, kept in this range.
const UPPER_RADIUS_MIN := 0.041
const UPPER_RADIUS_MAX := 0.047
## Beyond this share of the forearm the old hand bones no longer move the arm.
const HAND_FREE := 0.40
## Half the width (share of the forearm) of the elbow's bend band: across it
## the skin passes evenly from the upper arm to the forearm, so the bent
## elbow is a round arc instead of a point sticking out behind it.
const ELBOW_BEND := 0.40
## The tube's radius at the elbow (m, world), where both parts meet.
const ELBOW_RADIUS := 0.041
## The tube's radius where the sculpted hand's forearm stub ends inside it
## (hands_3p.gd STUB): a little wider than that stub (about 0.035 m).
const MID_RADIUS := 0.037
const MID_SHARE := 0.66
## Radius (m, world) the forearm ends in at the wrist: inside the sculpted
## wrist (hands_3p.gd, at least 0.029 m).
const WRIST_RADIUS := 0.020
## Clothes and items stay this much (share) outside the skin while rounding.
const CLOTH_ROOM := 0.12
## Most a sleeve stands off the rounded arm, as a share of the arm's radius.
const CLOTH_ROOM_MAX := 1.6
const HAND_BONES := ["Hand", "WristBlend", "Fingers1", "Fingers2", "Thumb"]
const ARM_BONES := ["Forearm", "ForearmTwist", "ElbowBlend", "WristBlend", "Hand", "Fingers1", "Fingers2", "Thumb"]
const UPPER_BONES := ["UpperArm"]
static var _cache := {}

## Rounds every skinned mesh of [param model] whose skin has the arm bones.
## [param skeleton] gives the rest pose and the world scale.
static func apply(model: Node, skeleton: Skeleton3D) -> void:
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	var body: MeshInstance3D = null
	for mesh: MeshInstance3D in meshes:
		if String(mesh.name) == "Corpo":
			body = mesh
	if body == null or body.skin == null or not body.mesh is ArrayMesh:
		return
	var profiles := {}
	for suffix in [".L", ".R"]:
		profiles[suffix] = {
			"upper": _profile(body, skeleton, "UpperArm" + suffix, "Forearm" + suffix, _group(body.skin, suffix, UPPER_BONES)),
			"fore": _profile(body, skeleton, "Forearm" + suffix, "Hand" + suffix, _group(body.skin, suffix, ARM_BONES)),
		}
	for mesh: MeshInstance3D in meshes:
		if mesh.skin == null or not mesh.mesh is ArrayMesh:
			continue
		var key := "%d:%d" % [mesh.mesh.get_instance_id(), mesh.skin.get_instance_id()]
		if not _cache.has(key):
			_cache[key] = _taper(mesh, profiles, mesh == body)
		if _cache[key] != null:
			mesh.mesh = _cache[key]

## A limb segment's frame, from bone [param from] to bone [param to] (mesh
## space scaled as in the world, [param from] at the origin), and its skin's
## ring centers and mean radius by share of it, from the body mesh vertices
## mostly on [param group].
static func _profile(body: MeshInstance3D, skeleton: Skeleton3D, from: String, to: String, group: Array) -> Dictionary:
	if skeleton.find_bone(from) < 0 or skeleton.find_bone(to) < 0 or group.is_empty():
		return {}
	var scale := Basis.from_scale(skeleton.global_basis.get_scale())
	var start := scale * skeleton.get_bone_global_rest(skeleton.find_bone(from)).origin
	var end := scale * skeleton.get_bone_global_rest(skeleton.find_bone(to)).origin
	var bind := Transform3D(scale, -start)
	var axis := (end - start).normalized()
	var length := start.distance_to(end)
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var sums := {}
	var points := {}
	for v in vertices.size():
		if _weight(arrays, v, group) < 0.5:
			continue
		var local := bind * vertices[v]
		var bin := clampi(int(round(local.dot(axis) / length * 20.0)), 0, 20)
		var radial := local - axis * local.dot(axis)
		sums[bin] = (sums.get(bin, Vector3.ZERO) as Vector3) + radial
		if not points.has(bin):
			points[bin] = []
		points[bin].append(radial)
	var radii := []
	for bin in 21:
		var radius := 0.0
		if points.has(bin):
			var center: Vector3 = sums[bin] / float(points[bin].size())
			for p: Vector3 in points[bin]:
				radius += p.distance_to(center)
			radius /= float(points[bin].size())
		radii.append(radius)
	# Fill empty bins from the nearest filled one.
	for bin in 21:
		if not points.has(bin):
			for step in range(1, 21):
				var near := -1
				for other in [bin - step, bin + step]:
					if other >= 0 and other <= 20 and points.has(other):
						near = other
						break
				if near >= 0:
					radii[bin] = radii[near]
					break
	return {"bind": bind, "axis": axis, "length": length, "radii": radii}

## The forearm tube's radius at share [param t] of the forearm.
static func tube_radius(t: float) -> float:
	if t <= MID_SHARE:
		return lerpf(ELBOW_RADIUS, MID_RADIUS, smoothstep(0.0, MID_SHARE, t))
	return lerpf(MID_RADIUS, WRIST_RADIUS, smoothstep(MID_SHARE, 1.0, t))

## The upper arm tube's radius at share [param t] of the upper arm, for an
## arm whose own mean width there is [param own].
static func upper_radius(own: float, t: float) -> float:
	var even := clampf(own, UPPER_RADIUS_MIN, UPPER_RADIUS_MAX)
	return lerpf(even, ELBOW_RADIUS, smoothstep(0.55, 1.0, t))

static func _sample(list: Array, t: float):
	var x := clampf(t, 0.0, 1.0) * 20.0
	var i := mini(int(floor(x)), 19)
	return lerp(list[i], list[i + 1], x - float(i))

static func _taper(mesh: MeshInstance3D, profiles: Dictionary, skin_surface: bool) -> ArrayMesh:
	var original := mesh.mesh as ArrayMesh
	var skin := mesh.skin
	var binds := _binds(skin)
	var result := ArrayMesh.new()
	result.blend_shape_mode = original.blend_shape_mode
	for shape in original.get_blend_shape_count():
		result.add_blend_shape(original.get_blend_shape_name(shape))
	var changed := false
	for surface in original.get_surface_count():
		var arrays := original.surface_get_arrays(surface)
		var shapes := original.surface_get_blend_shape_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var bones = arrays[Mesh.ARRAY_BONES]
		var weights = arrays[Mesh.ARRAY_WEIGHTS]
		var cut := {}
		if bones != null and weights != null and not vertices.is_empty():
			var stride: int = bones.size() / vertices.size()
			for suffix in [".L", ".R"]:
				var fore_profile: Dictionary = profiles[suffix].fore
				var upper_profile: Dictionary = profiles[suffix].upper
				if fore_profile.is_empty() or upper_profile.is_empty() or not binds.has("Forearm" + suffix) or not binds.has("UpperArm" + suffix):
					continue
				var forearm: int = binds["Forearm" + suffix]
				var upper: int = binds["UpperArm" + suffix]
				var hand_group := _group(skin, suffix, HAND_BONES)
				var fore_group := _group(skin, suffix, ARM_BONES)
				var upper_group := _group(skin, suffix, UPPER_BONES)
				var elbow_group := fore_group + upper_group
				var own_upper := float(_sample(upper_profile.radii, 0.5))
				for v in vertices.size():
					var on_fore := _weight(arrays, v, fore_group)
					var on_upper := _weight(arrays, v, upper_group)
					if on_fore + on_upper < 0.5:
						continue
					var in_upper := on_upper > on_fore
					var profile: Dictionary = upper_profile if in_upper else fore_profile
					var bind: Transform3D = profile.bind
					var axis: Vector3 = profile.axis
					var length: float = profile.length
					var local := bind * vertices[v]
					var along := local.dot(axis)
					var t := along / length
					var s := 1.0
					var round_radius := ELBOW_RADIUS
					if in_upper:
						if t <= UPPER_FROM:
							continue
						s = smoothstep(UPPER_FROM, UPPER_ROUND, t)
						round_radius = upper_radius(own_upper, t)
					elif t > 0.0:
						round_radius = tube_radius(t)
					var radial := local - axis * along
					var natural: float = _sample(profile.radii, t)
					var length_now := radial.length()
					var wanted := lerpf(length_now, round_radius, s)
					if not skin_surface:
						# Keep the cloth's own room over the skin as it rounds. The skin's
						# width is floored at the tube's: where few body vertices lie on
						# the bone it measures near zero, and the room would fling the
						# sleeve away (a hoodie's, by 17 units).
						var room := clampf(length_now / maxf(natural, round_radius), 1.0 + CLOTH_ROOM, CLOTH_ROOM_MAX)
						wanted = lerpf(length_now, round_radius * room, s)
					var direction := radial / length_now if length_now > 0.000001 else Vector3.ZERO
					# Round about the bones' line (the upper arm easing into it). Past
					# the wrist the forearm ends; the elbow's tip keeps its place.
					var moved := axis * (along if in_upper else minf(along, length)) + direction * wanted
					var unbind := bind.affine_inverse()
					var position := unbind * moved
					var shift := position - vertices[v]
					vertices[v] = position
					for shape in shapes.size():
						var shape_vertices: PackedVector3Array = shapes[shape][Mesh.ARRAY_VERTEX]
						shape_vertices[v] += shift
						shapes[shape][Mesh.ARRAY_VERTEX] = shape_vertices
					if not normals.is_empty() and direction != Vector3.ZERO:
						var outward := (unbind.basis * direction).normalized()
						normals[v] = normals[v].lerp(outward, s).normalized()
					if _weight(arrays, v, hand_group) >= 0.5:
						cut[v] = true
					changed = true
					# Share of the forearm this vertex is at (behind the elbow < 0).
					var fore_local: Vector3 = fore_profile.bind * position
					var fore_t: float = fore_local.dot(fore_profile.axis) / float(fore_profile.length)
					if absf(fore_t) < ELBOW_BEND:
						_bend(bones, weights, stride, v, elbow_group, upper, forearm, smoothstep(-ELBOW_BEND, ELBOW_BEND, fore_t))
					if in_upper or t <= HAND_FREE:
						continue
					# Toward the wrist the arm follows the forearm only.
					var moved_weight := 0.0
					for k in stride:
						if int(bones[v * stride + k]) in hand_group:
							moved_weight += float(weights[v * stride + k])
							weights[v * stride + k] = 0.0
					if moved_weight > 0.0:
						var placed := false
						for k in stride:
							if int(bones[v * stride + k]) == forearm:
								weights[v * stride + k] += moved_weight
								placed = true
								break
						if not placed:
							for k in stride:
								if float(weights[v * stride + k]) <= 0.0:
									bones[v * stride + k] = forearm
									weights[v * stride + k] = moved_weight
									break
			arrays[Mesh.ARRAY_VERTEX] = vertices
			if not normals.is_empty():
				arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_BONES] = bones
			arrays[Mesh.ARRAY_WEIGHTS] = weights
		# The old hand is cut out: triangles whose corners all were the hand's.
		if not cut.is_empty() and arrays[Mesh.ARRAY_INDEX] != null:
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var kept := PackedInt32Array()
			for i in range(0, indices.size(), 3):
				if cut.has(indices[i]) and cut.has(indices[i + 1]) and cut.has(indices[i + 2]):
					continue
				kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
			arrays[Mesh.ARRAY_INDEX] = kept
		arrays[Mesh.ARRAY_TANGENT] = null
		var flags := original.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays, shapes, {}, flags)
		result.surface_set_material(surface, original.surface_get_material(surface))
		result.surface_set_name(surface, original.surface_get_name(surface))
	if not changed:
		return null
	result.custom_aabb = original.custom_aabb
	for meta in original.get_meta_list():
		result.set_meta(meta, original.get_meta(meta))
	return result

## Gives vertex [param v]'s arm weight (bones in [param group]) to the upper
## arm and the forearm, [param share] of it to the forearm.
static func _bend(bones, weights, stride: int, v: int, group: Array, upper: int, forearm: int, share: float) -> void:
	var total := 0.0
	for k in stride:
		if int(bones[v * stride + k]) in group:
			total += float(weights[v * stride + k])
			weights[v * stride + k] = 0.0
	var parts := [[upper, total * (1.0 - share)], [forearm, total * share]]
	for part in parts:
		for k in stride:
			if float(weights[v * stride + k]) <= 0.0:
				bones[v * stride + k] = int(part[0])
				weights[v * stride + k] = float(part[1])
				break

static func _weight(arrays: Array, v: int, group: Array) -> float:
	var bones = arrays[Mesh.ARRAY_BONES]
	var weights = arrays[Mesh.ARRAY_WEIGHTS]
	if bones == null or weights == null:
		return 0.0
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var stride: int = bones.size() / maxi(vertices.size(), 1)
	return _weight_raw(bones, weights, stride, v, group)

static func _weight_raw(bones, weights, stride: int, v: int, group: Array) -> float:
	var total := 0.0
	for k in stride:
		if int(bones[v * stride + k]) in group:
			total += float(weights[v * stride + k])
	return total

static func _binds(skin: Skin) -> Dictionary:
	var binds := {}
	for index in skin.get_bind_count():
		binds[String(skin.get_bind_name(index))] = index
	return binds

## Bind indices of [param names] + [param suffix] in [param skin].
static func _group(skin: Skin, suffix: String, names: Array) -> Array:
	var binds := _binds(skin)
	var group := []
	for name in names:
		if binds.has(name + suffix):
			group.append(int(binds[name + suffix]))
	return group
