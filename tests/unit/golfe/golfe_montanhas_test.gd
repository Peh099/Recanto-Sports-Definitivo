extends GdUnitTestSuite
## The golf reworked for crossing the land (2026-12-08): every hole climbs
## from mountain to mountain over rivers with a bridge, the clubs reach
## farther and tilt higher or lower, the golfers walk to their balls instead
## of being moved there, and the Zona de Guerra card warns before each shell.

const COURSE := preload("res://game/golf/campo_golfe.gd")
const RULES := preload("res://game/golf/regras_golfe.gd")
const BALL := preload("res://game/golf/bola_golfe.gd")
const GAME_SCENE := "res://game/golf/golfe.tscn"

func after_test() -> void:
	COURSE.roof = false
	COURSE.race_mode = false
	COURSE.use(0)

## A point [param t] (0..1) of the way along [param path].
func _at(path: Array, t: float) -> Vector2:
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i - 1] as Vector2).distance_to(path[i])
	var left := total * t
	for i in range(1, path.size()):
		var seg := (path[i - 1] as Vector2).distance_to(path[i])
		if left <= seg:
			return (path[i - 1] as Vector2).lerp(path[i], left / maxf(seg, 0.001))
		left -= seg
	return path.back()

func _game(chaos := false, course := 0) -> Node:
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": course, "chaos": chaos})
	var game: Node = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	return game

# ----------------------------------------------------------- the land ---
func test_every_hole_of_every_course_crosses_a_river_between_mountains() -> void:
	for c in COURSE.course_count():
		COURSE.use(c)
		for i in COURSE.count():
			# Arrange
			var h := COURSE.hole(i)
			var label := "%s %d" % [COURSE.course_name(c), i + 1]
			var path: Array = h.path
			# Act: walk the path, find the water and the lowest point.
			var wet := false
			var low := INF
			for k in 201:
				var p := _at(path, k / 200.0)
				low = minf(low, COURSE.height(h, p.x, p.y))
				if COURSE.lie(h, p.x, p.y) == "agua":
					wet = true
			# Assert: a river on the way, the tee and the green well above it.
			assert_int(COURSE.rivers(h).size()).override_failure_message(label).is_greater_equal(1)
			assert_bool(wet).override_failure_message(label).is_true()
			var climb := 6.0 if bool(h.get("city", false)) else 10.0
			assert_float(COURSE.tee(h).y - low).override_failure_message(label).is_greater(climb)
			assert_float(COURSE.pin(h).y - low).override_failure_message(label).is_greater(climb)

func test_a_river_is_water_for_the_ball_and_the_bridge_is_walked_over() -> void:
	# Arrange
	COURSE.use(0)
	var h := COURSE.hole(1) # Ladeira: rivers, no lake
	var river: Array = COURSE.rivers(h)[0]
	var centre: Vector2 = river[4]
	var level := float(river[3])
	# Act
	var ball_lie := COURSE.lie(h, centre.x, centre.y)
	var on_deck := COURSE.walk_height(h, centre.x, centre.y, 0.95)
	var beside: Vector2 = centre + (river[5] as Vector2).orthogonal() * 8.0
	var wading := COURSE.walk_height(h, beside.x, beside.y, 0.95)
	# Assert: water under the bridge, the deck over it, wading in it.
	assert_str(ball_lie).is_equal("agua")
	assert_float(on_deck).is_equal_approx(level + COURSE.BRIDGE_DECK, 0.01)
	assert_bool(COURSE.on_bridge(h, centre.x, centre.y)).is_true()
	assert_float(wading).is_equal_approx(level - 0.95, 0.05)

func test_a_ball_stops_on_a_mountain_plateau() -> void:
	# Arrange: a slow ball on the middle of the plateau of a three-mountain hole.
	COURSE.use(0)
	var h := COURSE.hole(1)
	var p := _at(h.path, 0.5)
	var ground := func(x: float, z: float) -> Dictionary: return COURSE.query(h, x, z, true)
	var start := Vector3(p.x, COURSE.height(h, p.x, p.y) + 0.02, p.y)
	# Act
	var ball := BALL.simulate(start, Vector3(0.0, 0.0, -2.0), 0.0, 0.0, 1.0, Vector3.ZERO, ground, Vector3(0, -1000, 0))
	# Assert: it rests up there, not rolled down into the valley.
	assert_str(String(ball.state)).is_equal("parada")
	assert_float(ball.pos.y).is_greater(start.y - 2.0)

