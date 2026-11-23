extends GdUnitTestSuite
## The Morro do Recanto course (game/golf/campo_golfe.gd): every hole has its
## tee, green, cup, hazards and out of bounds where the ball expects them,
## and a ground without steps.

const COURSE := preload("res://game/golf/campo_golfe.gd")

func test_every_hole_starts_on_the_tee_and_ends_on_the_green() -> void:
	for i in COURSE.count():
		var h := COURSE.hole(i)
		var tee := COURSE.tee(h)
		var pin := COURSE.pin(h)
		assert_str(COURSE.lie(h, tee.x, tee.z)).override_failure_message("buraco %d: saída" % (i + 1)).is_equal("tee")
		assert_str(COURSE.lie(h, pin.x, pin.z)).override_failure_message("buraco %d: bandeira" % (i + 1)).is_equal("green")

func test_pars_and_lengths_fit_the_hole() -> void:
	# Par 3 up to ~200 m, par 4 up to ~400 m, par 5 beyond: the usual bands.
	var bands := {3: [100.0, 200.0], 4: [220.0, 400.0], 5: [400.0, 560.0]}
	for i in COURSE.count():
		var h := COURSE.hole(i)
		var band: Array = bands[int(h.par)]
		assert_float(COURSE.length(h)).override_failure_message("buraco %d" % (i + 1)).is_between(band[0], band[1])

func test_a_lake_is_water_and_far_off_the_hole_is_out_of_bounds() -> void:
	var h := COURSE.hole(0)
	var lake: Vector2 = h.lake[0]
	assert_str(COURSE.lie(h, lake.x, lake.y)).is_equal("agua")
	assert_str(COURSE.lie(h, 300.0, -70.0)).is_equal("fora")

func test_the_ground_has_no_steps() -> void:
	# Walking along each hole in 0.5 m steps, the height never jumps.
	for i in COURSE.count():
		var h := COURSE.hole(i)
		var path: Array = h.path
		for k in range(1, path.size()):
			var a: Vector2 = path[k - 1]
			var b: Vector2 = path[k]
			var steps := int(a.distance_to(b) / 0.5)
			var last := COURSE.height(h, a.x, a.y)
			for s in range(1, steps + 1):
				var p := a.lerp(b, float(s) / steps)
				var y := COURSE.height(h, p.x, p.y)
				assert_float(absf(y - last)).override_failure_message("buraco %d degrau em %s" % [i + 1, p]).is_less(0.25)
				last = y

func test_the_green_tilts_by_its_slope() -> void:
	for i in COURSE.count():
		var h := COURSE.hole(i)
		var pin := COURSE.pin(h)
		var fall := COURSE.slope(h, pin.x, pin.z)
		assert_float(fall.length()).override_failure_message("buraco %d" % (i + 1)).is_greater(0.005)
