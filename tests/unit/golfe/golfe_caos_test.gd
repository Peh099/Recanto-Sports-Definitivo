extends GdUnitTestSuite
## Golfe Caos (design/gdd/golfe-caos.md, game/golf/caos_golfe.gd and its
## use in golfe.gd / bola_golfe.gd): the cards, what they do to the ball,
## balls knocking balls, the Terremoto, its energy and the bomb.

const CHAOS := preload("res://game/golf/caos_golfe.gd")
const BALL := preload("res://game/golf/bola_golfe.gd")
const RULES := preload("res://game/golf/regras_golfe.gd")
const COURSE := preload("res://game/golf/campo_golfe.gd")
const GAME_SCENE := "res://game/golf/golfe.tscn"
const STATE := preload("res://game/golf/estado_lan_golfe.gd")
## A hole with and without bunkers (only "bunkers" matters to the draw).
const WITH_BUNKER := {"bunkers": [[Vector2(0, -100), 5.0]]}
const NO_BUNKER := {"bunkers": []}
const DRIVER := 0
const PUTTER_SPEED := 4.0
## A gentle putt on ice (m/s).
const ICE_PUTT := 2.0
## A putt that stops about 1.5 m short of a cup 6 m off on a flat green
## (green friction 0.55 m/s²: d = v² / 1.1).
const SHORT_PUTT := 2.2

func after_test() -> void:
	COURSE.use(0)
	COURSE.roof = false
	COURSE.race_mode = false
	if Engine.get_main_loop().root.has_node("GameConfig"):
		GameConfig.set_meta("golfe_settings", {})

## The flat-ground shot of [param club] at full power with [param mods].
func _drive(club: int, mods: Dictionary) -> RefCounted:
	var launch := RULES.shot(club, {"power": 1.0, "error": 0.0}, Vector3.FORWARD, "fairway", Vector2.ZERO,
		{"forca": 1.0, "tecnica": 1.0, "alcance": 1.0, "velocidade": 1.0, "folego": 1.0})
	return BALL.simulate(Vector3.ZERO, launch.velocity, launch.back, launch.side, launch.keep,
		Vector3.ZERO, BALL.flat, Vector3(0, -1000, 0), mods)

## A putt on flat green: how far it rolls under [param mods].
func _putt(mods: Dictionary) -> float:
	var green := func(_x: float, _z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "green"}
	var ball := BALL.simulate(Vector3.ZERO, Vector3.FORWARD * PUTTER_SPEED, 0.0, 0.0, 1.0,
		Vector3.ZERO, green, Vector3(0, -1000, 0), mods)
	return Vector2(ball.pos.x, ball.pos.z).length()

# ------------------------------------------------------------------ cards ---
func test_the_card_never_repeats_the_previous_one() -> void:
	# Arrange
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var previous := "lua"
	# Act / Assert
	for i in 200:
		var card := CHAOS.draw(rng, previous, WITH_BUNKER)
		assert_str(card).is_not_equal(previous)
		previous = card

func test_high_tide_is_only_drawn_on_a_hole_with_bunkers() -> void:
	# Arrange
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var seen_on_bunker := false
	# Act
	for i in 300:
		assert_str(CHAOS.draw(rng, "", NO_BUNKER)).is_not_equal("mare")
		seen_on_bunker = seen_on_bunker or CHAOS.draw(rng, "", WITH_BUNKER) == "mare"
	# Assert
	assert_bool(seen_on_bunker).is_true()

func test_high_tide_turns_a_bunker_into_water_only() -> void:
	assert_str(CHAOS.lie_for("mare", "bunker")).is_equal("agua")
	assert_str(CHAOS.lie_for("mare", "lama")).is_equal("lama")
	assert_str(CHAOS.lie_for("lua", "bunker")).is_equal("bunker")

func test_the_moon_card_makes_the_driver_fly_farther() -> void:
	# Act
	var plain := _drive(DRIVER, {})
	var moon := _drive(DRIVER, CHAOS.ball_mods("lua"))
	# Assert
	assert_float(Vector2(moon.landed_at.x, moon.landed_at.z).length()).is_greater(Vector2(plain.landed_at.x, plain.landed_at.z).length() * 1.2)

func test_the_ice_card_makes_the_same_putt_roll_farther() -> void:
	assert_float(_putt(CHAOS.ball_mods("gelo"))).is_greater(_putt({}) * 2.0)

func test_on_ice_a_putt_on_a_sloped_green_still_comes_to_rest() -> void:
	# Arrange: a green tilted 3 % down along +x (a typical break).
	var tilt := Vector3(-0.03, 1.0, 0.0).normalized()
	var slope := func(x: float, _z: float) -> Dictionary: return {"h": -0.03 * x, "n": tilt, "lie": "green"}
	# Act
	var ball := BALL.simulate(Vector3.ZERO, Vector3.FORWARD * ICE_PUTT, 0.0, 0.0, 1.0,
		Vector3.ZERO, slope, Vector3(0, -1000, 0), CHAOS.ball_mods("gelo"))
	# Assert: it stopped by itself, before the time limit (that would stop
	# a ball still running).
	assert_float(ball.time).is_less(BALL.MAX_TIME * 0.9)

func test_the_bouncy_card_bounces_more() -> void:
	assert_int(_drive(4, CHAOS.ball_mods("pulapula")).bounces).is_greater(_drive(4, {}).bounces)

func test_the_hurricane_quadruples_the_wind_and_others_leave_it() -> void:
	assert_float(CHAOS.wind_scale("furacao")).is_equal(4.0)
	assert_float(CHAOS.wind_scale("gelo")).is_equal(1.0)

