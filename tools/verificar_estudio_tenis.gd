extends Node
## Run this scene headlessly. -- --capture also saves a GPU-rendered overview.
const STUDIO := preload("res://tools/tennis_animation_viewer.tscn")
var checks := 0
var failures: Array[String] = []

func _ready() -> void:
	preload("res://tools/janela_oculta.gd").hide_window()
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok and label not in failures:
		failures.append(label)

func _run() -> void:
	var studio = STUDIO.instantiate()
	add_child(studio)
	studio.set_process(false)
	var motion = studio.MOTION.from_rig(studio.rig)
	var skeleton: Skeleton3D = motion.experimental_skeleton
	_check(skeleton != null, "actual game skeleton loaded")
	if skeleton == null:
		printerr("TENNIS_STUDIO_VERIFY: imported athlete missing; restore/reimport model assets")
		get_tree().quit(1)
		return
	_verify_skin(studio)
	_verify_roll(studio)
	# Every sport now plays the same athlete: the arm length is baked into the
	# model (arm_lengthen.gd), nothing left to apply with the joints.
	_check(is_equal_approx(float(skeleton.get_meta("arm_baked", 1.0)), studio.MOTION.arm_length_scale()), "tennis uses the athlete's baked arm length")
	_check(is_equal_approx(motion.current_arm_length_scale(), 1.0), "no extra joint stretch over the baked arm")
	# Measure actual posed soles, not the planned IK support flags. Slow
	# walking must have continuous ground support and double support.
	studio.selected = 1
	studio._seek(0.7)
	var double_support := 0
	for frame in 240:
		studio._advance()
		var right: float = studio.tennis.body.sole_height(skeleton, studio.actor, 1.0)
		var left: float = studio.tennis.body.sole_height(skeleton, studio.actor, -1.0)
		_check(minf(left, right) < 0.004, "walking never has both shoes airborne")
		if maxf(left, right) < 0.004:
			double_support += 1
	_check(double_support > 24, "walking includes double support")
	studio.selected = 0
	studio._seek(0.1)
	var hop_peak := 0.0
	var hop_air := 0
	var hop_ground := 0
	var waiting_root: Transform3D = studio.actor.transform
	for frame in 240:
		studio._advance()
		var sole := minf(studio.tennis.body.sole_height(skeleton, studio.actor, 1.0), studio.tennis.body.sole_height(skeleton, studio.actor, -1.0))
		hop_peak = maxf(hop_peak, sole)
		if sole > 0.006: hop_air += 1
		if sole < 0.004: hop_ground += 1
	_check(hop_peak > 0.012 and hop_peak < 0.035, "ready warmup includes small visible hops")
	_check(hop_air > 10 and hop_ground > 100, "ready hops alternate flight and grounded loading")
	_check(studio.actor.transform.is_equal_approx(waiting_root), "warmup does not move the gameplay root")
	_check(studio.TENNIS.TENNIS_BODY.ready_hop(0.2, studio.tuning).is_equal_approx(studio.TENNIS.TENNIS_BODY.ready_hop(4.2, studio.tuning)), "warmup cycle closes at the laboratory loop")
	for lateral_action in [3, 4]:
		studio.selected = lateral_action
		studio._seek(0.7)
		for frame in 120:
			studio._advance()
			var right_foot: Vector3 = studio.actor.to_local(skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot.R")).origin))
			var left_foot: Vector3 = studio.actor.to_local(skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot.L")).origin))
			var width: float = right_foot.x - left_foot.x
			_check(width > 0.22 and width < 0.62, "reference shuffle keeps an athletic base without joining feet or splits")
	var center: Vector3 = studio.racket.get_meta("head_center")
	var radius: Vector2 = studio.racket.get_meta("head_radius")
	var upper: float = studio.racket.get_meta("grip_max")
	var support: Vector3 = studio.racket.get_meta("support_point")
	_check(upper + 0.10 < center.y - radius.y, "grip and string bed have a separate throat")
	_check(support.y + 0.10 < upper, "support hand has room below the fork")
	for action in studio.MOVES.size():
		studio.selected = action
		for at in [0.0, 0.7, 1.1, 2.0, 3.8]:
			studio._seek(at)
			var metrics: Dictionary = studio.inspector.metrics
			_check(float(metrics.grip) < 0.002, "racket stays attached to palm")
			_check(float(metrics.wrist) <= 32.01, "wrist stays inside bend limit")
			_check(float(metrics.length_error) < 0.00001, "no stretched limbs")
			_check(float(metrics.knee_min) >= 7.9 and float(metrics.knee_max) <= 135.1, "knees flex forward within limits")
			_check(float(metrics.sole) >= -0.0001, "shoes stay above floor")
			_check(float(metrics.elbow_max) <= 115.1, "elbows do not fold backwards")
			for suffix in [".R", ".L"]:
				var helper := skeleton.find_bone("KneeSupport" + suffix)
				_check(helper >= 0, "real model includes knee deformation support")
				if helper >= 0:
					var shin := skeleton.find_bone("Shin" + suffix)
					var expected := Quaternion.IDENTITY.slerp(skeleton.get_bone_pose_rotation(shin), 0.5)
					_check(skeleton.get_bone_pose_rotation(helper).normalized().is_equal_approx(expected.normalized()), "knee skin follows the current tennis joint")
			_check(skeleton.get_bone_pose_scale(skeleton.find_bone("Head")).is_equal_approx(Vector3.ONE * studio.MOTION.head_scale()), "timeline preserves authored head proportions")
			var root_before: Transform3D = studio.actor.transform
			studio._pose_tennis(studio.STEP)
			_check(studio.actor.transform.is_equal_approx(root_before), "visual never moves gameplay actor")
		studio._frame(1)
		_check(is_equal_approx(studio.time, 3.8 + 1.0 / 60.0), "frame stepping")
		studio._frame(-1)
		_check(is_equal_approx(studio.time, 3.8), "backward frame stepping")
	studio.selected = 8
	studio._seek(0.8)
	var serve_palm: Vector3 = motion.palm_surface(studio.TENNIS.RACKET_SIDE)[0]
	_check(serve_palm.y > motion.experimental_shoulder(studio.TENNIS.RACKET_SIDE).y + 0.14, "serve raises the hitting hand above the shoulder")
	var head_pose: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var bed: Vector3 = studio.racket.to_global(studio.racket.get_meta("head_center"))
	_check(bed.y > head_pose.origin.y + 0.37, "serve string bed reaches above the head")
	studio.selected = 0
	studio._seek(1.0)
	_check(studio.tennis.support_active, "ready stance engages the support hand")
	_check(studio.tennis.support_error < 0.002, "support hand touches racket in ready stance")
	var pose: Array = []
	for bone in skeleton.get_bone_count():
		pose.append(skeleton.get_bone_pose(bone))
	studio._seek(1.0)
	for bone in skeleton.get_bone_count():
		_check(skeleton.get_bone_pose(bone).is_equal_approx(pose[bone]), "deterministic timeline seeking")
	studio.tuning.step_reach = 0.12
	studio._seek(0.5)
	_check(is_equal_approx(float(studio.tennis.body.tuning.step_reach), 0.12), "live preview uses same body solver")
	studio._reload_tuning()
	_check(is_equal_approx(float(studio.tennis.body.tuning.step_reach), float(studio.tuning.step_reach)), "reload restores saved game tuning")
	if "--capture" in OS.get_cmdline_user_args():
		studio.selected = 0
		studio._seek(1.0)
		studio.inspector.visible = true
		studio._inspect(0.0)
		for frame in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("tennis-studio-final.png"))
	print("TENNIS_STUDIO_VERIFY ", JSON.stringify({"checks": checks, "failures": failures, "actions": studio.MOVES.size(), "support_error_mm": studio.tennis.support_error * 1000}))
	get_tree().quit(0 if failures.is_empty() else 1)

func _verify_skin(studio: Node) -> void:
	# Check the real asset, including outfits not selected in the laboratory.
	var source: Node3D = load(studio.LOOK.BODY_MODEL).instantiate()
	var originals := {}
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		originals[String(mesh.name)] = mesh.mesh
	var repaired_count: int = studio.TENNIS.HAND_SKIN.apply(source)
	var checked := 0
	var cloth_errors := 0
	var distal_errors := 0
	var weight_errors := 0
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var cloth: bool = String(mesh.name) in studio.TENNIS.HAND_SKIN.CLOTH
		if mesh.skin == null or not (cloth or String(mesh.name) in ["Corpo", "Item__gloves"]):
			continue
		var original: ArrayMesh = originals[String(mesh.name)]
		_check(mesh.mesh.get_surface_count() == original.get_surface_count(), "skin repair preserves surface count")
		_check(mesh.mesh.get_blend_shape_count() == original.get_blend_shape_count(), "skin repair preserves shape keys")
		var names := {}
		for bind in mesh.skin.get_bind_count():
			names[String(mesh.skin.get_bind_name(bind))] = bind
		for surface in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			if arrays.is_empty() or arrays[Mesh.ARRAY_BONES] == null:
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for vertex in vertices.size():
				checked += 1
				var total := 0.0
				for slot in 4:
					total += weights[vertex * 4 + slot]
				if absf(total - 1.0) > 0.0001:
					weight_errors += 1
				for suffix in [".R", ".L"]:
					if not names.has("Hand" + suffix):
						continue
					var finger_weight := 0.0
					var forearm_weight := 0.0
					for slot in 4:
						var bind: int = bones[vertex * 4 + slot]
						var value: float = weights[vertex * 4 + slot]
						if bind in [names.get("Fingers1" + suffix), names.get("Fingers2" + suffix), names.get("Thumb" + suffix)]:
							finger_weight += value
						if bind == names.get("Forearm" + suffix):
							forearm_weight += value
					if cloth and finger_weight > 0.0001:
						cloth_errors += 1
					var local: Vector3 = mesh.skin.get_bind_pose(names["Hand" + suffix]) * vertices[vertex]
					var along: float = local.dot(studio.MOTION._hand_axis(studio.MOTION.HAND_FINGERS, 1.0 if suffix == ".R" else -1.0))
					if not cloth and along >= 0.035 and finger_weight > 0.1 and forearm_weight > 0.0001:
						distal_errors += 1
	print("TENNIS_SKIN_VERIFY ", JSON.stringify({"repaired": repaired_count, "vertices": checked, "cloth_errors": cloth_errors, "distal_errors": distal_errors, "weight_errors": weight_errors}))
	_check(repaired_count > 0 and checked > 100, "real skinned mesh was read and repaired")
	_check(cloth_errors == 0, "finger curl cannot pull sleeves or wristbands")
	_check(distal_errors == 0, "distal fingers are not tethered to the forearm")
	_check(weight_errors == 0, "repaired skin weights remain normalized")
	var repaired_meshes := {}
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		repaired_meshes[String(mesh.name)] = mesh.mesh
	studio.TENNIS.HAND_SKIN.apply(source)
	var reused := true
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		reused = reused and mesh.mesh == repaired_meshes[String(mesh.name)]
	_check(reused, "restarting a preview does not clone repaired meshes again")
	source.free()

func _verify_roll(studio: Node) -> void:
	for direction in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		studio.selected = 14
		studio.defense_direction = direction
		studio._seek(0.60)
		var peak_angle := 0.0
		var peak_knee := 0.0
		var previous_angle := 0.0
		for frame in 100:
			var root_before: Vector3 = studio.actor.position
			studio._advance()
			var expected: Vector3 = root_before + (direction * 3.8 * studio.STEP if studio.time > 0.6 and studio.time < 1.0 else Vector3.ZERO)
			_check(studio.actor.position.distance_to(expected) < 0.00001, "roll preserves gameplay displacement")
			if studio.tennis.roll_active:
				_check(studio.tennis.roll_angle + 0.00001 >= previous_angle, "roll completes its rotation continuously")
				_check(studio.tennis.roll_clearance >= 0.006, "roll keeps body and held racket above court")
				previous_angle = studio.tennis.roll_angle
				peak_angle = maxf(peak_angle, previous_angle)
				peak_knee = maxf(peak_knee, float(studio.inspector.metrics.knee_max))
		_check(peak_angle > TAU - 0.01, "defense performs a complete roll")
		_check(peak_knee > 80.0, "rolling body tucks the legs instead of cartwheeling upright")
		_check(not studio.tennis.roll_active and studio.rig.rotation.is_zero_approx(), "roll recovers upright")
		_check(Vector2(studio.rig.position.x, studio.rig.position.z).length() < 0.00001, "roll does not accumulate visual root drift")
	studio.defense_direction = Vector3.RIGHT
	studio.selected = 14
	studio._seek(0.78)
	var interrupted_angle: float = studio.tennis.roll_angle
	studio.selected = 0
	studio._advance()
	_check(studio.tennis.roll_active and studio.tennis.roll_angle >= interrupted_angle, "successful early return does not snap a half-roll upright")
	for frame in 90:
		studio._advance()
	_check(not studio.tennis.roll_active, "early-return roll finishes its recovery")
