extends GdUnitTestSuite
## The golf aim (game/golf/golfe.gd): it turns slowly while the key is just
## pressed (fine adjustments) and faster only when held; and each turn
## starts along the fairway where the ball is, not pointing at the cup.

const GOLF := preload("res://game/golf/golfe.gd")
const COURSE := preload("res://game/golf/campo_golfe.gd")

func after_test() -> void:
	COURSE.use(0)

func test_a_tap_turns_the_aim_by_less_than_one_degree() -> void:
	# Arrange: a tap of a tenth of a second, from rest.
	var turned := 0.0
	var held := 0.0
	var dt := 1.0 / 60.0
	# Act
	for i in 6:
		held += dt
		turned += GOLF.aim_rate(held, false) * dt
	# Assert
	assert_float(rad_to_deg(turned)).is_less(1.0)

func test_holding_the_key_speeds_the_aim_up() -> void:
	var start := GOLF.aim_rate(0.0, false)
	var later := GOLF.aim_rate(3.0, false)
	assert_float(later).is_greater(start * 3.0)
	# Slower than before the change (0.9 rad/s), even at full speed.
	assert_float(later).is_less(0.9)

func test_the_green_turns_slower_than_the_fairway() -> void:
	for held in [0.0, 0.5, 3.0]:
		assert_float(GOLF.aim_rate(held, true)).is_less(GOLF.aim_rate(held, false))

func test_the_tee_shot_aims_along_the_fairway_not_at_the_cup() -> void:
	# Arrange: a hole that bends (Morro 2, Ladeira), ball on the tee.
	COURSE.use(0)
	var h := COURSE.hole(1)
	var tee := COURSE.tee(h)
	# Act
	var aim := GOLF.start_aim(h, tee)
	# Assert: along the first leg...
	var leg: Vector2 = ((h.path[1] as Vector2) - (h.path[0] as Vector2)).normalized()
	assert_float(Vector2(aim.x, aim.z).dot(leg)).is_greater(0.999)
	# ...which is not the line to the cup.
	var pin := COURSE.pin(h)
	var to_pin := Vector2(pin.x - tee.x, pin.z - tee.z).normalized()
	assert_float(absf(rad_to_deg(Vector2(aim.x, aim.z).angle_to(to_pin)))).is_greater(3.0)

func test_every_turn_starts_off_the_line_to_the_cup_on_every_hole() -> void:
	# From a spot 9 m to the side of the middle of each hole's first leg, the
	# start aim follows the hole, not the cup.
	for c in COURSE.course_count():
		COURSE.use(c)
		for i in COURSE.count():
			var h := COURSE.hole(i)
			var a: Vector2 = h.path[0]
			var b: Vector2 = h.path[1]
			var leg := (b - a).normalized()
			var mid: Vector2 = (a + b) * 0.5 + Vector2(-leg.y, leg.x) * 9.0
			var from := Vector3(mid.x, 0, mid.y)
			var aim := GOLF.start_aim(h, from)
			var pin := COURSE.pin(h)
			var to_pin := Vector2(pin.x - from.x, pin.z - from.z).normalized()
			var off := absf(rad_to_deg(Vector2(aim.x, aim.z).angle_to(to_pin)))
			assert_float(off).override_failure_message("%s %d: mira no buraco" % [COURSE.course_name(c), i + 1]).is_greater(1.0)
			# And still toward the cup's side, not backwards.
			assert_float(Vector2(aim.x, aim.z).dot(to_pin)).override_failure_message("%s %d: mira para trás" % [COURSE.course_name(c), i + 1]).is_greater(0.0)