# ------------------------------------------------------------- collisions ---
func test_a_ball_rolling_into_a_resting_one_passes_its_speed_on() -> void:
	# Act: rolling at 5 m/s straight at a ball 0.3 m ahead.
	var hit := CHAOS.collide(Vector3.ZERO, Vector3(0, 0, -5), Vector3(0, 0, -0.3))
	# Assert
	assert_bool(hit.is_empty()).is_false()
	assert_float((hit.rest as Vector3).z).is_equal_approx(-5.25, 0.001)
	assert_float((hit.moving as Vector3).length()).is_less(0.01)

func test_a_ball_flying_over_or_passing_wide_does_not_touch() -> void:
	assert_bool(CHAOS.collide(Vector3(0, 2.0, 0), Vector3(0, 0, -5), Vector3(0, 0, -0.2)).is_empty()).is_true()
	assert_bool(CHAOS.collide(Vector3.ZERO, Vector3(0, 0, -5), Vector3(1.0, 0, 0)).is_empty()).is_true()
	assert_bool(CHAOS.collide(Vector3.ZERO, Vector3(0, 0, 5), Vector3(0, 0, -0.2)).is_empty()).is_true()

# ------------------------------------------------------------------ quake ---
func test_the_quake_throws_near_balls_harder_and_misses_far_ones() -> void:
	# Act
	var near := CHAOS.quake_velocity(Vector3.ZERO, Vector3(2, 0, 0))
	var edge := CHAOS.quake_velocity(Vector3.ZERO, Vector3(12, 0, 0))
	var far := CHAOS.quake_velocity(Vector3.ZERO, Vector3(CHAOS.quake_radius() + 1.0, 0, 0))
	# Assert
	assert_float(near.x).is_greater(edge.x)
	assert_float(edge.x).is_greater(0.0)
	assert_float(near.y).is_greater(0.0)
	assert_bool(far.is_finite()).is_false()

func test_a_sticky_ball_stops_dead_where_it_lands() -> void:
	# Arrange
	var launch := RULES.shot(4, {"power": 1.0, "error": 0.0}, Vector3.FORWARD, "fairway", Vector2.ZERO,
		{"forca": 1.0, "tecnica": 1.0, "alcance": 1.0, "velocidade": 1.0, "folego": 1.0})
	var ball := BALL.new()
	ball.sticky = true
	ball.launch(Vector3.ZERO, launch.velocity, launch.back, launch.side, launch.keep)
	# Act
	while ball.moving():
		ball.step(BALL.DT, Vector3.ZERO, BALL.flat, Vector3(0, -1000, 0))
	# Assert
	assert_bool(ball.stuck).is_true()
	assert_float(ball.pos.distance_to(ball.landed_at)).is_less(0.01)

# ----------------------------------------------------------------- energy ---
func test_energy_comes_faster_from_behind_up_to_the_cap() -> void:
	var base := CHAOS.energy_base("bom_lugar")
	assert_float(CHAOS.energy_gain(base, 0)).is_equal_approx(base, 0.0001)
	assert_float(CHAOS.energy_gain(base, 2)).is_equal_approx(base * 1.3, 0.0001)
	assert_float(CHAOS.energy_gain(base, 20)).is_equal_approx(base * 1.75, 0.0001)

# ---------------------------------------------------- the game, with balls ---
## A chaos round on the Morro, built in the tree (no presentation headless).
func _game() -> Node:
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": true})
	var game: Node = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	return game

## A dry, flat-ish fairway spot of the first hole, [param ahead] m on.
func _spot(game: Node, ahead: float) -> Vector3:
	var tee := COURSE.tee(game.hole_data)
	var p := Vector3(tee.x, 0, tee.z - ahead)
	p.y = float(game.ground.call(p.x, p.z).h)
	return p

func test_a_rival_ball_knocked_into_water_stays_there_and_going_back_costs_its_owner_a_stroke() -> void:
	# Arrange: Luis's ball at rest; the shooter's ball rolls into it.
	var game := _game()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	game.current = 0
	var rest := _spot(game, 60.0)
	luis.ball.pos = rest
	luis.ball.state = "parada"
	luis.strokes = 1
	you.ball.launch(rest + Vector3(0, 0.02, 0.25), Vector3(0, 0, -6), 0.0, 0.0, 1.0)
	# Act: the knock, then the knocked ball ends in the water.
	game._knock_balls()
	luis.ball.state = "agua"
	game._knocked_stopped(luis)
	# Assert: in the water, no stroke yet; going back costs one and returns
	# to where it was knocked from.
	assert_int(luis.strokes).is_equal(1)
	assert_str(String(luis.ball.lie)).is_equal("agua")
	game._drop(luis)
	assert_int(luis.strokes).is_equal(2)
	assert_vector(luis.ball.pos).is_equal_approx(rest, Vector3.ONE * 0.05)

func test_the_quake_moves_balls_in_reach_and_leaves_far_ones() -> void:
	# Arrange: the shooter's ball stuck at 60 m; Luis 5 m away. A third
	# golfer is not in this round, so a far ball is Luis again later.
	var game := _game()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	game.current = 0
	you.ball.pos = _spot(game, 60.0)
	luis.ball.pos = you.ball.pos + Vector3(5, 0, 0)
	luis.ball.state = "parada"
	# Act
	game._quake(you)
	# Assert
	assert_bool(luis.ball.moving()).is_true()
	assert_float(luis.ball.vel.x).is_greater(0.0)
	# Far away: untouched.
	var far = game.golfers[1]
	far.ball.state = "parada"
	far.ball.vel = Vector3.ZERO
	far.ball.pos = you.ball.pos + Vector3(CHAOS.quake_radius() + 3.0, 0, 0)
	game._knocked.clear()
	game._quake(you)
	assert_bool(far.ball.moving()).is_false()

