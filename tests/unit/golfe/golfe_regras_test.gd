extends GdUnitTestSuite
## Golf rules and ball physics (game/golf/regras_golfe.gd, bola_golfe.gd):
## each club flies its distance, power scales it, spin and wind change the
## shot, the ground and the slope decide the roll, the cup catches a slow
## ball, and the meter, club choice, order of play and score names.

const RULES := preload("res://game/golf/regras_golfe.gd")
const BALL := preload("res://game/golf/bola_golfe.gd")
const NO_CARD := {}
const FAR_CUP := Vector3(0, 0, 9999)

func _club(id: String) -> int:
	for i in RULES.clubs().size():
		if RULES.club(i).id == id:
			return i
	return -1

## Plays a shot on [param ground] from the origin toward -z; returns the ball.
func _play(id: String, power: float, ground: Callable, spin := Vector2.ZERO, wind := Vector3.ZERO, error := 0.0, lie := "fairway") -> RefCounted:
	var index := _club(id)
	var launch := RULES.shot(index, {"power": power, "error": error}, Vector3.FORWARD, lie, spin, NO_CARD)
	return BALL.simulate(Vector3.ZERO, launch.velocity, launch.back, launch.side, launch.keep, wind, ground, FAR_CUP)

func _flat_ground() -> Callable:
	return Callable(BALL, "flat")

func test_every_club_reaches_its_distance_on_a_flat_fairway() -> void:
	for i in RULES.clubs().size():
		var c := RULES.club(i)
		if c.id == "putter":
			continue
		var ball := _play(String(c.id), 1.0, _flat_ground())
		var reach := Vector2(ball.pos.x, ball.pos.z).length()
		assert_float(reach).override_failure_message("%s: %.1f m" % [c.id, reach]).is_equal_approx(float(c.distancia), float(c.distancia) * 0.05)

func test_half_power_goes_about_half_as_far() -> void:
	var full_ball := _play("ferro7", 1.0, _flat_ground())
	var full := Vector2(full_ball.pos.x, full_ball.pos.z).length()
	var half_ball := _play("ferro7", 0.5, _flat_ground())
	var half := Vector2(half_ball.pos.x, half_ball.pos.z).length()
	assert_float(half / full).is_between(0.42, 0.58)

func test_backspin_stops_shorter_than_topspin() -> void:
	var back := _play("ferro7", 1.0, _flat_ground(), Vector2(0, -1))
	var top := _play("ferro7", 1.0, _flat_ground(), Vector2(0, 1))
	assert_float(-back.pos.z).is_less(-top.pos.z - 5.0)

func test_crosswind_pushes_the_ball_sideways() -> void:
	var ball := _play("driver", 1.0, _flat_ground(), Vector2.ZERO, Vector3(6, 0, 0))
	assert_float(ball.pos.x).is_greater(3.0)

func test_fade_curves_right_and_draw_left() -> void:
	var fade := _play("ferro5", 1.0, _flat_ground(), Vector2(1, 0))
	var draw := _play("ferro5", 1.0, _flat_ground(), Vector2(-1, 0))
	assert_float(fade.pos.x).is_greater(2.0)
	assert_float(draw.pos.x).is_less(-2.0)

func test_rough_and_bunker_cut_the_distance() -> void:
	var fairway: float = -_play("ferro7", 1.0, _flat_ground()).pos.z
	var rough: float = -_play("ferro7", 1.0, _flat_ground(), Vector2.ZERO, Vector3.ZERO, 0.0, "rough").pos.z
	var bunker: float = -_play("ferro7", 1.0, _flat_ground(), Vector2.ZERO, Vector3.ZERO, 0.0, "bunker").pos.z
	assert_float(rough).is_less(fairway * 0.9)
	assert_float(bunker).is_less(rough)

func test_a_ball_landing_in_a_bunker_stays_close() -> void:
	var sand := func(_x: float, _z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "bunker"}
	var ball := _play("ferro7", 1.0, sand)
	assert_float(Vector2(ball.pos.x, ball.pos.z).distance_to(Vector2(ball.landed_at.x, ball.landed_at.z))).is_less(2.0)

func test_water_and_out_of_bounds_end_the_shot() -> void:
	var lake := func(_x: float, z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "agua" if z < -60.0 else "fairway"}
	assert_str(_play("ferro7", 1.0, lake).state).is_equal("agua")
	var fence := func(_x: float, z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "fora" if z < -60.0 else "fairway"}
	assert_str(_play("ferro7", 1.0, fence).state).is_equal("fora")

func test_a_putt_of_half_power_rolls_half_the_putter_distance() -> void:
	var green := func(_x: float, _z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "green"}
	var ball := _play("putter", 0.5, green, Vector2.ZERO, Vector3.ZERO, 0.0, "green")
	assert_float(-ball.pos.z).is_equal_approx(float(RULES.club(RULES.putter_index()).distancia) * 0.5, 1.0)

