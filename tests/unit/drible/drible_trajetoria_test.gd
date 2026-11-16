extends GdUnitTestSuite
## Unit tests for game/basketball/dribble_path.gd: one dribble cycle must be a
## real bounce (down from the hand, off the floor, back up into the hand) with
## no jumps in height or speed between free flight and the hand.

const PATH := preload("res://game/basketball/dribble_path.gd")

## Fixed cycle settings (real gravity, a 0.23 m ball, the hand on the ball for
## 36% of the cycle), so the tests do not depend on movimento_basquete.json.
const RADIUS := 0.23
const GRAVITY := 9.8
const CONTACT := 0.36
const RELEASE := 0.50
const CATCH_SPEED := 0.4
const CATCH_ABOVE := Vector2(-0.06, 0.20)

func _plan(period: float) -> Dictionary:
	return PATH.plan(period, CONTACT, RELEASE, RADIUS, GRAVITY, 0.80, CATCH_SPEED, CATCH_ABOVE)

func test_standing_cycle_reaches_floor_and_back() -> void:
	# Arrange / Act
	var cycle := _plan(0.48)
	# Assert: the ball meets the floor at the planned moment and the hand at the catch.
	assert_float(PATH.height(cycle, cycle.fall)).is_equal_approx(RADIUS, 0.002)
	assert_float(PATH.height(cycle, cycle.flight)).is_equal_approx(cycle.catch_height, 0.002)
	assert_float(PATH.height(cycle, 0.0)).is_equal_approx(RELEASE, 0.002)

func test_ball_is_pushed_down_and_caught_rising() -> void:
	# Every cycle length the game uses, standing to running.
	for period in [0.40, 0.48, 0.56]:
		var cycle := _plan(period)
		assert_float(cycle.push).is_greater(0.0)
		assert_float(cycle.catch_speed).is_greater_equal(0.0)

func test_pushed_fall_is_faster_than_the_rise() -> void:
	# The push speeds the ball to the floor; it comes back up more slowly.
	var cycle := _plan(0.48)
	assert_float(cycle.fall).is_less(float(cycle.flight) - float(cycle.fall))

func test_ball_never_goes_below_the_floor() -> void:
	for period in [0.40, 0.48, 0.56]:
		var cycle := _plan(period)
		var t := 0.0
		while t <= period:
			assert_float(PATH.height(cycle, t)).is_greater_equal(RADIUS - 0.001)
			t += 0.005

func test_catch_height_stays_near_the_hand() -> void:
	for period in [0.40, 0.48, 0.56]:
		var above: float = _plan(period).catch_height - RELEASE
		assert_float(above).is_between(CATCH_ABOVE.x - 0.01, CATCH_ABOVE.y + 0.01)

func test_height_is_continuous_over_the_whole_cycle() -> void:
	# The hand takes and gives the ball without a jump.
	for period in [0.40, 0.48, 0.56]:
		var cycle := _plan(period)
		var step := 0.002
		var t := step
		while t <= period:
			var jump := absf(PATH.height(cycle, t) - PATH.height(cycle, t - step))
			assert_float(jump).is_less(0.06)
			t += step

func test_longer_cycle_bounces_higher() -> void:
	# Running (longer cycle) dribbles higher than standing, as on the court.
	assert_float(_plan(0.56).catch_height).is_greater(_plan(0.40).catch_height)

func test_in_hand_only_after_the_flight() -> void:
	var cycle := _plan(0.48)
	assert_bool(PATH.in_hand(cycle, 0.0)).is_false()
	assert_bool(PATH.in_hand(cycle, cycle.flight + 0.01)).is_true()
	assert_float(PATH.flight_progress(cycle, cycle.flight * 0.5)).is_equal_approx(0.5, 0.001)