func test_the_bomb_sends_the_ball_back_where_it_was_hit_with_a_stroke() -> void:
	# Arrange: the bomb card, the fuse spent, the ball short of the cup.
	var game := _game()
	var you = game.golfers[0]
	game.chaos_card = "bomba"
	game.current = 0
	you.fuse = CHAOS.fuse(int(game.hole_data.par))
	you.strokes = you.fuse
	you.safe = _spot(game, 40.0)
	you.ball.pos = _spot(game, 80.0)
	you.ball.state = "parada"
	you.ball.lie = "rough"
	game._last_perfect = false
	# Act
	game._chaos_after_shot(you)
	# Assert
	assert_vector(you.ball.pos).is_equal_approx(you.safe, Vector3.ONE * 0.01)
	assert_int(you.strokes).is_equal(CHAOS.fuse(int(game.hole_data.par)) + 1)
	assert_int(you.fuse).is_equal(0)

func test_the_bomb_goes_off_only_once_a_hole() -> void:
	# Arrange: already blown up once on this hole, fuse spent again.
	var game := _game()
	var you = game.golfers[0]
	game.chaos_card = "bomba"
	game.current = 0
	you.bombed = true
	you.fuse = CHAOS.fuse(int(game.hole_data.par))
	you.strokes = 6
	var spot := _spot(game, 80.0)
	you.ball.pos = spot
	you.ball.state = "parada"
	you.ball.lie = "rough"
	game._last_perfect = false
	# Act
	game._chaos_after_shot(you)
	# Assert: nothing happens the second time.
	assert_vector(you.ball.pos).is_equal_approx(spot, Vector3.ONE * 0.01)
	assert_int(you.strokes).is_equal(6)

func test_using_the_quake_spends_all_the_energy() -> void:
	# Arrange: full energy, armed.
	var game := _game()
	var you = game.golfers[0]
	game.current = 0
	you.energy = 1.0
	you.armed = true
	game._pending_launch = {"velocity": Vector3(0, 8, -20), "back": 0.0, "side": 0.0, "keep": 0.75, "wind": Vector3.ZERO}
	# Act
	game._launch()
	# Assert
	assert_float(you.energy).is_equal(0.0)
	assert_bool(you.ball.sticky).is_true()
	assert_bool(you.armed).is_false()


# ------------------------------------------------------------- phase 2 ---
## A flat green Callable with, optionally, something solid at [param at]
## (radius 1 m) moving at [param moving].
static func _green_with(at: Vector2, moving := Vector2.ZERO) -> Callable:
	return func(x: float, z: float) -> Dictionary:
		var answer := {"h": 0.0, "n": Vector3.UP, "lie": "green"}
		if Vector2(x, z).distance_to(at) < 1.0:
			answer["solid"] = {"c": at, "r": 1.0, "top": 2.0}
			if moving != Vector2.ZERO:
				answer.solid["v"] = moving
		return answer

func test_item_boxes_stand_the_same_on_dry_play_away_from_tee_and_cup() -> void:
	var margin := float(CHAOS.tuning().caixas.margem)
	for c in COURSE.course_count():
		COURSE.use(c)
		for i in COURSE.count():
			# Arrange
			var h := COURSE.hole(i)
			var tee: Vector2 = h.path[0]
			var pin: Vector2 = h.path[h.path.size() - 1]
			# Act
			var spots := CHAOS.boxes(h)
			# Assert
			assert_array(spots).is_equal(CHAOS.boxes(h))
			for spot in spots:
				assert_bool(COURSE.lie(h, spot.x, spot.y) in ["fairway", "rough"]).is_true()
				assert_float((spot as Vector2).distance_to(tee)).is_greater(margin)
				assert_float((spot as Vector2).distance_to(pin)).is_greater(margin)

func test_a_ball_at_rest_by_a_box_gives_its_owner_an_item_once() -> void:
	# Arrange
	var game := _game()
	var you = game.golfers[0]
	game.current = 0
	assert_bool(game._boxes.is_empty()).is_false()
	var box: Dictionary = game._boxes[0]
	you.ball.pos = Vector3(box.p.x + 1.0, 0, box.p.y)
	you.ball.state = "parada"
	# Act
	game._take_boxes()
	# Assert
	assert_bool(you.item in CHAOS.ITEMS).is_true()
	assert_bool(box.taken).is_true()

func test_with_an_item_kept_the_box_stays() -> void:
	# Arrange
	var game := _game()
	var you = game.golfers[0]
	game.current = 0
	you.item = "ima"
	var box: Dictionary = game._boxes[0]
	you.ball.pos = Vector3(box.p.x, 0, box.p.y)
	you.ball.state = "parada"
	# Act
	game._take_boxes()
	# Assert
	assert_str(you.item).is_equal("ima")
	assert_bool(box.taken).is_false()

func test_the_rocket_makes_the_driver_fly_farther() -> void:
	var plain := _drive(DRIVER, {})
	var rocket := _drive(DRIVER, CHAOS.item_mods("foguete"))
	assert_float(Vector2(rocket.landed_at.x, rocket.landed_at.z).length()).is_greater(Vector2(plain.landed_at.x, plain.landed_at.z).length() * 1.2)

