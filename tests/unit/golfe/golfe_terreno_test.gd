extends GdUnitTestSuite
## Golf ground past the rough and water (game/golf/campo_golfe.gd query(),
## bola_golfe.gd, golfe.gd): past the rough is "mato" ("calcada" in the
## city), playable; out of bounds only past the drawn ground; the hedges,
## the trees there and the buildings send the ball back; a ball in the water
## stays there: a wild shot from it, or back with a stroke.

const COURSE := preload("res://game/golf/campo_golfe.gd")
const BALL := preload("res://game/golf/bola_golfe.gd")
const RULES := preload("res://game/golf/regras_golfe.gd")
const SCENERY := preload("res://game/golf/cenario_golfe.gd")
const GAME_SCENE := "res://game/golf/golfe.tscn"
const MORRO := 0
const CENTRO := 2

func after_test() -> void:
	COURSE.use(0)
	COURSE.roof = false
	if Engine.get_main_loop().root.has_node("GameConfig"):
		GameConfig.set_meta("golfe_settings", {})

func _game(course := MORRO) -> Node:
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": course})
	var game: Node = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	return game

## A point [param out] m past the rough's edge, beside the first leg.
func _past_rough(h: Dictionary, out: float) -> Vector2:
	var a: Vector2 = h.path[0]
	var b: Vector2 = h.path[1]
	var dir := (b - a).normalized()
	return a.lerp(b, 0.5) + Vector2(-dir.y, dir.x) * (float(h.corridor_half) + out)

func _roll(ball: RefCounted, ground: Callable) -> void:
	while ball.moving():
		ball.step(BALL.DT, Vector3.ZERO, ground, Vector3(0, -1000, 0))

func test_past_the_rough_is_playable_mato_and_only_past_the_map_is_out() -> void:
	# Arrange
	COURSE.use(MORRO)
	var h := COURSE.hole(0)
	var inside := _past_rough(h, 8.0)
	var outside := _past_rough(h, COURSE.MARGIN + 30.0)
	# Act / Assert
	assert_str(String(COURSE.query(h, inside.x, inside.y).lie)).is_equal("mato")
	assert_str(String(COURSE.query(h, outside.x, outside.y).lie)).is_equal("fora")

func test_past_the_rough_by_the_sea_is_dune_sand() -> void:
	# Arrange
	COURSE.use(1)
	var h := COURSE.hole(0)
	var inside := _past_rough(h, 8.0)
	# Act / Assert
	assert_str(String(COURSE.query(h, inside.x, inside.y).lie)).is_equal("duna")

func test_past_the_rough_in_the_city_is_the_sidewalk() -> void:
	COURSE.use(CENTRO)
	var h := COURSE.hole(0)
	var p := _past_rough(h, 3.0)
	var lie := String(COURSE.query(h, p.x, p.y).lie)
	assert_bool(lie in ["calcada", "rough", "fairway"]).is_true()
	assert_bool(lie != "fora").is_true()

func test_a_rolling_ball_bounces_back_off_a_hedge() -> void:
	# Arrange: a ball rolling straight across a hedge from the rough side.
	COURSE.use(MORRO)
	var h := COURSE.hole(0)
	var hedge: Array = COURSE._hedges(h)[0]
	var at: Vector2 = hedge[0]
	var dir: Vector2 = hedge[1]
	var across := Vector2(-dir.y, dir.x)
	var ground := func(x: float, z: float) -> Dictionary: return COURSE.query(h, x, z, true)
	# Which side is the rough: the one nearer the path.
	var inner := at + across * 4.0 if float(COURSE.along(h, (at + across * 4.0).x, (at + across * 4.0).y).d) < float(COURSE.along(h, (at - across * 4.0).x, (at - across * 4.0).y).d) else at - across * 4.0
	var out := (at - inner).normalized()
	var ball := BALL.new()
	ball.launch(Vector3(inner.x, COURSE.height(h, inner.x, inner.y) + 0.02, inner.y), Vector3(out.x, 0, out.y) * 9.0, 0.0, 0.0, 1.0)
	# Act
	_roll(ball, ground)
	# Assert: still on the rough side of the hedge.
	assert_float((Vector2(ball.pos.x, ball.pos.z) - at).dot(out)).is_less(0.0)
	assert_int(ball.hits).is_greater(0)

func test_the_trees_planted_past_the_rough_stand_for_the_ball() -> void:
	# Arrange: a built hole (its scenery planted the trees).
	var game := _game()
	assert_bool(SCENERY.wild_spots.is_empty()).is_false()
	var tree: Array = SCENERY.wild_spots[0]
	var at: Vector2 = tree[0]
	# Act
	var answer := COURSE.query(game.hole_data, at.x, at.y, true)
	# Assert
	assert_bool(answer.has("solid")).is_true()

