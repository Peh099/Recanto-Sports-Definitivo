extends RefCounted
## A tucked defensive roll. Rotate the visual model only, then ground its
## conservative body volumes and held equipment against the court.

static func apply(rig: Node3D, skeleton: Skeleton3D, direction: Vector3, phase: float) -> float:
	var axis := Vector3.UP.cross(direction).normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	var angle := TAU * smoothstep(0.18, 0.86, phase)
	var pivot := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin) + Vector3.UP * 0.10
	var rotation := Basis(axis, angle)
	var pose := rig.global_transform
	pose.origin = pivot + rotation * (pose.origin - pivot)
	pose.basis = rotation * pose.basis
	rig.global_transform = pose
	return angle

static func lowest(skeleton: Skeleton3D, racket: Node3D, body: RefCounted) -> float:
	var result := INF
	for side in [1.0, -1.0]:
		var suffix := ".R" if side > 0.0 else ".L"
		var foot := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Foot" + suffix))
		for point: Vector3 in body.sole_points(side):
			result = minf(result, (foot * point).y)
		for part in ["Thigh", "Shin", "UpperArm", "Forearm", "Hand"]:
			var at := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(part + suffix)).origin)
			result = minf(result, at.y - (0.065 if part != "Hand" else 0.05))
	for part in ["Hips", "Spine", "Chest"]:
		var at := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(part)).origin)
		result = minf(result, at.y - 0.13)
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	result = minf(result, (head.origin + head.basis.y.normalized() * 0.22).y - 0.27)
	var center: Vector3 = racket.get_meta("head_center")
	var radii: Vector2 = racket.get_meta("head_radius")
	for index in 32:
		var a := TAU * index / 32.0
		result = minf(result, racket.to_global(center + Vector3(cos(a) * (radii.x + 0.014), sin(a) * (radii.y + 0.014), 0)).y - 0.012)
	for y: float in [float(racket.get_meta("grip_min")), float(racket.get_meta("grip_max"))]:
		result = minf(result, racket.to_global(Vector3(0, y, 0)).y - 0.019)
	return result
