extends SceneTree
## Stages an assisted dunk and records the palm-to-ball gap through the lift.

const MOTION := preload("res://game/avatar/athlete_motion.gd")
const DT := 1.0 / 120.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var config := root.get_node("GameConfig")
	config.set_meta("basketball_settings", {"practice": true, "size": 1, "teams": [0, 1], "bots": [], "duration": 0, "network": ""})
	var court = load("res://game/basketball/basketball.tscn").instantiate()
	root.add_child(court)
	if court.get_script() == null:
		quit(1)
		return
	await process_frame
	court.process_mode = Node.PROCESS_MODE_DISABLED
	court._set_developer_third_person(true)
	var rim: Vector3 = court._hoop(0)
	var player: Node3D = court.roster[0]
	player.position = rim + Vector3(0, 1.46 - rim.y, -signf(rim.z) * 1.10)
	player.rotation.y = atan2(0.0, -signf(rim.z))
	court.view_yaw = player.rotation.y
	court.boosted_jump[0] = true
	court.jump_height = player.position.y
	court.jump_speed = sqrt(2.0 * court._jump_gravity() * (2.85 - court.jump_height))
	court.owner_index = 0
	court.opening_tip = false
	court._shoot(0, court.DUNK_RELEASE, rim)
	if court.dunk_left <= 0.0:
		push_error("Assisted dunk did not launch.")
		quit(1)
		return
	var animator := MOTION.from_rig(court.rigs[0]) as MOTION
	var args := OS.get_cmdline_user_args()
	var measure_cpu := "--cpu" in args
	var capture := not args.is_empty() and not measure_cpu and DisplayServer.get_name() != "headless"
	var animation_times := PackedFloat64Array()
	var recovery_times := PackedFloat64Array()
	var samples := 0
	var worst := 0.0
	var total := 0.0
	for step in 46:
		court._move(0, Vector3.BACK * signf(rim.z), DT, 3.5)
		court._tick_jump(DT, false)
		var velocity: Vector3 = court.movement_velocity[0]
		velocity.y = court.jump_speed
		var pose_begin := Time.get_ticks_usec() if measure_cpu else 0
		court._pose_athlete(0, velocity, DT)
		var pose_elapsed := Time.get_ticks_usec() - pose_begin if measure_cpu else 0
		court._step_ball(DT)
		var hands_begin := Time.get_ticks_usec() if measure_cpu else 0
		court._update_court_hands(DT)
		if measure_cpu:
			animation_times.push_back(pose_elapsed + Time.get_ticks_usec() - hands_begin)
		var phase: float = 1.0 - court.dunk_left / court.DUNK_REACH_TIME
		if phase >= 0.18 and phase <= 0.78:
			var palm: Vector3 = animator.palm_surface(1.0)[0]
			var gap := palm.distance_to(court.ball.global_position) - float(court.BALL_RADIUS)
			total += absf(gap)
			worst = maxf(worst, absf(gap))
			samples += 1
		if step == 26 and capture and not await _capture(court.camera, player, rim, args[0]):
			quit(1)
			return
	var scored := false
	var released := false
	var score_before: int = court.score[0]
	var landed := false
	var ankle_error := 0.0
	var ankle_anchor := {}
	var support_ticks := 0
	var drift := 0.0
	for tick in 180:
		var physics_begin := Time.get_ticks_usec() if measure_cpu else 0
		court._physics_process(DT)
		var physics_elapsed := Time.get_ticks_usec() - physics_begin if measure_cpu else 0
		if not released and court.dunk_left <= 0.0 and court.flight_kind == "shot" and court.ball_velocity.y < 0.0:
			released = true
			if capture and not await _capture(court.camera, player, rim, args[0].get_basename() + "-soltura.png"):
				quit(1)
				return
		if court.basket_display_left > 0.0:
			scored = court.score[0] == score_before + 2
		if scored and player.position.y <= 0.001:
			landed = true
			if measure_cpu:
				recovery_times.push_back(physics_elapsed)
			var skeleton := animator.experimental_skeleton
			for name in ["Foot.L", "Foot.R"]:
				var bone := skeleton.find_bone(name)
				var actual := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
				var rest := skeleton.to_global(skeleton.get_bone_global_rest(bone).origin)
				var at := Vector2(actual.x, actual.z)
				if not ankle_anchor.has(name):
					ankle_anchor[name] = at
				drift = maxf(drift, at.distance_to(ankle_anchor[name]))
				ankle_error = maxf(ankle_error, absf(actual.y - rest.y))
			support_ticks += 1
			if support_ticks == 18 and capture and not await _capture(court.camera, player, rim, args[0].get_basename() + "-pouso.png"):
				quit(1)
				return
			if support_ticks >= 18:
				break
	print("BASQUETE_POUSO amostras=", support_ticks, " deslizamento=", drift, " desvio vertical=", ankle_error)
	print("BASQUETE_ENTERRADA soltura=", released, " cesta=", scored, " pouso=", landed)
	print("BASQUETE_ENTERRADA amostras=", samples, " media=", total / maxi(samples, 1), " maximo=", worst)
	var passed := released and scored and landed and support_ticks == 18 and drift <= 0.025 and ankle_error <= 0.025 and samples >= 25 and total / samples <= 0.025 and worst <= 0.11
	if measure_cpu:
		_report_cpu("pose-e-maos", animation_times)
		_report_cpu("quadro-fisico-no-apoio", recovery_times)
	quit(0 if passed else 1)

func _capture(camera: Camera3D, player: Node3D, rim: Vector3, path: String) -> bool:
	var target := player.global_position + Vector3.UP * 1.25
	camera.look_at_from_position(target + Vector3(3.1, 0.8, -signf(rim.z) * 2.2), target)
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path) == OK
func _report_cpu(stage: String, values: PackedFloat64Array) -> void:
	if values.is_empty():
		print("BASQUETE_CPU %s · sem amostras" % stage)
		return
	values.sort()
	var total := 0.0
	for sample in values:
		total += sample
	print("BASQUETE_CPU %s · %d amostras · média %.3f ms · p95 %.3f ms" % [
		stage, values.size(), total / values.size() / 1000.0, values[int(values.size() * 0.95)] / 1000.0])