func test_the_magnet_sinks_a_putt_that_would_stop_short() -> void:
	# Arrange: a putt that stops about 1.5 m short of a cup 6 m away.
	var green := func(_x: float, _z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "green"}
	var cup := Vector3(0, 0, -6.0)
	var speed := SHORT_PUTT
	# Act
	var plain := BALL.simulate(Vector3.ZERO, Vector3.FORWARD * speed, 0.0, 0.0, 1.0, Vector3.ZERO, green, cup, {})
	var magnet := BALL.simulate(Vector3.ZERO, Vector3.FORWARD * speed, 0.0, 0.0, 1.0, Vector3.ZERO, green, cup, CHAOS.item_mods("ima"))
	# Assert
	assert_str(String(plain.state)).is_equal("parada")
	assert_float(plain.pos.distance_to(cup)).is_greater(1.0)
	assert_str(String(magnet.state)).is_equal("buraco")

func test_the_ghost_rolls_through_a_tree_that_turns_a_ball_back() -> void:
	# Arrange: a tree 3 m ahead on a flat green.
	var tree := _green_with(Vector2(0, -3))
	var far := Vector3(0, -1000, 0)
	# Act
	var plain := BALL.simulate(Vector3.ZERO, Vector3.FORWARD * PUTTER_SPEED, 0.0, 0.0, 1.0, Vector3.ZERO, tree, far, {})
	var ghost := BALL.simulate(Vector3.ZERO, Vector3.FORWARD * PUTTER_SPEED, 0.0, 0.0, 1.0, Vector3.ZERO, tree, far, CHAOS.item_mods("fantasma"))
	# Assert
	assert_float(plain.pos.z).is_greater(-3.0)
	assert_float(ghost.pos.z).is_less(-4.0)

func test_in_chaos_a_car_throws_the_ball_faster_and_higher() -> void:
	# Arrange: a car 3 m ahead driving across at 9 m/s.
	var road := _green_with(Vector2(0, -3), Vector2(9, 0))
	var plain := BALL.new()
	var chaos := BALL.new()
	chaos.mods = CHAOS.traffic_mods()
	for ball in [plain, chaos]:
		ball.launch(Vector3.ZERO, Vector3.FORWARD * PUTTER_SPEED, 0.0, 0.0, 1.0)
		# Act: roll until the car is hit.
		while ball.hits == 0 and ball.moving():
			ball.step(BALL.DT, Vector3.ZERO, road, Vector3(0, -1000, 0))
	# Assert
	assert_float(Vector2(chaos.vel.x, chaos.vel.z).length()).is_greater(Vector2(plain.vel.x, plain.vel.z).length() * 1.5)
	assert_float(chaos.vel.y).is_greater(5.0)
	assert_int(chaos.run_over).is_equal(1)
	assert_int(plain.run_over).is_equal(0)

## The first hole (Morro, "Mirante") has a capybara: mover 0.
func test_a_capybara_carries_a_ball_off_without_a_penalty() -> void:
	# Arrange: your ball at rest right by the capybara.
	var game := _game()
	var you = game.golfers[0]
	var now := COURSE.mover_at(game.hole_data, 0, COURSE.clock)
	var start := Vector3(now.p.x + 1.0, 0, now.p.y)
	start.y = float(game.ground.call(start.x, start.z).h)
	you.ball.pos = start
	you.ball.state = "parada"
	var strokes: int = you.strokes
	game._capybaras()
	assert_int(game._rides.size()).is_equal(1)
	# Act: the ride ends.
	COURSE.clock += CHAOS.ride_time() + 0.1
	game._ride()
	# Assert
	assert_bool(game._rides.is_empty()).is_true()
	assert_str(String(you.ball.state)).is_equal("parada")
	assert_float(Vector2(you.ball.pos.x, you.ball.pos.z).distance_to(Vector2(start.x, start.z))).is_greater(2.0)
	assert_int(you.strokes).is_equal(strokes)

func test_a_capybara_dropping_into_water_gives_the_ball_back() -> void:
	# Arrange: a ride, and water everywhere when it ends.
	var game := _game()
	var you = game.golfers[0]
	var now := COURSE.mover_at(game.hole_data, 0, COURSE.clock)
	var start := Vector3(now.p.x + 1.0, 0, now.p.y)
	you.ball.pos = start
	you.ball.state = "parada"
	game._capybaras()
	game.ground = func(_x: float, _z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "agua"}
	# Act
	COURSE.clock += CHAOS.ride_time() + 0.1
	game._ride()
	# Assert
	assert_vector(you.ball.pos).is_equal_approx(start, Vector3.ONE * 0.01)

func test_on_lan_the_guest_gets_the_card_boxes_and_items_of_the_host() -> void:
	# Arrange: a host round with its card, an item and a box taken.
	var host := _game()
	host.chaos_card = "lua"
	host.golfers[1].item = "ima"
	host.golfers[0].energy = 0.6
	host._boxes[0].taken = true
	var guest := _game()
	guest.chaos_card = "gelo"
	# Act
	STATE.apply(guest, STATE.pack(host))
	# Assert
	assert_str(guest.chaos_card).is_equal("lua")
	assert_str(guest.golfers[1].item).is_equal("ima")
	assert_float(guest.golfers[0].energy).is_equal_approx(0.6, 0.001)
	assert_array(guest.boxes_taken()).is_equal(host.boxes_taken())


# ------------------------------------------------------------- phase 3 ---
## The city course (Centro) with the rooftop on: its hole and building.
const CENTRO := 2

func _roof_hole() -> Dictionary:
	COURSE.use(CENTRO)
	COURSE.roof = true
	return COURSE.hole(0)

## A ball dropped straight down from [param above] m over (x, z) of [param h].
func _drop(h: Dictionary, at: Vector2, above: float, sideways := Vector3.ZERO, cups := []) -> RefCounted:
	var ground := func(x: float, z: float) -> Dictionary: return COURSE.query(h, x, z, true)
	var ball := BALL.new()
	ball.mods = {"cups": cups} if not cups.is_empty() else {}
	var start := Vector3(at.x, COURSE.roof_cup(h).y + above, at.y)
	ball.launch(start, Vector3(0, -1.0, 0) + sideways, 0.0, 0.0, 1.0)
	ball.state = "voo"
	while ball.moving():
		ball.step(BALL.DT, Vector3.ZERO, ground, Vector3(0, -1000, 0))
	return ball

