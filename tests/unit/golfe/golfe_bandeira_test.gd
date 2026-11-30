extends GdUnitTestSuite
## The flagstick has physics (game/golf/bola_golfe.gd _pin, golfe.json
## "bandeira"): depending on how hard the ball meets it, it drops into the cup
## or bounces out. Flat ground, the cup at the origin.

const BALL := preload("res://game/golf/bola_golfe.gd")
const CUP := Vector3.ZERO

## Simulates a shot from [param from] at [param velocity] until it stops.
func _play(from: Vector3, velocity: Vector3) -> BALL:
	var ball := BALL.new()
	ball.launch(from, velocity, 0.0, 0.0, 1.0)
	for i in int(20.0 / BALL.DT):
		if not ball.moving():
			break
		ball.step(BALL.DT, Vector3.ZERO, BALL.flat, CUP)
	return ball

func _expect(actual: Variant, expected: Variant, what: String) -> void:
	assert_that(actual).override_failure_message("%s: esperado %s, veio %s" % [what, str(expected), str(actual)]).is_equal(expected)


func test_firm_putt_off_center_rolls_over_the_cup() -> void:
	# Control: 3 m/s passes over the cup 10 cm off its center (inside the cup,
	# outside the pole): too fast for the cup alone.
	var ball := _play(Vector3(-0.6, 0, 0.10), Vector3(3.0, 0, 0))
	_expect(ball.pin_hits, 0, "batidas no mastro")
	_expect(ball.state == "buraco", false, "caiu no buraco")

func test_same_putt_at_the_pole_is_stopped_and_drops_in() -> void:
	# The same speed straight at the pole: it kills the ball over the cup.
	var ball := _play(Vector3(-0.6, 0, 0), Vector3(3.0, 0, 0))
	_expect(ball.pin_hits, 1, "batidas no mastro")
	_expect(ball.state, "buraco", "estado")

func test_very_hard_putt_bounces_back_out() -> void:
	var ball := _play(Vector3(-0.6, 0, 0), Vector3(9.0, 0, 0))
	_expect(ball.pin_hits >= 1, true, "bateu no mastro")
	_expect(ball.state == "buraco", false, "caiu no buraco")
	_expect(ball.pos.x < -0.1, true, "voltou para trás (x = %.2f)" % ball.pos.x)

func test_glancing_hit_deflects_and_runs_on() -> void:
	# 5 cm off center: it grazes the pole and keeps most of its speed.
	var ball := _play(Vector3(-0.6, 0, 0.05), Vector3(4.0, 0, 0))
	_expect(ball.pin_hits, 1, "batidas no mastro")
	_expect(ball.state == "buraco", false, "caiu no buraco")
	_expect(ball.pos.x > 0.3, true, "seguiu em frente (x = %.2f)" % ball.pos.x)

func test_slow_chip_into_the_pole_slides_down_into_the_cup() -> void:
	# In the air at 1.5 m, 3 m/s along the ground: it dies on the pole.
	var ball := _play(Vector3(-0.6, 1.5, 0), Vector3(3.0, 0.5, 0))
	_expect(ball.pin_hits, 1, "batidas no mastro")
	_expect(ball.state, "buraco", "estado")

func test_fast_shot_into_the_pole_bounces_away() -> void:
	var ball := _play(Vector3(-1.5, 1.5, 0), Vector3(14.0, 0.5, 0))
	_expect(ball.pin_hits, 1, "batidas no mastro")
	_expect(ball.state == "buraco", false, "caiu no buraco")

func test_flying_over_the_pole_top_misses_it() -> void:
	# Above the pole (3.6 m): nothing to hit.
	var ball := BALL.new()
	ball.launch(Vector3(-0.6, 5.0, 0), Vector3(3.0, 0.5, 0), 0.0, 0.0, 1.0)
	for i in 30:
		ball.step(BALL.DT, Vector3.ZERO, BALL.flat, CUP)
	_expect(ball.pin_hits, 0, "batidas no mastro")
