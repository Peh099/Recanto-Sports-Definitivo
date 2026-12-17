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
## Long sleeves narrow, across this share of the forearm, to a cuff this far
## (m, world) from the bone, just off the sculpted wrist; its folds spread
## this much farther.
const CUFF_SHARE := Vector2(0.50, 0.74)
const CUFF_RADIUS := 0.0385
const CUFF_FOLD := 0.0035
const HAND_BONES := ["Hand", "WristBlend", "Fingers1", "Fingers2", "Thumb"]
const ARM_BONES := ["Forearm", "ForearmTwist", "ElbowBlend", "WristBlend", "Hand", "Fingers1", "Fingers2", "Thumb"]
const UPPER_BONES := ["UpperArm"]
const TWIST_BONE := "UpperArmTwist"
## The avatar's own wrist items, shaped on the mitten hand: not drawn here, the
## sculpted hands wear theirs (hand_wear.gd).
const WRIST_ITEMS := ["Item__gloves", "Item__gloves_keeper", "Item__glove_golf", "Item__glove_sinuca",
	"Item__wristbands", "Item__watch", "Item__watch_round"]
## The compression sleeve, rebuilt over the tube: from this share of the upper
## arm to this share of the forearm, this far (m, world) off the skin; its hems
## (width, rise) and its stripe (distance above the elbow, half width).
const SLEEVE_ITEM := "Item__sleeve_arm"
const SLEEVE_FROM := 0.46
const SLEEVE_TO := 0.94
const SLEEVE_GAP := 0.0030
const SLEEVE_ELBOW := 0.0035
const SLEEVE_HEM := Vector2(0.016, 0.0016)
const SLEEVE_STRIPE := Vector2(0.030, 0.011)
const SLEEVE_STEP := 0.004
const SLEEVE_RADIAL := 40
## The captain's armband keeps its own shape, drawn in to this far (m, world)
## off the arm or the shirt's sleeve under it.
const ARMBAND_ITEM := "Item__armband_captain"
const ARMBAND_GAP := 0.0025
## Its thickness, as a share of the shop's (made for a thicker arm).
const ARMBAND_THIN := 0.45
const ARMBAND_SECTORS := 36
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
		profiles[suffix]["twist"] = _twist(body, profiles[suffix].upper, suffix)
	for mesh: MeshInstance3D in meshes:
		if mesh.skin == null or not mesh.mesh is ArrayMesh:
			continue
		if String(mesh.name) in WRIST_ITEMS:
			mesh.hide()
			continue
		if String(mesh.name) == ARMBAND_ITEM:
			continue
		if String(mesh.name) == SLEEVE_ITEM:
			_put_sleeve(mesh, skeleton, profiles[".R"])
			continue
		var key := "%d:%d" % [mesh.mesh.get_instance_id(), mesh.skin.get_instance_id()]
		if not _cache.has(key):
			_cache[key] = _taper(mesh, profiles, mesh == body)
		if _cache[key] != null:
			mesh.mesh = _cache[key]
	# Last: it goes over the shirt's sleeve, rounded by now.
	for mesh: MeshInstance3D in meshes:
		if String(mesh.name) == ARMBAND_ITEM and mesh.visible and mesh.mesh is ArrayMesh:
			_fit_armband(mesh, meshes, skeleton, profiles[".L"])

