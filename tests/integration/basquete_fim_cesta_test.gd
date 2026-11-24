extends GdUnitTestSuite

var court: Node3D

func before() -> void:
	court = auto_free(load("res://game/basketball/basketball.tscn").instantiate())
	add_child(court)
	court.set_physics_process(false)

func _arrange() -> void:
	# These tests advance physics manually, outside the pre-match UI timeline.
	# A rendered runner starts that deferred intro between test cases.
	court.presenting = false
	court.owner_index = -1
	court.opening_tip = false
	court.shooting_practice = false
	court.finished = false
	court.basket_display_left = 0
	court.dunk_left = 0
	court.ball_from_pass = false
	court.backstop_hit = false
	court.upward_rim_crossings = 0
	court.flight_kind = "shot"
	court.flight_time = 1.0
	court.shot_team = 0
	court.shot_value = 2
	court.score = [1,0]
	court.catch_attempts.clear()
	court.steal_attempts.clear()
	court.clock = 20
	court.match_seconds = 20
	court.ball.position = Vector3(3,200,-4)
	court.ball_velocity = Vector3.ZERO
	for index in court.roster.size():
		court.roster[index].position = Vector3(4 + index, 0, 7)
	court.knock_time.fill(0.0)

func test_fim_da_partida_aguarda_voo_maior_que_cinco_segundos() -> void:
	_arrange()
	court.timed_match = true
	court.match_seconds = 0.01
	for tick in range(360): court._physics_process(1.0/60)
	assert_bool(court.ball.position.y > court.BALL_GROUND_CONTACT).is_true()
	assert_bool(court.finished).is_false()
	court.ball.position = Vector3(3,0.25,-4)
	court.ball_velocity = Vector3.DOWN * 3
	court._physics_process(1.0/60)
	assert_bool(court.finished).is_true()

func test_fim_da_posse_tambem_aguarda_o_chao() -> void:
	_arrange()
	court.timed_match = false
	court.clock = 0.01
	for tick in range(360): court._physics_process(1.0/60)
	assert_float(court.clock).is_zero()
	assert_bool(court.ball.position.y > court.BALL_GROUND_CONTACT).is_true()
	court.ball.position = Vector3(3,0.25,-4)
	court.ball_velocity = Vector3.DOWN * 3
	court._physics_process(1.0/60)
	assert_bool(court.clock > 0).is_true()
	assert_bool(court.finished).is_false()

func test_cesta_tem_prioridade_sobre_corpo_no_cruzamento_do_aro() -> void:
	_arrange()
	var rim: Vector3 = court._hoop(0)
	court.ball.position = rim + Vector3.UP * 0.005
	court.ball_velocity = Vector3.DOWN * 10
	court.roster[1].position = rim - Vector3.UP * 1.1
	court.release_actor = 0
	court._step_ball(0.002)
	assert_int(court.score[0]).is_equal(3)
	assert_str(court.flight_kind).is_equal("scored")
	court.request_catch(1)
	court._take(1)
	assert_int(court.owner_index).is_equal(-1)
	assert_bool(court.catch_attempts.is_empty()).is_true()
	# An explicit restart is still allowed to serve the next possession.
	court.basket_display_left = 0
	court._reset_play(1)
	assert_int(court._team(court.owner_index)).is_equal(1)
	assert_str(court.flight_kind).is_equal("")

func test_bola_dentro_da_rede_nao_pode_ser_capturada_ou_bloqueada() -> void:
	_arrange()
	court.ball.position = court._hoop(0) - Vector3.UP * 0.20
	court.ball_velocity = Vector3.DOWN
	court.request_catch(0)
	court._take(0)
	assert_bool(court.catch_attempts.is_empty()).is_true()
	assert_int(court.owner_index).is_equal(-1)
	assert_bool(court._block_shot(court.ball.position + Vector3.UP * 0.1)).is_false()

func test_subida_por_baixo_do_aro_nao_marca_cesta() -> void:
	_arrange()
	var rim: Vector3 = court._hoop(0)
	court.ball.position = rim + Vector3.UP * 0.01
	court.ball_velocity = Vector3.UP
	assert_bool(court._try_score_crossing(rim - Vector3.UP * 0.01)).is_false()
	assert_int(court.score[0]).is_equal(1)
