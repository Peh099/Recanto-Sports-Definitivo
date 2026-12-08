extends GdUnitTestSuite
## Golfe Corrida (design/gdd/golfe-caos.md, fase 3; game/golf/corrida_golfe.gd
## and the race in golfe.gd): points by the order into the cup, the round's
## ranking, everyone's balls in play at once and the deadline.

const RACE := preload("res://game/golf/corrida_golfe.gd")
const COURSE := preload("res://game/golf/campo_golfe.gd")
const GAME_SCENE := "res://game/golf/golfe.tscn"

func after_test() -> void:
	COURSE.use(0)
	COURSE.roof = false
	COURSE.race_mode = false
	if Engine.get_main_loop().root.has_node("GameConfig"):
		GameConfig.set_meta("golfe_settings", {})

## A race round on the Morro against [param rivals], built in the tree.
func _race(rivals := ["Luis"], chaos := false) -> Node:
	GameConfig.set_meta("golfe_settings", {"rivals": rivals, "holes": 3, "course": 0, "chaos": chaos, "race": true})
	var game: Node = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	game._race_begin()
	return game

func test_points_go_by_the_order_into_the_cup() -> void:
	assert_int(RACE.points_for(1)).is_equal(3)
	assert_int(RACE.points_for(2)).is_equal(2)
	assert_int(RACE.points_for(3)).is_equal(1)
	assert_int(RACE.points_for(4)).is_equal(0)
	assert_int(RACE.points_for(0)).is_equal(0)

func test_the_most_points_win_and_fewer_strokes_break_a_tie() -> void:
	# Arrange: B and C tie on points, C with fewer strokes.
	var points := [5, 9, 9, 2]
	var strokes := [14, 20, 18, 12]
	# Act
	var order := RACE.ranking(points, strokes)
	var place := RACE.places(points, strokes)
	# Assert
	assert_array(order).is_equal([2, 1, 0, 3])
	assert_array(place).is_equal([3, 2, 1, 4])

func test_everyone_gets_ready_at_once_when_the_race_starts() -> void:
	# Arrange / Act
	var game := _race(["Luis", "Hian"])
	# Assert
	assert_str(game.state).is_equal("corrida")
	for g in game.golfers:
		assert_str(g.race_phase).is_equal("espera")

func test_two_golfers_balls_fly_at_the_same_time() -> void:
	# Arrange: both swing their own shot, no turns.
	var game := _race()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	for g in [you, luis]:
		g.race_phase = "voo"
		game._launch_ball(g, {"velocity": Vector3(0, 12, -25), "back": 0.0, "side": 0.0, "keep": 0.75, "wind": Vector3.ZERO})
	# Act
	game._race_balls(1.0 / 60.0)
	# Assert
	assert_bool(you.ball.moving()).is_true()
	assert_bool(luis.ball.moving()).is_true()
	assert_int(you.strokes).is_equal(1)
	assert_int(luis.strokes).is_equal(1)

func test_your_own_presses_swing_without_waiting_a_turn() -> void:
	# Arrange: your ball at rest and lined up while the rival is mid-swing.
	var game := _race()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	game._race_ready(you)
	luis.race_phase = "precisao"
	# Act: the three presses.
	game._press_race(you, "tacada")
	you.race_mark = 0.8
	game._press_race(you, "tacada")
	you.race_mark = 0.0
	game._press_race(you, "tacada")
	# Assert
	assert_str(you.race_phase).is_equal("tacada")
	assert_float(you.race_power).is_equal_approx(0.8, 0.001)
	assert_str(luis.race_phase).is_equal("precisao")

func test_the_hole_ends_at_the_deadline_with_points_by_arrival() -> void:
	# Arrange: you are in first; the rival still out there.
	var game := _race(["Luis", "Hian"])
	var you = game.golfers[0]
	you.holed = true
	you.ball.state = "buraco"
	game._race_arrive(you)
	assert_float(game._race_left).is_equal(RACE.deadline())
	# Act: the clock runs out.
	game._race_left = 0.01
	game._race_frame(0.05)
	# Assert
	assert_str(game.state).is_equal("fim_buraco")
	assert_array(you.points).is_equal([3])
	assert_array(game.golfers[1].points).is_equal([0])
	assert_array(game.golfers[2].points).is_equal([0])

func test_on_lan_each_golfers_own_swing_and_points_reach_the_guest() -> void:
	# Arrange: the host's race, the rival mid-swing with a point.
	const STATE := preload("res://game/golf/estado_lan_golfe.gd")
	var host := _race()
	var rival = host.golfers[1]
	rival.race_phase = "forca"
	rival.race_aim = Vector3(1, 0, -1).normalized()
	rival.race_mark = 0.42
	rival.points = [3]
	var guest := _race()
	# Act
	STATE.apply(guest, STATE.pack(host))
	# Assert
	assert_str(guest.golfers[1].race_phase).is_equal("forca")
	assert_vector(guest.golfers[1].race_aim).is_equal_approx(rival.race_aim, Vector3.ONE * 0.001)
	assert_array(guest.golfers[1].points).is_equal([3])
	# This screen still follows its own golfer.
	assert_int(guest.current).is_equal(guest.golfers.find(guest.own_golfer()))

