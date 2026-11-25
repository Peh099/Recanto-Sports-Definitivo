extends GdUnitTestSuite
## The golf courses (game/golf/campo_golfe.gd): every hole of every course
## has its tee, green, cup, hazards, obstacles and out of bounds where the
## ball expects them, and a ground without steps.

const COURSE := preload("res://game/golf/campo_golfe.gd")

func after_test() -> void:
	COURSE.use(0)

## Calls [param check] with (course name, hole index, hole) for every hole.
func _each_hole(check: Callable) -> void:
	for c in COURSE.course_count():
		COURSE.use(c)
		for i in COURSE.count():
			check.call(COURSE.course_name(c), i, COURSE.hole(i))

func test_every_hole_starts_on_the_tee_and_ends_on_the_green() -> void:
	_each_hole(func(course: String, i: int, h: Dictionary):
		var tee := COURSE.tee(h)
		var pin := COURSE.pin(h)
		assert_str(COURSE.lie(h, tee.x, tee.z)).override_failure_message("%s %d: saída" % [course, i + 1]).is_equal("tee")
		assert_str(COURSE.lie(h, pin.x, pin.z)).override_failure_message("%s %d: bandeira" % [course, i + 1]).is_equal("green"))

func test_pars_and_lengths_fit_the_hole() -> void:
	# The bands of real golf, now that the Morro and Orla holes are played
	# longer and bent (campo_golfe.gd shaped(), PAR_REACH): par 3 up to 250 m,
	# par 4 up to 470 m, par 5 up to 650 m, par 6 beyond.
	var bands := {3: [100.0, 250.0], 4: [220.0, 470.0], 5: [400.0, 650.0], 6: [560.0, 760.0]}
	_each_hole(func(course: String, i: int, h: Dictionary):
		var band: Array = bands[int(h.par)]
		assert_float(COURSE.length(h)).override_failure_message("%s %d" % [course, i + 1]).is_between(band[0], band[1]))

func test_the_orla_has_a_long_l_shaped_par_6() -> void:
	COURSE.use(1)
	var found := false
	for i in COURSE.count():
		var h := COURSE.hole(i)
		if int(h.par) == 6 and (h.path as Array).size() == 3:
			var a: Vector2 = h.path[1] - h.path[0]
			var b: Vector2 = h.path[2] - h.path[1]
			# A right angle: the corner turns ~90°.
			found = absf(a.normalized().dot(b.normalized())) < 0.2
	assert_bool(found).is_true()

func test_lakes_are_water_and_far_off_the_hole_is_out_of_bounds() -> void:
	var h := COURSE.hole(0)
	var lake: Vector2 = h.lakes[0][0]
	assert_str(COURSE.lie(h, lake.x, lake.y)).is_equal("agua")
	assert_str(COURSE.lie(h, 300.0, -70.0)).is_equal("fora")

func test_no_hazard_or_obstacle_sits_on_a_tee_or_a_cup() -> void:
	_each_hole(func(course: String, i: int, h: Dictionary):
		for spot in [COURSE.tee(h), COURSE.pin(h)]:
			var q := COURSE.query(h, spot.x, spot.z)
			assert_bool(q.has("solid") or q.has("push")).override_failure_message("%s %d: obstáculo em %s" % [course, i + 1, spot]).is_false())

func test_cutting_the_corner_of_the_l_is_out_of_bounds() -> void:
	COURSE.use(1)
	for i in COURSE.count():
		var h := COURSE.hole(i)
		if int(h.par) == 6:
			# Halfway on the straight line from the tee to the cup.
			var mid: Vector2 = (h.path[0] + h.path[2]) * 0.5
			assert_str(COURSE.lie(h, mid.x, mid.y)).is_equal("fora")

func test_obstacles_answer_the_ground_query() -> void:
	COURSE.use(1)
	var h := COURSE.hole(3)
	var rock: Vector2 = h.rocks[0][0]
	var q := COURSE.query(h, rock.x, rock.y)
	assert_bool(q.has("solid")).is_true()
	assert_float(float(q.solid.top)).is_greater(float(q.h))
	var pad: Vector2 = h.pads[0][0]
	assert_bool(COURSE.query(h, pad.x, pad.y).has("push")).is_true()
	var mud: Vector2 = h.mud[0][0]
	assert_str(COURSE.lie(h, mud.x, mud.y)).is_equal("lama")
	COURSE.use(0)
	var ringed := COURSE.hole(2)
	var ring: Vector2 = ringed.rings[0][0]
	var r := COURSE.query(ringed, ring.x, ring.y)
	assert_bool(r.has("ring")).is_true()
	assert_float(float(r.ring.high)).is_greater(float(r.ring.low))

func test_the_ground_has_no_steps() -> void:
	# Walking along each hole in 0.5 m steps, the height never jumps.
	_each_hole(func(course: String, i: int, h: Dictionary):
		var path: Array = h.path
		for k in range(1, path.size()):
			var a: Vector2 = path[k - 1]
			var b: Vector2 = path[k]
			var steps := int(a.distance_to(b) / 0.5)
			var last := COURSE.height(h, a.x, a.y)
			for s in range(1, steps + 1):
				var p := a.lerp(b, float(s) / steps)
				var y := COURSE.height(h, p.x, p.y)
				assert_float(absf(y - last)).override_failure_message("%s %d degrau em %s" % [course, i + 1, p]).is_less(0.25)
				last = y)

func test_the_green_tilts_by_its_slope() -> void:
	_each_hole(func(course: String, i: int, h: Dictionary):
		var pin := COURSE.pin(h)
		var fall := COURSE.slope(h, pin.x, pin.z)
		assert_float(fall.length()).override_failure_message("%s %d" % [course, i + 1]).is_greater(0.005))
