extends GdUnitTestSuite
## Unit tests for the athlete card rules of game/core/atributos_atleta.gd.
## Runs with gdUnit4: see tests/README.md.

const ATTR := preload("res://game/core/atributos_atleta.gd")

## Fixed tuning so the tests do not depend on atributos.json balance changes.
const T := {
	"base": 5.0, "minimo": 1.0, "maximo": 10.0, "efeito_maximo": 0.15,
	"corpo": {"altura": {"alcance": 2.5, "velocidade": -1.25, "tecnica": -1.25},
		"porte": {"forca": 2.5, "velocidade": -1.25, "folego": -1.25}},
	"estilos": {"equilibrado": {"pontos": {}},
		"velocista": {"pontos": {"velocidade": 2.0, "folego": 1.0, "forca": -1.5, "alcance": -1.5}},
		"saltador": {"pontos": {"alcance": 2.5, "forca": 0.5, "folego": -1.5, "tecnica": -1.5}}},
	"especialidades_max": 2,
	"especialidades": {"mao_quente": {}, "muralha": {}, "resiliente": {}, "pulmao_de_aco": {}},
	"dinamica": {"chamas_acertos": 2, "chamas_duracao": 12.0, "chamas_bonus": 2.0, "muralha_bonus": 2.0,
		"pulmao_gasto": 0.7, "virada_derrotas": 2, "virada_duracao": 10.0, "virada_bonus": 1.5,
		"fadiga_inicio": 0.35, "fadiga_maxima": 1.5},
}


func _sum(stats: Dictionary) -> float:
	var total := 0.0
	for stat in ATTR.STATS:
		total += float(stats[stat])
	return total

func test_compute_average_body_balanced_style_is_all_base() -> void:
	# Act
	var stats := ATTR.compute(0.0, 0.0, {}, T)
	# Assert
	for stat in ATTR.STATS:
		assert_float(stats[stat]).is_equal(5.0)

func test_compute_taller_gains_reach_and_loses_speed_and_technique() -> void:
	# Act
	var tall := ATTR.compute(1.0, 0.0, {}, T)
	var short := ATTR.compute(-1.0, 0.0, {}, T)
	# Assert
	assert_float(tall.alcance).is_equal(7.5)
	assert_float(tall.velocidade).is_equal(3.75)
	assert_float(short.velocidade).is_equal(6.25)
	assert_float(short.tecnica).is_equal(6.25)
	assert_float(short.alcance).is_equal(2.5)

func test_compute_keeps_the_total_when_nothing_is_clamped() -> void:
	# Act
	var stats := ATTR.compute(0.6, -0.4, {"estilo": "velocista"}, T)
	# Assert
	assert_float(_sum(stats)).is_equal_approx(25.0, 0.0001)

func test_compute_clamps_to_the_scale() -> void:
	# Act: tall and heavy speedster pushes speed below the minimum.
	var stats := ATTR.compute(1.0, 1.0, {"estilo": "saltador"}, T)
	# Assert
	assert_float(stats.velocidade).is_equal(2.5)
	assert_float(stats.alcance).is_equal(10.0)
	for stat in ATTR.STATS:
		assert_float(stats[stat]).is_between(1.0, 10.0)

func test_clean_ficha_drops_unknown_duplicate_and_extra_specialties() -> void:
	# Act
	var card := ATTR.clean_ficha({"estilo": "voador", "especialidades": ["muralha", "muralha", "xyz", "mao_quente", "resiliente"]}, T)
	# Assert
	assert_str(card.estilo).is_equal("equilibrado")
	assert_array(card.especialidades).is_equal(["muralha", "mao_quente"])

func test_multiplier_spans_the_effect_around_the_base() -> void:
	# Assert
	assert_float(ATTR.multiplier(5.0, T)).is_equal(1.0)
	assert_float(ATTR.multiplier(10.0, T)).is_equal_approx(1.15, 0.0001)
	assert_float(ATTR.multiplier(0.0, T)).is_equal_approx(0.85, 0.0001)

