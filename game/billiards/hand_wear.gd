extends RefCounted
## The shop's wrist items (gloves, wristbands, watches) made for the sculpted
## hands of the pool table (hands_3p.gd). The shop's own meshes are shaped on
## the avatar's mitten hand, which is not drawn here: gloves and wristbands are
## built over the sculpted hand's own surface, in the same three colors, cuffs,
## stripes and material (spatial_item_panels.gdshader) as in the shop; a watch
## is the shop's own mesh, fitted whole to the thinner wrist.
##
## Lengths are in FP_VIEW_ARM units. Stations along the arm are measured from
## the wrist joint: below 0 up the forearm, above 0 into the hand.
const FP_VIEW_ARM := preload("res://game/avatar/fp_view_arm.gd")
const AVATAR_LOOK := preload("res://game/avatar/avatar_look.gd")
const GLOVES := ["gloves", "gloves_keeper", "glove_golf", "glove_sinuca"]
const WATCHES := ["watch", "watch_round"]
## Items worn on one hand only, the left one (as their shop descriptions say
## and as the first-person hand wears them).
const LEFT_ONLY := ["glove_golf", "glove_sinuca", "watch", "watch_round"]
## Corners around the arm and around a finger.
const RADIAL := 48
const FINGER_RADIAL := 20
## Spacing of the rings along the hand.
const RING_STEP := 0.0025
## Cloth of the glove over the palm and over the fingers.
const PALM_CLOTH := 0.0030
const FINGER_CLOTH := 0.0016
## The goalkeeper's glove is padded: this much thicker.
const KEEPER_PAD := 0.0022
## Where a glove's cuff starts, its cloth, and the band in it (from, to).
const CUFF_FROM := -0.040
## Over a long sleeve the cuff reaches farther up, past the sleeve's end.
const CUFF_OVER_SLEEVE := -0.060
const CUFF_CLOTH := 0.0055
const STRIPE := Vector2(-0.027, -0.013)
const CUFF_TO := -0.002
## Where the goalkeeper's wide cuff ends.
const KEEPER_CUFF_TO := 0.030
## Knuckle pad of the tactical gloves: stations, and how far it rises.
const PAD := Vector2(0.066, 0.089)
const PAD_RISE := 0.0026
## The wristband: from, to, cloth, half width of its middle stripe.
const BAND := Vector2(-0.070, -0.012)
const BAND_CLOTH := 0.0070
const BAND_STRIPE := 0.0080
## Width and height of a rolled hem.
const HEM := 0.0060
const HEM_RISE := 0.0022
## Share of the first phalanx a fingerless glove covers, and of the bare
## fingers' that a bridge glove does.
const FINGERLESS := 0.62
const BRIDGE_HEM := 0.34
## Room between an item and a sleeve under it.
const SLEEVE_ROOM := 0.0020
## Centimeters of sleeve, up from the wrist, that the items lie over.
const SLEEVE_REACH := 7
static var _cache := {}

## Puts item [param part] on [param arm]'s hand (after its setup()).
## [param side] is the hand's fp side (+1 right, -1 left), [param stub] the
## forearm length it is drawn with (update_pose short_forearm). [param sleeve]
## is the radius of the clothes over the forearm by centimeter from the wrist
## (arm_taper.gd cloth_radii, FP_VIEW_ARM units). [param watch] is the shop's
## watch, {mesh, from, axis, up} (arm_taper.gd watch_source).
static func dress(arm: FP_VIEW_ARM, part: String, colors: Array, side: float, stub: float,
		sleeve: PackedFloat32Array = PackedFloat32Array(), watch: Dictionary = {}) -> void:
	if part.is_empty() or (part in LEFT_ONLY and side > 0.0):
		return
	var material := AVATAR_LOOK._panel_material(colors, part)
	if part in WATCHES:
		if not watch.is_empty():
			_put_watch(arm, watch, material, stub, sleeve)
		return
	var glove := part in GLOVES
	_put_shell(arm, part if glove else "wristbands", side, stub, sleeve, material)
	if glove:
		_put_fingers(arm, part, material)

## The drawn hand is skinned with its forearm squeezed to the stub's length:
## the rest height that is drawn at station [param at].
static func rest_y(at: float, stub: float) -> float:
	return at if at >= 0.0 else at * FP_VIEW_ARM.FOREARM_REST_LENGTH / maxf(stub, 0.055)

