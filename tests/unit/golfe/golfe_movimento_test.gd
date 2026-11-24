extends GdUnitTestSuite
## The golf holes are not straight or flat, have obstacles in the middle and
## things passing across them (game/golf/campo_golfe.gd); what passes pushes
## the ball (bola_golfe.gd); the mini map (mapa_golfe.gd) shows each hole
## from the tee (bottom) to the cup (top).

const COURSE := preload("res://game/golf/campo_golfe.gd")
const BALL := preload("res://game/golf/bola_golfe.gd")
const MAP := preload("res://game/golf/mapa_golfe.gd")

func after_test() -> void:
	COURSE.use(0)
	COURSE.clock = 0.0

func _each_hole(check: Callable) -> void:
	for c in COURSE.course_count():
		COURSE.use(c)
		for i in COURSE.count():
			check.call("%s %d" % [COURSE.course_name(c), i + 1], COURSE.hole(i))

func test_every_hole_bends() -> void:
	# At least one turn of 12° or more along the path.
	_each_hole(func(where: String, h: Dictionary):
		var path: Array = h.path
		var sharpest := 0.0
		for k in range(1, path.size() - 1):
			var a: Vector2 = path[k] - path[k - 1]
			var b: Vector2 = path[k + 1] - path[k]
			sharpest = maxf(sharpest, absf(a.angle_to(b)))
		assert_float(rad_to_deg(sharpest)).override_failure_message("%s: reto" % where).is_greater_equal(12.0))

func test_the_fairway_rolls() -> void:
	# Between the tee and the green the ground goes up and down by more than
	# the path's own slope would.
	_each_hole(func(where: String, h: Dictionary):
		var lowest := INF
		var highest := -INF
		var path: Array = h.path
		for k in range(1, path.size()):
			for s in 20:
				var p: Vector2 = (path[k - 1] as Vector2).lerp(path[k], s / 20.0)
				var t := float(COURSE.along(h, p.x, p.y).t)
				if t < 0.08 or t > 0.85:
					continue
				var bump := COURSE.height(h, p.x, p.y) - COURSE._path_height(h, t)
				lowest = minf(lowest, bump)
				highest = maxf(highest, bump)
		assert_float(highest - lowest).override_failure_message("%s: plano" % where).is_greater(0.8))

func test_most_holes_have_an_obstacle_in_play() -> void:
	# A tree or rock inside the fairway or the rough (not only the lining).
	var with_one := [0]
	var total := [0]
	_each_hole(func(_where: String, h: Dictionary):
		total[0] += 1
		var spots: Array = []
		for tree in h.get("trees", []):
			spots.append(tree[0])
		for rock in h.get("rocks", []):
			spots.append(rock[0])
		for p in spots:
			if COURSE.lie(h, p.x, p.y) in ["fairway", "rough"]:
				with_one[0] += 1
				break)
	assert_int(with_one[0]).is_greater_equal(total[0] - 2)

func test_every_hole_has_something_passing() -> void:
	var holes := [0]
	_each_hole(func(where: String, h: Dictionary):
		holes[0] += 1
		assert_bool(not (h.get("movers", []) as Array).is_empty()).override_failure_message("%s: nada passa" % where).is_true())
	assert_int(holes[0]).is_greater(10)

func test_movers_stay_off_the_tee_and_the_green() -> void:
	_each_hole(func(where: String, h: Dictionary):
		var tee: Vector2 = h.path[0]
		var pin: Vector2 = h.path[h.path.size() - 1]
		for mover in h.get("movers", []):
			for s in 41:
				var p: Vector2 = (mover[0] as Vector2).lerp(mover[1], s / 40.0)
				assert_float(p.distance_to(tee)).override_failure_message("%s: móvel na saída" % where).is_greater(12.0)
				assert_float(p.distance_to(pin)).override_failure_message("%s: móvel no green" % where).is_greater(float(h.green_radius) + 4.0))

func test_a_mover_goes_back_and_forth_on_its_track() -> void:
	COURSE.use(0)
	var h := COURSE.hole(1)
	var mover: Array = h.movers[0]
	var a: Vector2 = mover[0]
	var b: Vector2 = mover[1]
	var span := a.distance_to(b)
	var seen: Array = []
	for second in range(0, 120, 3):
		var now := COURSE.mover_at(h, 0, float(second))
		var p: Vector2 = now.p
		# On the segment a-b.
		assert_float(absf(p.distance_to(a) + p.distance_to(b) - span)).is_less(0.01)
		seen.append(p)
	var moved := 0.0
	for k in range(1, seen.size()):
		moved = maxf(moved, (seen[k] as Vector2).distance_to(seen[0]))
	assert_float(moved).is_greater(span * 0.6)

func test_a_mover_is_solid_where_it_is_now_but_not_for_planning() -> void:
	COURSE.use(0)
	var h := COURSE.hole(1)
	COURSE.clock = 7.0
	var now := COURSE.mover_at(h, 0, COURSE.clock)
	var p: Vector2 = now.p
	var q := COURSE.query(h, p.x, p.y)
	assert_bool(q.has("solid")).is_true()
	assert_bool(q.solid.has("v")).is_true()
	assert_bool(COURSE.query(h, p.x, p.y, true).has("solid")).is_false()
	# A while later it is gone from that spot.
	COURSE.clock = 7.0 + 20.0
	assert_bool(COURSE.query(h, p.x, p.y).has("solid")).is_false()

func test_what_passes_carries_the_ball_along() -> void:
	# A ball rolling toward -z meets a cart going +x: it leaves going +x.
	var cart := {"c": Vector2(0, -5), "r": 1.5, "top": 1.9, "v": Vector2(4.5, 0)}
	var ground := func(x: float, z: float) -> Dictionary:
		var q := {"h": 0.0, "n": Vector3.UP, "lie": "fairway"}
		if Vector2(x, z).distance_to(cart.c) < float(cart.r):
			q["solid"] = cart
		return q
	var ball := BALL.new()
	ball.launch(Vector3.ZERO, Vector3(0, 0, -6), 0.0, 0.0, 1.0)
	for i in 120:
		ball.step(BALL.DT, Vector3.ZERO, ground, Vector3(0, -100, 0))
	assert_int(ball.hits).is_greater(0)
	assert_float(ball.vel.x).is_greater(2.0)

func test_the_map_shows_the_tee_below_the_cup() -> void:
	_each_hole(func(where: String, h: Dictionary):
		var box := Vector2(172, 300)
		var f := MAP.frame(h, box)
		var tee := MAP.to_map(f, COURSE.tee(h))
		var pin := MAP.to_map(f, COURSE.pin(h))
		assert_float(tee.y).override_failure_message(where).is_greater(pin.y + 40.0)
		assert_float(absf(tee.x - pin.x)).override_failure_message(where).is_less(2.0)
		for p in [tee, pin]:
			assert_bool(Rect2(Vector2.ZERO, box).has_point(p)).override_failure_message("%s: fora do mapa" % where).is_true()
		# Back and forth between the world and the map.
		var spot := Vector3(13.0, 0.0, -42.0)
		var back := MAP.to_world(f, MAP.to_map(f, spot))
		assert_float(back.distance_to(Vector2(spot.x, spot.z))).is_less(0.01))
