extends GdUnitTestSuite

const BALL := preload("res://game/basketball/ball_dynamics.gd")

func test_impact_dissipates_energy_without_killing_the_bounce() -> void:
	var incoming := Vector3(3, -6, 2)
	var rebound := BALL.floor_velocity(incoming)
	# A heavy ball: it keeps the tuned share of its fall, still a real bounce.
	assert_float(rebound.y).is_equal_approx(6.0 * BALL.restitution(), 0.001)
	assert_float(rebound.y).is_greater(2.5)
	assert_bool(rebound.length_squared() < incoming.length_squared()).is_true()
	assert_bool(rebound.x > 0 and rebound.z > 0).is_true()

func test_roll_stops_without_reversing_and_is_frame_rate_independent() -> void:
	var results: Array[Vector3] = []
	for rate in [30, 60, 120]:
		var velocity := Vector3(2, 0, 0)
		for tick in range(rate * 2):
			velocity = BALL.rolling_velocity(velocity, 1.0/rate)
		results.append(velocity)
	assert_bool(results[0].distance_to(results[2]) < 0.0001).is_true()
	var stopped := BALL.rolling_velocity(Vector3(0.01, 0, 0), 1.0)
	assert_bool(stopped == Vector3.ZERO).is_true()

func test_small_contacts_settle_without_perpetual_micro_bounces() -> void:
	assert_float(BALL.floor_velocity(Vector3(0, -0.1, 0)).y).is_zero()

## Real basketball (FIBA: dropped from 1.8 m it bounces back 1.2-1.4 m):
## the floor keeps about 0.75-0.82 of the fall speed, a steel rim about half,
## the glass board a little more than the rim; a support pad less.
func test_floor_and_hoop_bounces_match_a_real_basketball() -> void:
	# Arrange
	const MEC := preload("res://game/basketball/mecanicas_1p.gd")
	# Act
	var floor_keep := BALL.restitution()
	var rim := MEC.hoop_bounce("aro")
	var board := MEC.hoop_bounce("tabela")
	var support := MEC.hoop_bounce("suporte")
	# Assert
	assert_float(floor_keep).is_between(0.75, 0.82)
	assert_float(rim).is_between(0.4, 0.6)
	assert_float(board).is_between(rim, 0.75)
	assert_float(support).is_less(rim)

func test_a_rolling_ball_keeps_going_like_on_hardwood() -> void:
	# Arrange: a ball rolling at 3 m/s.
	var velocity := Vector3(3, 0, 0)
	# Act: one second of rolling.
	for tick in 60:
		velocity = BALL.rolling_velocity(velocity, 1.0 / 60.0)
	# Assert: it still rolls at more than 2 m/s (it does not stop dead).
	assert_float(velocity.x).is_greater(2.0)
