extends GdUnitTestSuite
## Unit tests for the head size (recanto/avatar/escala_cabeca) in
## game/avatar/athlete_motion.gd, athlete_arm.gd and volley_touch.gd: a
## smaller head rides up the neck so its chin stays above the collar, and the
## hands' room around the head follows its size and place.

const MOTION := preload("res://game/avatar/athlete_motion.gd")
const ARM := preload("res://game/avatar/athlete_arm.gd")
const TOUCH := preload("res://game/avatar/volley_touch.gd")
const SETTING := "recanto/avatar/escala_cabeca"

var _saved: Variant

func before_test() -> void:
	_saved = ProjectSettings.get_setting(SETTING, 0.65)

func after_test() -> void:
	ProjectSettings.set_setting(SETTING, _saved)

func test_head_at_three_quarters_keeps_its_tuned_neck() -> void:
	# Arrange
	ProjectSettings.set_setting(SETTING, 0.75)
	# Act / Assert: the lift the 75% head was tuned with.
	assert_float(MOTION.neck_lift()).is_equal_approx(
		MOTION.NECK_LIFT + MOTION.NECK_ATHLETIC * MOTION.BUILD.amount(), 0.0001)

func test_smaller_head_rides_higher_on_the_neck() -> void:
	ProjectSettings.set_setting(SETTING, 0.75)
	var three_quarters := MOTION.neck_lift()
	ProjectSettings.set_setting(SETTING, 0.5)
	var half := MOTION.neck_lift()
	# The chin would otherwise sink into the collar as the head shrinks.
	assert_float(half).is_greater(three_quarters)

func test_hands_room_follows_the_smaller_head() -> void:
	ProjectSettings.set_setting(SETTING, 0.75)
	var clear_three_quarters := ARM.head_clear()
	var rise_three_quarters := ARM.head_rise()
	ProjectSettings.set_setting(SETTING, 0.5)
	# A smaller head: less room needed, its center lower (it scales about the
	# neck) though lifted by the neck.
	assert_float(ARM.head_clear()).is_less(clear_three_quarters)
	assert_float(ARM.head_rise()).is_less(rise_three_quarters)
	assert_float(ARM.head_rise()).is_greater(ARM.NECK_RISE)

func test_project_uses_athletic_head() -> void:
	# project.godot: a head of about a quarter of the height (athletic cartoon, not chibi).
	assert_float(float(_saved)).is_equal_approx(0.62, 0.001)

func test_volley_head_sphere_follows_the_head_size() -> void:
	# Arrange: the sphere was measured on the 75% head.
	ProjectSettings.set_setting(SETTING, 0.75)
	var radius_at_75 := TOUCH.head_radius()
	var rise_at_75 := TOUCH.head_rise()
	# Act
	ProjectSettings.set_setting(SETTING, 0.65)
	# Assert: a smaller head, a proportionally smaller sphere, lower on the neck.
	assert_float(radius_at_75).is_equal_approx(TOUCH.HEAD_RADIUS, 0.0001)
	assert_float(rise_at_75).is_equal_approx(TOUCH.HEAD_RISE, 0.0001)
	assert_float(TOUCH.head_radius()).is_equal_approx(TOUCH.HEAD_RADIUS * 0.65 / 0.75, 0.0001)
	assert_float(TOUCH.head_rise()).is_equal_approx(TOUCH.HEAD_RISE * 0.65 / 0.75, 0.0001)
