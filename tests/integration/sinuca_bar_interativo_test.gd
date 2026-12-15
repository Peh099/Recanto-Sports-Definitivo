extends GdUnitTestSuite
## The bar's interactive objects in the real pool scene: use, sit, get up when
## the turn comes, and the host's checks.

const STATE := preload("res://game/billiards/bar_state.gd")
var game: Node3D

func before_test() -> void:
	get_tree().root.get_node("GameConfig").set_meta("sinuca_settings", {"size": 1, "hotseat": true})
	game = auto_free(load("res://game/billiards/billiards.tscn").instantiate())
	add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.presenting = false

func after_test() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().root.get_node("GameConfig").remove_meta("sinuca_settings")

## Strolls with athlete 0 standing at [param at], looking along [param angle].
func _stroll(at: Vector3, angle: float) -> void:
	if not game.walking_free: game._set_free_walk(true)
	game.actors[0].root.position = at
	game.walk_target = at
	game.walkers[0] = at
	game.walk_angle = angle

func _run(seconds: float) -> void:
	for i in int(seconds * 60): game._process(1.0 / 60)

func _press(command: String) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = int(load("res://game/core/teclas_esportes.gd").bind("sinuca", command).c)
	event.keycode = event.physical_keycode
	event.pressed = true
	game._unhandled_input(event)

func test_tecla_usa_o_objeto_a_frente() -> void:
	_stroll(Vector3(-4.1, 0, 0), PI)
	_press("giz")
	assert_int(game.bar.state.tv).is_equal(1)
	_stroll(Vector3(2.6, 0, 4.6), PI / 2)
	_press("giz")
	assert_int(game.bar.state.juke_change).is_equal(1)
	_press("recusar")
	assert_bool(game.bar.state.juke_on).is_false()

func test_anfitriao_recusa_objeto_longe() -> void:
	_stroll(Vector3(2.6, 0, 4.6), PI / 2)
	assert_bool(game.bar.perform(0, "tv")).is_false()
	assert_bool(game.bar.perform(0, "sentar", 9)).is_false()
	assert_bool(game.bar.perform(1, "musica")).is_false()

func test_sentar_abaixa_o_quadril_e_levantar_devolve_ao_lado() -> void:
	_stroll(STATE.seat_exit(0), 0.0)
	_run(0.3)
	var actor = game.actors[0]
	var sk: Skeleton3D = actor.animator.experimental_skeleton
	var hips := func() -> float: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips"))).origin.y
	var standing: float = hips.call()
	_press("giz")
	_run(2.0)
	assert_float(actor.root.position.distance_to(STATE.SEATS[0])).is_less(0.01)
	assert_float(hips.call()).is_less(standing - 0.05)
	_press("giz")
	_run(2.0)
	assert_float(actor.root.position.distance_to(STATE.seat_exit(0))).is_less(0.05)
	assert_float(absf(hips.call() - standing)).is_less(0.03)

func test_vez_de_jogar_tira_da_cadeira_e_deixa_mirar() -> void:
	_stroll(STATE.seat_exit(0), 0.0)
	_press("giz")
	_run(2.0)
	game._prepare_turn()
	_run(6.0)
	assert_int(game.bar.state.seat_of(0)).is_equal(-1)
	assert_float(game.actors[0].stance).is_equal_approx(1.0, 0.001)

func test_tampinhas_prendem_os_pes_e_gastam_a_rodada() -> void:
	_stroll(Vector3(-4.0, 0, -1.9), PI)
	_press("giz")
	_run(0.1)
	assert_bool(game.bar.holds_feet()).is_true()
	var total := int(STATE.value("tampinhas_por_rodada", 0))
	for i in total:
		_press("giz")
		_run(1.0)
	assert_int(int(game.bar.state.caps[0].left)).is_equal(0)
	_press("recusar")
	assert_bool(game.bar.holds_feet()).is_false()

func test_provocacao_tem_intervalo_minimo() -> void:
	_stroll(Vector3(-2.5, 0, 2.5), 0.0)
	assert_bool(game.bar.perform(0, "aplaudir")).is_true()
	assert_bool(game.bar.perform(0, "taco")).is_false()
	_run(1.5)
	assert_bool(game.bar.perform(0, "taco")).is_true()

func test_retrato_cabe_dentro_do_salao() -> void:
	var spot: Vector3 = game.bar.photos.camera_spot(Vector3(4.2, 0, 5.2), Vector3(1, 0, 1))
	assert_bool(absf(spot.x) < 4.8 and absf(spot.z) < 5.8).is_true()