func test_race_is_a_chaos_submode_and_caos_normal_draws_only_non_weapon_powers() -> void:
	const CONFIG := preload("res://game/golf/golfe_config.gd")
	const CHAOS := preload("res://game/golf/caos_golfe.gd")
	var normalized := CONFIG.normalize({"rivals": ["Luis"], "race": true, "chaos": false})
	assert_bool(bool(normalized.race)).is_true()
	assert_bool(bool(normalized.chaos)).is_true()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for _i in 60:
		var item := CHAOS.draw_item(rng, false)
		assert_bool(CHAOS.is_weapon_item(item)).is_false()
		assert_bool(item in CHAOS.POWER_ITEMS).is_true()
	var saw_weapon := false
	for _i in 40:
		if CHAOS.is_weapon_item(CHAOS.draw_item(rng, true)):
			saw_weapon = true
			break
	assert_bool(saw_weapon).is_true()

func test_race_courses_climb_ascending_separated_mountains_with_bridges_jumps_and_deep_water() -> void:
	COURSE.roof = true
	COURSE.race_mode = true
	for c in COURSE.course_count():
		COURSE.use(c)
		for i in COURSE.count():
			var h := COURSE.hole(i)
			var label := "%s %d" % [COURSE.course_name(c), i + 1]
			# Cup is higher than tee (climbing up, not descending) and on a later mountain.
			assert_float(COURSE.pin(h).y).override_failure_message(label).is_greater(COURSE.tee(h).y + 2.0)
			# Separated by at least one deep river/sea with bridge and jump pads.
			assert_int(COURSE.rivers(h).size()).override_failure_message(label).is_greater_equal(1)
			assert_int(COURSE.jumps(h).size()).override_failure_message(label).is_greater_equal(2)
			var river: Array = COURSE.rivers(h)[0]
			var centre: Vector2 = river[4]
			var side_in_water: Vector2 = centre + (river[5] as Vector2).orthogonal() * 8.0
			assert_bool(COURSE.on_bridge(h, centre.x, centre.y)).override_failure_message(label).is_true()
			assert_bool(COURSE.is_deep_water(h, centre.x, centre.y)).override_failure_message(label).is_false()
			assert_bool(COURSE.is_deep_water(h, side_in_water.x, side_in_water.y)).override_failure_message(label).is_true()

func test_volcano_lava_caldera_stays_below_playable_terrain() -> void:
	const SCENERY := preload("res://game/golf/cenario_golfe.gd")
	COURSE.use(3) # Vulcão do Recanto
	COURSE.roof = false
	COURSE.race_mode = false
	var h := COURSE.hole(0)
	var info := COURSE._scenery_info(h)
	SCENERY._setup(info)
	var tee_y := COURSE.tee(h).y
	var pin_y := COURSE.pin(h).y
	assert_float(SCENERY._lava_floor).is_less(minf(tee_y, pin_y) - 8.0)

func test_race_time_limit_deep_water_death_penalty_and_aim_assist_on_rival_ball() -> void:
	var game := _race(["Luis"], true)
	var you = game.golfers[0]
	var luis = game.golfers[1]
	# Race starts with a finite hole time limit from the very beginning.
	assert_float(game._race_left).is_less(INF)
	assert_float(game._race_left).is_greater_equal(RACE.deadline())
	# Falling into a deep river in Race mode kills with the longer respawn penalty.
	var river: Array = COURSE.rivers(game.hole_data)[0]
	var deep_pt: Vector2 = (river[4] as Vector2) + (river[5] as Vector2).orthogonal() * 9.0
	luis.free_pos = Vector3(deep_pt.x, COURSE.height(game.hole_data, deep_pt.x, deep_pt.y), deep_pt.y)
	luis.body_air = false
	luis.body_vel = Vector3.ZERO
	game._tick_athlete_physics(0.05)
	assert_float(luis.dead_left).is_greater_equal(RACE.death_respawn() - 0.1)
	# Aim assist locks onto rival ball and new sniper weapon blasts the rival ball far away!
	luis.dead_left = 0.0
	var p_you := COURSE.tee(game.hole_data)
	var p_ball := p_you + Vector3(0.0, 0.0, -14.0)
	p_ball.y = COURSE.height(game.hole_data, p_ball.x, p_ball.z)
	you.free_pos = p_you
	you.node.position = p_you
	luis.ball.pos = p_ball
	luis.ball.vel = Vector3.ZERO
	luis.ball.state = "parada"
	luis.node.position = p_ball + Vector3(12.0, 0.0, 0.0)
	you.item = "sniper"
	game.equip_weapon(you)
	var slightly_off := Vector3(0.12, -0.02, -1.0).normalized()
	var locked: Dictionary = game._find_aim_assist_target(p_you + Vector3.UP * 1.4, slightly_off)
	assert_str(String(locked.get("kind", ""))).is_equal("ball")
	assert_object(locked.get("golfer")).is_same(luis)
	game.fire_aimed_weapon(you, slightly_off)
	for _i in 25:
		game._tick_projectiles(0.02)
	assert_bool(luis.ball.moving()).is_true()
	assert_float(Vector2(luis.ball.vel.x, luis.ball.vel.z).length()).is_greater(30.0)