## Mean weight the arm's skin gives to the upper arm's twist bone, by share of
## the upper arm (20ths; past the elbow too, up to 1.5): what is made to lie on
## the skin follows it with the same share, or the skin comes out through it.
static func _twist(body: MeshInstance3D, upper: Dictionary, suffix: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(31)
	var group := _group(body.skin, suffix, [TWIST_BONE])
	if upper.is_empty() or group.is_empty():
		return out
	var near := _group(body.skin, suffix, UPPER_BONES + [TWIST_BONE, "Forearm", "ElbowBlend"])
	var counts := PackedInt32Array()
	counts.resize(out.size())
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for v in vertices.size():
		if _weight(arrays, v, near) < 0.5:
			continue
		var t: float = ((upper.bind as Transform3D) * vertices[v]).dot(upper.axis) / float(upper.length)
		var bin := int(round(t * 20.0))
		if bin >= 0 and bin < out.size():
			out[bin] += _weight(arrays, v, group)
			counts[bin] += 1
	for bin in out.size():
		if counts[bin] > 0:
			out[bin] /= counts[bin]
		elif bin > 0:
			out[bin] = out[bin - 1]
	return out

static func _twist_at(twist: PackedFloat32Array, t: float) -> float:
	var x := clampf(t * 20.0, 0.0, twist.size() - 1.001)
	var i := int(x)
	return lerpf(twist[i], twist[i + 1], x - i)

## The compression sleeve as a tube over the rounded arm, with its rolled hems
## and stripe, bending with the same weights as the skin under it.
static func _put_sleeve(mesh: MeshInstance3D, skeleton: Skeleton3D, profile: Dictionary) -> void:
	if profile.upper.is_empty() or profile.fore.is_empty():
		return
	var upper: Dictionary = profile.upper
	var fore: Dictionary = profile.fore
	var own := float(_sample(upper.radii, 0.5))
	var key := "manguito:%.4f:%.4f:%.4f:%s" % [upper.length, fore.length, own, upper.axis]
	if not _cache.has(key):
		var elbow: Vector3 = (upper.bind as Transform3D).affine_inverse() * (upper.axis * upper.length)
		var unscale := (upper.bind as Transform3D).basis.inverse()
		var from: float = -(1.0 - SLEEVE_FROM) * upper.length
		var to: float = SLEEVE_TO * fore.length
		var rows := []
		var count := ceili((to - from) / SLEEVE_STEP)
		for i in count + 1:
			rows.append([lerpf(from, to, float(i) / float(count)), 1.0])
		# The edges turn inward to the skin: no open rim shows.
		rows.push_front([from, 0.0])
		rows.append([to, 0.0])
		var verts := PackedVector3Array()
		var colors := PackedColorArray()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for row in rows:
			var at: float = row[0]
			var along: Vector3 = upper.axis if at < 0.0 else fore.axis
			# The rings turn evenly from one part to the other across the elbow.
			var turn := smoothstep(-ELBOW_BEND, ELBOW_BEND, at / fore.length)
			var normal := (upper.axis as Vector3).slerp(fore.axis, turn).normalized()
			var side := normal.cross(Vector3.FORWARD).normalized()
			var other := normal.cross(side)
			var radius: float = upper_radius(own, 1.0 + at / upper.length) if at < 0.0 else tube_radius(minf(at / fore.length, MID_SHARE))
			var edge := minf(at - from, to - at)
			var hem := clampf(edge / SLEEVE_HEM.x, 0.0, 1.0)
			# A little more room in the crook of the bent elbow.
			radius += SLEEVE_ELBOW * (1.0 - smoothstep(0.0, ELBOW_BEND, absf(at) / float(fore.length))) * float(row[1])
			radius += (SLEEVE_GAP + SLEEVE_HEM.y * sin(hem * PI)) * float(row[1])
			var band := clampf((SLEEVE_STRIPE.y - absf(at + SLEEVE_STRIPE.x)) / SLEEVE_STEP + 0.5, 0.0, 1.0)
			var trim := clampf((SLEEVE_HEM.x - edge) / SLEEVE_STEP + 0.5, 0.0, 1.0)
			var twist := _twist_at(profile.twist, 1.0 + at / float(upper.length))
			for s in SLEEVE_RADIAL:
				var angle := TAU * float(s) / float(SLEEVE_RADIAL)
				var point := along * at + (side * cos(angle) + other * sin(angle)) * radius
				verts.append(elbow + unscale * point)
				colors.append(Color(trim, band, 1.0))
				var share := smoothstep(-ELBOW_BEND, ELBOW_BEND, point.dot(fore.axis) / float(fore.length))
				bones.append_array([0, 1, 2, 0])
				weights.append_array([(1.0 - twist) * (1.0 - share), (1.0 - twist) * share, twist, 0.0])
		var indices := PackedInt32Array()
		for r in rows.size() - 1:
			for s in SLEEVE_RADIAL:
				var a := r * SLEEVE_RADIAL + s
				var b := r * SLEEVE_RADIAL + (s + 1) % SLEEVE_RADIAL
				indices.append_array([a, b, a + SLEEVE_RADIAL, b, b + SLEEVE_RADIAL, a + SLEEVE_RADIAL])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = _outward_normals(verts, indices)
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = indices
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_cache[key] = made
	var material := mesh.get_active_material(0)
	var skin := Skin.new()
	for bone in ["UpperArm.R", "Forearm.R", TWIST_BONE + ".R"]:
		skin.add_named_bind(bone, skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse())
	mesh.mesh = _cache[key]
	mesh.skin = skin
	mesh.set_surface_override_material(0, material)

static func _outward_normals(verts: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0, indices.size(), 3):
		var a := verts[indices[i]]
		var face := (verts[indices[i + 2]] - a).cross(verts[indices[i + 1]] - a) * 1000.0
		for k in 3:
			normals[indices[i + k]] += face
	for v in normals.size():
		normals[v] = normals[v].normalized()
	return normals

## Draws the armband in around the arm, its thickness, rims and the C kept:
## each vertex keeps its height over the band's inner face.
static func _fit_armband(mesh: MeshInstance3D, meshes: Array, skeleton: Skeleton3D, profile: Dictionary) -> void:
	var upper: Dictionary = profile.upper
	if upper.is_empty():
		return
	var arrays := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bind: Transform3D = upper.bind
	var axis: Vector3 = upper.axis
	var side := axis.cross(Vector3.FORWARD).normalized()
	var other := axis.cross(side)
	var local := PackedVector3Array()
	var low := Vector3.INF
	var high := -Vector3.INF
	for v in vertices:
		var p := bind * v
		var q := Vector3(p.dot(side), p.dot(axis), p.dot(other))
		local.append(q)
		low = low.min(q)
		high = high.max(q)
	var middle := (low + high) * 0.5
	var inner := PackedFloat32Array()
	inner.resize(ARMBAND_SECTORS)
	inner.fill(INF)
	for q in local:
		# (Not by its rims, which roll in toward the arm.)
		if absf(q.y - middle.y) > (high.y - low.y) * 0.25:
			continue
		var flat := Vector2(q.x - middle.x, q.z - middle.z)
		var sector := posmod(int(round(flat.angle() / TAU * ARMBAND_SECTORS)), ARMBAND_SECTORS)
		inner[sector] = minf(inner[sector], flat.length())
	# What it goes around: the arm, or the widest the shirt's sleeve is there.
	var around := 0.0
	var own := float(_sample(upper.radii, 0.5))
	for i in 5:
		around = maxf(around, upper_radius(own, lerpf(low.y, high.y, i / 4.0) / float(upper.length)))
	for cloth: MeshInstance3D in meshes:
		if cloth == mesh or not cloth.visible or cloth.skin == null or not String(cloth.name).begins_with("Item__top_"):
			continue
		around = maxf(around, _widest(cloth, bind, axis, _group(cloth.skin, ".L", UPPER_BONES), low.y, high.y))
	around += ARMBAND_GAP
	for v in vertices.size():
		var q := local[v]
		var flat := Vector2(q.x - middle.x, q.z - middle.z)
		var x := fposmod(flat.angle() / TAU * ARMBAND_SECTORS, ARMBAND_SECTORS)
		var i := int(x) % ARMBAND_SECTORS
		var face := lerpf(inner[i], inner[(i + 1) % ARMBAND_SECTORS], x - floorf(x))
		var moved := flat.normalized() * (around + maxf(0.0, flat.length() - face) * ARMBAND_THIN)
		vertices[v] = bind.affine_inverse() * (side * moved.x + axis * q.y + other * moved.y)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TANGENT] = null
	# The band is stiff: all of it follows the arm as the skin at its middle.
	var twist := _twist_at(profile.twist, middle.y / float(upper.length))
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for v in vertices.size():
		bones.append_array([0, 1, 0, 0])
		weights.append_array([1.0 - twist, twist, 0.0, 0.0])
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var fitted := ArrayMesh.new()
	fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := mesh.get_active_material(0)
	var skin := Skin.new()
	for bone in ["UpperArm.L", TWIST_BONE + ".L"]:
		skin.add_named_bind(bone, skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse())
	mesh.skin = skin
	mesh.mesh = fitted
	mesh.set_surface_override_material(0, material)

