extends GdUnitTestSuite

var court: Node3D

func before() -> void:
	court = auto_free(load("res://game/basketball/basketball.tscn").instantiate())
	add_child(court)
	court.set_physics_process(false)

func _arrange(height: float) -> void:
	court.match_settings["teams"] = []
	for index in court.roster.size():
		court.match_settings.teams.append(1 if index == 1 else 0)
		court.roster[index].position = Vector3(40 + index, 0, 40)
	court.roster[0].position = Vector3.ZERO
	court.roster[0].rotation.y = 0.0
	court.roster[1].position = Vector3(0, 0, -0.90)
	court.owner_index = 1
	court.ball.position = Vector3(0.28, height, -0.74)
	court.possession_guard = 0.0
	court.basket_display_left = 0.0
	court.opening_tip = false
	court.flight_kind = ""
	court.cooldown.fill(0.0)
	court.knock_time.fill(0.0)
	court.stamina.fill(1.0)
	court.steal_attempts.clear()

func _swipe() -> void:
	court._request_steal(0)
	for tick in range(48):
		court._tick_steal_attempts(1.0/120)

func test_roubo_controla_bola_do_bot_em_diferentes_alturas() -> void:
	for height in [0.23, 0.35, 0.50, 0.65]:
		_arrange(height)
		_swipe()
		assert_int(court.owner_index).override_failure_message("Roubo do bot na altura %s" % height).is_equal(0)
		court._step_ball(1.0/60)
		assert_int(court.owner_index).is_equal(0)
		assert_bool(court.possession_guard > 0.0).is_true()
		# The bot cannot undo the successful steal in the next frame.
		court._request_steal(1)
		for tick in range(48): court._tick_steal_attempts(1.0/120)
		assert_int(court.owner_index).is_equal(0)

func test_roubo_acompanha_o_drible_real_do_bot() -> void:
	for delay in [0, 12, 24, 36, 48]:
		_arrange(0.50)
		court.roster[1].rotation.y = PI
		court.movement_velocity.fill(Vector3.ZERO)
		court.dribble_actor = -1
		court.elapsed = 2.0
		court.remote_controls.clear()
		for tick in range(delay + 1): court._step_ball(1.0/120)
		court._request_steal(0)
		for tick in range(48):
			court._step_ball(1.0/120)
			court._tick_steal_attempts(1.0/120)
		assert_int(court.owner_index).override_failure_message("Drible real, atraso %s" % delay).is_equal(0)

func test_nao_rouba_de_longe_ou_de_costas() -> void:
	_arrange(0.35)
	court.roster[0].position.z = 2.0
	_swipe()
	assert_int(court.owner_index).is_equal(1)
	_arrange(0.35)
	court.roster[0].rotation.y = PI
	_swipe()
	assert_int(court.owner_index).is_equal(1)

func test_respeita_aliados_protecao_de_posse_e_estamina() -> void:
	_arrange(0.35)
	court.match_settings.teams[1] = 0
	_swipe()
	assert_int(court.owner_index).is_equal(1)
	_arrange(0.35)
	court.possession_guard = 1.0
	_swipe()
	assert_int(court.owner_index).is_equal(1)
	_arrange(0.35)
	court.stamina[0] = 0.0
	_swipe()
	assert_int(court.owner_index).is_equal(1)
