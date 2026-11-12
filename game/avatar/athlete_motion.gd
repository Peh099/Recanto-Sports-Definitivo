extends RefCounted

const DATA := preload("res://game/avatar/movimentos_recanto.res")
const POINTS := 16
const BODY_SCALE := 0.55
const LOOPS := ["idle", "idle_alt", "jog", "sprint", "run_back", "strafe_fwd", "strafe_left", "strafe_right", "charge"]

var _avatar: Node3D
var _bind := {}
var _clips: Dictionary = DATA.get_meta("clips")
var _rest: PackedVector3Array = DATA.get_meta("rest")
var _pose: PackedVector3Array
var _clip := ""
var _time := 0.0
var _body := Transform3D.IDENTITY
var _height := 0.0

func _init(avatar: Node3D) -> void:
	_avatar = avatar

static func names() -> PackedStringArray:
	var clips: Dictionary = DATA.get_meta("clips")
	var result := PackedStringArray(clips.keys())
	result.sort()
	return result

func reset_bind() -> void:
	for part in _bind:
		if is_instance_valid(part):
			part.transform = _bind[part]
	_bind.clear()
	_body = Transform3D.IDENTITY
	_avatar.set_meta("motion_body", _body)

func bind(height: float) -> void:
	_height = height
	# Only move full subtrees. Head features and equipment retain their local fit.
	var source: Node3D
	for child in _avatar.get_children():
		if child is Node3D and String(child.name).begins_with("Atleta"):
			source = child
			break
	if source == null:
		source = _avatar
	for part in source.get_children():
		if part is Node3D:
			_bind[part] = part.transform
	var gear := _avatar.get_node_or_null("Acessorios") as Node3D
	if gear != null:
		_bind[gear] = gear.transform

func animate(clip: String, delta: float, pace := 1.0, repeat := false, phase := -1.0, grounded := false, stride := Vector2(-1.0, 0.0)) -> void:
	if not _clips.has(clip):
		clip = "idle"
	var changed := clip != _clip
	if changed:
		_clip = clip
		_time = 0.0
	var source: Dictionary = _clips[clip]
	var length: float = source.length
	_time += delta * pace
	var progress := phase if phase >= 0.0 else _time / length
	progress = fposmod(progress, 1.0) if repeat or clip in LOOPS else clampf(progress, 0.0, 1.0)
	var frames: PackedVector3Array = source.frames
	var frame := progress * (float(frames.size()) / POINTS - 1.0)
	var first := floori(frame) * POINTS
	var last := mini(first + POINTS, frames.size() - POINTS)
	var blend := 1.0 - exp(-18.0 * delta) if delta > 0.0 else 1.0
	if _pose.is_empty():
		_pose = _rest.duplicate()
		blend = 1.0
	for i in POINTS:
		_pose[i] = _pose[i].lerp(frames[first + i].lerp(frames[last + i], frame - floorf(frame)), blend)
	_apply(grounded, stride)

