extends Node
var court: Node
var checks := 0
var failures: Array[String] = []

func _ready() -> void:
	Engine.set_meta("tennis_verify_running", true)
	# The standard keys, whatever the player saved.
	var keys := preload("res://game/core/teclas_esportes.gd")
	keys.use_store(keys.make_store())
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("TENNIS_FAIL ", label)

func fresh() -> void:
	court._start_match()
	court.set_physics_process(false)
	court.set_process_input(false)

func point(who: int) -> void:
	court.state = "rally"
	court._award_point(who, "TEST")

func _run() -> void:
	court = load("res://game/tennis/tennis.tscn").instantiate()
	get_tree().root.add_child(court)
	await get_tree().process_frame
	await get_tree().process_frame
	fresh()
	# Deuce must not end a game; advantage can return to deuce.
	for i in range(3):
		point(0)
		point(1)
	check(court.games == [0, 0] and court._point_text(0) == "40", "deuce")
	point(0)
	check(court._point_text(0) == "AD", "advantage")
	point(1)
	check(court._point_text(0) == "40", "advantage cancelled")
	point(1)
	point(1)
	check(court.games == [0, 1] and court.server == 1, "game and alternate server")
	# A set at 6-5 continues; 7-5 finishes.
	fresh()
	court.games = [5, 5]
	for i in range(4): point(0)
	check(court.games == [6, 5] and court.state != "finished", "6-5 continues")
	for i in range(4): point(0)
	check(court.sets == [1, 0] and court.state == "finished", "7-5 wins set")
	check(court.result_panel.visible and court.result_heading.text == "Você venceu!" and "7 × 5" in court.result_detail.text, "result identifies the winner and the final games")
	check(court.score_rows[0][1].text == "—" and court.score_rows[0][2].text == "7", "finished scoreboard preserves games and removes live points")
	# Tiebreak serving sequence: A, BB, AA, BB ...
	fresh()
	court.games = [6, 5]
	for i in range(4): point(1)
	check(court.tiebreak, "6-6 tiebreak")
	var first: int = court.server
	point(0)
	check(court.server == 1-first, "tiebreak second serve")
	point(1)
	check(court.server == 1-first, "tiebreak third serve")
	point(0)
	check(court.server == first, "tiebreak fourth serve")
	court.points = [6, 6]
	point(0)
	check(court.state != "finished", "tiebreak win by two")
	point(0)
	check(court.sets == [1, 0], "tiebreak completes set")
	fresh()
	court._fault("TEST")
	check(court.faults == 1 and court.points == [0, 0], "first fault no point")
	court.state = "serve"
	court._fault("TEST")
	check(court.points == [0, 1], "double fault")
	# Every shot must follow a finite legal arc and land inside the selected court.
	for kind in range(7):
		for who in range(2):
			fresh()
			court.ball.position = Vector3(-2, 1.2, court._side(who)*10)
			court._launch(who, kind, Vector3(2, court.R, -court._side(who)*9), 0.8)
			var samples := 0
			while court.bounces == 0 and court.state == "rally" and samples < 900:
				court._step_ball(1.0/240.0)
				samples += 1
			check(court.bounces == 1 and court.ball.position.is_finite(), "legal arc %d side %d" % [kind, who])
			check(absf(court.ball.position.x - 2) < 0.25 and absf(absf(court.ball.position.z) - 9) < 0.3, "target accuracy %d side %d" % [kind, who])
	# A valid service must bounce in the diagonal service box, from either side.
	for server in range(2):
		for parity in range(2):
			fresh()
			court.server = server
			court.points = [parity, 0]
			court._reset_point()
			court.state = "toss"
			court.toss = 0.58
			court.ball.position = court.athletes[server].position + Vector3(0.25, 2.8, -court._side(server)*0.3)
			court._serve(0)
			for tick in range(900):
				if court.bounces > 0 or court.state != "rally": break
				court._step_ball(1.0/240)
			check(court.bounces == 1 and court.faults == 0, "service box %d parity %d" % [server, parity])
	# Perfect timing preserves the racket, early blocks take damage, special breaks it.
	for kind in [5, 6]:
		for perfect in [true, false]:
			fresh()
			court.state = "rally"
			court.last_hit = 1
			court.crossed = true
			court.incoming_kind = kind
			court.ball.position = court.athletes[0].position + Vector3(0, 1.0, -0.7)
			court.time = 10
			court.pressed_at[0] = 10.0 if perfect else 9.0
			court.buffer[0] = 9.0
			court.charging[0] = true
			court._try_hit(0)
			check((court.durability[0] == 3 and court.spare[0] == 2) if perfect else (court.durability[0] == 2 if kind == 5 else court.spare[0] == 1), "block kind %d perfect %s" % [kind, perfect])
	fresh()
	court.simple = true
	court.energy = [100.0, 100.0]
	court.state = "rally"
	court.last_hit = 1
	court._press(0, 6)
	check(court.zone_owner == -1, "simple mode excludes special")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.energy[0] = 100
	court.crossed = true
	court.ball.position = court.athletes[0].position + Vector3(0, 1.1, -3.0)
	court._update_hud()
	check(court.match_hud.special_key == "Q", "full local meter displays the keyboard special button")
	court._press(0, 6)
	check(court.zone_owner == 0 and court.zone_phase == "intro" and not court.landing.visible, "special begins with a cinematic before aiming")
	court._tick_special_intro(court.SPECIAL_INTRO * 0.5)
	check(court.athletes[0].position.y > 1.0, "special raises the player off the court")
	court._tick_special_intro(court.SPECIAL_INTRO * 0.5)
	court._update_camera(0.0)
	check(court.zone_phase == "aim" and court.athletes[0].position.y == 0 and court.special_overlay.phase == "aim" and court.aim_camera.current, "jump ends with first-person aim")
	court._physics_process(0.2)
	check(court.energy[0] < 100.0 and court.energy[0] > 0.0, "aiming consumes energy progressively")
	court._fire_zone()
	check(court.zone_phase == "windup" and court.landing.visible, "power confirms target before launch")
	court._release_zone()
	check(court.energy[0] == 0 and court.incoming_kind == 6, "special consumes full energy")
	fresh()
	court.energy[0] = 100.0
	court.state = "rally"
	court.last_hit = 0
	court._press(0, 6)
	check(court.zone_owner == -1 and court.energy[0] == 100.0, "the special cannot take back the player's own hit")
	fresh()
	court.energy[0] = 100.0
	court._press(0, 6)
	check(court.state == "serve" and court.zone_owner == -1 and court.energy[0] == 100.0, "a special cannot start or reserve during a serve")
	court.state = "rally"
	court.last_hit = 1
	court.crossed = true
	court.ball.position = court.athletes[0].position + Vector3(0, 1.1, -3.0)
	court.service_flight = true
	court._press(0, 6)
	check(court.zone_owner == 0 and court.zone_phase == "intro", "full special can intercept an incoming serve on its own half")
	court._tick_special_intro(court.SPECIAL_INTRO)
	check(court.zone_phase == "aim", "serve interception reaches full-special aiming normally")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.crossed = true
	court.incoming_kind = 6
	court.ball.position = court.athletes[0].position + Vector3(0, 1.0, 0)
	court._try_hit(0)
	check(court.state == "point" and court.spare[0] == 2 and "BODY SHOT" in court.notice.text, "a body hit without a swing awards only a point")
	for depth in [0.25, 9.0, 13.0]:
		fresh()
		court.ball.position = Vector3(0, 2.0, 9.0)
		court._launch(0, 6, Vector3(0, court.R, -depth), 1.0)
		for tick in range(300):
			if court.state != "rally": break
			court._step_ball(1.0 / 120.0)
		var result := "REDE" if depth < 1.0 else "FORA" if depth > court.L else "DOIS QUIQUES"
		var expected: bool = result in court.notice.text if depth != 9.0 else court.bounces > 0 and court.points[0] == 1
		check(court.state == "point" and expected and court.spare[1] == 2, "special resolves %s through real ball physics" % result)
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.crossed = true
	court.incoming_kind = 6
	court.ball.position = court.athletes[0].position + Vector3(0, 1.0, -0.7)
	court.charging[0] = true
	court.spare[0] = 1
	court._try_hit(0)
	check(court.state == "finished" and court.spare[0] == 0 and court.break_slot == 0, "a mistimed contact with the last racket is a KO")
	for slowed in [false, true]:
		fresh()
		court.state = "rally"
		court.last_hit = 1
		court.crossed = true
		court.incoming_kind = 6
		court.energy[0] = 50.0
		court.slow_used[0] = slowed
		court.ball.position = court.athletes[0].position + Vector3(0, 1.0, -0.60)
		court.velocity = Vector3(0, 0, 42.0)
		court._press(0, 0)
		court._try_hit(0)
		check(court.last_hit == 0 and court.spare[0] == 2 and court.durability[0] == 3 and "BLOQUEIO PERFEITO" in court.notice.text, "perfect block returns a moving special safely")
		check(court.energy[0] == 50.0 if slowed else court.energy[0] > 50.0, "singles block recovers energy only without Zone Speed")
	# Camera: both baseline players fit; smooth transitions preserve screen orientation.
	fresh()
	court.state = "rally"
	for tick in range(180): court._update_camera(1.0/60)
	for who in range(2):
		var feet: Vector2 = court.camera.unproject_position(court.athletes[who].position)
		var head: Vector2 = court.camera.unproject_position(court.athletes[who].position + Vector3.UP*1.8)
		var rect := get_tree().root.get_visible_rect()
		if not (rect.has_point(feet) and rect.has_point(head)):
			print("TENNIS_CAMERA_DIAG ", who, " rect=", rect, " feet=", feet, " head=", head, " camera=", court.camera.position)
		check(rect.has_point(feet) and rect.has_point(head), "camera contains player %d" % who)
	var old_camera: Vector3 = court.camera.position
	court.state = "serve"
	court._update_camera(1.0/60)
	check(court.camera.position.distance_to(old_camera) < 0.6, "serve camera blends")
	for tick in range(180): court._update_camera(1.0/60)
	check(court.camera.position.y < old_camera.y, "serve camera lowers")
	court.server = 1
	for tick in range(180): court._update_camera(1.0/60)
	check(court.camera.position.z > 0, "receiver camera stays behind P1")
	# Serve is queued, cannot teleport into a hit on the button-down frame.
	fresh()
	court._press(0, 2)
	check(court.state == "toss" and not court.serve_pending, "first press tosses")
	court.toss = court.TOSS_PEAK
	court._press(0, 2)
	check(court.state == "toss" and court.serve_pending, "second press queues overhead contact")
	court.toss = court.serve_hit_at
	court._serve(court.serve_kind)
	check(court.state == "rally" and court.serve_grade == "NICE!", "apex button gets NICE despite animation delay")
	var nice_speed: int = court.serve_speed
	fresh()
	court.toss = court.TOSS_PEAK + 0.2
	court._serve(2)
	check(court.serve_speed < nice_speed, "poor timing gives weaker serve")
	for who in range(2):
		for parity in range(2):
			fresh()
			court.server = who
			court.points = [parity, 0]
			var left: Vector3 = court._service_target(Vector2.LEFT)
			var right: Vector3 = court._service_target(Vector2.RIGHT)
			check(left.x < right.x and absf(left.x) < court.W and absf(right.x) < court.W, "screen-relative service aim %d %d" % [who, parity])
	var speeds: Array[float] = []
	for kind in range(3):
		fresh()
		court.toss = court.TOSS_PEAK
		court._serve(kind)
		speeds.append(Vector2(court.velocity.x, court.velocity.z).length())
	check(speeds[2] > speeds[0] and speeds[0] > speeds[1], "flat fastest, topspin next, slice slower")
	# Official Zone Speed budget: 20% minimum, 18% per second thereafter.
	fresh()
	court.energy[0] = 100.0
	court._tick_slow(0, true, 0.1)
	court._tick_slow(0, false, 0.01)
	check(is_equal_approx(court.energy[0], 80.0), "short Zone Speed costs minimum 20")
	court.energy[0] = 100.0
	court._tick_slow(0, true, 2.0)
	court._tick_slow(0, false, 0.01)
	check(is_equal_approx(court.energy[0], 64.0), "Zone Speed continuous 18 per second")
	court.energy[0] = 100.0
	court.state = "rally"
	court._tick_slow(0, true, 0.1)
	court.ball.position = Vector3(0, 1.5, 8)
	court._launch(0, 0, Vector3(0, 0.12, -8), 1.0)
	check(is_equal_approx(court.energy[0], 80.0), "return after Zone Speed cannot regenerate energy")
	# A premature trick must never create free energy just for pressing the button.
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.energy[0] = 50.0
	court.ball.position = Vector3(0, 4, -6)
	court._trick(0, Vector2.LEFT)
	check(court.energy[0] == 30.0 and court.trick_pending[0], "wrong-direction trick debits energy immediately")
	var start_trick: float = court.trick_started[0]
	court._trick(0, Vector2.RIGHT)
	check(court.trick_started[0] == start_trick and court.trick_dir[0].x < 0, "trick cooldown prevents spam")
	for tick in range(60): court._physics_process(1.0/120)
	check(court.energy[0] <= 30.0 and not court.trick_pending[0], "missed trick spends energy")
	# Charge counters absorb knockback. Non-counters recoil without teleporting.
	for counter in [true, false]:
		fresh()
		court.state = "rally"
		court.last_hit = 1
		court.crossed = true
		court.incoming_kind = 0
		court.incoming_power = 1.0
		court.shot_kind[0] = 1 if counter else 0
		court.charging[0] = true
		court.ball.position = court.athletes[0].position + Vector3(0, 1.0, -0.7)
		var position_before: Vector3 = court.athletes[0].position
		court._try_hit(0)
		check(court.athletes[0].position == position_before, "recoil never teleports")
		check(court.recoil[0].length() < 0.01 if counter else court.recoil[0].length() > 1, "counter cancels recoil %s" % counter)
	# Lob produces a chance point; Zone is gated by actual court position.
	fresh()
	court.ball.position = Vector3(0, 1.2, -9)
	court._launch(1, 3, Vector3(0, 0.12, 9), 0.2)
	check(court.chance_owner == 0, "lob creates chance point")
	court.athletes[0].position = court.chance_position + Vector3.RIGHT * 2
	court.energy[0] = 33
	court._press(0, 5)
	check(court.zone_owner == -1, "Zone rejects activation outside the gold circle")
	court.athletes[0].position = court.chance_position * Vector3(1, 0, 1)
	court.ball.position = court.chance_position
	court.velocity.y = -2.0
	court.crossed = true
	court._step_ball(1.0 / 120.0)
	check(court.bounces == 1 and court.chance.visible, "the gold circle survives a legal first bounce")
	court.energy[0] = 32
	court._press(0, 5)
	check(court.zone_owner == -1, "Zone requires at least 33 energy")
	court.energy[0] = 33
	court._update_hud()
	check(court.match_hud.zone_key == "E", "Zone displays the button inside the circle")
	court._press(0, 5)
	check(court.zone_owner == 0 and court.zone_phase == "aim", "Zone starts in the circle at exactly 33 energy without a height gate")
	court._press(0, 0)
	check(court.energy[0] == 0 and court.zone_phase == "windup", "Zone consumes 33 energy and confirms with a shot button")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court._press(0, 0, true)
	check(court.powered[0], "simultaneous shot combination selects powerful shot")
	court._press(0, 6)
	check(not court.charging[0] and not court.held[0], "L cancels charge without full special energy")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.crossed = true
	court.incoming_kind = 6
	court.incoming_power = 1.0
	court.ball.position = court.athletes[0].position + Vector3(0, 1, -0.7)
	court.pressed_at[0] = court.time
	court.charging[0] = true
	court._try_hit(0)
	check(court.recoil[0] == Vector2.ZERO and court.durability[0] == 3, "perfect special block has no recoil or racket damage")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.crossed = true
	court.energy[0] = 50
	court.ball.position = court.athletes[0].position + Vector3(0, 1, -0.7)
	court._trick(0, Vector2.UP)
	court.time += 0.12
	court._try_hit(0)
	check(court.energy[0] > 50 and not court.trick_pending[0], "successful well-timed trick restores energy")
	fresh()
	court.length_choice.select(2)
	court._start_match()
	for game in range(2):
		for p in range(4): point(game)
	check(court.tournament and court.tiebreak, "tournament enters tiebreak at 1-1")
	for p in range(7): point(0)
	check(court.state == "finished" and court.sets == [1, 0] and court.games == [2, 1], "short tournament ends at 2–1 and retains the final score")
	court.length_choice.select(1)
	fresh()
	for p in range(24): point(0)
	check(court.sets == [1, 0] and court.games == [0, 0] and court.state != "finished", "best of three continues after the first set")
	for p in range(24): point(1)
	check(court.sets == [1, 1] and court.state != "finished", "best of three continues at one set each")
	for p in range(24): point(0)
	check(court.sets == [2, 1] and court.games == [6, 0] and court.state == "finished", "best of three finishes at two sets and retains the last game score")
	court.length_choice.select(0)
	fresh()
	for p in range(24): point(0)
	check(court.sets == [1, 0] and court.games == [6, 0] and court.state == "finished", "single set ends at 6–0")
	# Controller support: radial deadzone, map swapping, menu focus and held buttons.
	var controls = court.PAD_CONTROLS.new()
	controls.deadzone = 0.2
	check(controls.analog(Vector2(0.1, 0.1)) == Vector2.ZERO, "stick drift stays inside radial deadzone")
	check(controls.analog(Vector2(1, 1)).length() <= 1.001, "diagonal stick cannot exceed full speed")
	check(controls.analog(Vector2(0.6, 0)).is_equal_approx(Vector2(0.5, 0)), "stick magnitude scales after deadzone")
	check(controls.binding_for_guid("verify-device", 0) == JOY_BUTTON_B, "Aces physical right button is topspin")
	controls.set_binding_for_guid("verify-device", 0, JOY_BUTTON_RIGHT_SHOULDER)
	check(controls.binding_for_guid("verify-device", 0) == JOY_BUTTON_RIGHT_SHOULDER and controls.binding_for_guid("verify-device", 5) == JOY_BUTTON_B, "remapping swaps conflicting actions")
	check(controls.binding_for_guid("other-device", 0) == JOY_BUTTON_B, "mapping isolated per controller model")
	controls.config.set_value("legacy", "8", JOY_BUTTON_RIGHT_SHOULDER)
	check(controls.slow_button_for_guid("legacy") == -1, "old Zone and Zone Speed overlap is ignored")
	controls.config.set_value("legacy", "8", JOY_BUTTON_LEFT_SHOULDER)
	check(controls.slow_button_for_guid("legacy") == -1, "old special and Zone Speed overlap is ignored")
	check(court.controller_settings.binding_buttons.size() == 9, "all nine controller actions remappable")
	check(not court.play_button.focus_neighbor_top.is_empty() and not court.play_button.focus_neighbor_bottom.is_empty(), "menu has explicit controller focus routes")
	var pad_wake := InputEventJoypadMotion.new()
	pad_wake.device = 0
	pad_wake.axis = JOY_AXIS_LEFT_X
	pad_wake.axis_value = 0.8
	court._input(pad_wake)
	court._open_controller_menu()
	await get_tree().process_frame
	if not Input.get_connected_joypads().is_empty():
		check(court.get_viewport().gui_get_focus_owner() == court.controller_settings.binding_buttons[0], "controller setup receives actual GUI focus")
	else:
		check(court.controller_settings.binding_buttons[0].disabled, "remapping requires a connected controller")
	court._close_controller_menu()
	await get_tree().process_frame
	check(court.get_viewport().gui_get_focus_owner() == court.play_button, "return from controller setup restores menu focus")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	# Standard keys (teclas_esportes.gd): topspin on the left mouse, flat on L.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	court._input(click)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_L
	key.pressed = true
	court._input(key)
	click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = false
	court._input(click)
	check(court.held[0], "releasing one shot button does not release another held button")
	key = InputEventKey.new()
	key.physical_keycode = KEY_L
	key.pressed = false
	court._input(key)
	check(not court.held[0], "releasing final held shot ends charge hold")
	fresh()
	court.state = "setup"
	var start := InputEventJoypadButton.new()
	start.device = 0
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	court._input(start)
	check(court.state == "serve" and not court.menu.visible, "Start launches match without mouse")
	court._input(start)
	check(court.pause and court.menu.visible, "Start pauses match")
	court._input(start)
	check(not court.pause and not court.menu.visible, "Start resumes match")
	court.active_pad = 0
	court._pad_connection_changed(0, false)
	check(court.pause, "disconnected active controller pauses gameplay")
	# Trick must stop promptly, cover <=3m, and never coast out of the arena.
	for who in range(2):
		for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(1,1), Vector2(-1,-1)]:
			for near_edge in [false, true]:
				fresh()
				court.local_two = true
				court.state = "rally"
				court.last_hit = 1-who
				court.athletes[who].position = Vector3(court.W+0.9 if near_edge else 0, 0, court._side(who)*(court.L+1.4 if near_edge else 8))
				court.ball.position = Vector3(0, 5, -court._side(who)*8)
				var origin: Vector3 = court.athletes[who].position
				court.motion[who] = Vector2(8, 6)
				court._trick(who, direction)
				for tick in range(60): court._advance_trick(who, 1.0/120)
				var stopped: Vector3 = court.athletes[who].position
				check(origin.distance_to(stopped) <= 3.0 and court.trick_left[who] == 0, "bounded short trick side %d edge %s direction %s" % [who, near_edge, direction])
				for tick in range(60): court._advance_trick(who, 1.0/120)
				check(court.athletes[who].position == stopped and court.motion[who] == Vector2.ZERO, "no post-trick slide")
				check(absf(stopped.x) <= court.W+1.3 and absf(stopped.z) <= court.L+2.2, "trick stays in playable arena")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court._stick_trick(0, Vector2.RIGHT)
	var first_start: float = court.trick_started[0]
	court.time += 1.0
	court.trick_cooldown[0] = 0.0
	court._stick_trick(0, Vector2.RIGHT)
	check(court.trick_started[0] == first_start, "held right stick cannot repeatedly roll")
	court._stick_trick(0, Vector2.ZERO)
	court._stick_trick(0, Vector2.LEFT)
	check(court.trick_started[0] > first_start, "neutral re-arms directional trick")
	# Neither attacker's perspective can flip a shared camera during powers.
	for attacker in range(2):
		fresh()
		court.local_two = true
		court.state = "rally"
		court.last_hit = 1-attacker
		court.energy[attacker] = 100
		for tick in range(180): court._update_camera(1.0/60)
		court.ball.position = court.athletes[attacker].position + Vector3(0, 1, 0)
		court._begin_zone(attacker, 6)
		court.aim = Vector2(-2, -court._side(attacker)*8)
		for tick in range(180): court._update_camera(1.0/60)
		check(court.special_overlay.phase == "intro" and court.camera.current, "the jump uses a cinematic camera for attacker %d" % attacker)
		court._tick_special_intro(court.SPECIAL_INTRO)
		for tick in range(90): court._update_camera(1.0/60)
		var frozen_ball: Vector3 = court.ball.position
		court._fire_zone()
		var final_target: Vector3 = court.zone_target
		for tick in range(24): court._physics_process(1.0/120)
		check(court.zone_phase == "windup" and court.ball.position == frozen_ball, "visible power warning precedes launch")
		check(court.landing.visible and court.landing.position.distance_to(final_target) < 0.2, "receiver sees confirmed landing point")
		for tick in range(48): court._physics_process(1.0/120)
		check(court.zone_owner == -1 and court.incoming_kind == 6 and court.landing.visible, "power launches with marker still visible")
		check(court.camera.position.z > 30, "reception retains the same camera side")
		court._launch(1-attacker, 0, Vector3(0, 0.12, -court._side(1-attacker)*8), 0.0)
		check(not court.landing.visible, "target warning clears after return")
	check(court.match_hud != null and court.bars.is_empty(), "circular two-player HUD replaces legacy energy panel")
	# Correct direction must intercept a real moving ball beyond a short fixed roll.
	for initial_energy in [0.0, 60.0]:
		fresh()
		court.local_two = true
		court.state = "rally"
		court.last_hit = 1
		court.crossed = true
		court.incoming_kind = 2
		court.athletes[0].position = Vector3(-3, 0, 9)
		court.ball.position = Vector3(3.3, 1.6, 5)
		court.velocity = Vector3(0, 0, 10)
		court.energy[0] = initial_energy
		court._trick(0, Vector2.RIGHT)
		check(court.trick_assisted[0] and court.trick_target[0].distance_to(court.trick_origin[0]) > 5, "correct stick direction targets distant intercept")
		for tick in range(130):
			court.time += 1.0/120
			court._advance_trick(0, 1.0/120)
			court._step_ball(1.0/120)
			court._try_hit(0)
			if court.last_hit == 0 or court.state != "rally": break
		check(court.last_hit == 0, "assisted trick actually returns moving ball")
		check(court.energy[0] > initial_energy, "well-timed assisted trick restores energy even from empty")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.crossed = true
	court.incoming_kind = 2
	court.athletes[0].position = Vector3(-3, 0, 9)
	court.ball.position = Vector3(3.3, 1.6, 5)
	court.velocity = Vector3(0, 0, 10)
	court.energy[0] = 60
	court._trick(0, Vector2.LEFT)
	check(not court.trick_assisted[0] and court.energy[0] == 40, "wrong direction cannot magnetically return the ball")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.crossed = true
	court.incoming_kind = 2
	court.athletes[0].position = Vector3(-3, 0, 9)
	court.ball.position = Vector3(3.3, 3, 1)
	court.velocity = Vector3(0, 3, 8)
	court.energy[0] = 100
	court._trick(0, Vector2.RIGHT)
	check(court.trick_assisted[0] and court.energy[0] == 80, "early long-reach trick consumes energy")
	fresh()
	court.state = "rally"
	court.last_hit = 1
	court.ball.position = Vector3(0, 100, -8)
	court.velocity = Vector3.ZERO
	court._press(0, 0)
	for tick in range(60): court._physics_process(1.0/120)
	check(court.charge_panels[0].visible and court.charge_bars[0].value > 0.5, "volleyball-style force bar fills while holding shot")
	court.charge_value[0] = 1.0
	court._update_hud()
	check("MÁXIMA" in court.charge_labels[0].text, "full charge has maximum force feedback")
	court.ball.position = Vector3(0, 1.2, 9)
	court._launch(0, 0, Vector3(0, 0.12, -9), 1.0)
	court._update_hud()
	check(court.charge_panels[0].visible and court.charge_bars[0].value == 1.0, "force result remains briefly visible after contact")
	fresh()
	court.toss = court.TOSS_PEAK
	court.state = "toss"
	court._update_hud()
	check(court.charge_bars[0].value == 1.0 and "REBATA AGORA" in court.charge_labels[0].text, "serve bar marks the ideal timing")
	court.state = "rally"
	court.charging[1] = true
	court.charge_value[1] = 1.0
	court.energy[1] = 100.0
	court._update_hud()
	check(court.charge_panels.size() == 1 and not court.charge_panels[0].visible, "opponent charge is private")
	check(court.match_hud.special_key == "", "opponent meter does not display a local activation button")
	# LAN room readiness and real four-actor tennis rules.
	fresh()
	var network = court.lan
	network.active = true
	network.hosting = true
	network.settings = {"count":4}
	network.fill_bots.set_pressed_no_signal(true)
	network.seats = {1:0}
	network.ready_peers = {1:true}
	check(network._can_start(), "the host can play with bots when enabled")
	network.seats[9] = -1
	network.ready_peers[9] = true
	check(not network._can_start(), "a guest must choose a side before starting")
	check(network._available_slot(0) == 2 and network._available_slot(1) == 1, "both teams offer their first free seat")
	network.seats[9] = 1
	network.ready_peers[9] = false
	check(not network._can_start(), "room requires guest readiness")
	network.ready_peers[9] = true
	check(network._can_start(), "two humans plus two bots can start doubles")
	network.fill_bots.set_pressed_no_signal(false)
	check(not network._can_start(), "all seats need people when bots are disabled")
	network.seats[10] = 2
	network.seats[11] = 3
	network.ready_peers[10] = true
	network.ready_peers[11] = true
	check(network._can_start() and network._available_slot(0) == -1 and network._available_slot(1) == -1, "filled teams start and reject additional picks")
	network.active = false
	network.hosting = false
	network.seats.clear()
	network.ready_peers.clear()
	court._prepare_players(4)
	check(court.athletes.size() == 4 and court.energy.size() == 4 and court.ai_clock.size() == 4, "four independent player states and models exist")
	check(court._team(0) == court._team(2) and court._team(1) == court._team(3), "doubles slots belong to alternating teams")
	for server in range(4):
		court.server = server
		court._reset_point()
		check(court.ai_clock.size() == 4 and court.athletes[server].position.z*court._side(server)>court.L, "doubles server stays behind correct baseline")
		check(court._team(court._serve_receiver()) != court._team(server), "serve receiver belongs to opposite team")
	check(court._next_server(0)==1 and court._next_server(1)==2 and court._next_server(2)==3 and court._next_server(3)==0, "all four players rotate serves")
	court.first_server = 2
	check(court._tiebreak_server(1)==3 and court._tiebreak_server(3)==0 and court._tiebreak_server(5)==1, "doubles tiebreak rotates pairs of serves")
	court.state = "rally"
	court.ball.position = Vector3(0,1.2,-9)
	court._launch(3,0,Vector3(0,0.12,9),0.0)
	check(court.last_hit == 1, "B2 shots update team B authority")
	check(court._court_width() > court.W and court._bounded_position(2,Vector3(99,0,99)).z > 0, "doubles alleys and A2 movement bounds are valid")
	network.started = true
	network.local_slot = 3
	court._update_camera(0.0)
	check(court.camera.position.z < -30, "far-side camera turns immediately when the match begins")
	court.athletes[3].position = Vector3(0.0, 0.0, -0.8)
	for tick in range(240): court._update_camera(1.0/60)
	check(court.camera.position.z < -30, "far-side LAN client views its own end")
	check(court.camera.to_local(court.athletes[3].position + Vector3.UP * 0.9).y < 0.0, "far-side player stays below the center near the net")
	network.local_slot = 2
	court.athletes[2].position = Vector3(0.0, 0.0, 0.8)
	court._update_camera(0.0)
	check(court.camera.position.z > 30 and court.camera.to_local(court.athletes[2].position + Vector3.UP * 0.9).y < 0.0, "near-side view mirrors the far-side framing")
	court._change_energy(1, -100.0)
	court._change_energy(1, 64.0)
	check(court.energy[1] == court.energy[3] and court.energy[3] == 64, "doubles partners share energy")
	court._begin_zone(3, 6)
	court._update_camera(0.0)
	check(court.special_overlay.phase == "intro", "LAN defenders see the shared cinematic")
	court._tick_special_intro(court.SPECIAL_INTRO)
	var defender_view: Dictionary = court._lan_snapshot()
	court._apply_lan_snapshot(defender_view)
	court._update_camera(0.0)
	check(court.zone_base == 6 and court.zone_phase == "aim" and court.landing.visible and court.special_overlay.phase == "", "LAN receiver gets the landing marker without the attacker's aiming overlay")
	network.local_slot = 3
	court._update_camera(0.0)
	check(court.special_overlay.phase == "aim" and court.aim_camera.current and court.aim.y > 0.0, "far-side attacker sees their aim on the opposite half")
	# The exact reliable keyboard/button command used by guests must move every
	# seat, including the far side and the second player of each doubles team.
	for slot in range(4):
		court.zone_owner = -1
		court.pause = false
		court.state = "rally"
		court.simple = false
		court.last_hit = 1 - court._team(slot)
		court.trick_cooldown[slot] = 0.0
		court.athletes[slot].position = Vector3(0, 0, court._side(slot) * 6)
		court.ball.position = Vector3(0, 2, -court._side(slot) * 7)
		var before: Vector3 = court.athletes[slot].position
		network._apply_command(slot, {"kind":"shot", "shot":7, "down":true, "direction":Vector2.RIGHT})
		check(court.trick_left[slot] > 0 and court.trick_dir[slot].x > 0, "guest dash accepted for seat %d" % slot)
		var dash_state: Dictionary = court._lan_snapshot().duplicate(true)
		check(dash_state.has("trick_target") and dash_state.has("trick_duration"), "dash trajectory replicated")
		for tick in range(120): court._advance_trick(slot, 1.0/120)
		check(court.athletes[slot].position.x > before.x + 0.5, "guest dash moves seat %d" % slot)
		court._apply_lan_snapshot(dash_state)
		check(court.trick_target[slot] == dash_state.trick_target[slot], "client restores authoritative dash destination")
		court.trick_left[slot] = 0.0
	network.started = false
	court._prepare_players(2)
	check(court.athletes.size() == 2 and court.energy.size() == 2, "leaving doubles restores offline singles safely")
	fresh()
	# Two CPU agents exercise the same movement, physics, reception and scoring paths.
	fresh()
	court.smoke = true
	court.smoke_hits = 0
	court.smoke_points = 0
	court.smoke_kinds = {}
	court.rng.seed = 472
	for tick in range(120*65):
		court._physics_process(1.0/120)
		if court.state == "finished": break
	check(court.smoke_hits > 12, "rallies can be returned: " + str(court.smoke_hits))
	check(court.smoke_points >= 3, "points complete: " + str(court.smoke_points))
	check(court.ball.position.is_finite(), "simulation remains finite")
	print("TENNIS_VERIFY ", JSON.stringify({"checks":checks,"failures":failures,"rally_hits":court.smoke_hits,"completed_points":court.smoke_points,"shot_types":court.smoke_kinds.keys()}))
	get_tree().quit(0 if failures.is_empty() else 1)