# ---------------------------------------------------------- the clubs ---
func test_the_driver_reaches_three_hundred_meters() -> void:
	# Arrange
	var driver := 0
	# Act
	var reach := RULES.club_reach(driver, "fairway")
	# Assert
	assert_float(reach).is_greater_equal(290.0)

func test_a_higher_loft_launches_steeper_within_its_range() -> void:
	# Arrange
	var iron := 3
	var plain := {"power": 1.0, "error": 0.0}
	# Act
	var low: Dictionary = RULES.shot(iron, plain, Vector3.FORWARD, "fairway", Vector2.ZERO, {"loft": -10.0})
	var mid: Dictionary = RULES.shot(iron, plain, Vector3.FORWARD, "fairway", Vector2.ZERO, {})
	var high: Dictionary = RULES.shot(iron, plain, Vector3.FORWARD, "fairway", Vector2.ZERO, {"loft": 25.0})
	var too_high: Dictionary = RULES.shot(iron, plain, Vector3.FORWARD, "fairway", Vector2.ZERO, {"loft": 90.0})
	# Assert
	var angle := func(v: Vector3) -> float: return rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length()))
	assert_float(angle.call(low.velocity)).is_less(angle.call(mid.velocity))
	assert_float(angle.call(high.velocity)).is_greater(angle.call(mid.velocity) + 20.0)
	assert_float(angle.call(too_high.velocity)).is_equal_approx(angle.call(high.velocity), 0.01)

func test_w_and_s_at_the_aim_tilt_the_shot_and_never_a_putt() -> void:
	# Arrange
	var game := _game()
	var you = game.golfers[0]
	game.current = 0
	game.state = "mira"
	you.club = 2
	# Act: W held for a second (move y -1).
	game._loft_input(you, -1.0, 1.0)
	var raised: float = you.loft
	you.club = RULES.putter_index()
	you.loft = 0.0
	game._loft_input(you, -1.0, 1.0)
	# Assert
	assert_float(raised).is_greater(15.0)
	assert_float(you.loft).is_equal(0.0)

# --------------------------------------------------- walking to the ball ---
func test_after_a_shot_the_player_stays_and_the_bot_walks_to_its_ball() -> void:
	# Walking to the ball is exclusive to Caos Corrida.
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": true, "race": true})
	var game: Node = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	game.require_walk_to_ball = true # (off headless by default)
	var you = game.golfers[0]
	var luis = game.golfers[1]
	game.state = "resultado"
	var standing: Vector3 = you.node.position
	var luis_from: Vector3 = luis.node.position
	var far := _at(game.hole_data.path, 0.3)
	you.ball.pos = Vector3(far.x, COURSE.height(game.hole_data, far.x, far.y), far.y)
	luis.ball.pos = you.ball.pos + Vector3(6.0, 0.0, 0.0)
	you.strokes = 1
	luis.strokes = 1
	# Act
	game.current = 1
	game._place_golfers()
	for _i in 10:
		game._walk_golfers(0.1)
	# Assert: nobody jumped there; the player is where they were, the bot on its way.
	var stayed: float = Vector2(you.node.position.x - standing.x, you.node.position.z - standing.z).length()
	assert_float(stayed).is_less(2.0) # (only the nudge apart from Luis at the tee)
	assert_bool(luis.walk_to.is_finite()).is_true()
	var moved: float = Vector2(luis.node.position.x - luis_from.x, luis.node.position.z - luis_from.z).length()
	assert_float(moved).is_between(3.0, 13.0)

