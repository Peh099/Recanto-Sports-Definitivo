extends GdUnitTestSuite
## Unit tests for game/volleyball/catalog.gd lineup(): the bots picked on the
## setup screen play where they were picked, never twice, the rest drawn.

const CATALOG := preload("res://game/volleyball/catalog.gd")
## Every bot in a fixed "random" order (no randomness in the tests).
const ORDER := ["Luis", "Hian", "Anderson", "Edinho", "Gilvam", "Marcos", "Samuel", "Pedro"]

func test_picked_bots_play_on_their_teams() -> void:
	# Arrange / Act: 3 × 3, two allies and three rivals picked.
	var teams := CATALOG.lineup(3, ["Pedro", "Samuel"], ["Luis", "Marcos", "Gilvam"], ORDER)
	# Assert: home has the human's 2 partners, visitors 3 bots.
	assert_array(teams[0]).is_equal(["Pedro", "Samuel"])
	assert_array(teams[1]).is_equal(["Luis", "Marcos", "Gilvam"])

func test_random_places_take_bots_not_picked() -> void:
	var teams := CATALOG.lineup(3, [CATALOG.RANDOM, "Hian"], ["Luis", CATALOG.RANDOM, CATALOG.RANDOM], ORDER)
	var everyone: Array = teams[0] + teams[1]
	assert_int(everyone.size()).is_equal(5)
	for name in everyone:
		assert_int(everyone.count(name)).is_equal(1)
	assert_str(teams[0][1]).is_equal("Hian")
	assert_str(teams[1][0]).is_equal("Luis")

func test_bot_picked_twice_plays_once() -> void:
	var teams := CATALOG.lineup(2, ["Pedro"], ["Pedro", "Hian"], ORDER)
	assert_str(teams[0][0]).is_equal("Pedro")
	assert_str(teams[1][0]).is_not_equal("Pedro")
	assert_str(teams[1][1]).is_equal("Hian")

func test_two_a_side_uses_one_ally_and_two_rivals() -> void:
	var teams := CATALOG.lineup(2, ["Hian", "Pedro"], ["Luis", "Marcos", "Gilvam"], ORDER)
	assert_array(teams[0]).is_equal(["Hian"])
	assert_array(teams[1]).is_equal(["Luis", "Marcos"])

func test_every_bot_has_a_description() -> void:
	for name in CATALOG.BOTS:
		assert_str(CATALOG.describe(name)).is_not_empty()
