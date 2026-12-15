extends GdUnitTestSuite
## Walking round the room with F on one's own turn, starting from where the
## athlete stands to shoot (against the table); and the view of one's own shot,
## which only changes to the third person when the turn passes on.

const ROOM := preload("res://game/billiards/bar_room.gd")
var game: Node3D

func before_test() -> void:
	get_tree().root.get_node("GameConfig").set_meta("sinuca_settings", {"size": 1})
	game = auto_free(load("res://game/billiards/billiards.tscn").instantiate())
	add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.presenting = false

func after_test() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().root.get_node("GameConfig").remove_meta("sinuca_settings")

func test_sai_da_posicao_de_tacada_para_qualquer_lado() -> void:
	for spot in [Vector3(0, 0, 1.75), Vector3(0, 0, -1.75), Vector3(1.02, 0, 0.4), Vector3(-1.02, 0, -0.9), Vector3(1.0, 0, 1.7)]:
		assert_bool(ROOM.can_walk(spot)).is_false()
		game.actors[0].root.position = spot
		game._set_free_walk(true)
		var start: Vector3 = game.walk_target
		assert_bool(ROOM.can_walk(start)).override_failure_message(str(spot)).is_true()
		assert_float(start.distance_to(spot)).is_less(0.3)
		for i in 30: game._move_free_walk(Vector2(0, 1), 1.0 / 60)
		assert_float(game.walk_target.distance_to(start)).override_failure_message(str(spot)).is_greater(0.2)
		game._set_free_walk(false)

func test_lugar_livre_nao_muda() -> void:
	assert_vector(ROOM.nearest_walkable(Vector3(2, 0, 3))).is_equal(Vector3(2, 0, 3))

func test_primeira_pessoa_fica_ate_a_jogada_acabar() -> void:
	game.state = "rolling"
	for seconds in [0.1, 0.5, 2.0, 8.0]:
		game.stroke_time = seconds
		game._process(1.0 / 60)
		assert_bool(game._local_shot()).override_failure_message(str(seconds)).is_true()
		assert_bool(game.walking_free).is_false()
		assert_bool(game.actors[0].root.visible).is_false()
	assert_bool(game.bridge_view.visible).is_false()

func test_terceira_pessoa_so_quando_a_vez_passa() -> void:
	game.state = "aim"
	game._process(1.0 / 60)
	assert_bool(game._local_shot()).is_true()
	game.rules.turn = 1
	game._process(1.0 / 60)
	assert_bool(game._local_shot()).is_false()
	assert_bool(game.walking_free).is_true()
