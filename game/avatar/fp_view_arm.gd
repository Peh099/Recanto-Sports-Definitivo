extends Node3D
## Sculpted, articulated first-person hand seamlessly skinned to its forearm and
## upper arm, with detailed fitted wrist accessories (digital/analog watches,
## striped wristbands, gloves) and smooth pose/finger easing.

const UPPER_REST_LENGTH := 0.35
const FOREARM_REST_LENGTH := 0.35
const ELBOW_BLEND_HALF := 0.065
const WRIST_BLEND_MIN := -0.038
const WRIST_BLEND_MAX := 0.024
const ACCESSORY_OFFSET := 0.064

var _side := 1.0
var _wrist_offset := 0.070
var _skeleton: Skeleton3D
var _arm_mesh: MeshInstance3D
var _wrist_accessory: Node3D
var _palm_accessory: MeshInstance3D
var _hand_node: Node3D
var _knuckles: Array[Node3D] = []
var _middle_joints: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _thumb := Node3D.new()
var _thumb_tip := Node3D.new()
var _skin: Material
var _acc_base_rx := 0.043
var _acc_base_rz := 0.036
## Thin wrist-sized forearm and upper arm, tapering thinner toward the elbow:
## for a hand drawn on another arm's wrist (billiards hands_3p.gd), its short
## forearm stub comes out of that arm with no visible step. Set before setup().
var narrow_forearm := false

# Smoothed orientation and finger state so transitions between dribble, shot,
# pass, defense, and release never snap in a single frame.
var _has_pose := false
var _smooth_hand_q := Quaternion.IDENTITY
var _smooth_forearm_q := Quaternion.IDENTITY
var _smooth_upper_q := Quaternion.IDENTITY
var _curl_now := 0.24
var _spread_now := 0.45

func setup(side: float, wrist_offset: float, skin: Material, hand_node: Node3D,
		wrist_part := "", wrist_colors: Array = []) -> void:
	_side = 1.0 if side >= 0.0 else -1.0
	_wrist_offset = wrist_offset
	_skin = skin
	_hand_node = hand_node
	_build_skinned_arm_palm()
	_build_fingers()
	if not wrist_part.is_empty():
		_build_wrist_accessory(wrist_part, wrist_colors)
	_apply_finger_rotations(_curl_now, _spread_now)

func set_skin(skin: Material) -> void:
	_skin = skin
	if _arm_mesh != null:
		_arm_mesh.material_override = skin
	if _hand_node != null:
		for child in _hand_node.find_children("*", "MeshInstance3D", true, false):
			if child.get_meta("fp_finger_part", false):
				(child as MeshInstance3D).material_override = skin

func set_visible_parts(show_hand: bool, show_forearm: bool) -> void:
	visible = show_hand
	if _arm_mesh != null:
		_arm_mesh.visible = show_hand
	if _wrist_accessory != null:
		_wrist_accessory.visible = show_hand and show_forearm
	if _palm_accessory != null:
		_palm_accessory.visible = show_hand
	if _hand_node != null:
		for k in _knuckles:
			k.visible = show_hand
		_thumb.visible = show_hand