func test_the_rooftop_building_is_always_the_same_and_mid_height() -> void:
	# Arrange
	var h := _roof_hole()
	# Act
	var block := COURSE.roof_block(h)
	# Assert
	assert_bool(block.is_empty()).is_false()
	assert_bool(is_same(block, COURSE.roof_block(h))).is_true()
	assert_float(float(block.tall)).is_between(COURSE.ROOF_TALL.x, COURSE.ROOF_TALL.y)

func test_a_ball_dropping_on_the_roof_stays_on_it() -> void:
	# Arrange
	var h := _roof_hole()
	var block := COURSE.roof_block(h)
	var off := Vector2(3.0, 2.0)   # beside the cup, not in it
	# Act
	var ball := _drop(h, (block.c as Vector2) + off, 6.0)
	# Assert
	assert_str(String(ball.lie)).is_equal("telhado")
	assert_float(ball.pos.y).is_equal_approx(COURSE.roof_cup(h).y, 0.3)

func test_a_ball_rolling_off_the_roof_edge_falls_to_the_street() -> void:
	# Arrange: on the roof, rolling fast toward its front edge.
	var h := _roof_hole()
	var block := COURSE.roof_block(h)
	var front: Vector2 = block.front
	# Act
	var ball := _drop(h, block.c, 0.5, Vector3(front.x, 0, front.y) * 14.0)
	# Assert
	assert_float(ball.pos.y).is_less(COURSE.roof_cup(h).y - 5.0)

func test_a_ball_flying_low_into_the_building_bounces_off_its_wall() -> void:
	# Arrange: 3 m over the street, heading at the building from its front.
	var h := _roof_hole()
	var block := COURSE.roof_block(h)
	var front: Vector2 = block.front
	var c: Vector2 = block.c
	var start2 := c + front * (float(block.d) * 0.5 + 8.0)
	var ground := func(x: float, z: float) -> Dictionary: return COURSE.query(h, x, z, true)
	var ball := BALL.new()
	ball.launch(Vector3(start2.x, COURSE.height(h, start2.x, start2.y) + 3.0, start2.y), Vector3(-front.x, 0.5, -front.y) * 14.0, 0.0, 0.0, 1.0)
	# Act
	while ball.moving():
		ball.step(BALL.DT, Vector3.ZERO, ground, Vector3(0, -1000, 0))
	# Assert: it ended outside the building, in front of it.
	assert_float((Vector2(ball.pos.x, ball.pos.z) - c).dot(front)).is_greater(float(block.d) * 0.5)

func test_the_rooftop_cup_counts_as_holed() -> void:
	# Arrange
	var h := _roof_hole()
	var cup := COURSE.roof_cup(h)
	# Act
	var ball := _drop(h, Vector2(cup.x, cup.z), 2.0, Vector3.ZERO, [cup])
	# Assert
	assert_str(String(ball.state)).is_equal("buraco")
	assert_vector(ball.pos).is_equal_approx(cup, Vector3.ONE * 0.01)

func test_chaos_courses_have_aerial_rings_dense_hazards_and_longer_holes() -> void:
	COURSE.roof = true
	for c in COURSE.course_count():
		COURSE.use(c)
		for i in COURSE.count():
			var h := COURSE.hole(i)
			assert_float(COURSE.length(h)).override_failure_message("%s %d" % [COURSE.course_name(c), i + 1]).is_greater(240.0)
			assert_int((h.get("rings", []) as Array).size()).override_failure_message("%s %d rings" % [COURSE.course_name(c), i + 1]).is_greater_equal(2)
			assert_int((h.get("movers", []) as Array).size()).override_failure_message("%s %d movers" % [COURSE.course_name(c), i + 1]).is_greater_equal(3)

func test_boost_strips_stay_above_ground_everywhere() -> void:
	COURSE.roof = true
	COURSE.use(0)
	var h := COURSE.hole(1) # Ladeira: hilly fairway with boost strips
	assert_bool((h.get("pads", []) as Array).is_empty()).is_false()
	var holder := Node3D.new()
	add_child(holder)
	COURSE._pads(holder, h)
	var checked := 0
	for child in holder.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var verts := mi.mesh.get_faces()
		for v in verts:
			var ground_y := maxf(COURSE.height(h, v.x, v.z), COURSE.visible_height(h, v.x, v.z))
			assert_float(v.y).is_greater_equal(ground_y + 0.04)
			checked += 1
	assert_int(checked).is_greater(100)
	holder.queue_free()

func test_capybara_grabs_resting_off_turn_ball_from_farther_away() -> void:
	var game := _game()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	# Luis is currently taking his turn, while your ball sits resting 11 m from the capybara.
	game.current = 1
	game.state = "bot"
	var now := COURSE.mover_at(game.hole_data, 0, COURSE.clock)
	var spot := Vector3(now.p.x + 11.0, 0.0, now.p.y)
	spot.y = float(game.ground.call(spot.x, spot.z).h)
	you.ball.pos = spot
	you.ball.state = "parada"
	luis.ball.pos = COURSE.tee(game.hole_data)
	game._chaos_tick(0.016)
	assert_bool(game._rides.any(func(r: Dictionary) -> bool: return r.g == you)).is_true()

