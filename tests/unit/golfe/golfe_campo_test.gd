extends GdUnitTestSuite
## The golf courses (game/golf/campo_golfe.gd): every hole of every course
## has its tee, green, cup, hazards, obstacles and out of bounds where the
## ball expects them, and a ground without steps.

const COURSE := preload("res://game/golf/campo_golfe.gd")

func after_test() -> void:
	COURSE.roof = false
	COURSE.use(0)

func test_normal_golf_courses_have_no_props_nor_extra_machines() -> void:
	COURSE.roof = false
	_each_hole(func(course: String, i: int, h: Dictionary):
		var label := "%s %d" % [course, i + 1]
		assert_int((h.get("props", []) as Array).size()).override_failure_message(label).is_equal(0)
		for mover in h.get("movers", []):
			assert_bool(String(mover[2]) in ["cortador", "varredeira"]).override_failure_message(label).is_false())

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
	# Walking along each hole in 0.5 m steps, the height never jumps: the
	# mountain faces climb (up to ~1.6 m per 1 m on the steepest bank), but
	# never a step of more than 0.9 m in 0.5 m.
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
				assert_float(absf(y - last)).override_failure_message("%s %d degrau em %s" % [course, i + 1, p]).is_less(0.9)
				last = y)

func test_the_green_tilts_by_its_slope() -> void:
	_each_hole(func(course: String, i: int, h: Dictionary):
		var pin := COURSE.pin(h)
		var fall := COURSE.slope(h, pin.x, pin.z)
		assert_float(fall.length()).override_failure_message("%s %d" % [course, i + 1]).is_greater(0.005))

func test_new_hazards_are_distributed_and_affect_the_ball() -> void:
	# The props and the maintenance machines are the Caos' (Golfe Normal is
	# the course alone).
	COURSE.roof = true
	_each_hole(func(course: String, i: int, h: Dictionary):
		var label := "%s %d" % [course, i + 1]
		assert_int(h.props.size()).override_failure_message(label).is_greater_equal(2)
		var maintenance_count := 0
		for mover in h.movers:
			if mover[2] in ["cortador", "varredeira"]:
				maintenance_count += 1
		assert_int(maintenance_count).override_failure_message(label).is_greater_equal(1))

	COURSE.use(0)
	var h := COURSE.hole(1)
	var ball = load("res://game/golf/bola_golfe.gd").new()
	var speeds := {}
	for prop in h.props:
		var spot: Vector2 = prop[0]
		var ground := COURSE.query(h, spot.x, spot.y, true)
		assert_bool(ground.has("solid")).is_true()
		ball.pos = Vector3(spot.x + 0.25, ground.h, spot.y)
		ball.vel = Vector3(-4, 0, 0)
		ball._bounce_off(ground.solid, false)
		speeds[prop[1]] = ball.vel.x
	assert_float(float(speeds.get("rebatedor", 0.0))).is_greater(3.0)

	var index := (h.movers as Array).size() - 1
	var before := COURSE.mover_at(h, index, COURSE.clock)
	var after := COURSE.mover_at(h, index, COURSE.clock + 0.25)
	assert_bool(before.p != after.p).is_true()
	var center: Vector2 = before.p
	var collision := COURSE.query(h, center.x, center.y)
	assert_bool(collision.has("solid") and collision.solid.has("v")).is_true()
	ball.pos = Vector3(center.x + 0.25, collision.h, center.y)
	ball.vel = Vector3.ZERO
	ball._bounce_off(collision.solid, false)
	assert_float(ball.vel.length()).is_greater(2.0)
