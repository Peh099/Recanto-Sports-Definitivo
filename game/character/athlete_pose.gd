extends SkeletonModifier3D

var head_bone: int = -1
var stride: float = 0.0
var running: float = 0.0
var procedural := false
var crouch := 0.0
var foot_fake := 0.0
var airborne := 0.0
var vertical_speed := 0.0
var stride_phase := 0.0
var leg_bones: Array[int] = []


func step_procedural(speed: float, grounded: bool, rise: float, dt: float) -> void:
	var weight := 1.0 - exp(-14.0 * dt)
	running = lerpf(running, smoothstep(0.06, 3.8, speed) if grounded else 0.0, weight)
	airborne = lerpf(airborne, 0.0 if grounded else 1.0, weight)
	vertical_speed = lerpf(vertical_speed, rise, weight)
	stride_phase = fposmod(stride_phase + speed * dt / 1.42, 1.0)

func _pose_legs(skeleton: Skeleton3D) -> void:
	if leg_bones.is_empty():
		for bone_name in ["thigh.l", "calf.l", "foot.l", "thigh.r", "calf.r", "foot.r"]:
			leg_bones.append(skeleton.find_bone(bone_name))
	for side in range(2):
		var thigh := leg_bones[side * 3]
		var calf := leg_bones[side * 3 + 1]
		var foot := leg_bones[side * 3 + 2]
		if mini(thigh, mini(calf, foot)) < 0:
			continue
		var hip_pose := skeleton.get_bone_global_pose(thigh)
		var knee_pose := skeleton.get_bone_global_pose(calf)
		var foot_pose := skeleton.get_bone_global_pose(foot)
		var upper := hip_pose.origin.distance_to(knee_pose.origin)
		var lower := knee_pose.origin.distance_to(foot_pose.origin)
		if minf(upper, lower) < 0.001:
			continue
		var phase := fposmod(stride_phase + side * 0.5, 1.0)
		var swing := phase >= 0.55
		var progress := (phase - 0.55) / 0.45 if swing else phase / 0.55
		var reach := lerpf(-0.44, 0.44, smoothstep(0.0, 1.0, progress)) if swing else lerpf(0.44, -0.44, progress)
		var lift := sin(progress * PI) * 0.28 if swing else 0.0
		var leg := upper + lower
		var support := foot_fake * (0.24 if side == 1 else -0.08)
		var tuck := airborne * clampf(0.17 + vertical_speed * 0.012, 0.08, 0.25)
		var target := foot_pose.origin + Vector3(0, lift * running + tuck + maxf(support, 0.0) + crouch * 0.07, reach * running + tuck * 0.6 + support) * leg
		var axis := (target - hip_pose.origin).normalized()
		if axis.is_zero_approx():
			continue
		var distance := clampf(hip_pose.origin.distance_to(target), absf(upper - lower) + 0.001, leg - 0.001)
		var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
		var bend := (Vector3.BACK - axis * Vector3.BACK.dot(axis)).normalized()
		var knee := hip_pose.origin + axis * along + bend * sqrt(maxf(0.0, upper * upper - along * along))
		target = hip_pose.origin + axis * distance
		hip_pose.basis = Basis(Quaternion(hip_pose.origin.direction_to(knee_pose.origin), hip_pose.origin.direction_to(knee))) * hip_pose.basis
		knee_pose.basis = Basis(Quaternion(knee_pose.origin.direction_to(foot_pose.origin), knee.direction_to(target))) * knee_pose.basis
		knee_pose.origin = knee
		foot_pose.origin = target
		skeleton.set_bone_global_pose(thigh, hip_pose)
		skeleton.set_bone_global_pose(calf, knee_pose)
		skeleton.set_bone_global_pose(foot, foot_pose)

func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if procedural:
		_pose_legs(skeleton)
	if head_bone < 0:
		return
	var size := skeleton.get_bone_pose_scale(head_bone)
	skeleton.set_bone_pose_scale(head_bone, size * Vector3(0.76, 0.81, 0.76))
	var rotation := skeleton.get_bone_pose_rotation(head_bone)
	var stabilization := Quaternion(Vector3.RIGHT, sin(stride * TAU) * running * 0.035)
	skeleton.set_bone_pose_rotation(head_bone, rotation * stabilization)