func test_a_ball_flying_into_a_city_building_comes_back_in_play() -> void:
	# Arrange: low over the sidewalk, heading straight at a building.
	COURSE.use(CENTRO)
	var h := COURSE.hole(0)
	# A building whose front sidewalk is inside the drawn ground (some stand
	# past it, among the scenery).
	var block := {}
	var start := Vector2.ZERO
	for candidate in COURSE.blocks(h):
		var spot: Vector2 = candidate.c + candidate.front * (float(candidate.d) * 0.5 + 7.0)
		if COURSE.bounds(h).grow(-10.0).has_point(spot):
			block = candidate
			start = spot
			break
	assert_bool(block.is_empty()).is_false()
	var front: Vector2 = block.front
	var c: Vector2 = block.c
	var ground := func(x: float, z: float) -> Dictionary: return COURSE.query(h, x, z, true)
	var ball := BALL.new()
	ball.launch(Vector3(start.x, COURSE.height(h, start.x, start.y) + 2.5, start.y), Vector3(-front.x, 0.4, -front.y) * 16.0, 0.0, 0.0, 1.0)
	# Act
	_roll(ball, ground)
	# Assert: not out of bounds, in front of the building.
	assert_str(String(ball.state)).is_not_equal("fora")
	assert_float((Vector2(ball.pos.x, ball.pos.z) - c).dot(front)).is_greater(float(block.d) * 0.5)

func test_a_ball_in_the_water_stays_there_without_a_stroke() -> void:
	# Arrange: your shot ends in the lake.
	var game := _game()
	var you = game.golfers[0]
	var lake: Vector2 = game.hole_data.lakes[0][0]
	game.current = 0
	you.strokes = 1
	you.ball.pos = Vector3(lake.x, COURSE.height(game.hole_data, lake.x, lake.y), lake.y)
	you.ball.state = "agua"
	# Act
	game._ball_stopped(you)
	# Assert
	assert_int(you.strokes).is_equal(1)
	assert_str(String(you.ball.lie)).is_equal("agua")
	assert_str(String(you.ball.state)).is_equal("parada")
	assert_float(you.ball.pos.y).is_equal_approx(COURSE.water_surface(game.hole_data, lake.x, lake.y), 0.01)

func test_leaving_the_water_costs_a_stroke_and_goes_back_where_it_was_hit() -> void:
	# Arrange: in the water, aiming.
	var game := _game()
	var you = game.golfers[0]
	game.current = 0
	game.state = "mira"
	you.strokes = 1
	var lake: Vector2 = game.hole_data.lakes[0][0]
	you.safe = Vector3(0, COURSE.height(game.hole_data, 0, -10), -10)
	you.ball.pos = Vector3(lake.x, 0, lake.y)
	you.ball.state = "parada"
	you.ball.lie = "agua"
	# Act
	game._press("dropar")
	# Assert
	assert_int(you.strokes).is_equal(2)
	assert_vector(you.ball.pos).is_equal_approx(you.safe, Vector3.ONE * 0.01)
	assert_str(String(you.ball.lie)).is_not_equal("agua")

func test_a_shot_from_the_water_is_thrown_off_and_splashes_up() -> void:
	# Arrange
	var game := _game()
	var you = game.golfers[0]
	you.ball.lie = "agua"
	var straight := {"velocity": Vector3(0, 2.0, -30.0), "back": 0.0, "side": 0.0, "keep": 0.75}
	game._rng.seed = 3
	# Act
	var wild: Dictionary = game._splash(you, straight)
	you.ball.lie = "fairway"
	var dry: Dictionary = game._splash(you, straight)
	# Assert
	var v: Vector3 = wild.velocity
	assert_float(v.y).is_greater_equal(float(RULES.tuning().agua.sobe))
	assert_bool(v.is_equal_approx(straight.velocity)).is_false()
	assert_vector(dry.velocity).is_equal(straight.velocity)

func test_a_bot_far_from_the_cup_goes_back_and_near_it_chips_out() -> void:
	# Arrange
	var game := _game()
	var luis = game.golfers[1]
	var pin: Vector3 = COURSE.pin(game.hole_data)
	luis.safe = Vector3(0, 0, -10)
	luis.strokes = 2
	luis.ball.lie = "agua"
	var lake: Vector2 = game.hole_data.lakes[0][0]
	luis.ball.pos = Vector3(lake.x, 0, lake.y)
	assert_float(Vector2(lake.x - pin.x, lake.y - pin.z).length()).is_greater(float(RULES.tuning().agua.bot_perto))
	# Act: far (the lake is well past the bots' reach from the Mirante cup).
	var far: Dictionary = game._bot_water(luis)
	# Assert
	assert_bool(far.is_empty()).is_true()
	assert_int(luis.strokes).is_equal(3)
	# Near the cup: a chip from the water.
	luis.ball.lie = "agua"
	luis.ball.pos = pin + Vector3(0, 0, 20)
	var near: Dictionary = game._bot_water(luis)
	assert_bool(near.is_empty()).is_false()
	assert_int(luis.strokes).is_equal(3)