func test_shield_blocks_capybara_theft_and_rival_attacks() -> void:
	var game := _game()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	# Shield repels capybara theft.
	var now := COURSE.mover_at(game.hole_data, 0, COURSE.clock)
	you.ball.pos = Vector3(now.p.x + 2.0, 0.0, now.p.y)
	you.ball.state = "parada"
	you.item = "escudo"
	game._use_instant_item(you)
	assert_bool(you.shield).is_true()
	game._capybaras()
	assert_bool(game._rides.is_empty()).is_true()
	assert_bool(you.shield).is_false()
	# Shield also blocks a rival cannon attack.
	you.shield = true
	luis.item = "canhao"
	game._use_instant_item(luis)
	assert_bool(you.ball.moving()).is_false()
	assert_bool(you.shield).is_false()

func test_offensive_chaos_items_launch_rival_balls() -> void:
	var game := _game()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	var spot := _spot(game, 70.0)
	luis.ball.pos = spot
	luis.ball.state = "parada"
	you.ball.pos = _spot(game, 30.0)
	# Cannon launches rival ball.
	you.item = "canhao"
	game._use_instant_item(you)
	assert_bool(luis.ball.moving()).is_true()
	# Lightning launches rival ball.
	luis.ball.pos = spot
	luis.ball.vel = Vector3.ZERO
	luis.ball.state = "parada"
	you.item = "raio"
	game._use_instant_item(you)
	assert_bool(luis.ball.moving()).is_true()
	# War barrage schedules shells and launches rival ball upon detonation.
	luis.ball.pos = spot
	luis.ball.vel = Vector3.ZERO
	luis.ball.state = "parada"
	you.item = "guerra"
	game._use_instant_item(you)
	assert_bool(game._barrage.is_empty()).is_false()
	# The shells show their warning first: nothing is hit yet.
	game._tick_barrage(0.5)
	assert_bool(luis.ball.moving()).is_false()
	game._tick_barrage(1.5)
	assert_bool(luis.ball.moving()).is_true()

func test_chaos_courses_have_more_animals_boxes_and_boost_pads() -> void:
	COURSE.roof = true
	COURSE.race_mode = false
	COURSE.use(0)
	var h := COURSE.hole(1) # Ladeira
	# Caos Normal has plenty of power boxes spread across the map.
	assert_int(CHAOS.boxes(h, false).size()).is_greater_equal(10)
	assert_int((h.get("props", []) as Array).size()).is_greater_equal(7)
	assert_int((h.get("pads", []) as Array).size()).is_greater_equal(2)
	var animals := 0
	for m in h.get("movers", []):
		if String(m[2]) in ["capivara", "caramelo", "tatu"]:
			animals += 1
	assert_int(animals).is_greater_equal(3)

func test_centro_course_has_six_distinct_city_holes_with_rooftops() -> void:
	COURSE.roof = true
	COURSE.use(CENTRO)
	assert_int(COURSE.count()).is_equal(6)
	var seen := {}
	for i in COURSE.count():
		var h := COURSE.hole(i)
		assert_bool(bool(h.get("city", false))).is_true()
		assert_bool(seen.has(String(h.name))).is_false()
		seen[String(h.name)] = true
		assert_bool(COURSE.roof_block(h).is_empty()).override_failure_message(String(h.name)).is_false()

func test_volcano_and_abyss_courses_exist_with_lava_pits_and_a_few_boxes() -> void:
	assert_int(COURSE.course_count()).is_equal(5)
	COURSE.roof = true
	# Course 3: Vulcão do Recanto — lava pools + deadly abyss pits + abundant item boxes.
	COURSE.use(3)
	assert_str(COURSE.theme()).is_equal("vulcao")
	assert_int(COURSE.count()).is_equal(6)
	var v0 := COURSE.hole(0)
	var lava_c: Vector2 = v0.lava[0][0]
	var pit_c: Vector2 = v0.pits[0][0]
	assert_str(COURSE.lie(v0, lava_c.x, lava_c.y)).is_equal("lava")
	assert_str(COURSE.lie(v0, pit_c.x, pit_c.y)).is_equal("abismo")
	assert_int(CHAOS.boxes(v0, false).size()).is_greater_equal(8)
	# Course 4: Ilha do Abismo — deep chasm pits + ocean surrounds.
	COURSE.use(4)
	assert_str(COURSE.theme()).is_equal("abismo")
	assert_int(COURSE.count()).is_equal(6)
	var a0 := COURSE.hole(0)
	var apit: Vector2 = a0.pits[0][0]
	assert_str(COURSE.lie(a0, apit.x, apit.y)).is_equal("abismo")
	assert_int(CHAOS.boxes(a0, false).size()).is_greater_equal(8)

func test_roaming_capybara_actively_chases_and_steals_resting_off_turn_ball() -> void:
	# Golfe Caos, while the player is stopped off-turn.
	var game := _game()
	var you = game.golfers[0]
	assert_bool(game._animal_roam.is_empty()).is_false()
	var cap: Dictionary = game._animal_roam[0]
	var start_pos: Vector2 = cap.pos
	# Place the player's resting ball 12 m away from the capybara during the rival's turn.
	var ball_xy := start_pos + Vector2(12.0, 0.0)
	var by := float(game.ground.call(ball_xy.x, ball_xy.y).h)
	you.ball.pos = Vector3(ball_xy.x, by, ball_xy.y)
	you.ball.vel = Vector3.ZERO
	you.ball.state = "parada"
	game.current = 1
	game.state = "bot"
	# Tick animals for ~3.5 seconds: the capybara walks over, grabs the ball, and carries it away.
	for _i in 35:
		COURSE.clock += 0.1
		game._tick_animals(0.1)
		game._ride()
	assert_bool(game._rides.any(func(r: Dictionary) -> bool: return r.g == you)).is_true()
	assert_float(Vector2(you.ball.pos.x, you.ball.pos.z).distance_to(ball_xy)).is_greater(2.5)

