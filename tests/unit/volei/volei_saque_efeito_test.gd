extends GdUnitTestSuite
## Volleyball feel of 2026-12-09: the serve's spin (flight.gd spin, set by
## match.gd _serve_spin from W/A/S/D right after the hit) and steering in the
## air (athlete_body.gd _air_control, atleta.ar). Values: game/data/volei.json.

const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const DT := 1.0 / 120.0
const FROM := Vector3(0.0, 2.8, 9.5)
const TARGET := Vector3(0.0, 0.0, -5.0)

## The ball's position after [param seconds] of a serve with [param spin].
func _serve_after(spin: Vector2, seconds: float) -> Vector3:
	var ball := FLIGHT.new()
	ball.launch(KIND.SPIKE, FROM, TARGET, 0.8, {"driven": true})
	ball.spin = spin
	for i in int(seconds / DT):
		ball.step(DT)
	return ball.position

func test_side_spin_bends_the_serve_the_way_pressed() -> void:
	var plain := _serve_after(Vector2.ZERO, 0.4)
	var right := _serve_after(Vector2(5.5, 0.0), 0.4)
	var left := _serve_after(Vector2(-5.5, 0.0), 0.4)
	assert_float(right.x - plain.x).is_greater(0.2)
	assert_float(left.x - plain.x).is_less(-0.2)

func test_topspin_dips_and_backspin_floats() -> void:
	var plain := _serve_after(Vector2.ZERO, 0.4)
	assert_float(_serve_after(Vector2(0.0, 5.0), 0.4).y).is_less(plain.y - 0.1)
	assert_float(_serve_after(Vector2(0.0, -3.5), 0.4).y).is_greater(plain.y + 0.1)

func test_any_new_touch_or_hold_clears_the_spin() -> void:
	var ball := FLIGHT.new()
	ball.spin = Vector2(5.0, 5.0)
	ball.launch(KIND.BUMP, FROM, TARGET, 0.5)
	assert_vector(ball.spin).is_equal(Vector2.ZERO)
	ball.spin = Vector2(5.0, 5.0)
	ball.hold(FROM)
	assert_vector(ball.spin).is_equal(Vector2.ZERO)

## An athlete in the air (just took off straight up), stepped for 0.4 s
## pressing [param move].
func _jump_with(move: Vector2, bot: bool, start := Vector3.ZERO) -> BODY:
	var body := BODY.new()
	body.is_bot = bot
	body.airborne = true
	body.position = Vector3(0.0, 0.05, 5.0)
	body.velocity = start + Vector3.UP * 9.0
	var intent := BODY.Intent.new()
	intent.move = move
	intent.aim = Vector3(0.0, 0.0, -5.0)
	for i in int(0.4 / DT):
		body.step(DT, intent, 22.0)
	return body

func test_a_person_steers_in_the_air() -> void:
	var body := _jump_with(Vector2(1.0, 0.0), false)
	assert_bool(body.airborne).is_true()
	assert_float(body.velocity.x).is_greater(1.5)
	assert_float(body.position.x).is_greater(0.3)

func test_no_keys_keeps_the_jump_momentum() -> void:
	var body := _jump_with(Vector2.ZERO, false, Vector3(2.0, 0.0, 0.0))
	assert_float(body.velocity.x).is_equal_approx(2.0, 0.001)

func test_steering_does_not_brake_a_faster_run_up() -> void:
	# Run-up at 6 m/s (faster than the air top speed) steered the same way.
	var body := _jump_with(Vector2(1.0, 0.0), false, Vector3(6.0, 0.0, 0.0))
	assert_float(body.velocity.x).is_greater_equal(5.99)

func test_bots_jump_as_before() -> void:
	var body := _jump_with(Vector2(1.0, 0.0), true)
	assert_float(body.velocity.x).is_equal_approx(0.0, 0.001)
