extends GdUnitTestSuite
## Golf round rules with up to 4 golfers (game/golf/golfe.gd and
## regras_golfe.gd): the menu settings, the order of play and the places.

const GAME := preload("res://game/golf/golfe.gd")
const RULES := preload("res://game/golf/regras_golfe.gd")

func test_settings_keep_one_to_three_rivals_and_a_valid_round() -> void:
	var s := GAME.normalize({"rivals": ["Luis", "Ninguém", "Hian", "Pedro", "Edinho"], "holes": 9})
	assert_array(s.rivals).contains_exactly(["Luis", "Aleatório", "Hian"])
	assert_int(s.holes).is_equal(9)
	assert_int(GAME.normalize({"holes": 5}).holes).is_equal(3)
	assert_array(GAME.normalize({}).rivals).contains_exactly(["Aleatório"])

func test_an_old_single_rival_setting_still_works() -> void:
	assert_array(GAME.normalize({"rival": "Marcos"}).rivals).contains_exactly(["Marcos"])

func test_four_golfers_tee_off_in_order_then_the_farthest_plays() -> void:
	var players := [
		{"holed": false, "strokes": 1, "distance": 40.0},
		{"holed": false, "strokes": 0, "distance": 300.0},
		{"holed": false, "strokes": 0, "distance": 300.0},
		{"holed": false, "strokes": 1, "distance": 90.0},
	]
	assert_int(RULES.next_turn(players)).is_equal(1)
	players[1].strokes = 1
	players[1].distance = 60.0
	players[2].strokes = 1
	players[2].distance = 12.0
	assert_int(RULES.next_turn(players)).is_equal(3)
	players[3].holed = true
	assert_int(RULES.next_turn(players)).is_equal(1)

func test_places_rank_fewest_strokes_first_and_share_ties() -> void:
	assert_array(GAME.places([14, 12, 14, 17])).contains_exactly([2, 1, 2, 4])
	assert_array(GAME.places([30, 30])).contains_exactly([1, 1])
