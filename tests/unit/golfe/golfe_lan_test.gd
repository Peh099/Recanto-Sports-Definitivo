extends GdUnitTestSuite
## Golf on LAN (game/golf/lan_golfe.gd, estado_lan_golfe.gd): the round every
## computer builds, the guests' input made safe and malformed state refused.

const LAN := preload("res://game/golf/lan_golfe.gd")
const STATE := preload("res://game/golf/estado_lan_golfe.gd")

func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return rng

func test_people_take_their_seats_and_bots_fill_the_rest() -> void:
	var people := {0: {"name": "Ana", "look": {}}, 2: {"name": "Bia", "look": {}}}
	var round := LAN.round_config({"rivals": ["Luis", "Hian", "Marcos"], "holes": 9}, people, _rng())
	assert_int(round.holes).is_equal(9)
	assert_array(round.lineup).contains_exactly(["Ana", "Luis", "Bia", "Marcos"])

func test_random_and_repeated_friends_draw_someone_not_playing() -> void:
	var round := LAN.round_config({"rivals": ["Luis", "Luis", "Aleatório"], "holes": 3}, {0: {"name": "Ana", "look": {}}}, _rng())
	var lineup: Array = round.lineup
	assert_int(lineup.size()).is_equal(4)
	assert_str(lineup[1]).is_equal("Luis")
	for name in lineup.slice(2):
		assert_bool(preload("res://game/core/bots_amigos.gd").is_friend(name)).is_true()
	# Nobody plays twice.
	var unique := {}
	for name in lineup:
		unique[name] = true
	assert_int(unique.size()).is_equal(4)

func test_guest_input_is_kept_inside_the_stick() -> void:
	assert_vector(STATE.clean_input({"axis": Vector2(3, 4)}).axis).is_equal(Vector2(0.6, 0.8))
	assert_vector(STATE.clean_input({"axis": Vector2(NAN, 1)}).axis).is_equal(Vector2.ZERO)
	assert_vector(STATE.clean_input("lixo").axis).is_equal(Vector2.ZERO)
	assert_vector(STATE.clean_input({"axis": "x"}).axis).is_equal(Vector2.ZERO)

func _row() -> Array:
	return [Vector3.ZERO, Vector3.ZERO, "parada", "tee", 0, [], false, 2, "golfe_postura", 0.0, Vector3.ONE, 0.0, true, false]

func _state(rows: Array) -> Dictionary:
	return {"state": "mira", "current": 0, "hole": 0, "aim": Vector3.FORWARD, "mark": 0.0, "power": 0.0, "wind": Vector3.ZERO, "golfers": rows}

func test_a_well_formed_state_is_accepted() -> void:
	assert_bool(STATE._valid(_state([_row(), _row()]), 2)).is_true()

func test_malformed_states_are_refused() -> void:
	var wrong_count := _state([_row()])
	assert_bool(STATE._valid(wrong_count, 2)).is_false()
	var bad_state := _state([_row(), _row()])
	bad_state.state = "hackeado"
	assert_bool(STATE._valid(bad_state, 2)).is_false()
	var bad_ball := _row()
	bad_ball[0] = Vector3(INF, 0, 0)
	assert_bool(STATE._valid(_state([bad_ball, _row()]), 2)).is_false()
	var short_row := _row()
	short_row.pop_back()
	assert_bool(STATE._valid(_state([short_row, _row()]), 2)).is_false()
