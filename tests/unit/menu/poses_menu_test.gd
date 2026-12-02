extends GdUnitTestSuite
## Unit tests for the menu athlete's shared movements (game/ui/recanto/
## poses_menu.gd): the keepy-uppy timing never lets the ball into the foot,
## and the racket hand is turned the way the tennis game grips the handle.

const POSES := preload("res://game/ui/recanto/poses_menu.gd")
## Samples over one keepy-uppy cycle.
const STEPS := 200

func test_foot_meets_the_ball_at_the_touch_and_rests_mid_flight() -> void:
	# Act
	var at_touch := POSES.foot_raise(0.0)
	var mid_flight := POSES.foot_raise(0.5)
	# Assert
	assert_float(at_touch).is_equal_approx(1.0, 0.0001)
	assert_float(mid_flight).is_equal_approx(0.0, 0.0001)
	assert_float(POSES.ball_rise(0.0)).is_equal_approx(0.0, 0.0001)

func test_the_ball_never_goes_below_the_rising_foot() -> void:
	# Arrange: heights over the instep at rest, the touch at full lift.
	for i in STEPS:
		var u := float(i) / STEPS
		# Act
		var foot := POSES.JUGGLE_LIFT * POSES.foot_raise(u)
		var ball_bottom := POSES.JUGGLE_LIFT + POSES.ball_rise(u)
		# Assert
		assert_float(ball_bottom).override_failure_message("ball into the foot at u=%.3f" % u).is_greater_equal(foot - 0.0001)

func test_the_ball_peaks_halfway_between_touches() -> void:
	# Act
	var peak := POSES.ball_rise(0.5)
	# Assert
	assert_float(peak).is_equal_approx(POSES.JUGGLE_RISE, 0.0001)
	assert_float(POSES.ball_rise(0.25)).is_less(peak)

func test_racket_hand_palm_faces_the_strings_and_fingers_wrap_the_handle() -> void:
	# Arrange
	var handle := Vector3(-0.55, 0.75, 0.35).normalized()
	var strings := Vector3(-0.8, 0.0, 0.6)
	# Act
	var hold := POSES.racket_hand(handle, strings, -1.0)
	var fingers: Vector3 = hold[0]
	var palm: Vector3 = hold[1]
	# Assert: palm square to the handle, fingers turned GRIP_TURN off it
	# about the palm (round the handle, as in the tennis game).
	assert_float(palm.dot(handle)).is_equal_approx(0.0, 0.0001)
	assert_float(fingers.dot(palm)).is_equal_approx(0.0, 0.0001)
	assert_float(fingers.angle_to(handle)).is_equal_approx(POSES.GRIP_TURN, 0.0001)

func test_a_thrown_ball_leaves_from_its_start_and_lands_exactly_on_its_target() -> void:
	# Arrange
	var from := Vector3(0.16, 0.86, 0.36)
	var to := Vector3(-0.62, 0.94, 0.49)
	# Act
	var start := POSES.arc(from, to, 0.72, 1.68, 0.72)
	var end := POSES.arc(from, to, 0.72, 1.68, 1.68)
	var past := POSES.arc(from, to, 0.72, 1.68, 3.0)
	# Assert: the ball meets the strings where they are, whatever the throw.
	assert_vector(start).is_equal_approx(from, Vector3.ONE * 0.0001)
	assert_vector(end).is_equal_approx(to, Vector3.ONE * 0.0001)
	assert_vector(past).is_equal_approx(to, Vector3.ONE * 0.0001)

func test_a_thrown_ball_rises_over_a_straight_line_under_gravity() -> void:
	# Arrange: a throw between two points at the same height.
	var from := Vector3(0.0, 1.0, 0.0)
	var to := Vector3(1.0, 1.0, 0.0)
	# Act
	var middle := POSES.arc(from, to, 0.0, 1.0, 0.5)
	# Assert: the apex is g·T²/8 over the line, halfway along.
	assert_float(middle.y - 1.0).is_equal_approx(POSES.BALL_GRAVITY / 8.0, 0.0001)
	assert_float(middle.x).is_equal_approx(0.5, 0.0001)

func test_a_stroke_passes_through_its_keys_and_eases_between_them() -> void:
	# Arrange
	var keys := [
		[0.0, Vector3.ZERO, Vector3.UP, Vector3.BACK],
		[0.5, Vector3(1, 0, 0), Vector3.RIGHT, Vector3.BACK],
		[1.0, Vector3.ZERO, Vector3.UP, Vector3.BACK],
	]
	# Act
	var at_key := POSES.sample_stroke(keys, 0.5)
	var between := POSES.sample_stroke(keys, 0.25)
	# Assert
	assert_vector(at_key[0]).is_equal_approx(Vector3(1, 0, 0), Vector3.ONE * 0.0001)
	assert_vector(at_key[1]).is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.0001)
	assert_float((between[0] as Vector3).x).is_equal_approx(0.5, 0.0001)
	assert_float((between[1] as Vector3).length()).is_equal_approx(1.0, 0.0001)
