extends GdUnitTestSuite
## Unit tests for the Modo Caos specials (game/volleyball/sim/chaos_rules.gd,
## design/gdd/volei-caos.md "Poderes"): the super defense / counter dash
## only goes for a ball the athlete can reach (caos.arrancada), and a high
## ball needs the time to jump to it. Runs with gdUnit4: see tests/README.md.

const CHAOS := preload("res://game/volleyball/sim/chaos_rules.gd")
const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")

## The few match parts the dash planning reads.
class FakeMatch extends Node3D:
	var ball := FLIGHT.new()

## A seat with just a body.
class FakeSeat extends RefCounted:
	var id := 0
	var body := BODY.new()

func _chaos(ball_at: Vector3, ball_velocity: Vector3) -> Node3D:
	var game: FakeMatch = auto_free(FakeMatch.new())
	game.ball.position = ball_at
	game.ball.velocity = ball_velocity
	var chaos: Node3D = auto_free(CHAOS.new())
	chaos.m = game
	chaos._c = TUNING.get_section("caos")
	return chaos

func _seat_at(at: Vector3) -> FakeSeat:
	var seat := FakeSeat.new()
	seat.body.position = at
	return seat

func test_dash_to_a_ball_in_reach_plans_a_touch_before_it_lands() -> void:
	# Arrange: a ball 2 m away at chest height, falling slowly.
	var chaos := _chaos(Vector3(0.0, 1.2, 2.0), Vector3(0.0, -1.0, 0.0))
	var seat := _seat_at(Vector3.ZERO)
	# Act
	var t: float = chaos._dash_time(seat, "defesa")
	# Assert: on time, within the dash's window.
	assert_float(t).is_greater(0.0)
	assert_float(t).is_less_equal(float(chaos._c.arrancada.max))

func test_dash_to_a_ball_out_of_reach_is_refused() -> void:
	# Arrange: a ball about to land 9 m away.
	var chaos := _chaos(Vector3(0.0, 0.4, 9.0), Vector3(0.0, -6.0, 0.0))
	var seat := _seat_at(Vector3.ZERO)
	# Act
	var t: float = chaos._dash_time(seat, "defesa")
	# Assert
	assert_float(t).is_equal(-1.0)

func test_high_ball_overhead_waits_for_the_jump() -> void:
	# Arrange: a ball floating right over the athlete, above standing reach.
	var chaos := _chaos(Vector3(0.0, 2.4, 0.3), Vector3.ZERO)
	chaos.m.ball.gravity_scale = 0.0
	var seat := _seat_at(Vector3.ZERO)
	var d: Dictionary = chaos._c.arrancada
	# Act
	var t: float = chaos._dash_time(seat, "defesa")
	# Assert: no run needed, but the jump takes its time.
	var rise := float(d.pulo_tempo) * sqrt((2.4 - float(d.pulo)) / (float(d.alta) - float(d.pulo)))
	assert_float(t).is_greater_equal(rise - 1.0 / 60.0)