## The widest the sleeve under the item is (0 on a bare wrist).
static func _sleeve_width(sleeve: PackedFloat32Array) -> float:
	var widest := 0.0
	for i in mini(sleeve.size(), SLEEVE_REACH):
		widest = maxf(widest, sleeve[i])
	return widest

## 0..1 ramp crossing the shader's panel edge (0.5) inside [param span].
static func _within(at: float, span: Vector2) -> float:
	return clampf(minf(at - span.x, span.y - at) / RING_STEP + 0.5, 0.0, 1.0)

## Height of a rolled hem at [param distance] from the item's edge.
static func _hem(distance: float) -> float:
	var x := clampf(distance / HEM, 0.0, 1.0)
	return HEM_RISE * sin(x * PI)

## Cloth thickness (x) and panel colors (y second, z third) and shading (w) of
## [param part] at station [param at], [param dorsal] 0 palm .. 1 back of the hand.
static func _cloth(part: String, at: float, dorsal: float, across: float, from: float) -> Vector4:
	if part == "wristbands":
		var edge := minf(at - BAND.x, BAND.y - at)
		var middle := (BAND.x + BAND.y) * 0.5
		return Vector4(BAND_CLOTH + _hem(edge), _within(at, Vector2(middle - BAND_STRIPE, middle + BAND_STRIPE)),
			1.0 - clampf((edge - HEM) / RING_STEP + 0.5, 0.0, 1.0), 1.0)
	var pad := KEEPER_PAD if part == "gloves_keeper" else 0.0
	var cuff_to := KEEPER_CUFF_TO if part == "gloves_keeper" else CUFF_TO
	var cuff := 1.0 - smoothstep(cuff_to, cuff_to + 0.004, at)
	var out := Vector4(lerpf(PALM_CLOTH, CUFF_CLOTH, cuff) + pad + _hem(at - from), 0.0, 0.0, 1.0)
	# The seam where the cuff meets the hand.
	out.w = 1.0 - 0.35 * exp(-pow((at - cuff_to - 0.004) / 0.0016, 2.0))
	match part:
		"gloves":
			out.y = _within(at, Vector2(-1.0, cuff_to + 0.002))
			out.z = _within(at, STRIPE)
			# Padding over the knuckles, on the back of the hand.
			var on := smoothstep(0.50, 0.62, dorsal) * (1.0 - smoothstep(0.80, 0.90, absf(across)))
			var run := _within(at, PAD) * clampf(on, 0.0, 1.0)
			out.y = maxf(out.y, run)
			out.x += PAD_RISE * smoothstep(PAD.x - 0.002, PAD.x + 0.003, at) * (1.0 - smoothstep(PAD.y - 0.003, PAD.y + 0.002, at)) * on
		"gloves_keeper":
			out.y = _within(at, Vector2(-1.0, cuff_to + 0.002))
			# The light band across the back of the hand.
			out.z = _within(at, Vector2(0.046, 0.060)) * smoothstep(0.50, 0.62, dorsal)
		_:
			out.y = _within(at, STRIPE)
	return out

