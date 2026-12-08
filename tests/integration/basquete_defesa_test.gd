extends GdUnitTestSuite

var court: Node3D

func before() -> void:
	court = auto_free(load("res://game/basketball/basketball.tscn").instantiate())
	add_child(court)
	court.set_physics_process(false)

func _arrange() -> void:
	court.match_settings["teams"] = []
	for index in court.roster.size():
		court.match_settings.teams.append(1 if index == 1 else 0)
		court.roster[index].position = Vector3(40 + index, 0, 40)
	court.roster[0].position = Vector3(0, 0, -3)
	court.roster[1].position = Vector3.ZERO
	court.roster[1].rotation.y = 0
	court.body_frames[1].rotation.y = 0
	court.movement_velocity.fill(Vector3.ZERO)
	court.knock_time.fill(0.0)
	court.boost_support.fill(0.0)
	court.owner_index = 0
	# Bot 1 (team 1) marks the ball handler: the defender close to the play,
	# which takes the defensive stance (basketball.gd _bot_in_stance).
	court.bot_roles.clear()
	court.bot_roles["marca1"] = 1
	court.ball.position = Vector3(0.25, 0.5, -3)
	court.opening_tip = false
	court.finished = false
	court.steal_attempts.clear()
	court.body_yaws.clear()
	court.body_lags.clear()
	court.hip_turns.clear()
	court.gaits.clear()
	court.locomotion_states.clear()

func _move_to(target: Vector3) -> void:
	for tick in range(90):
		# Even a stale requested facing must not turn a defender away from the ball.
		court._steer_bot(1, target, Vector3.RIGHT, 4.1, 1.0/120)
		court._pose_athlete(1, court.movement_velocity[1], 1.0/120)

func _assert_facing_ball() -> void:
	var direction: Vector3 = court.ball.position - court.roster[1].position
	direction.y = 0
	var facing: Vector3 = -court.body_frames[1].global_basis.z
	assert_bool(facing.dot(direction.normalized()) > 0.95).is_true()
	assert_float(absf(court.body_frames[1].rotation.y)).is_less(0.08)
	assert_bool(court._defending(1)).is_true()

func test_defensor_corre_de_lado_sem_dar_as_costas_para_a_bola() -> void:
	_arrange()
	_move_to(Vector3(5, 0, 0))
	_assert_facing_ball()
	assert_bool(court.movement_velocity[1].length() > 3.0).is_true()
	assert_bool(court.gaits[1].defensive).is_true()
	var animator = court.MOTION.from_rig(court.rigs[1])
	assert_bool(animator.gait_slide >= 0.60).is_true()

func test_defensor_recua_olhando_para_a_bola() -> void:
	_arrange()
	_move_to(Vector3(0, 0, 5))
	_assert_facing_ball()
	assert_bool(court.gaits[1].backpedal_weight > 0.9).is_true()

func test_defesa_termina_quando_o_bot_pega_a_bola() -> void:
	_arrange()
	_move_to(Vector3(0, 0, 5))
	court.owner_index = 1
	assert_bool(court._bot_defending(1)).is_false()
	court._pose_athlete(1, court.movement_velocity[1], 1.0/120)
	assert_bool(court.gaits[1].defensive).is_false()
	assert_bool(court._bot_defending(0)).is_false()

func test_defensor_longe_da_jogada_e_sem_marcar_fica_relaxado() -> void:
	# Arrange: bot 1 is not the one marking the ball handler.
	_arrange()
	court.bot_roles.clear()
	# Act: it moves off to the side, away from the ball.
	_move_to(Vector3(5, 0, 0))
	# Assert: still defending (facing the ball) but no crouch, no arms wide.
	assert_bool(court._bot_defending(1)).is_true()
	assert_bool(court._defending(1)).is_false()
	assert_bool(court.gaits[1].defensive).is_false()