## The farthest [param cloth] drawn on bones [param group] stands from the
## line [param axis], between [param from] and [param to] along it (m, world).
static func _widest(cloth: MeshInstance3D, bind: Transform3D, axis: Vector3, group: Array, from: float, to: float) -> float:
	var widest := 0.0
	for surface in cloth.mesh.get_surface_count():
		var arrays := cloth.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in vertices.size():
			var p := bind * vertices[v]
			var at := p.dot(axis)
			if at >= from and at <= to and _weight(arrays, v, group) >= 0.5:
				widest = maxf(widest, (p - axis * at).length())
	return widest

## How far (m, world) the clothes drawn on the [param suffix] forearm stand
## from its bone, by centimeter up from the wrist (0 where it is bare).
static func cloth_radii(model: Node, skeleton: Skeleton3D, suffix: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(10)
	var scale := skeleton.global_basis.get_scale()
	var elbow := skeleton.get_bone_global_rest(skeleton.find_bone("Forearm" + suffix)).origin * scale
	var wrist := skeleton.get_bone_global_rest(skeleton.find_bone("Hand" + suffix)).origin * scale
	var up_arm := wrist.direction_to(elbow)
	for cloth: MeshInstance3D in model.find_children("Item__*", "MeshInstance3D", true, false):
		if not cloth.visible or cloth.skin == null or not cloth.mesh is ArrayMesh or String(cloth.name) in WRIST_ITEMS:
			continue
		var group := _group(cloth.skin, suffix, ["Forearm"])
		if group.is_empty():
			continue
		for surface in cloth.mesh.get_surface_count():
			var arrays := cloth.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in vertices.size():
				var p := vertices[v] * scale - wrist
				var at := p.dot(up_arm)
				var bin := int(at / 0.01)
				# (At the wrist itself lie the corners of the old hand, cut out.)
				if at < 0.001 or bin >= out.size() or _weight(arrays, v, group) < 0.5:
					continue
				out[bin] = maxf(out[bin], (p - up_arm * at).length())
	return out

## The worn shop watch [param part] for hand_wear.gd: its mesh and the frame of
## the forearm it is made on (from the elbow, along it, and out of the back of
## the hand). Empty when it is not a watch.
static func watch_source(model: Node, skeleton: Skeleton3D, part: String) -> Dictionary:
	if not part in ["watch", "watch_round"]:
		return {}
	var mesh := model.find_child("Item__" + part, true, false) as MeshInstance3D
	if mesh == null or not mesh.mesh is ArrayMesh:
		return {}
	var from := skeleton.get_bone_global_rest(skeleton.find_bone("Forearm.L")).origin
	var axis := from.direction_to(skeleton.get_bone_global_rest(skeleton.find_bone("Hand.L")).origin)
	return {"mesh": mesh.get_meta("wardrobe_base_mesh", mesh.mesh), "from": from, "axis": axis,
		"up": (Vector3.UP - axis * axis.y).normalized()}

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
						if not in_upper:
							# A long sleeve closes evenly on the sculpted wrist, instead of
							# sinking into it with the skin's hidden end.
							var close := CUFF_RADIUS + CUFF_FOLD * inverse_lerp(1.0 + CLOTH_ROOM, CLOTH_ROOM_MAX, room)
							wanted = lerpf(wanted, close, smoothstep(CUFF_SHARE.x, CUFF_SHARE.y, t))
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