func test_live_hot_hand_fires_after_two_points_and_expires() -> void:
	# Arrange
	var athlete := ATTR.live(ATTR.compute(0.0, 0.0, {}, T), {"especialidades": ["mao_quente"]}, T)
	# Act
	athlete.scored()
	var before := athlete.value("forca")
	athlete.scored()
	var during := athlete.value("forca")
	athlete.tick(12.5)
	# Assert
	assert_float(before).is_equal(5.0)
	assert_float(during).is_equal(7.0)
	assert_float(athlete.value("forca")).is_equal(5.0)

func test_live_lost_point_resets_the_hot_streak() -> void:
	# Arrange
	var athlete := ATTR.live(ATTR.compute(0.0, 0.0, {}, T), {"especialidades": ["mao_quente"]}, T)
	# Act
	athlete.scored()
	athlete.team_lost_point()
	athlete.scored()
	# Assert
	assert_bool(athlete.on_fire()).is_false()

func test_live_resilient_triggers_comeback_after_two_lost_points() -> void:
	# Arrange
	var athlete := ATTR.live(ATTR.compute(0.0, 0.0, {}, T), {"especialidades": ["resiliente"]}, T)
	# Act
	athlete.team_lost_point()
	athlete.team_lost_point()
	# Assert
	assert_bool(athlete.comeback()).is_true()
	assert_float(athlete.value("tecnica")).is_equal(6.5)

func test_live_wall_adds_reach_only_on_blocks() -> void:
	# Arrange
	var athlete := ATTR.live(ATTR.compute(0.0, 0.0, {}, T), {"especialidades": ["muralha"]}, T)
	# Assert
	assert_float(athlete.value("alcance")).is_equal(5.0)
	assert_float(athlete.value("alcance", "bloqueio")).is_equal(7.0)

func test_live_fatigue_lowers_speed_unless_iron_lungs() -> void:
	# Arrange
	var tired := ATTR.live(ATTR.compute(0.0, 0.0, {}, T), {}, T)
	var lungs := ATTR.live(ATTR.compute(0.0, 0.0, {}, T), {"especialidades": ["pulmao_de_aco"]}, T)
	# Act
	tired.set_stamina(0.0)
	lungs.set_stamina(0.0)
	# Assert
	assert_float(tired.value("velocidade")).is_equal(3.5)
	assert_float(lungs.value("velocidade")).is_equal(5.0)
	assert_float(lungs.stamina_cost()).is_equal_approx(0.7, 0.0001)
	assert_float(lungs.endurance_gain()).is_equal_approx(1.3, 0.0001)
	assert_float(tired.endurance_gain()).is_equal_approx(1.0, 0.0001)

func test_standardized_precision_and_power_helpers_scale_monotonically() -> void:
	# Arrange
	var low_m := ATTR.multiplier(1.0, T)
	var base_m := ATTR.multiplier(5.0, T)
	var high_m := ATTR.multiplier(10.0, T)
	# Assert: dispersion shrinks as técnica rises; sweet-spot window grows.
	assert_float(ATTR.spread_scale(base_m, T)).is_equal_approx(1.0, 0.0001)
	assert_float(ATTR.spread_scale(low_m, T)).is_greater(1.5)
	assert_float(ATTR.spread_scale(high_m, T)).is_less(0.5)
	assert_float(ATTR.precision_window(base_m, T)).is_equal_approx(1.0, 0.0001)
	assert_float(ATTR.precision_window(low_m, T)).is_less(0.8)
	assert_float(ATTR.precision_window(high_m, T)).is_greater(1.3)
	assert_float(ATTR.skill_deficit(high_m, T)).is_equal(0.0)
	assert_float(ATTR.skill_deficit(base_m, T)).is_equal(0.0)
	assert_float(ATTR.skill_deficit(low_m, T)).is_greater(0.6)
	assert_float(ATTR.power_scale(high_m, 1.35)).is_greater(ATTR.power_scale(base_m, 1.35))
	assert_float(ATTR.power_scale(low_m, 1.35)).is_less(ATTR.power_scale(base_m, 1.35))