func test_running_golfer_picks_up_item_box_on_foot() -> void:
	# Walking/roaming the map to grab boxes on foot is exclusive to Caos Corrida.
	var normal_chaos := _game()
	normal_chaos.set_roaming(true)
	assert_bool(normal_chaos._roaming).is_false()
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": true, "race": true})
	var game = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	var you = game.golfers[0]
	assert_bool(game._boxes.is_empty()).is_false()
	var box: Dictionary = game._boxes[0]
	game.set_roaming(true)
	assert_bool(game._roaming).is_true()
	# Keep the ball far away at the tee, move only the running golfer beside the box.
	you.free_pos = Vector3(box.p.x, float(box.y), box.p.y)
	you.node.position = you.free_pos
	you.item = ""
	game._tick_boxes(0.016)
	assert_bool(box.taken).is_true()
	assert_bool(you.item in CHAOS.ITEMS).is_true()

func test_attack_launches_rival_character_and_lethal_terrain_kills_with_penalty() -> void:
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 3, "chaos": true})
	var game = auto_free(load("res://game/golf/golfe.gd").new())
	add_child(game)
	var you = game.golfers[0]
	var luis = game.golfers[1]
	# Firing a cannon launches the rival's physical character flying into the air.
	luis.ball.pos = _spot(game, 60.0)
	luis.node.position = luis.ball.pos + Vector3(1.0, 0.0, 0.0)
	you.item = "canhao"
	game._use_instant_item(you)
	assert_bool(luis.body_air).is_true()
	assert_float(Vector2(luis.body_vel.x, luis.body_vel.z).length()).is_greater(18.0)
	# Landing in lava kills the rival with +1 stroke penalty and hides them until respawn.
	var strokes_before: int = luis.strokes
	var lava_c: Vector2 = game.hole_data.lava[0][0]
	var lava_h := COURSE.height(game.hole_data, lava_c.x, lava_c.y)
	luis.free_pos = Vector3(lava_c.x, lava_h, lava_c.y)
	luis.body_air = false
	luis.body_vel = Vector3.ZERO
	game._tick_athlete_physics(0.05)
	assert_int(luis.strokes).is_equal(strokes_before + RULES.penalty())
	assert_float(luis.dead_left).is_greater(0.0)
	assert_bool(luis.node.visible).is_false()
	# After respawn timer finishes, the golfer returns visibly on safe ground.
	game._tick_athlete_physics(2.2)
	assert_float(luis.dead_left).is_equal(0.0)
	assert_bool(luis.node.visible).is_true()

func test_manual_weapon_equip_and_aimed_projectile_launches_rival() -> void:
	# Manual weapons are exclusive to Caos Corrida.
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": true, "race": true})
	var game = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	var you = game.golfers[0]
	var luis = game.golfers[1]
	you.item = "canhao"
	game.equip_weapon(you)
	assert_str(you.weapon_equipped).is_equal("canhao")
	assert_int(you.weapon_ammo).is_equal(3)
	assert_bool(game._aiming_weapon).is_true()
	# Aim directly away from Luis: manual shot must NOT auto-hit Luis!
	var p_you := _spot(game, 30.0)
	var p_luis := p_you + Vector3(18.0, 0.0, 0.0)
	p_luis.y = COURSE.height(game.hole_data, p_luis.x, p_luis.z)
	you.free_pos = p_you
	you.node.position = p_you
	luis.ball.pos = p_luis
	luis.node.position = p_luis
	game.fire_aimed_weapon(you, Vector3(-1.0, 0.0, 0.0))
	for _i in 30:
		game._tick_projectiles(0.05)
	assert_bool(luis.body_air).is_false()
	assert_float(luis.dead_left).is_equal(0.0)
	assert_int(you.weapon_ammo).is_equal(2)
	# Now aim directly AT Luis: projectile flies and either blasts Luis airborne or eliminates him!
	var dir_to_luis: Vector3 = (((luis.node.position as Vector3) + Vector3.UP * 1.0) - ((you.node.position as Vector3) + Vector3.UP * 1.38)).normalized()
	game.fire_aimed_weapon(you, dir_to_luis)
	for _i in 20:
		game._tick_projectiles(0.03)
	assert_bool(luis.body_air or luis.dead_left > 0.0).is_true()
	assert_int(you.weapon_ammo).is_equal(1)

func test_ball_never_stops_in_unplayable_spot() -> void:
	var game := _game()
	var you = game.golfers[0]
	# Place ball directly inside a solid rock obstacle.
	var rock: Vector2 = game.hole_data.rocks[0][0]
	you.ball.pos = Vector3(rock.x, COURSE.height(game.hole_data, rock.x, rock.y), rock.y)
	you.ball.state = "parada"
	you.ball.lie = "rough"
	var moved: bool = game._ensure_playable_lie(you)
	assert_bool(moved).is_true()
	assert_bool(COURSE.query(game.hole_data, you.ball.pos.x, you.ball.pos.z, true).has("solid")).is_false()
	assert_float(COURSE.slope(game.hole_data, you.ball.pos.x, you.ball.pos.z).length()).is_less_equal(0.50)

func test_item_box_vanishes_and_relocates_to_new_random_spot() -> void:
	var game := _game()
	var you = game.golfers[0]
	var box: Dictionary = game._boxes[0]
	var old_p: Vector2 = box.p
	you.ball.pos = Vector3(old_p.x, float(box.y), old_p.y)
	you.ball.state = "parada"
	you.item = ""
	game._tick_boxes(0.016)
	assert_bool(box.taken).is_true()
	# Not right back: it stays gone for its respawn time...
	COURSE.clock += 0.35
	game._tick_boxes(0.016)
	assert_bool(box.taken).is_true()
	# ...then reappears at a different random position across the map.
	you.ball.pos = COURSE.tee(game.hole_data)
	you.item = "escudo"
	COURSE.clock += CHAOS.box_respawn(false)
	game._tick_boxes(0.016)
	assert_bool(box.taken).is_false()
	assert_float((box.p as Vector2).distance_to(old_p)).is_greater(20.0)