func test_a_slow_ball_over_the_cup_drops_in_and_a_fast_one_does_not() -> void:
	var green := func(_x: float, _z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "green"}
	var cup := Vector3(0, 0, -4.0)
	var slow := BALL.simulate(Vector3.ZERO, Vector3(0, 0, -2.4), 0.0, 0.0, 1.0, Vector3.ZERO, green, cup)
	assert_str(slow.state).is_equal("buraco")
	var fast := BALL.simulate(Vector3.ZERO, Vector3(0, 0, -9.0), 0.0, 0.0, 1.0, Vector3.ZERO, green, cup)
	assert_str(fast.state).is_not_equal("buraco")

func test_a_ball_on_a_sloped_green_breaks_downhill() -> void:
	# The green falls toward +x: a straight putt ends right of its line.
	var slope := Vector3(0.05, 1, 0).normalized()
	var tilted := func(x: float, _z: float) -> Dictionary: return {"h": -x * 0.05, "n": slope, "lie": "green"}
	var ball := BALL.simulate(Vector3.ZERO, Vector3(0, 0, -3.0), 0.0, 0.0, 1.0, Vector3.ZERO, tilted, FAR_CUP)
	assert_float(ball.pos.x).is_greater(0.3)

func test_the_meter_perfect_zone_early_late_and_mishit() -> void:
	var perfect := RULES.swing(0.8, 0.005, 1.0)
	assert_bool(perfect.perfect).is_true()
	assert_float(perfect.error).is_equal(0.0)
	assert_float(RULES.swing(0.8, 0.06, 1.0).error).is_greater(0.0)
	assert_float(RULES.swing(0.8, -0.06, 1.0).error).is_less(0.0)
	var missed := RULES.swing(0.8, null, 1.0)
	assert_bool(missed.missed).is_true()
	assert_float(missed.power).is_less(0.4)
	# Técnica widens the perfect zone.
	assert_bool(RULES.swing(0.8, 0.025, 1.0).perfect).is_false()
	assert_bool(RULES.swing(0.8, 0.025, 1.3).perfect).is_true()

func test_an_early_press_pulls_left_and_a_late_one_pushes_right() -> void:
	var early := _play("ferro7", 1.0, _flat_ground(), Vector2.ZERO, Vector3.ZERO, 0.06)
	var late := _play("ferro7", 1.0, _flat_ground(), Vector2.ZERO, Vector3.ZERO, -0.06)
	assert_float(early.pos.x).is_less(-3.0)
	assert_float(late.pos.x).is_greater(3.0)

func test_club_choice_by_distance_and_lie() -> void:
	# The clubs reach about 30 % farther since the mountain courses (driver 300 m).
	assert_str(String(RULES.club(RULES.best_club(290.0, "tee")).id)).is_equal("driver")
	assert_str(String(RULES.club(RULES.best_club(290.0, "fairway")).id)).is_equal("madeira3")
	assert_str(String(RULES.club(RULES.best_club(160.0, "fairway")).id)).is_equal("ferro7")
	assert_str(String(RULES.club(RULES.best_club(80.0, "fairway")).id)).is_equal("wedge")
	assert_str(String(RULES.club(RULES.best_club(8.0, "green")).id)).is_equal("putter")
	assert_bool(RULES.allowed(_club("putter"), "fairway")).is_false()
	assert_bool(RULES.allowed(_club("driver"), "green")).is_false()

func test_order_tee_first_then_farthest_from_the_hole() -> void:
	var players := [{"holed": false, "strokes": 1, "distance": 80.0}, {"holed": false, "strokes": 0, "distance": 300.0}]
	assert_int(RULES.next_turn(players)).is_equal(1)
	players[1] = {"holed": false, "strokes": 1, "distance": 40.0}
	assert_int(RULES.next_turn(players)).is_equal(0)
	players[0] = {"holed": true, "strokes": 3, "distance": 0.0}
	assert_int(RULES.next_turn(players)).is_equal(1)
	players[1] = {"holed": true, "strokes": 4, "distance": 0.0}
	assert_int(RULES.next_turn(players)).is_equal(-1)

func test_score_names() -> void:
	assert_str(RULES.score_name(1, 3)).is_equal("Hole in one!")
	assert_str(RULES.score_name(3, 5)).is_equal("Eagle")
	assert_str(RULES.score_name(3, 4)).is_equal("Birdie")
	assert_str(RULES.score_name(4, 4)).is_equal("Par")
	assert_str(RULES.score_name(5, 4)).is_equal("Bogey")
	assert_str(RULES.score_name(8, 4)).is_equal("+4")

