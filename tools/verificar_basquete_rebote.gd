extends SceneTree
## Capture a descending rebound and verify the transition into possession.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var config := root.get_node("GameConfig")
	config.set_meta("basketball_settings", {"practice": true, "size": 1, "teams": [0, 1], "bots": [], "duration": 0, "network": ""})
	var court = load("res://game/basketball/basketball.tscn").instantiate()
	root.add_child(court)
	if court.get_script() == null:
		quit(1)
		return
	await process_frame
	court.set_physics_process(false)
	var first_person := "--primeira-pessoa" in args
	court._set_developer_third_person(not first_person)
	court.roster[0].position = Vector3(0, 0.50, 0)
	court.owner_index = -1
	court.opening_tip = false
	court.flight_kind = "loose"
	court.ball.global_position = court.roster[0].to_global(Vector3(0, 1.40, -0.4))
	court.ball_visual.global_position = court.ball.global_position
	court.ball_velocity = Vector3(0.0, -3.0, 0.0)
	var weight: float = court._receive_weight(0)
	if weight < 0.55 or not court.lan_state().get("rebound", false):
		push_error("Rebound anticipation did not engage.")
		quit(1)
		return
	if first_person:
		court._update_view()
		court.camera.look_at(court.ball.global_position)
		for tick in 20:
			court._animate_hands(1.0 / 120.0)
		for hand in court.view_hands:
			var gap: float = hand.global_position.distance_to(court.ball_visual.global_position) - court.BALL_RADIUS
			print("BASQUETE_REBOTE_VISAO folga=", gap, " visivel=", hand.visible)
			if not hand.visible or gap < -0.04 or gap > 0.10:
				push_error("First person rebound hand outside the contact band.")
				quit(1)
				return
	for tick in 20:
		court._update_court_hands(1.0 / 120.0)
	var motion = preload("res://game/avatar/athlete_motion.gd").from_rig(court.rigs[0])
	for side in [-1.0, 1.0]:
		var palm: Vector3 = motion.palm_surface(side)[0]
		var gap: float = palm.distance_to(court.ball_visual.global_position) - court.BALL_RADIUS
		print("BASQUETE_PALMA lado=", side, " folga=", gap)
		if gap < -0.02 or gap > 0.05:
			push_error("Rebound palm missed the contact band.")
			quit(1)
			return
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		if not first_person:
			var camera := Camera3D.new()
			root.add_child(camera)
			var target: Vector3 = court.roster[0].position + Vector3.UP
			camera.look_at_from_position(target + Vector3(2.2, 0.6, -2.7), target)
			camera.make_current()
		court.process_mode = Node.PROCESS_MODE_DISABLED
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0]) != OK:
			quit(1)
			return
	court.process_mode = Node.PROCESS_MODE_INHERIT
	var previous: Vector3 = court.ball_visual.global_position
	court.flight_time = 0.25
	court.request_catch(0)
	court._step_ball(1.0 / 120.0)
	if court.owner_index != 0 or court.receive_carry_left <= 0.0 or court.receive_carry_from != previous:
		push_error("Rebound carry failed, owner=%s, carry=%s, attempts=%s, ball=%s" % [court.owner_index, court.receive_carry_left, court.catch_attempts, court.ball.position])
		quit(1)
		return
	print("BASQUETE_REBOTE apoio=", weight, " transicao=", court.receive_carry_left)
	quit()
