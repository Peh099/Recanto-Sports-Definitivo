extends Node3D
## Read-only instrumentation of the final skinned pose, after all IK/easing.
const MOTION := preload("res://game/avatar/athlete_motion.gd")
var lines := ImmediateMesh.new()
var material := StandardMaterial3D.new()
var metrics := {}
var _previous_feet := {}

func _ready() -> void:
	var drawing := MeshInstance3D.new()
	drawing.mesh = lines
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	drawing.material_override = material
	add_child(drawing)

func inspect_pose(actor: Node3D, rig: Node3D, racket: Node3D, visual: RefCounted, delta: float) -> void:
	var motion := MOTION.from_rig(rig) as MOTION
	if motion == null or motion.experimental_skeleton == null:
		return
	var skeleton := motion.experimental_skeleton
	metrics = {"length_error": 0.0, "wrist": 0.0, "elbow_min": 180.0, "elbow_max": 0.0,
		"knee_min": 180.0, "knee_max": 0.0, "slip": 0.0, "support": visual.support_error,
		"ground_contacts": 0, "gait": visual.body.gait}
	for side in [1.0, -1.0]:
		var suffix := ".R" if side > 0.0 else ".L"
		var joints := {}
		for part in ["UpperArm", "Forearm", "Hand", "Thigh", "Shin", "Foot"]:
			var bone := skeleton.find_bone(part + suffix)
			joints[part] = skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
			if part in ["Forearm", "Hand", "Shin", "Foot"]:
				var parent := skeleton.get_bone_parent(bone)
				# Measure in the rig's frame: appearance height/width can give
				# the whole avatar a nonuniform scale, independent of animation.
				var length := skeleton.get_bone_rest(bone).origin.length()
				if part in ["Forearm", "Hand"]:
					length *= motion.current_arm_length_scale()
				var actual := skeleton.get_bone_global_pose(bone).origin.distance_to(skeleton.get_bone_global_pose(parent).origin)
				var model_scale := skeleton.global_basis.get_scale()
				metrics.length_error = maxf(metrics.length_error, absf(actual - length) * model_scale[model_scale.max_axis_index()])
		var elbow := rad_to_deg((joints.UpperArm as Vector3).direction_to(joints.Forearm).angle_to((joints.Forearm as Vector3).direction_to(joints.Hand)))
		var knee := rad_to_deg((joints.Thigh as Vector3).direction_to(joints.Shin).angle_to((joints.Shin as Vector3).direction_to(joints.Foot)))
		metrics.elbow_min = minf(metrics.elbow_min, elbow)
		metrics.elbow_max = maxf(metrics.elbow_max, elbow)
		metrics.knee_min = minf(metrics.knee_min, knee)
		metrics.knee_max = maxf(metrics.knee_max, knee)
		metrics.wrist = maxf(metrics.wrist, motion.wrist_bend(side))
		var foot_world := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Foot" + suffix))
		var contact_point := Vector3.ZERO
		var lowest := INF
		for point: Vector3 in visual.body.sole_points(side):
			var at := foot_world * point
			if at.y < lowest:
				lowest = at.y
				contact_point = point
		var planted: bool = visual.body.feet.get(side, {}).get("planted", false) and lowest - actor.global_position.y < 0.02
		if lowest - actor.global_position.y < 0.004:
			metrics.ground_contacts += 1
		if delta > 0.0 and _previous_feet.has(side) and planted and _previous_feet[side].planted:
			var travel: Vector3 = foot_world * contact_point - (_previous_feet[side].frame as Transform3D) * contact_point
			travel.y = 0.0
			metrics.slip = maxf(metrics.slip, travel.length() / delta)
		_previous_feet[side] = {"frame": foot_world, "planted": planted}
	var surface := motion.palm_surface(1.0)
	var grip: Vector3 = surface[0] + surface[1] * visual.GRIP_DEPTH + surface[2] * visual.GRIP_SHIFT
	metrics.grip = racket.global_position.distance_to(grip)
	metrics.sole = minf(visual.body.sole_height(skeleton, actor, 1.0), visual.body.sole_height(skeleton, actor, -1.0))
	metrics.warning = ""
	if float(metrics.slip) > 0.3:
		metrics.warning = "Revisar: pé deslizando durante o apoio."
	if visual.support_active and float(metrics.support) > 0.015:
		metrics.warning += " Mão de apoio fora do contato."
	lines.clear_surfaces()
	if not visible:
		return
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		if parent < 0:
			continue
		var at := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
		var from := skeleton.to_global(skeleton.get_bone_global_pose(parent).origin)
		lines.surface_set_color(Color("76efb8"))
		lines.surface_add_vertex(to_local(from))
		lines.surface_add_vertex(to_local(at))
	_mark(surface[0], Color("ffe06b"))
	_mark(racket.global_position, Color("ff7997"))
	if visual.support_active:
		_mark(visual.support_target, Color("7cdfff"))
	lines.surface_end()

func _mark(at: Vector3, tint: Color) -> void:
	lines.surface_set_color(tint)
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		lines.surface_add_vertex(to_local(at - axis * 0.012))
		lines.surface_add_vertex(to_local(at + axis * 0.012))

func reset() -> void:
	_previous_feet.clear()

func summary(support_active: bool) -> String:
	if metrics.is_empty():
		return "Modelo não disponível."
	return "Âncora do cabo: %.1f mm · apoio: %s\nPunhos: %.1f° · cotovelos: %.0f–%.0f°\nJoelhos: %.0f–%.0f° · sola: %.1f mm\nVariação dos membros: %.3f mm\nDeslize do apoio: %.2f m/s\nPés no chão: %d" % [
		metrics.grip * 1000, "%.1f mm" % (metrics.support * 1000) if support_active else "livre",
		metrics.wrist, metrics.elbow_min, metrics.elbow_max, metrics.knee_min, metrics.knee_max,
		metrics.sole * 1000, metrics.length_error * 1000, metrics.slip, metrics.ground_contacts] + ("\n" + String(metrics.warning) if not String(metrics.warning).is_empty() else "")
