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
	var samples := 0
	var worst := 0.0
	var total := 0.0
	for step in 46:
		court._move(0, Vector3.BACK * signf(rim.z), DT, 3.5)
		court._tick_jump(DT, false)
		var velocity: Vector3 = court.movement_velocity[0]
		velocity.y = court.jump_speed
		court._pose_athlete(0, velocity, DT)
		court._step_ball(DT)
		court._update_court_hands(DT)
		var phase: float = 1.0 - court.dunk_left / court.DUNK_REACH_TIME
		if phase >= 0.18 and phase <= 0.78:
			var palm: Vector3 = animator.palm_surface(1.0)[0]
			var gap := palm.distance_to(court.ball.global_position) - float(court.BALL_RADIUS)
			total += absf(gap)
			worst = maxf(worst, absf(gap))
			samples += 1
		if step == 26 and not args.is_empty() and DisplayServer.get_name() != "headless":
			var target := player.global_position + Vector3.UP * 1.25
			court.camera.look_at_from_position(target + Vector3(3.1, 0.8, -signf(rim.z) * 2.2), target)
			await process_frame
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(args[0]) != OK:
				quit(1)
				return
	print("BASQUETE_ENTERRADA amostras=", samples, " media=", total / maxi(samples, 1), " maximo=", worst)
	var passed := samples >= 25 and total / samples <= 0.025 and worst <= 0.11
	quit(0 if passed else 1)