# ------------------------------------------------------ the war card ---
func test_the_war_card_warns_then_only_pushes_a_resting_ball_a_little() -> void:
	# Arrange
	var game := _game(true)
	game.chaos_card = "guerra"
	var you = game.golfers[0]
	var luis = game.golfers[1]
	game.current = 0
	game.state = "mira"
	luis.strokes = 1
	luis.ball.pos = you.ball.pos + Vector3(0.0, 0.0, -60.0)
	luis.ball.pos.y = float(game.ground.call(luis.ball.pos.x, luis.ball.pos.z).h)
	luis.ball.state = "parada"
	luis.ball.lie = "fairway"
	# Act: the card throws a shell.
	game._trigger_card_hazard()
	# Assert: scheduled beside Luis' ball (never at the one aiming), with time to see it.
	assert_int(game._barrage.size()).is_equal(1)
	var shell: Dictionary = game._barrage[0]
	assert_float(float(shell.delay)).is_greater_equal(2.0)
	assert_float(Vector2(shell.spot.x - you.ball.pos.x, shell.spot.z - you.ball.pos.z).length()).is_greater(10.0)
	game._tick_barrage(1.0)
	assert_bool(luis.ball.moving()).is_false()
	shell.spot = luis.ball.pos + Vector3(2.0, 0.0, 0.0)
	game._tick_barrage(1.5)
	assert_bool(luis.ball.moving()).is_true()
	assert_float(luis.ball.vel.length()).is_less(12.0)
	assert_bool(luis.body_air).is_false()
	assert_bool(you.ball.moving()).is_false()

# -------------------------------------------------------------- the bots ---
## A ground for the bot: flat fairway, then a wall too tall to fly over
## ([param from_z] to [param to_z], going -z) where every ball rolls back.
func _wall_ground(from_z: float, to_z: float, top: float) -> Callable:
	var rise := top / absf(to_z - from_z)
	return func(x: float, z: float) -> Dictionary:
		var h := clampf((from_z - z) * rise, 0.0, top)
		var n := Vector3.UP
		if z < from_z and z > to_z:
			n = Vector3(0.0, 1.0, rise).normalized()
		return {"h": h, "n": n, "lie": "fairway"}

func test_a_bot_facing_a_wall_it_cannot_clear_keeps_aiming_ahead() -> void:
	# Arrange: every trial ball climbs the wall and rolls back behind the
	# bot (a QA round, 2026-12-08: the bot then turned its aim around and
	# played back over the river).
	var game := _game()
	game._finish_plan_task()
	var luis = game.golfers[1]
	game.current = 1
	game.wind = Vector3.ZERO
	game.ground_still = _wall_ground(-12.0, -52.0, 70.0)
	luis.ball.pos = Vector3(0.0, 0.0, 0.0)
	luis.ball.lie = "fairway"
	luis.ball.state = "parada"
	var target := Vector3(0.0, 70.0, -120.0)
	# Act
	var plan: Dictionary = game._plan_to(luis, 3, target, Vector3.ZERO, game._card(luis))
	# Assert: still aimed up the hole, and a shot back down is never "safe".
	assert_float(Vector2(plan.aim.x, plan.aim.z).normalized().dot(Vector2(0.0, -1.0))).is_greater(0.9)
	assert_bool(plan.safe).is_false()

func test_a_bot_knocked_off_its_walk_sets_out_again_and_never_stalls_the_turn() -> void:
	# Arrange: Luis' turn in Race mode, his ball far down the hole, him standing still
	# with no walk (a cannon threw him off it).
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": true, "race": true})
	var game: Node = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	game.require_walk_to_ball = true
	var luis = game.golfers[1]
	game.current = 1
	game.state = "bot"
	luis.strokes = 1
	var far := _at(game.hole_data.path, 0.3)
	luis.ball.pos = Vector3(far.x, COURSE.height(game.hole_data, far.x, far.y), far.y)
	luis.walk_to = Vector3.INF
	# Act
	game.state_time = 2.0
	game._keep_bot_walking(luis)
	var set_out: bool = luis.walk_to.is_finite()
	luis.walk_to = Vector3.INF
	game.state_time = game.BOT_WALK_GIVEUP + 1.0
	game._keep_bot_walking(luis)
	# Assert
	assert_bool(set_out).is_true()
	assert_bool(game._at_ball(luis)).is_true()
