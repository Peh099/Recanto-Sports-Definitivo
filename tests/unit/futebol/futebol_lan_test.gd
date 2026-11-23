extends GdUnitTestSuite
## Unit tests for what a futebol LAN guest sends and the host accepts
## (game/soccer/estado_lan_futebol.gd clean_input).

const STATE := preload("res://game/soccer/estado_lan_futebol.gd")

func test_clean_input_keeps_move_and_held_buttons() -> void:
	# Arrange
	var raw := {"x": 0.6, "z": -0.8, "pass": true, "shoot": false, "sprint": true}
	# Act
	var clean := STATE.clean_input(raw)
	# Assert
	assert_float(clean.x).is_equal_approx(0.6, 0.0001)
	assert_float(clean.z).is_equal_approx(-0.8, 0.0001)
	assert_bool(clean.pass).is_true()
	assert_bool(clean.sprint).is_true()
	assert_bool(clean.shoot).is_false()
	assert_bool(clean.tackle).is_false()
	assert_bool(clean.switch).is_false()

func test_clean_input_limits_a_move_longer_than_one() -> void:
	var clean := STATE.clean_input({"x": 1.0, "z": 1.0})
	assert_float(Vector2(clean.x, clean.z).length()).is_equal_approx(1.0, 0.0001)

func test_clean_input_drops_bad_values_and_unknown_keys() -> void:
	# Arrange: not numbers, infinite, a string for a button, an extra key.
	var raw := {"x": "rápido", "z": INF, "pass": "sim", "teleport": true}
	# Act
	var clean := STATE.clean_input(raw)
	# Assert
	assert_float(clean.x).is_equal(0.0)
	assert_float(clean.z).is_equal(0.0)
	assert_bool(clean.pass).is_false()
	assert_bool(clean.has("teleport")).is_false()

func test_clean_input_of_garbage_is_standing_still() -> void:
	var clean := STATE.clean_input(42)
	assert_float(clean.x).is_equal(0.0)
	for button in STATE.BUTTONS:
		assert_bool(clean[button]).is_false()