func _apply(grounded: bool, stride: Vector2) -> void:
	var spine_delta := (_pose[0] - _rest[0]) * BODY_SCALE
	var hip := Vector3(0, 0.77 + _height * 0.14, 0)
	var torso_axis := (_pose[1] - _pose[0]).normalized()
	var torso := Basis(Quaternion(Vector3.UP, torso_axis))
	_body = _around(hip, torso, spine_delta)
	var thighs: Array[Transform3D] = []
	var shins: Array[Transform3D] = []
	var shoes: Array[Transform3D] = []
	var lowest := INF
	for side in range(2):
		var index := 8 + side * 4
		var sign_side := 1.0 if side == 0 else -1.0
		var top := hip + Vector3(sign_side * 0.112, 0.0, 0.0)
		var knee := Vector3(sign_side * 0.133, 0.63 + _height * 0.10, 0)
		var ankle := Vector3(sign_side * 0.149, 0.18, 0)
		var top_pose := top + spine_delta + (_pose[index] - _rest[index] - (_pose[0] - _rest[0])) * BODY_SCALE
		var thigh_axis := (_pose[index + 1] - _pose[index]).normalized()
		var shin_axis := (_pose[index + 2] - _pose[index + 1]).normalized()
		if stride.x >= 0.0:
			var phase := fposmod(stride.x + side * 0.5, 1.0)
			var swing := phase >= 0.55
			var progress := (phase - 0.55) / 0.45 if swing else phase / 0.55
			var reach := lerpf(-0.44, 0.44, smoothstep(0.0, 1.0, progress)) if swing else lerpf(0.44, -0.44, progress)
			var lift := sin(progress * PI) * 0.28 if swing else 0.0
			var upper := top.distance_to(knee)
			var lower := knee.distance_to(ankle)
			var total := upper + lower
			var target := ankle + Vector3(0, lift, reach) * total * stride.y
			var axis := top_pose.direction_to(target)
			var distance := clampf(top_pose.distance_to(target), absf(upper - lower) + 0.002, total - 0.002)
			var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
			var bend := (Vector3.BACK - axis * axis.z).normalized()
			var solved_knee := top_pose + axis * along + bend * sqrt(maxf(0.0, upper * upper - along * along))
			thigh_axis = top_pose.direction_to(solved_knee)
			shin_axis = solved_knee.direction_to(top_pose + axis * distance)
		var thigh := Basis(Quaternion((knee - top).normalized(), thigh_axis))
		var shin := Basis(Quaternion((ankle - knee).normalized(), shin_axis))
		var knee_pose := top_pose + thigh * (knee - top)
		var ankle_pose := knee_pose + shin * (ankle - knee)
		var foot_rest := (_rest[index + 3] - _rest[index + 2]).normalized()
		var foot_axis := (_pose[index + 3] - _pose[index + 2]).normalized()
		thighs.append(_around(top, thigh, top_pose - top))
		shins.append(_around(knee, shin, knee_pose - knee))
		var shoe := _around(ankle, Basis(Quaternion(foot_rest, foot_axis)), ankle_pose - ankle)
		shoes.append(shoe)
		lowest = minf(lowest, minf((shoe * Vector3(ankle.x, 0.017, 0.22)).y,
			(shoe * Vector3(ankle.x, 0.017, -0.07)).y))
	# A dive can put the oversized head below the source athlete's contact plane.
	var head_bottom := (_body * Vector3(0, 1.65 + _height * 0.21, 0)).y - 0.47
	lowest = minf(lowest, head_bottom)
	var correction := clampf(0.017 - lowest, -0.22, 0.72) if grounded else 0.0
	_body.origin.y += correction
	_avatar.set_meta("motion_body", _body)
	for part in _bind:
		if not is_instance_valid(part):
			continue
		var name := String(part.name).to_lower()
		var side := 0 if "_d" in name else 1
		var movement := _body
		if name.begins_with("perna_short"):
			movement = thighs[side]
		elif name.begins_with("perna") or name.begins_with("meia"):
			movement = shins[side]
		elif name.begins_with("tênis") or name.begins_with("tenis") or name.begins_with("sola") or name.begins_with("cadar"):
			movement = shoes[side]
		if movement != _body:
			movement.origin.y += correction
		part.transform = movement * _bind[part]

func arm_target(side: float) -> Vector3:
	var index := 2 if side > 0.0 else 5
	return (_pose[index + 2] - _pose[index]) * BODY_SCALE if not _pose.is_empty() else Vector3(side * 0.14, -0.45, 0.06)

func arm_bend(side: float) -> Vector3:
	var index := 2 if side > 0.0 else 5
	return (_pose[index + 1] - _pose[index]).normalized() if not _pose.is_empty() else Vector3(side * 0.25, -1, -0.4)

static func from_rig(rig: Node3D) -> RefCounted:
	var avatar := rig.get_node_or_null("SportsAvatar")
	return avatar.get_meta("motion") if avatar != null else null

static func _around(pivot: Vector3, rotation: Basis, offset: Vector3) -> Transform3D:
	return Transform3D(rotation, pivot + offset - rotation * pivot)