func test_normal_golf_has_no_boxes_items_nor_thieving_animals() -> void:
	# Arrange
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": false})
	var game = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	var you = game.golfers[0]
	you.ball.pos = _spot(game, 60.0)
	you.ball.state = "parada"
	game.current = 1
	game.state = "bot"
	# Act: a while of play off-turn, the athlete on top of where a box would be.
	for _i in 30:
		COURSE.clock += 0.1
		game._physics_process(0.1)
	# Assert
	assert_bool(game._boxes.is_empty()).is_true()
	assert_bool(game._animal_roam.is_empty()).is_true()
	assert_bool(game._rides.is_empty()).is_true()
	assert_str(you.item).is_equal("")
	assert_int((game.hole_data.get("props", []) as Array).size()).is_equal(0)

func test_player_must_walk_to_ball_before_swinging() -> void:
	# Walking to the ball is exclusive to Caos Corrida (not required in Caos Normal).
	var chaos_normal := _game()
	chaos_normal.require_walk_to_ball = true
	chaos_normal._check_walk_to_ball(chaos_normal.golfers[0])
	assert_bool(chaos_normal._must_walk_to_ball).is_false()
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": true, "race": true})
	var game = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	game.require_walk_to_ball = true
	var you = game.golfers[0]
	var luis = game.golfers[1]
	you.strokes = 1
	luis.strokes = 1
	# Place your ball far ahead of where your character is standing.
	you.free_pos = COURSE.tee(game.hole_data)
	you.node.position = you.free_pos
	you.ball.pos = _spot(game, 90.0)
	you.ball.state = "parada"
	luis.ball.pos = _spot(game, 140.0)
	game._next_turn()
	assert_int(game.current).is_equal(0)
	assert_bool(game._must_walk_to_ball).is_true()
	assert_bool(game._roaming).is_true()
	# Cannot swing while far away from the ball.
	game._press("tacada")
	assert_str(game.state).is_equal("mira")
	# Walk within reach of the ball: automatically unlocks aiming & swinging!
	you.free_pos = you.ball.pos + Vector3(1.5, 0.0, 0.0)
	you.node.position = you.free_pos
	game._tick_roam(0.016)
	assert_bool(game._must_walk_to_ball).is_false()
	assert_bool(game._roaming).is_false()
	game._press("tacada")
	assert_str(game.state).is_equal("forca")

func test_all_courses_have_steep_mountain_climbs_and_distinct_club_models() -> void:
	for c in COURSE.course_count():
		COURSE.use(c)
		var h := COURSE.hole(0)
		var hs: Array = h.heights
		var lo := INF
		var hi := -INF
		for v in hs:
			lo = minf(lo, float(v))
			hi = maxf(hi, float(v))
		assert_float(hi - lo).override_failure_message(COURSE.course_name(c)).is_greater_equal(10.0)
	var game := _game()
	var you = game.golfers[0]
	var seen_heads := {}
	for idx in RULES.clubs().size():
		you.club = idx
		game._sync_club_visual(you)
		seen_heads[you.club_visual_kind] = true
	assert_bool(seen_heads.has("HeadWood")).is_true()
	assert_bool(seen_heads.has("HeadIron")).is_true()
	assert_bool(seen_heads.has("HeadWedge")).is_true()
	assert_bool(seen_heads.has("HeadPutter")).is_true()

func test_close_putt_over_or_near_cup_funnels_in_and_drops() -> void:
	var green := func(_x: float, _z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "green"}
	var cup := Vector3(0.0, 0.0, -3.0)
	# Slightly off-center close putt (0.20 m lateral offset) funnels into the cup instead of passing straight by!
	var close_edge := BALL.simulate(Vector3(0.20, 0.0, 0.0), Vector3(0.0, 0.0, -2.5), 0.0, 0.0, 1.0, Vector3.ZERO, green, cup)
	assert_str(close_edge.state).is_equal("buraco")
	# Medium putt rolling squarely over the hole (2.3 m/s at cup) drops cleanly into the cup.
	var medium_putt := BALL.simulate(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, -2.5), 0.0, 0.0, 1.0, Vector3.ZERO, green, cup)
	assert_str(medium_putt.state).is_equal("buraco")

func test_roam_camera_mouse_look_and_club_stays_visible_with_equipped_weapon() -> void:
	GameConfig.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": true, "race": true})
	var game = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	var you = game.golfers[0]
	# Equip weapon while roaming: mouse motion turns camera yaw & pitch freely.
	you.item = "canhao"
	game.equip_weapon(you)
	var yaw0: float = game._roam_cam_yaw
	var pitch0: float = game._weapon_pitch
	game._apply_roam_mouse_look(Vector2(120.0, -40.0))
	assert_float(absf(game._roam_cam_yaw - yaw0)).is_greater(0.1)
	assert_float(absf(game._weapon_pitch - pitch0)).is_greater(0.02)
	# When returning to the ball to swing, weapon ammo is kept holstered AND the golf club is visible!
	game.set_roaming(false)
	you.anim = "golfe_postura"
	game._pose_club(you)
	game._pose_weapon(you)
	assert_int(you.weapon_ammo).is_equal(3)
	assert_bool(you.weapon_mesh.visible).is_false()
	assert_bool(you.club_mesh.visible).is_true()
