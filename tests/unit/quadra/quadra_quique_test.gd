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