func update_pose(shoulder: Vector3, elbow: Vector3, wrist: Vector3, hand_basis: Basis,
		forearm_visible: bool, short_forearm := 0.0, dt := 0.0) -> void:
	if _skeleton == null:
		return
	var target_h_basis := hand_basis.orthonormalized()
	var f_from := elbow
	var f_delta := wrist - f_from
	var f_len := f_delta.length()
	var f_dir := f_delta / f_len if f_len > 0.0001 else target_h_basis.y
	if not forearm_visible:
		f_len = 0.045
		f_from = wrist - f_dir * f_len
	elif short_forearm > 0.0:
		f_len = maxf(short_forearm, 0.055)
		f_from = wrist - f_dir * f_len
	else:
		f_len = maxf(f_len, 0.08)

	var target_h_q := target_h_basis.get_rotation_quaternion().normalized()
	var target_f_basis := (Basis(Quaternion(target_h_basis.y, f_dir)) * target_h_basis).orthonormalized()
	var target_f_q := target_f_basis.get_rotation_quaternion().normalized()

	var u_from := shoulder
	var u_delta := f_from - u_from
	var u_len := u_delta.length()
	var u_dir := u_delta / u_len if u_len > 0.0001 else f_dir
	if not forearm_visible or short_forearm > 0.0:
		u_len = 0.04
		u_dir = f_dir
		u_from = f_from - u_dir * u_len
	else:
		u_len = maxf(u_len, 0.08)
	var target_u_basis := (Basis(Quaternion(target_f_basis.y, u_dir)) * target_f_basis).orthonormalized()
	var target_u_q := target_u_basis.get_rotation_quaternion().normalized()

	if not _has_pose or dt <= 0.0:
		_smooth_hand_q = target_h_q
		_smooth_forearm_q = target_f_q
		_smooth_upper_q = target_u_q
		_has_pose = true
	else:
		var rot_blend := 1.0 - exp(-24.0 * dt)
		_smooth_hand_q = _smooth_hand_q.slerp(target_h_q, rot_blend).normalized()
		_smooth_forearm_q = _smooth_forearm_q.slerp(target_f_q, rot_blend).normalized()
		_smooth_upper_q = _smooth_upper_q.slerp(target_u_q, rot_blend).normalized()

	var h_basis := Basis(_smooth_hand_q).orthonormalized()
	# Keep forearm +Y aligned to elbow->wrist while preserving smooth roll.
	var raw_f := Basis(_smooth_forearm_q).orthonormalized()
	var forearm_basis := (Basis(Quaternion(raw_f.y, f_dir)) * raw_f).orthonormalized()
	var raw_u := Basis(_smooth_upper_q).orthonormalized()
	var upper_basis := (Basis(Quaternion(raw_u.y, u_dir)) * raw_u).orthonormalized()

	# Sync _hand_node basis with the smoothed hand basis so articulated fingers
	# stay locked with zero slip against the skinned palm.
	if _hand_node != null:
		_hand_node.basis = h_basis
		_hand_node.position = wrist + h_basis.y * _wrist_offset

	var y_scale := f_len / FOREARM_REST_LENGTH
	var upper_xf := Transform3D(upper_basis.scaled_local(Vector3(1.0, u_len / UPPER_REST_LENGTH, 1.0)), u_from)
	var forearm_xf := Transform3D(forearm_basis.scaled_local(Vector3(1.0, y_scale, 1.0)), f_from)
	var hand_xf := Transform3D(h_basis, wrist)

	_skeleton.set_bone_global_pose(0, upper_xf)
	_skeleton.set_bone_global_pose(1, forearm_xf)
	_skeleton.set_bone_global_pose(2, hand_xf)

	if _wrist_accessory != null and _wrist_accessory.visible:
		# Place on the pure-forearm zone (outside wrist skinning blend) and scale X/Z
		# to match the exact forearm ellipse at that station so it never floats or clips.
		var offset := minf(ACCESSORY_OFFSET, f_len * 0.58)
		var bind_y := clampf(-offset / maxf(y_scale, 0.25), -0.26, -0.042)
		var radii := _forearm_radii(bind_y)
		var sx := radii.x / _acc_base_rx
		var sz := radii.y / _acc_base_rz
		var acc_basis := forearm_basis.scaled_local(Vector3(sx, 1.0, sz))
		_wrist_accessory.transform = Transform3D(acc_basis, wrist - f_dir * offset)

func pose_fingers(curl: float, spread: float, dt := 0.0) -> void:
	curl = clampf(curl, 0.0, 1.0)
	spread = clampf(spread, 0.0, 1.0)
	if dt > 0.0:
		var blend := 1.0 - exp(-20.0 * dt)
		_curl_now = lerpf(_curl_now, curl, blend)
		_spread_now = lerpf(_spread_now, spread, blend)
	else:
		_curl_now = curl
		_spread_now = spread
	_apply_finger_rotations(_curl_now, _spread_now)

func _apply_finger_rotations(curl: float, spread: float) -> void:
	for i in _knuckles.size():
		var cascade := float(3 - i) * 0.035
		var flex := clampf(curl + cascade, 0.0, 1.0)
		var fan := -_side * (float(i) - 1.5) * 0.105 * spread
		var base_splay := -_side * (float(i) - 1.5) * 0.020
		_knuckles[i].rotation = Vector3(0.76 * flex, 0.0, fan + base_splay)
		_middle_joints[i].rotation.x = 1.08 * flex
		_tips[i].rotation.x = 0.62 * flex
	var abduct := lerpf(0.56 + 0.18 * spread, 0.34, curl)
	var oppose := lerpf(0.20, 0.60, curl)
	var twist := _side * lerpf(0.26, 0.52, curl)
	_thumb.rotation = Vector3(oppose, twist, -_side * abduct)
	_thumb_tip.rotation.x = lerpf(0.16, 0.74, curl)

## Real-life billiards open-bridge finger pose: arched fingers fanning gently
## forward onto the cloth while the thumb presses upward alongside the index
## finger to form a crisp V-groove cradle under the cue shaft.
func pose_billiards_bridge(arch := 0.0, dt := 0.0, weight := 1.0) -> void:
	arch = clampf(arch, 0.0, 1.0)
	var blend := (1.0 - exp(-20.0 * dt) if dt > 0.0 else 1.0) * clampf(weight, 0.0, 1.0)
	# Order: i=0 pinky, i=1 ring, i=2 middle, i=3 index.
	# Extended forward at the knuckles and gently arched down at PIP/DIP so
	# the fingers read clearly in first-person and plant cleanly on the cloth.
	var mcp_x := [
		lerpf(0.24, 0.40, arch),
		lerpf(0.18, 0.34, arch),
		lerpf(0.12, 0.28, arch),
		lerpf(0.06, 0.22, arch),
	]
	var pip_x := [
		lerpf(0.46, 0.38, arch),
		lerpf(0.50, 0.42, arch),
		lerpf(0.48, 0.40, arch),
		lerpf(0.42, 0.34, arch),
	]
	var dip_x := [
		lerpf(0.16, 0.12, arch),
		lerpf(0.18, 0.14, arch),
		lerpf(0.16, 0.12, arch),
		lerpf(0.14, 0.10, arch),
	]
	# Positive splay tilts toward thumb/cue side (-X for left hand); negative fans outward.
	var splay := [-0.24, -0.12, -0.02, 0.05]
	for i in _knuckles.size():
		var target_k := Vector3(float(mcp_x[i]), 0.0, -_side * float(splay[i]))
		_knuckles[i].rotation = _knuckles[i].rotation.lerp(target_k, blend)
		_middle_joints[i].rotation.x = lerpf(_middle_joints[i].rotation.x, float(pip_x[i]), blend)
		_tips[i].rotation.x = lerpf(_tips[i].rotation.x, float(dip_x[i]), blend)
	# Thumb tucked snugly beside index and angled slightly dorsally (-X rot) so
	# its upper side and the index knuckle form the V-groove under the cue.
	var target_thumb := Vector3(lerpf(-0.20, -0.14, arch), _side * 0.34, -_side * 0.18)
	_thumb.rotation = _thumb.rotation.lerp(target_thumb, blend)
	_thumb_tip.rotation.x = lerpf(_thumb_tip.rotation.x, -0.06, blend)

