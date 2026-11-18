extends GdUnitTestSuite
## Unit tests for volley_touch.ball_on_palms (game/avatar/volley_touch.gd):
## a ball held between two palms touches both, up to the widest spacing at
## which it still can (the arms at their full reach on an overhead set).
## Runs with gdUnit4: see tests/README.md.

const TOUCH := preload("res://game/avatar/volley_touch.gd")
const BALL_RADIUS := 0.2

## athlete_motion.gd with its palms put by hand (no skeleton).
class FakePalms extends "res://game/avatar/athlete_motion.gd":
	var at := {}
	func _init() -> void:
		super(null)
	func palm_surface(side: float) -> Array:
		return [at[side], Vector3.UP, Vector3.UP]

## Palms [param apart] m apart across x, at the same height.
func _palms(apart: float) -> FakePalms:
	var motion := FakePalms.new()
	motion.at = {-1.0: Vector3(-apart * 0.5, 0.0, 0.0), 1.0: Vector3(apart * 0.5, 0.0, 0.0)}
	return motion

func _gap(ball: Vector3, palm: Vector3) -> float:
	return ball.distance_to(palm) - BALL_RADIUS

func test_ball_between_close_palms_touches_both() -> void:
	# Arrange
	var motion := _palms(0.30)
	# Act
	var ball := TOUCH.ball_on_palms(motion, [-1.0, 1.0], Vector3.UP, BALL_RADIUS)
	# Assert
	assert_float(_gap(ball, motion.at[-1.0])).is_equal_approx(TOUCH.SKIN, 0.001)
	assert_float(_gap(ball, motion.at[1.0])).is_equal_approx(TOUCH.SKIN, 0.001)

func test_ball_between_palms_at_full_reach_still_touches_both() -> void:
	# Arrange: palms 0.41 m apart (the setter of the opening at full reach with
	# the 65% head): half the spacing is within the ball's radius plus skin,
	# but past the 95% cut that dropped the ball onto a single palm.
	var motion := _palms(0.41)
	# Act
	var ball := TOUCH.ball_on_palms(motion, [-1.0, 1.0], Vector3.UP, BALL_RADIUS)
	# Assert
	assert_float(_gap(ball, motion.at[-1.0])).is_equal_approx(TOUCH.SKIN, 0.001)
	assert_float(_gap(ball, motion.at[1.0])).is_equal_approx(TOUCH.SKIN, 0.001)

func test_ball_rests_on_one_palm_when_too_far_apart() -> void:
	# Arrange
	var motion := _palms(0.60)
	# Act
	var ball := TOUCH.ball_on_palms(motion, [-1.0, 1.0], Vector3.UP, BALL_RADIUS)
	# Assert: on the first palm, clear of the other.
	assert_float(_gap(ball, motion.at[-1.0])).is_equal_approx(TOUCH.SKIN, 0.001)
	assert_float(_gap(ball, motion.at[1.0])).is_greater(0.05)

func test_ball_centre_is_kept_clear_of_head_and_trunk() -> void:
	var motion := _palms(0.3)
	var rig := Skeleton3D.new()
	rig.add_bone("Hips")
	rig.set_bone_rest(0, Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)))
	rig.add_bone("Head")
	rig.set_bone_rest(1, Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)))
	add_child(rig)
	motion.experimental_skeleton = rig
	for point in [Vector3(0, 0.8, 0), Vector3(0, 1.35, 0), Vector3(0.1, 1.1, 0.1), Vector3(0, 1.0, -0.1)]:
		var safe := TOUCH.clear_ball(motion, point, 0.26, Vector3.FORWARD)
		assert_float(safe.distance_to(TOUCH.head_center(motion)) - TOUCH.head_radius()).is_greater_equal(0.26)
		var ends := TOUCH.trunk(motion)
		var core := Geometry3D.get_closest_point_to_segment(safe, ends[0], ends[1])
		assert_float(safe.distance_to(core) - TOUCH.TORSO_RADIUS).is_greater_equal(0.26)
		assert_float(TOUCH.clear_ball(motion, safe, 0.26, Vector3.FORWARD).distance_to(safe)).is_less(0.001)
	rig.free()