static func _stations(part: String, cuff_from: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var from := BAND.x if part == "wristbands" else cuff_from
	var to := BAND.y if part == "wristbands" else 0.1065
	var count := ceili((to - from) / RING_STEP)
	for i in count + 1:
		out.append(lerpf(from, to, float(i) / float(count)))
	return out

## The glove's palm and cuff, or the wristband: one shell skinned as the hand.
static func _put_shell(arm: FP_VIEW_ARM, part: String, side: float, stub: float, sleeve: PackedFloat32Array, material: Material) -> void:
	var key := "%s:%.0f:%.3f:%s" % [part, side, stub, sleeve]
	if not _cache.has(key):
		_cache[key] = _shell_mesh(arm, part, side, stub, sleeve)
	var node := MeshInstance3D.new()
	node.name = "ItemPulso"
	node.mesh = _cache[key]
	node.material_override = material
	node.extra_cull_margin = 2.0
	arm._skeleton.add_child(node)
	node.skeleton = NodePath("..")

static func _shell_mesh(arm: FP_VIEW_ARM, part: String, side: float, stub: float, sleeve: PackedFloat32Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var room := _sleeve_width(sleeve)
	var stations := _stations(part, CUFF_OVER_SLEEVE if room > 0.0 else CUFF_FROM)
	# The edges turn inward to the skin: no open rim shows.
	var rows: Array[Vector2] = [Vector2(stations[0], 0.0)]
	for at in stations:
		rows.append(Vector2(at, 1.0))
	if part == "wristbands":
		rows.append(Vector2(stations[stations.size() - 1], 0.0))
	for row in rows:
		var y := rest_y(row.x, stub)
		var cap := 0.0
		if y > 0.100:
			cap = lerpf(0.25, 0.94, clampf((y - 0.100) / 0.007, 0.0, 1.0))
		# The cuff over a sleeve eases back to the hand past the wrist.
		var over := 1.0 - smoothstep(-0.008, 0.012, row.x)
		var to_hand := smoothstep(FP_VIEW_ARM.WRIST_BLEND_MIN, FP_VIEW_ARM.WRIST_BLEND_MAX, y)
		for s in RADIAL:
			var angle := TAU * float(s) / float(RADIAL)
			var point := arm._sample_profile(y, cos(angle), sin(angle), cap)
			var flat := Vector2(point.x, point.z)
			var out := flat.normalized()
			var cloth := _cloth(part, row.x, 0.5 - 0.5 * sin(angle), cos(angle) * side, stations[0])
			var radius := flat.length()
			if room > 0.0:
				radius = lerpf(radius, maxf(radius, room + SLEEVE_ROOM), over)
			radius += cloth.x * row.y
			verts.append(Vector3(out.x * radius, point.y + (cloth.x * smoothstep(0.096, 0.107, y)), out.y * radius))
			colors.append(Color(cloth.y, cloth.z, cloth.w))
			bones.append_array([0, 1, 2, 0])
			weights.append_array([0.0, 1.0 - to_hand, to_hand, 0.0])
	var indices := _grid(rows.size(), RADIAL)
	if part != "wristbands":
		# The knuckles' end is closed: the fingers come out through it.
		var last := (rows.size() - 1) * RADIAL
		verts.append(Vector3(0.0, 0.108 + PALM_CLOTH, 0.001))
		colors.append(Color(0.0, 0.0, 1.0))
		bones.append_array([0, 1, 2, 0])
		weights.append_array([0.0, 0.0, 1.0, 0.0])
		for s in RADIAL:
			indices.append_array([last + s, last + (s + 1) % RADIAL, verts.size() - 1])
	return _mesh(verts, colors, indices, bones, weights)

## The glove's fingers, on each of the hand's phalanxes: all of them (golf,
## goalkeeper), the thumb and index (bridge glove, the others just a hem), or
## none past the first phalanx (tactical).
static func _put_fingers(arm: FP_VIEW_ARM, part: String, material: Material) -> void:
	var pad := KEEPER_PAD if part == "gloves_keeper" else 0.0
	# Order of the knuckles: pinky, ring, middle, index.
	var roots: Array[Node3D] = arm._knuckles.duplicate()
	roots.append(arm._thumb)
	for i in roots.size():
		var whole := part in ["glove_golf", "gloves_keeper"] or (part == "glove_sinuca" and i >= 3)
		var cover := FINGERLESS if part == "gloves" else BRIDGE_HEM
		var bones := roots[i].find_children("*", "MeshInstance3D", true, false)
		for j in bones.size():
			if not bones[j].has_meta("fp_phalanx") or (not whole and j > 0):
				continue
			var shape: Array = bones[j].get_meta("fp_phalanx")
			var node := MeshInstance3D.new()
			node.name = "ItemDedo"
			node.mesh = _finger_mesh(shape, FINGER_CLOTH + pad * 0.6, 1.0 if whole else cover)
			node.material_override = material
			bones[j].get_parent().add_child(node)

static func _finger_mesh(shape: Array, cloth: float, cover: float) -> ArrayMesh:
	var key := "dedo:%s:%.4f:%.2f" % [shape, cloth, cover]
	if _cache.has(key):
		return _cache[key]
	var length: float = shape[0]
	var from: float = shape[1]
	var to: float = shape[2]
	# (height, radius, depth share) from the phalanx's root.
	var rows: Array[Vector2] = []
	for k in range(5, 0, -1):
		var phi := PI * 0.5 * float(k) / 5.0
		rows.append(Vector2(-sin(phi) * (from + cloth), cos(phi) * (from + cloth)))
	if cover < 1.0:
		# Open at the end, with a rolled hem turned in to the skin.
		var end := length * cover
		for k in 13:
			var y := end * float(k) / 12.0
			rows.append(Vector2(y, lerpf(from, to, y / length) + cloth + _hem(end - y) * 0.45))
		rows.append(Vector2(end, lerpf(from, to, cover) * 0.9))
	else:
		for k in 5:
			var u := float(k) / 4.0
			rows.append(Vector2(u * length, lerpf(from, to, u) + cloth))
		var reach := 1.16 if shape[3] else 1.0
		for k in range(1, 6):
			var phi := PI * 0.5 * float(k) / 5.0
			rows.append(Vector2(length + sin(phi) * (to * reach + cloth), cos(phi) * (to + cloth)))
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for row in rows:
		for s in FINGER_RADIAL:
			var angle := TAU * float(s) / float(FINGER_RADIAL)
			var radius := maxf(row.y, 0.0002)
			verts.append(Vector3(cos(angle) * radius, row.x, sin(angle) * radius * 0.94))
			colors.append(Color(0.0, 0.0, 1.0))
	_cache[key] = _mesh(verts, colors, _grid(rows.size(), FINGER_RADIAL))
	return _cache[key]

## The shop's watch, kept whole: its strap takes the width of the wrist (or of
## the sleeve over it) and its case, in proportion, sits on the strap.
static func _put_watch(arm: FP_VIEW_ARM, watch: Dictionary, material: Material, stub: float, sleeve: PackedFloat32Array) -> void:
	var offset := minf(FP_VIEW_ARM.ACCESSORY_OFFSET, stub * 0.58)
	var wrist := arm._forearm_radii(clampf(rest_y(-offset, stub), -0.26, -0.042))
	arm._acc_base_rx = wrist.x
	arm._acc_base_rz = wrist.y
	var room := _sleeve_width(sleeve)
	if room > 0.0:
		wrist = wrist.max(Vector2.ONE * (room + SLEEVE_ROOM))
	var source: ArrayMesh = watch.mesh
	var up: Vector3 = watch.up
	var axis: Vector3 = watch.axis
	var across := axis.cross(up)
	var key := "relogio:%d:%s" % [source.get_instance_id(), wrist]
	if not _cache.has(key):
		var arrays := source.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var low := Vector3.INF
		var high := -Vector3.INF
		for v in vertices.size():
			var local := vertices[v] - (watch.from as Vector3)
			vertices[v] = Vector3(local.dot(across), local.dot(axis), local.dot(up))
			low = low.min(vertices[v])
			high = high.max(vertices[v])
		var half := (high.x - low.x) * 0.5
		var middle := (high.x + low.x) * 0.5
		# The strap is as deep above the bone as below it; the case is over it.
		var top := -low.z
		var strap := WATCH_STRAP
		var size := (wrist.x + strap) / half
		var deep := (wrist.y + strap) / top
		for v in vertices.size():
			var p := vertices[v]
			var on_case := smoothstep(top * 0.5, top, p.z)
			var z := p.z * deep if p.z <= top else top * deep + (p.z - top) * size
			# The case sits on the middle of the wrist; the strap goes around it.
			vertices[v] = Vector3((p.x - middle * (1.0 - on_case)) * size, (p.y - (low.y + high.y) * 0.5) * size, -z)
			vertices[v].x *= -1.0
			var n := normals[v]
			normals[v] = Vector3(-n.dot(across), n.dot(axis), -n.dot(up)).normalized()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_cache[key] = mesh
	var holder := Node3D.new()
	holder.name = "ItemPulso"
	arm.add_child(holder)
	var node := MeshInstance3D.new()
	node.mesh = _cache[key]
	node.material_override = material
	holder.add_child(node)
	arm._wrist_accessory = holder

## The watch strap's thickness over the skin.
const WATCH_STRAP := 0.0030

static func _grid(rows: int, radial: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for r in rows - 1:
		for s in radial:
			var next := (s + 1) % radial
			var a := r * radial + s
			var b := r * radial + next
			indices.append_array([a, b, a + radial, b, b + radial, a + radial])
	return indices

static func _mesh(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array,
		bones := PackedInt32Array(), weights := PackedFloat32Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = FP_VIEW_ARM._compute_smooth_normals(verts, indices)
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if not bones.is_empty():
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