## Real cue grip: index and middle fingers wrap firmly around the cue, ring
## and pinky a little looser, and the thumb closes over it from the other side.
## [param weight] blends from the pose the hand has now (0) to the grip (1).
func pose_billiards_grip(weight := 1.0) -> void:
	weight = clampf(weight, 0.0, 1.0)
	# Order: i=0 pinky, i=1 ring, i=2 middle, i=3 index.
	var mcp := [0.98, 0.96, 0.92, 0.86]
	var pip := [1.30, 1.32, 1.30, 1.24]
	var dip := [0.86, 0.84, 0.80, 0.72]
	var splay := [0.10, 0.04, -0.01, -0.05]
	for i in _knuckles.size():
		_knuckles[i].rotation = _knuckles[i].rotation.lerp(Vector3(float(mcp[i]), 0.0, -_side * float(splay[i])), weight)
		_middle_joints[i].rotation.x = lerpf(_middle_joints[i].rotation.x, float(pip[i]), weight)
		_tips[i].rotation.x = lerpf(_tips[i].rotation.x, float(dip[i]), weight)
	_thumb.rotation = _thumb.rotation.lerp(GRIP_THUMB * Vector3(1.0, _side, _side), weight)
	_thumb_tip.rotation.x = lerpf(_thumb_tip.rotation.x, GRIP_THUMB_TIP, weight)

## The thumb of pose_billiards_grip (right hand; mirrored by _side).
const GRIP_THUMB := Vector3(0.95, 0.70, -0.30)
const GRIP_THUMB_TIP := 0.45

## Where a cylinder held by pose_billiards_grip runs (its axis passes through
## this point, along the hand's X), in _hand_node space: the center of the
## circle through the joints of the curled index, middle and ring fingers.
func grip_center() -> Vector3:
	var sum := Vector3.ZERO
	for i in [1, 2, 3]:
		var knuckle: Transform3D = _knuckles[i].transform
		var middle: Transform3D = knuckle * _middle_joints[i].transform
		var tip: Transform3D = middle * _tips[i].transform
		sum += _circle_center(knuckle.origin, middle.origin, tip.origin)
	return sum / 3.0

