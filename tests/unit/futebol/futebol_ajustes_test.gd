extends GdUnitTestSuite
## game/data/futebol.json has every tuning value soccer.gd reads
## (game/soccer/ajustes_futebol.gd), each a usable number.

const TUNING := preload("res://game/soccer/ajustes_futebol.gd")

func test_every_tuning_key_is_a_positive_number() -> void:
	# Arrange
	var data := TUNING.all()
	# Act / Assert
	for section in TUNING.KEYS:
		assert_bool(data.has(section)).is_true()
		for key in TUNING.KEYS[section]:
			var value: Variant = data[section].get(key)
			assert_bool(value is float or value is int).override_failure_message("falta %s.%s" % [section, key]).is_true()
			assert_float(float(value)).is_greater(0.0)

func test_sprint_is_faster_than_running_and_bots_run_a_little_slower() -> void:
	assert_float(TUNING.number("atletas", "arrancada")).is_greater(TUNING.number("atletas", "corrida"))
	assert_float(TUNING.number("atletas", "ritmo_bots")).is_less_equal(1.0)

func test_next_kickoff_waits_for_the_celebration() -> void:
	assert_float(TUNING.number("gol", "reinicio_s")).is_greater_equal(TUNING.number("gol", "comemoracao_s"))