func test_card_strength_carries_farther() -> void:
	var index := _club("ferro7")
	var plain := RULES.shot(index, {"power": 1.0, "error": 0.0}, Vector3.FORWARD, "fairway", Vector2.ZERO, {})
	var strong := RULES.shot(index, {"power": 1.0, "error": 0.0}, Vector3.FORWARD, "fairway", Vector2.ZERO, {"forca": 1.15})
	assert_float(strong.velocity.length()).is_greater(plain.velocity.length())
	assert_float(RULES.club_reach(index, "fairway", {"forca": 1.15})).is_greater(RULES.club_reach(index, "fairway", {"forca": 0.88}) + 25.0)
	# Técnica reduz o desvio lateral quando o jogador erra o tempo do medidor.
	var low_err := RULES.shot(index, {"power": 1.0, "error": 0.06}, Vector3.FORWARD, "fairway", Vector2.ZERO, {"tecnica": 0.88})
	var high_err := RULES.shot(index, {"power": 1.0, "error": 0.06}, Vector3.FORWARD, "fairway", Vector2.ZERO, {"tecnica": 1.15})
	assert_float(absf(low_err.velocity.x)).is_greater(absf(high_err.velocity.x) * 2.5)

func test_irons_and_wedge_carry_most_of_their_distance_in_the_air() -> void:
	# A real iron flies most of the way; the roll is the smaller part.
	for id in ["ferro5", "ferro7", "wedge"]:
		var ball := _play(id, 1.0, _flat_ground())
		var carry := Vector2(ball.landed_at.x, ball.landed_at.z).length()
		var total := Vector2(ball.pos.x, ball.pos.z).length()
		assert_float(carry / total).override_failure_message("%s: voa %.0f de %.0f m" % [id, carry, total]).is_greater(0.7)

# ------------------------------------------------------------- obstacles ---
func _with(extra: Dictionary) -> Callable:
	return func(x: float, z: float) -> Dictionary:
		var q := {"h": 0.0, "n": Vector3.UP, "lie": "fairway"}
		var hit: Callable = extra.get("at", func(_x, _z): return true)
		if hit.call(x, z):
			for key in extra:
				if key != "at":
					q[key] = extra[key]
		return q

func test_a_tree_in_the_way_stops_a_low_shot() -> void:
	# A wall of a tree 40 m out: the ball comes back short of it.
	var tree := {"solid": {"c": Vector2(0, -40), "r": 1.6, "top": 40.0}, "at": func(x, z): return Vector2(x, z).distance_to(Vector2(0, -40)) < 1.6}
	var open_ground := _play("ferro5", 0.5, _flat_ground())
	var blocked := _play("ferro5", 0.5, _with(tree))
	assert_float(open_ground.pos.z).is_less(-40.0)
	assert_float(blocked.pos.z).is_greater(-40.0)
	assert_int(blocked.hits).is_greater(0)

func test_a_boost_strip_carries_a_rolling_ball_farther() -> void:
	var strip := {"push": Vector3(0, 0, -7), "at": func(_x, z): return z < -1.0 and z > -15.0}
	var plain := BALL.simulate(Vector3.ZERO, Vector3(0, 0, -4), 0.0, 0.0, 1.0, Vector3.ZERO, _flat_ground(), Vector3(0, 0, 999))
	var boosted := BALL.simulate(Vector3.ZERO, Vector3(0, 0, -4), 0.0, 0.0, 1.0, Vector3.ZERO, _with(strip), Vector3(0, 0, 999))
	assert_float(boosted.pos.z).is_less(plain.pos.z - 5.0)

func test_against_the_arrows_a_boost_strip_holds_the_ball_back() -> void:
	var strip := {"push": Vector3(0, 0, 7), "at": func(_x, z): return z < -1.0 and z > -15.0}
	var plain := BALL.simulate(Vector3.ZERO, Vector3(0, 0, -6), 0.0, 0.0, 1.0, Vector3.ZERO, _flat_ground(), Vector3(0, 0, 999))
	var held := BALL.simulate(Vector3.ZERO, Vector3(0, 0, -6), 0.0, 0.0, 1.0, Vector3.ZERO, _with(strip), Vector3(0, 0, 999))
	assert_float(held.pos.z).is_greater(plain.pos.z)

func test_a_wind_arch_pushes_the_ball_flying_through() -> void:
	var arch := {"ring": {"low": 0.0, "high": 40.0, "push": Vector3(0, 0, -55)}, "at": func(_x, z): return z < -20.0 and z > -23.0}
	var plain := _play("ferro7", 0.8, _flat_ground())
	var pushed := _play("ferro7", 0.8, _with(arch))
	assert_float(pushed.pos.z).is_less(plain.pos.z - 3.0)

func test_mud_stops_the_ball_where_it_lands() -> void:
	var muddy := func(_x: float, _z: float) -> Dictionary: return {"h": 0.0, "n": Vector3.UP, "lie": "lama"}
	var ball := _play("ferro7", 0.8, muddy)
	var carry := Vector2(ball.landed_at.x, ball.landed_at.z)
	assert_float(Vector2(ball.pos.x, ball.pos.z).distance_to(carry)).is_less(1.0)