static func _circle_center(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var normal := ab.cross(ac)
	var denominator := 2.0 * normal.length_squared()
	if denominator < 0.0000001:
		return (a + b + c) / 3.0
	return a + (normal.cross(ab) * ac.length_squared() + ac.cross(normal) * ab.length_squared()) / denominator

## Swap or clear the fitted wrist/palm accessory (e.g. when the active shooter
## changes in hotseat billiards).
func set_wrist_accessory(wrist_part: String, wrist_colors: Array = []) -> void:
	if _wrist_accessory != null:
		_wrist_accessory.queue_free()
		_wrist_accessory = null
	if _palm_accessory != null:
		_palm_accessory.queue_free()
		_palm_accessory = null
	if not wrist_part.is_empty():
		_build_wrist_accessory(wrist_part, wrist_colors)

func _forearm_radii(y: float) -> Vector2:
	if narrow_forearm:
		var n := smoothstep(-FOREARM_REST_LENGTH - UPPER_REST_LENGTH, -0.02, y)
		return Vector2(lerpf(0.024, 0.039, n), lerpf(0.022, 0.032, n))
	var t := clampf((y + FOREARM_REST_LENGTH) / (FOREARM_REST_LENGTH - 0.02), 0.0, 1.0)
	var belly := sin(t * PI * 0.85) * 0.004
	return Vector2(lerpf(0.050, 0.039, t) + belly, lerpf(0.048, 0.032, t) + belly * 0.85)

func _build_skinned_arm_palm() -> void:
	_skeleton = Skeleton3D.new()
	_skeleton.name = "FPArmSkeleton"
	# Independent root bones avoid parent non-uniform Y-scale shearing child bones
	# when set_bone_global_pose decomposes local TRS.
	var b_upper := _skeleton.add_bone("UpperArm")
	_skeleton.set_bone_rest(b_upper, Transform3D(Basis.IDENTITY, Vector3(0.0, -(UPPER_REST_LENGTH + FOREARM_REST_LENGTH), 0.0)))
	var b_forearm := _skeleton.add_bone("Forearm")
	_skeleton.set_bone_rest(b_forearm, Transform3D(Basis.IDENTITY, Vector3(0.0, -FOREARM_REST_LENGTH, 0.0)))
	var b_hand := _skeleton.add_bone("Hand")
	_skeleton.set_bone_rest(b_hand, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	add_child(_skeleton)

	var mesh := _generate_arm_palm_mesh()
	_arm_mesh = MeshInstance3D.new()
	_arm_mesh.name = "SkinnedArmPalm"
	_arm_mesh.mesh = mesh
	_arm_mesh.material_override = _skin
	_arm_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm_mesh.extra_cull_margin = 2.0
	_skeleton.add_child(_arm_mesh)
	_arm_mesh.skeleton = NodePath("..")

func _generate_arm_palm_mesh() -> ArrayMesh:
	var radial := 28
	var ys := PackedFloat32Array([
		-0.700, -0.580, -0.460, -0.410, -0.380, -0.350, -0.320, -0.290,
		-0.235, -0.180, -0.125, -0.080, -0.050,
		-0.036, -0.022, -0.010, 0.000,
		0.010, 0.020, 0.032, 0.045, 0.058, 0.072, 0.084, 0.094,
		0.100, 0.104, 0.107,
	])
	var ring_count := ys.size()
	var verts := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()

	for r in ring_count:
		var y_base := ys[r]
		var w_upper := 0.0
		var w_forearm := 0.0
		var w_hand := 0.0
		if y_base <= -FOREARM_REST_LENGTH - ELBOW_BLEND_HALF:
			w_upper = 1.0
		elif y_base < -FOREARM_REST_LENGTH + ELBOW_BLEND_HALF:
			w_forearm = smoothstep(-FOREARM_REST_LENGTH - ELBOW_BLEND_HALF, -FOREARM_REST_LENGTH + ELBOW_BLEND_HALF, y_base)
			w_upper = 1.0 - w_forearm
		elif y_base <= WRIST_BLEND_MIN:
			w_forearm = 1.0
		elif y_base < WRIST_BLEND_MAX:
			w_hand = smoothstep(WRIST_BLEND_MIN, WRIST_BLEND_MAX, y_base)
			w_forearm = 1.0 - w_hand
		else:
			w_hand = 1.0

		var cap_t := 0.0
		if r == ring_count - 3:
			cap_t = 0.25
		elif r == ring_count - 2:
			cap_t = 0.62
		elif r == ring_count - 1:
			cap_t = 0.94

		for s in radial:
			var theta := TAU * float(s) / float(radial)
			var cx := cos(theta)
			var sz := sin(theta)
			verts.append(_sample_profile(y_base, cx, sz, cap_t))
			bones.append_array([0, 1, 2, 0])
			weights.append_array([w_upper, w_forearm, w_hand, 0.0])

	var top_idx := verts.size()
	verts.append(Vector3(0.0, 0.108, 0.001))
	bones.append_array([0, 1, 2, 0])
	weights.append_array([0.0, 0.0, 1.0, 0.0])

	var bot_idx := verts.size()
	verts.append(Vector3(0.0, -(UPPER_REST_LENGTH + FOREARM_REST_LENGTH), 0.0))
	bones.append_array([0, 1, 2, 0])
	weights.append_array([1.0, 0.0, 0.0, 0.0])

	for r in ring_count - 1:
		var row0 := r * radial
		var row1 := (r + 1) * radial
		for s in radial:
			var s_next := (s + 1) % radial
			var a := row0 + s
			var b := row0 + s_next
			var c := row1 + s
			var d := row1 + s_next
			indices.append_array([a, b, c, b, d, c])

	var last_row := (ring_count - 1) * radial
	for s in radial:
		var s_next := (s + 1) % radial
		indices.append_array([last_row + s, last_row + s_next, top_idx])
		indices.append_array([s_next, s, bot_idx])

	var normals := _compute_smooth_normals(verts, indices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _sample_profile(y: float, cx: float, sz: float, cap_t: float) -> Vector3:
	var rx: float
	var rz: float
	if narrow_forearm and y < -0.02:
		var narrow := _forearm_radii(y)
		rx = narrow.x
		rz = narrow.y
	elif y < -FOREARM_REST_LENGTH:
		var t := clampf((y + UPPER_REST_LENGTH + FOREARM_REST_LENGTH) / UPPER_REST_LENGTH, 0.0, 1.0)
		rx = lerpf(0.056, 0.050, t)
		rz = lerpf(0.054, 0.048, t)
	elif y < -0.02:
		var radii := _forearm_radii(y)
		rx = radii.x
		rz = radii.y
	elif y < 0.035:
		var t := smoothstep(-0.02, 0.035, y)
		rx = lerpf(0.039, 0.052, t)
		rz = lerpf(0.032, 0.024, t)
	else:
		var t := smoothstep(0.035, 0.096, y)
		rx = lerpf(0.052, 0.057, t)
		rz = lerpf(0.024, 0.021, t)

	var palm_w := smoothstep(-0.005, 0.040, y)
	var sq_exp := lerpf(1.0, 0.78, palm_w)
	var sx := signf(cx) * pow(absf(cx), sq_exp)
	var sy_z := signf(sz) * pow(absf(sz), sq_exp)

	var x := sx * rx
	var z := sy_z * rz
	var y_out := y

	if palm_w > 0.001:
		var side_cx := cx * _side
		var arch := (0.0045 * (1.0 - absf(side_cx - 0.20) * 1.1) - maxf(-side_cx, 0.0) * 0.0075) * smoothstep(0.045, 0.095, y)
		y_out += arch

		var thenar_y := exp(-pow((y - 0.044) / 0.025, 2.0))
		var thenar_a := smoothstep(-0.05, 0.72, side_cx) * smoothstep(-0.15, 0.55, sz)
		z += thenar_y * thenar_a * 0.011 * palm_w
		x += _side * thenar_y * smoothstep(0.25, 0.90, side_cx) * 0.008 * palm_w

		var hypo_y := exp(-pow((y - 0.048) / 0.026, 2.0))
		var hypo_a := smoothstep(0.15, 0.85, -side_cx) * smoothstep(-0.1, 0.65, sz)
		z += hypo_y * hypo_a * 0.0055 * palm_w

		var cup_y := exp(-pow((y - 0.060) / 0.022, 2.0))
		var cup_x := exp(-pow(side_cx / 0.42, 2.0))
		var cup_z := smoothstep(0.25, 0.92, sz)
		z -= cup_y * cup_x * cup_z * 0.0045 * palm_w

		var knuck_y := exp(-pow((y - 0.092) / 0.012, 2.0))
		var knuck_z := smoothstep(0.15, 0.85, -sz)
		if knuck_y > 0.05 and knuck_z > 0.05:
			var wave := 0.5 + 0.5 * cos((side_cx * 0.88 + 0.02) * PI * 3.6)
			z -= knuck_y * knuck_z * wave * 0.0036

	if cap_t > 0.0:
		var pinch_z := sqrt(maxf(1.0 - cap_t * cap_t, 0.04))
		var pinch_x := lerpf(1.0, 0.94, cap_t * cap_t)
		z *= pinch_z
		x *= pinch_x

	return Vector3(x, y_out, z)

func _build_fingers() -> void:
	# Seat each knuckle firmly inside the sculpted palm ridge so no gap ever
	# opens between palm and fingers even when viewed from the palmar side.
	var specs := [
		{"x": -0.0400, "y": 0.013, "z": 0.001, "len": 0.070, "r": 0.0114},
		{"x": -0.0142, "y": 0.020, "z": 0.000, "len": 0.084, "r": 0.0124},
		{"x": 0.0122, "y": 0.023, "z": 0.000, "len": 0.090, "r": 0.0130},
		{"x": 0.0388, "y": 0.019, "z": 0.002, "len": 0.082, "r": 0.0125},
	]
	for i in specs.size():
		var sp: Dictionary = specs[i]
		var total_len: float = sp.len
		var r0: float = sp.r
		var knuckle := Node3D.new()
		knuckle.name = "FPKnuckle_%d" % i
		knuckle.position = Vector3(_side * float(sp.x), float(sp.y), float(sp.z))
		_hand_node.add_child(knuckle)
		_knuckles.append(knuckle)

		var l1 := total_len * 0.45
		var l2 := total_len * 0.32
		var l3 := total_len * 0.23
		var r1 := r0 * 0.91
		var r2 := r0 * 0.81
		var r3 := r0 * 0.69

		_add_phalanx(knuckle, l1, r0, r1, false)
		var mid := Node3D.new()
		mid.position.y = l1
		knuckle.add_child(mid)
		_middle_joints.append(mid)
		_add_phalanx(mid, l2, r1, r2, false)

		var tip := Node3D.new()
		tip.position.y = l2
		mid.add_child(tip)
		_tips.append(tip)
		_add_phalanx(tip, l3, r2, r3, true)

	_thumb.name = "FPThumb"
	_thumb.position = Vector3(_side * 0.044, -0.022, 0.014)
	_hand_node.add_child(_thumb)
	var t_l1 := 0.038
	var t_l2 := 0.031
	_add_phalanx(_thumb, t_l1, 0.0156, 0.0135, false)
	_thumb_tip.position.y = t_l1
	_thumb.add_child(_thumb_tip)
	_add_phalanx(_thumb_tip, t_l2, 0.0135, 0.0110, true)

func _add_phalanx(parent: Node3D, length: float, r_start: float, r_end: float, is_tip: bool) -> void:
	var part := MeshInstance3D.new()
	part.mesh = _tapered_capsule_mesh(length, r_start, r_end, is_tip)
	part.material_override = _skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta("fp_finger_part", true)
	# The shape a glove finger is made over (billiards hand_wear.gd).
	part.set_meta("fp_phalanx", [length, r_start, r_end, is_tip])
	parent.add_child(part)

func _tapered_capsule_mesh(length: float, r_start: float, r_end: float, is_tip: bool) -> ArrayMesh:
	var radial := 16
	var hemi_rings := 4
	var body_rings := 3
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()

	var stations: Array[Array] = []
	for k in range(hemi_rings, 0, -1):
		var phi := -PI * 0.5 * float(k) / float(hemi_rings)
		stations.append([sin(phi) * r_start, cos(phi) * r_start, 0.0])
	for k in range(body_rings + 1):
		var u := float(k) / float(body_rings)
		var waist := 1.0 - sin(u * PI) * 0.035
		stations.append([u * length, lerpf(r_start, r_end, u) * waist, u])
	for k in range(1, hemi_rings + 1):
		var phi := PI * 0.5 * float(k) / float(hemi_rings)
		var tip_len := r_end * (1.16 if is_tip else 1.0)
		stations.append([length + sin(phi) * tip_len, cos(phi) * r_end, 1.0 + float(k) / float(hemi_rings)])

	var ring_count := stations.size()
	for r in ring_count:
		var st: Array = stations[r]
		var y: float = st[0]
		var rad: float = maxf(float(st[1]), 0.0002)
		var phase: float = st[2]
		var z_scale := 0.90 if not is_tip else lerpf(0.90, 0.80, clampf(phase, 0.0, 1.0))
		for s in radial:
			var theta := TAU * float(s) / float(radial)
			var cx := cos(theta)
			var sz := sin(theta)
			var x := cx * rad
			var z := sz * rad * z_scale
			if is_tip and phase > 0.35:
				var tip_w := smoothstep(0.35, 1.1, phase)
				if sz > 0.0:
					z += sz * rad * 0.10 * tip_w
				elif sz < -0.2:
					z -= (sz + 0.2) * rad * 0.12 * tip_w
			verts.append(Vector3(x, y, z))

	for r in ring_count - 1:
		var row0 := r * radial
		var row1 := (r + 1) * radial
		for s in radial:
			var s_next := (s + 1) % radial
			var a := row0 + s
			var b := row0 + s_next
			var c := row1 + s
			var d := row1 + s_next
			indices.append_array([a, b, c, b, d, c])

	var normals := _compute_smooth_normals(verts, indices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# --------------------------------------------------------- wrist accessories ---
func _build_wrist_accessory(part: String, raw_colors: Array) -> void:
	# Watches and single-hand gloves belong only on the left wrist/hand (side < 0).
	if part in ["watch", "watch_round", "glove_golf", "glove_sinuca"] and _side > 0.0:
		return
	var c0: Color = raw_colors[0] if raw_colors.size() > 0 else Color("#252936")
	var c1: Color = raw_colors[1] if raw_colors.size() > 1 else c0.darkened(0.22)
	var c2: Color = raw_colors[2] if raw_colors.size() > 2 else Color("#78ebc7")

	var base_radii := _forearm_radii(-ACCESSORY_OFFSET)
	_acc_base_rx = base_radii.x
	_acc_base_rz = base_radii.y

	_wrist_accessory = Node3D.new()
	_wrist_accessory.name = "FPWristAccessory"
	add_child(_wrist_accessory)

	match part:
		"watch":
			_build_watch(_wrist_accessory, true, c0, c1, c2)
		"watch_round":
			_build_watch(_wrist_accessory, false, c0, c1, c2)
		"wristbands":
			_build_sweatband(_wrist_accessory, c0, c1, c2)
		"gloves", "glove_golf", "glove_sinuca", "gloves_keeper":
			_build_glove(_wrist_accessory, part, c0, c1, c2)
		_:
			_build_sweatband(_wrist_accessory, c0, c1, c2)

func _build_watch(parent: Node3D, digital: bool, strap_col: Color, bezel_col: Color, dial_col: Color) -> void:
	var rx := _acc_base_rx
	var rz := _acc_base_rz
	# Tuck inner strap wall 1.2 mm into the forearm so there is never an air gap at grazing angles.
	var strap_mat := _mat(strap_col, 0.58, 0.05)
	_add_acc_mesh(parent, _elliptical_band_mesh(rx - 0.0012, rz - 0.0012, 0.022, 0.0038), strap_mat)
	# Subtle metallic buckle clasp on the palmar (+Z) underside.
	var clasp_mat := _mat(bezel_col, 0.30, 0.65)
	var clasp := BoxMesh.new()
	clasp.size = Vector3(0.020, 0.024, 0.004)
	_add_acc_mesh(parent, clasp, clasp_mat, Vector3(0.0, 0.0, rz + 0.0022))

	# Watch case sits snugly on the dorsal (-Z) face of the wrist, directly visible in 1st person.
	var z_top := -(rz + 0.0038)
	var case_mat := _mat(bezel_col, 0.28 if not digital else 0.42, 0.72 if not digital else 0.18)
	var screen_mat := _mat(Color("#0d1118"), 0.14, 0.08)
	var glow_mat := _mat(dial_col, 0.25, 0.10, dial_col * (0.55 if digital else 0.18))

	if digital:
		# Sporty beveled rectangular case + dark screen + crisp digital segments ("23").
		var outer := BoxMesh.new()
		outer.size = Vector3(0.035, 0.041, 0.009)
		_add_acc_mesh(parent, outer, _mat(strap_col.darkened(0.08), 0.48, 0.12), Vector3(0.0, 0.0, z_top))
		var bezel := BoxMesh.new()
		bezel.size = Vector3(0.031, 0.036, 0.0035)
		_add_acc_mesh(parent, bezel, case_mat, Vector3(0.0, 0.0, z_top - 0.0038))
		var screen := BoxMesh.new()
		screen.size = Vector3(0.025, 0.029, 0.002)
		_add_acc_mesh(parent, screen, screen_mat, Vector3(0.0, 0.0, z_top - 0.0052))
		# Digital segments oriented cleanly left-to-right when viewed from the dorsal (-Z) side
		# (+X is screen-left on the left wrist when palm faces forward, so mirror X).
		var z_face := z_top - 0.0066
		var segs := [
			# Left digit "2" (+X side)
			[Vector2(0.0060, 0.0050), Vector2(0.0060, 0.0020)],
			[Vector2(0.0060, 0.0000), Vector2(0.0060, 0.0020)],
			[Vector2(0.0060, -0.0050), Vector2(0.0060, 0.0020)],
			[Vector2(0.0035, 0.0025), Vector2(0.0020, 0.0062)],
			[Vector2(0.0085, -0.0025), Vector2(0.0020, 0.0062)],
			# Right digit "3" (-X side)
			[Vector2(-0.0055, 0.0050), Vector2(0.0060, 0.0020)],
			[Vector2(-0.0055, 0.0000), Vector2(0.0060, 0.0020)],
			[Vector2(-0.0055, -0.0050), Vector2(0.0060, 0.0020)],
			[Vector2(-0.0080, 0.0000), Vector2(0.0020, 0.0114)],
			# Bottom status bar
			[Vector2(0.0000, -0.0105), Vector2(0.0160, 0.0018)],
		]
		for seg in segs:
			var b := BoxMesh.new()
			var sz_2: Vector2 = seg[1]
			b.size = Vector3(sz_2.x, sz_2.y, 0.0012)
			var pos_2: Vector2 = seg[0]
			_add_acc_mesh(parent, b, glow_mat, Vector3(pos_2.x, pos_2.y, z_face))
		for by in [-0.009, 0.009]:
			var btn := BoxMesh.new()
			btn.size = Vector3(0.0035, 0.0055, 0.0035)
			_add_acc_mesh(parent, btn, case_mat, Vector3(-0.0185, by, z_top - 0.001))
	else:
		# Classic round metallic bezel + dark dial + 12 ticks + hands + side crown.
		var case_cyl := CylinderMesh.new()
		case_cyl.top_radius = 0.0205
		case_cyl.bottom_radius = 0.0215
		case_cyl.height = 0.010
		case_cyl.radial_segments = 24
		_add_acc_mesh(parent, case_cyl, case_mat, Vector3(0.0, 0.0, z_top), Vector3(PI * 0.5, 0.0, 0.0))

		var dial_cyl := CylinderMesh.new()
		dial_cyl.top_radius = 0.0168
		dial_cyl.bottom_radius = 0.0168
		dial_cyl.height = 0.002
		dial_cyl.radial_segments = 24
		_add_acc_mesh(parent, dial_cyl, screen_mat, Vector3(0.0, 0.0, z_top - 0.0048), Vector3(PI * 0.5, 0.0, 0.0))

		var z_face := z_top - 0.0062
		for i in 12:
			var a := TAU * float(i) / 12.0
			var tick := BoxMesh.new()
			var major := (i % 3 == 0)
			tick.size = Vector3(0.0018 if major else 0.0011, 0.0034 if major else 0.0022, 0.0010)
			_add_acc_mesh(parent, tick, glow_mat, Vector3(sin(a) * 0.0135, cos(a) * 0.0135, z_face), Vector3(0.0, 0.0, -a))
		# Hour and minute hands.
		var hour_hand := BoxMesh.new()
		hour_hand.size = Vector3(0.0018, 0.0085, 0.0012)
		_add_acc_mesh(parent, hour_hand, glow_mat, Vector3(-0.0025, 0.0028, z_face - 0.0005), Vector3(0.0, 0.0, 0.72))
		var min_hand := BoxMesh.new()
		min_hand.size = Vector3(0.0013, 0.0125, 0.0012)
		_add_acc_mesh(parent, min_hand, glow_mat, Vector3(0.0038, 0.0035, z_face - 0.0008), Vector3(0.0, 0.0, -0.82))
		# Metallic crown knob on the side.
		var crown := CylinderMesh.new()
		crown.top_radius = 0.0032
		crown.bottom_radius = 0.0032
		crown.height = 0.0045
		crown.radial_segments = 12
		_add_acc_mesh(parent, crown, case_mat, Vector3(-0.0225, 0.0, z_top), Vector3(0.0, 0.0, PI * 0.5))

func _build_sweatband(parent: Node3D, main_col: Color, stripe_col: Color, trim_col: Color) -> void:
	var rx := _acc_base_rx
	var rz := _acc_base_rz
	# Matte terrycloth wristband seated snugly into the forearm with zero air gap.
	_add_acc_mesh(parent, _elliptical_band_mesh(rx - 0.0010, rz - 0.0010, 0.052, 0.0052), _mat(main_col, 0.92, 0.0))
	_add_acc_mesh(parent, _elliptical_band_mesh(rx + 0.0034, rz + 0.0034, 0.015, 0.0014), _mat(stripe_col, 0.88, 0.0))
	for edge_y in [-0.022, 0.022]:
		_add_acc_mesh(parent, _elliptical_band_mesh(rx + 0.0032, rz + 0.0032, 0.005, 0.0014), _mat(trim_col, 0.90, 0.0), Vector3(0.0, edge_y, 0.0))

func _build_glove(parent: Node3D, part: String, main_col: Color, second_col: Color, accent_col: Color) -> void:
	var rx := _acc_base_rx
	var rz := _acc_base_rz
	# Wrist cuff velcro strap on the forearm (seated snugly with zero air gap).
	_add_acc_mesh(parent, _elliptical_band_mesh(rx - 0.0010, rz - 0.0010, 0.032, 0.0042), _mat(second_col, 0.78, 0.0))
	var tab := BoxMesh.new()
	tab.size = Vector3(0.026, 0.014, 0.004)
	_add_acc_mesh(parent, tab, _mat(accent_col, 0.60, 0.05), Vector3(0.0, 0.0, -(rz + 0.0036)))
	# Fitted fingerless glove shell on the palm (_hand_node space).
	if _hand_node != null and part in ["gloves", "glove_golf", "glove_sinuca", "gloves_keeper"]:
		var glove_mesh := _generate_palm_glove_mesh()
		_palm_accessory = MeshInstance3D.new()
		_palm_accessory.name = "FPPalmGlove"
		_palm_accessory.mesh = glove_mesh
		_palm_accessory.material_override = _mat(main_col, 0.72, 0.05)
		_palm_accessory.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hand_node.add_child(_palm_accessory)

func _generate_palm_glove_mesh() -> ArrayMesh:
	var radial := 24
	var ys := PackedFloat32Array([0.016, 0.032, 0.050, 0.068, 0.084, 0.095])
	var ring_count := ys.size()
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in ring_count:
		var y_base := ys[r]
		for s in radial:
			var theta := TAU * float(s) / float(radial)
			var cx := cos(theta)
			var sz := sin(theta)
			var p := _sample_profile(y_base, cx, sz, 0.0)
			# Offset slightly outward from palm skin and shift into _hand_node space (-wrist_offset).
			var out := Vector3(p.x, 0.0, p.z)
			if out.length_squared() > 0.00001:
				p += out.normalized() * 0.0028
			p.y -= _wrist_offset
			verts.append(p)
	for r in ring_count - 1:
		var row0 := r * radial
		var row1 := (r + 1) * radial
		for s in radial:
			var s_next := (s + 1) % radial
			var a := row0 + s
			var b := row0 + s_next
			var c := row1 + s
			var d := row1 + s_next
			indices.append_array([a, b, c, b, d, c])
	var normals := _compute_smooth_normals(verts, indices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Smooth rounded elliptical band/strap hugging (rx, rz) with given height and bevel thickness.
func _elliptical_band_mesh(rx: float, rz: float, height: float, thickness: float) -> ArrayMesh:
	var radial := 28
	var half_h := height * 0.5
	# Profile loop around the band's cross-section (inner bottom -> outer bottom -> outer top -> inner top).
	var prof := [
		Vector2(0.0, -half_h),
		Vector2(thickness * 0.65, -half_h),
		Vector2(thickness, -half_h + thickness * 0.45),
		Vector2(thickness, half_h - thickness * 0.45),
		Vector2(thickness * 0.65, half_h),
		Vector2(0.0, half_h),
	]
	var ring_count := prof.size()
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in ring_count:
		var off: float = prof[r].x
		var y: float = prof[r].y
		for s in radial:
			var theta := TAU * float(s) / float(radial)
			verts.append(Vector3(cos(theta) * (rx + off), y, sin(theta) * (rz + off)))
	for r in ring_count - 1:
		var row0 := r * radial
		var row1 := (r + 1) * radial
		for s in radial:
			var s_next := (s + 1) % radial
			var a := row0 + s
			var b := row0 + s_next
			var c := row1 + s
			var d := row1 + s_next
			indices.append_array([a, b, c, b, d, c])
	var normals := _compute_smooth_normals(verts, indices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _add_acc_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _mat(color: Color, rough: float, metal: float, emit := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
	return m

static func _compute_smooth_normals(verts: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.ZERO)
	for i in range(0, indices.size(), 3):
		var ia := indices[i]
		var ib := indices[i + 1]
		var ic := indices[i + 2]
		var e1 := (verts[ic] - verts[ia]) * 1000.0
		var e2 := (verts[ib] - verts[ia]) * 1000.0
		var n := e1.cross(e2)
		normals[ia] += n
		normals[ib] += n
		normals[ic] += n
	for i in normals.size():
		if normals[i].length_squared() > 0.000001:
			normals[i] = normals[i].normalized()
		else:
			normals[i] = Vector3.UP
	return normals