# ------------------------------------------------- relief and feel (2026-11-25) ---
const GAME := preload("res://game/golf/golfe.gd")

func test_the_ground_rolls_several_meters_along_a_hole() -> void:
	# Arrange: the Morro's long par 5, walked along its rough's edge.
	COURSE.use(MORRO)
	var h := COURSE.hole(2)
	var low := INF
	var high := -INF
	# Act
	for i in range(1, (h.path as Array).size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var side := (b - a).normalized().orthogonal() * float(h.corridor_half) * 0.8
		for k in 10:
			var p: Vector2 = a.lerp(b, k / 10.0) + side
			var y := COURSE.height(h, p.x, p.y) - COURSE.height(h, a.lerp(b, k / 10.0).x, a.lerp(b, k / 10.0).y)
			low = minf(low, y)
			high = maxf(high, y)
	# Assert: beside the path the ground goes meters up and down.
	assert_float(high - low).is_greater(2.5)

func test_a_bunker_is_a_real_hollow_with_a_lip() -> void:
	# Arrange
	COURSE.use(MORRO)
	var h := COURSE.hole(0)
	var bunker: Array = h.bunkers[0]
	var c: Vector2 = bunker[0]
	var r := float(bunker[1])
	var out := Vector2(1, 0)
	# Act
	var floor_y := COURSE.height(h, c.x, c.y)
	# Both lips, opposite: on a mountain face their mean cancels the slope.
	var lip_a := c + out * (r + 1.2)
	var lip_b := c - out * (r + 1.2)
	var lip_y := (COURSE.height(h, lip_a.x, lip_a.y) + COURSE.height(h, lip_b.x, lip_b.y)) * 0.5
	# Assert
	assert_float(lip_y - floor_y).is_greater(0.6)

func test_the_hud_names_the_ground_with_what_it_costs() -> void:
	assert_str(GAME.ground_text("bunker")).is_equal("AREIA · força 55% · erro ×2,0")
	assert_str(GAME.ground_text("fairway")).is_equal("FAIRWAY")
	assert_str(GAME.ground_text("agua")).starts_with("ÁGUA · força 45%")

func test_all_playable_surfaces_have_feedback_and_a_name() -> void:
	var feel: Dictionary = GAME.GROUND_FEEL
	for lie in ["tee", "fairway", "franja", "green", "rough", "mato", "bunker", "duna", "agua", "lama", "calcada", "telhado"]:
		assert_bool(feel.has(lie) and GAME.GROUND_NAMES.has(lie)).is_true()

func test_ball_and_club_clear_the_drawn_bunker_rim() -> void:
	var game := _game()
	var golfer = game.golfers[0]
	var bunker: Vector2 = game.hole_data.bunkers[0][0]
	var spot := Vector2.ZERO
	var difference := 0.0
	for ix in range(-24, 25):
		for iz in range(-24, 25):
			var sample := bunker + Vector2(ix, iz) * 0.25
			var delta := COURSE.visible_height(game.hole_data, sample.x, sample.y) - COURSE.height(game.hole_data, sample.x, sample.y)
			if delta > difference:
				difference = delta
				spot = sample
	assert_float(difference).is_greater(0.03)
	golfer.ball.pos = Vector3(spot.x, COURSE.height(game.hole_data, spot.x, spot.y), spot.y)
	golfer.ball.lie = String(COURSE.query(game.hole_data, spot.x, spot.y).lie)
	game.current = 0
	game.state = "mira"
	game._place_golfers()
	game._animate(0.0)
	assert_float(golfer.ball_mesh.position.y - game.BALL_SHOWN).is_equal_approx(COURSE.visible_height(game.hole_data, spot.x, spot.y), 0.001)

	golfer.anim = "golfe_swing"
	for phase in [0.15, 0.30, 0.45, 0.55, 0.70]:
		golfer.anim_t = phase * 1.15
		game._animate(0.0)
		var head := golfer.club_mesh.get_child(1) as MeshInstance3D
		for x in [-1, 1]:
			for y in [-1, 1]:
				for z in [-1, 1]:
					var corner := head.to_global(Vector3(x, y, z) * (head.mesh as BoxMesh).size * 0.5)
					assert_float(corner.y).is_greater_equal(COURSE.visible_height(game.hole_data, corner.x, corner.z))

func test_rolling_ball_follows_the_drawn_ground_at_a_bunker() -> void:
	COURSE.use(MORRO)
	var h := COURSE.hole(0)
	var bunker: Vector2 = h.bunkers[0][0]
	var spot := bunker
	var difference := 0.0
	for ix in range(-24, 25):
		for iz in range(-24, 25):
			var sample := bunker + Vector2(ix, iz) * 0.25
			var delta := COURSE.height(h, sample.x, sample.y) - COURSE.visible_height(h, sample.x, sample.y)
			if delta > difference:
				difference = delta
				spot = sample
	assert_float(difference).is_greater(0.03)
	var ground := func(x: float, z: float) -> Dictionary: return COURSE.query(h, x, z, true)
	var ball := BALL.new()
	ball.pos = Vector3(spot.x, COURSE.height(h, spot.x, spot.y), spot.y)
	ball.vel = Vector3.RIGHT * 2.0
	ball.state = "rolando"
	ball.step(BALL.DT, Vector3.ZERO, ground, COURSE.pin(h))
	assert_str(ball.state).is_equal("rolando")
	assert_float(ball.pos.y).is_equal_approx(COURSE.visible_height(h, ball.pos.x, ball.pos.z), 0.001)

func test_aim_shows_nominal_range_at_locked_power() -> void:
	var game := _game()
	var golfer = game.golfers[0]
	game.current = 0
	game.aim = game.start_aim(game.hole_data, golfer.ball.pos)
	game.state = "mira"
	game._update_landing_marker()
	var full: Vector3 = game._landing_point
	game._set_power(0.5)
	var half: Vector3 = game._landing_point
	assert_float(full.distance_to(golfer.ball.pos)).is_greater(half.distance_to(golfer.ball.pos))
	assert_float(half.y).is_equal_approx(golfer.ball.pos.y + game.BALL_SHOWN + 0.05, 0.001)
	game.wind = Vector3(3.0, 0.0, 5.0)
	game.spin = Vector2(0.35, -0.5)
	game.ground = func(x: float, _z: float) -> Dictionary:
		return {"h": x + 100.0, "n": Vector3(1, 1, 0).normalized(), "lie": "rough"}
	game.ground_still = game.ground
	game._update_landing_marker()
	assert_vector(game._landing_point).is_equal(half)

func test_swing_and_putt_wind_back_away_from_target_and_finish_forward() -> void:
	var game := _game()
	var golfer = game.golfers[0]
	game.current = 0
	game.state = "mira"
	game.aim = Vector3(0.0, 0.0, -1.0)
	game._place_golfers()
	game._animate(0.0)
	var target_dir: Vector3 = game.aim.normalized()
	var head_mesh := golfer.club_mesh.get_child(1) as MeshInstance3D
	var skeleton: Skeleton3D = golfer.motion.experimental_skeleton
	var chest_idx := skeleton.find_bone("Chest")

	# Full swing: backswing winds up away from the target (-X), finish extends toward the target (+X).
	golfer.anim = "golfe_swing"
	golfer.anim_t = 0.38 * 1.15
	game._animate(0.0)
	var gpos: Vector3 = golfer.node.global_position
	var club_node := golfer.club_mesh as Node3D
	var back_grip := (club_node.global_position - gpos).dot(target_dir)
	var back_head := (head_mesh.global_position - gpos).dot(target_dir)
	var back_chest := (skeleton.global_transform * skeleton.get_bone_global_pose(chest_idx)).basis.z.normalized().dot(target_dir)
	assert_float(back_grip).is_less(-0.20)
	assert_float(back_head).is_less(-0.60)
	assert_float(back_chest).is_less(-0.40)

	golfer.anim_t = 0.84 * 1.15
	game._animate(0.0)
	var finish_grip := (club_node.global_position - gpos).dot(target_dir)
	var finish_head := (head_mesh.global_position - gpos).dot(target_dir)
	var finish_chest := (skeleton.global_transform * skeleton.get_bone_global_pose(chest_idx)).basis.z.normalized().dot(target_dir)
	assert_float(finish_grip).is_greater(0.20)
	assert_float(finish_head).is_greater(0.60)
	assert_float(finish_chest).is_greater(0.40)

	# Putt: pendulum backswing pulls behind impact and follow-through extends forward toward the target.
	golfer.anim = "golfe_putt"
	golfer.anim_t = 0.35 * 0.9
	game._animate(0.0)
	var putt_back := (head_mesh.global_position - gpos).dot(target_dir)
	golfer.anim_t = 0.50 * 0.9
	game._animate(0.0)
	var putt_impact := (head_mesh.global_position - gpos).dot(target_dir)
	golfer.anim_t = 0.72 * 0.9
	game._animate(0.0)
	var putt_through := (head_mesh.global_position - gpos).dot(target_dir)
	assert_float(putt_back).is_less(putt_impact - 0.15)
	assert_float(putt_through).is_greater(putt_impact + 0.15)
