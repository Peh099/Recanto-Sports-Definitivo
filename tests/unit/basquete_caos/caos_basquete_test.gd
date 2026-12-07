extends GdUnitTestSuite
## Basquete Caos, fase 1 (game/basketball/caos_basquete.gd): the mode switch,
## the special meter and comeback bonus, when each special may go, the
## Meteoro flight, the cards (draw, change, Bola quente, Zona dourada,
## Pula-pula) and the bots' choice. Numbers: mecanicas_basquete.json "caos".

const CHAOS := preload("res://game/basketball/caos_basquete.gd")
const RIM := Vector3(0.0, 3.05, 10.6)
const HALF := Vector2(7.0, 12.0)

func _rng(seed_value := 11) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

# ------------------------------------------------------------------- mode ---
func test_only_a_real_true_outside_practice_turns_the_chaos_on() -> void:
	assert_bool(CHAOS.enabled({})).is_false()
	assert_bool(CHAOS.enabled({"chaos": "sim"})).is_false()
	assert_bool(CHAOS.enabled({"chaos": true})).is_true()
	assert_bool(CHAOS.enabled({"chaos": true, "practice": true})).is_false()

func test_the_chaos_plays_on_the_lan_too() -> void:
	# Fase 3: the host decides it all; guests mirror it.
	assert_bool(CHAOS.enabled({"chaos": true, "network": "host"})).is_true()
	assert_bool(CHAOS.enabled({"chaos": true, "network": "join"})).is_true()

func test_the_chaos_plays_to_21_and_the_normal_game_keeps_its_goal() -> void:
	assert_int(CHAOS.goal(true, 11)).is_equal(21)
	assert_int(CHAOS.goal(false, 11)).is_equal(11)

# ----------------------------------------------------------------- energy ---
func test_a_basket_charges_the_meter_by_its_kind() -> void:
	assert_float(CHAOS.gain(0.0, "cesta2", 0)).is_equal_approx(0.18, 0.0001)
	assert_float(CHAOS.gain(0.0, "cesta3", 0)).is_equal_approx(0.24, 0.0001)
	assert_float(CHAOS.gain(0.5, "rebote", 0)).is_equal_approx(0.58, 0.0001)

func test_the_comeback_bonus_grows_with_the_deficit_up_to_its_cap() -> void:
	# 0, 5 and 20 points behind: ×1, ×1.2 and ×1.6 (the cap, 0.60).
	assert_float(CHAOS.gain(0.0, "toco", 0)).is_equal_approx(0.18, 0.0001)
	assert_float(CHAOS.gain(0.0, "toco", 5)).is_equal_approx(0.216, 0.0001)
	assert_float(CHAOS.gain(0.0, "toco", 20)).is_equal_approx(0.288, 0.0001)

func test_the_meter_never_passes_full_and_an_unknown_play_gives_nothing() -> void:
	assert_float(CHAOS.gain(0.95, "cesta3", 10)).is_equal(1.0)
	assert_float(CHAOS.gain(0.3, "falta", 0)).is_equal_approx(0.3, 0.0001)
	assert_bool(CHAOS.is_full(1.0)).is_true()
	assert_bool(CHAOS.is_full(0.99)).is_false()

func test_the_deficit_is_only_counted_when_trailing() -> void:
	assert_int(CHAOS.deficit([4, 9], 0)).is_equal(5)
	assert_int(CHAOS.deficit([4, 9], 1)).is_equal(0)

# --------------------------------------------------------------- specials ---
func test_each_key_means_one_special_with_and_one_without_the_ball() -> void:
	assert_int(CHAOS.special_for(1, true)).is_equal(CHAOS.METEORO)
	assert_int(CHAOS.special_for(1, false)).is_equal(CHAOS.IMA)
	assert_int(CHAOS.special_for(2, true)).is_equal(CHAOS.TELEGUIADO)
	assert_int(CHAOS.special_for(2, false)).is_equal(CHAOS.RELAMPAGO)
	assert_int(CHAOS.special_for(3, true)).is_equal(CHAOS.NONE)

func test_the_meteor_goes_from_up_to_ten_metres() -> void:
	assert_bool(CHAOS.meteor_in_range(10.0)).is_true()
	assert_bool(CHAOS.meteor_in_range(10.01)).is_false()

func test_the_meteor_flight_starts_at_the_athlete_peaks_over_the_rim_and_ends_on_it() -> void:
	var from := Vector3(1.0, 1.0, 3.0)
	var start := CHAOS.meteor_point(from, RIM, 0.0)
	var peak := CHAOS.meteor_point(from, RIM, 0.6)
	var finish := CHAOS.meteor_point(from, RIM, 1.0)
	assert_vector(start).is_equal_approx(from, Vector3.ONE * 0.001)
	assert_float(peak.y).is_equal_approx(RIM.y + 0.4, 0.001)
	assert_vector(finish).is_equal_approx(RIM, Vector3.ONE * 0.001)

func test_the_guided_shot_ends_just_over_the_rim_centre() -> void:
	var over := CHAOS.guided_point(Vector3(3.0, 2.1, 2.0), RIM, 1.0, 1.0)
	assert_float(Vector2(over.x - RIM.x, over.z - RIM.z).length()).is_less(0.01)
	assert_float(over.y).is_greater(RIM.y)

func test_the_dash_needs_a_carrier_within_reach_who_is_not_shooting() -> void:
	assert_bool(CHAOS.dash_allowed(6.9, false)).is_true()
	assert_bool(CHAOS.dash_allowed(7.1, false)).is_false()
	assert_bool(CHAOS.dash_allowed(2.0, true)).is_false()

func test_the_magnet_reaches_a_ball_within_four_and_a_half_metres() -> void:
	assert_bool(CHAOS.magnet_reaches(Vector3.ZERO, Vector3(0, 0, 4.4))).is_true()
	assert_bool(CHAOS.magnet_reaches(Vector3.ZERO, Vector3(0, 0, 4.6))).is_false()

# ------------------------------------------------------------------ cards ---
func test_a_drawn_card_never_repeats_the_previous_one() -> void:
	var rng := _rng()
	var previous := "lua"
	for _i in 60:
		var card := CHAOS.draw_card(rng, previous)
		assert_str(card).is_not_equal(previous)
		assert_array(CHAOS.card_list()).contains([card])
		previous = card

func test_the_draw_is_the_same_with_the_same_seed() -> void:
	var a := _rng(5)
	var b := _rng(5)
	for _i in 10:
		assert_str(CHAOS.draw_card(a, "")).is_equal(CHAOS.draw_card(b, ""))

func test_a_card_changes_after_four_baskets_or_75_seconds_of_a_timed_match() -> void:
	assert_bool(CHAOS.card_due(3, 0.0, false)).is_false()
	assert_bool(CHAOS.card_due(4, 0.0, false)).is_true()
	assert_bool(CHAOS.card_due(0, 80.0, false)).is_false()
	assert_bool(CHAOS.card_due(0, 75.0, true)).is_true()

func test_the_moon_lowers_gravity_and_the_giant_rim_widens_it() -> void:
	assert_float(CHAOS.gravity_scale("lua")).is_equal_approx(0.55, 0.0001)
	assert_float(CHAOS.gravity_scale("pula_pula")).is_equal(1.0)
	assert_float(CHAOS.rim_scale("aro_gigante")).is_equal_approx(1.5, 0.0001)
	assert_float(CHAOS.rim_scale("lua")).is_equal(1.0)

func test_pula_pula_doubles_the_bounce_up_to_its_share_of_the_impact() -> void:
	assert_float(CHAOS.floor_bounce("pula_pula", 6.0, 2.0)).is_equal_approx(4.0, 0.0001)
	assert_float(CHAOS.floor_bounce("pula_pula", 6.0, 3.6)).is_equal_approx(5.52, 0.0001)
	assert_float(CHAOS.floor_bounce("lua", 6.0, 2.0)).is_equal(2.0)
	assert_float(CHAOS.floor_bounce("pula_pula", 6.0, 0.0)).is_equal(0.0)

func test_holding_the_hot_ball_still_for_three_seconds_burns() -> void:
	var held := 0.0
	for _i in 180:
		held = CHAOS.hot_step(held, 1.0 / 60.0, false, 0.0)
	assert_float(held).is_greater_equal(CHAOS.hot_limit() - 0.001)

func test_dribbling_on_the_move_cools_the_hot_ball_and_protecting_heats_it_faster() -> void:
	assert_float(CHAOS.hot_step(2.5, 0.1, false, 3.0)).is_equal(0.0)
	assert_float(CHAOS.hot_step(1.0, 0.1, true, 3.0)).is_equal_approx(1.15, 0.0001)

func test_a_basket_from_inside_the_golden_zone_is_worth_five() -> void:
	var zone := Vector3(2.0, 0.0, 5.0)
	assert_int(CHAOS.basket_value(2, Vector3(2.5, 0.0, 5.5), zone, true)).is_equal(5)
	assert_int(CHAOS.basket_value(3, Vector3(5.0, 0.0, 5.0), zone, true)).is_equal(3)
	assert_int(CHAOS.basket_value(2, zone, zone, false)).is_equal(2)

func test_the_golden_zone_stays_in_the_attacking_half_at_its_distance() -> void:
	var rng := _rng(3)
	for _i in 40:
		var spot := CHAOS.zone_spot(rng, RIM, HALF)
		var distance := Vector2(spot.x - RIM.x, spot.z - RIM.z).length()
		assert_float(distance).is_between(3.0 - 0.001, 8.0 + 0.001)
		assert_float(spot.z).is_greater(0.0)
		assert_float(absf(spot.x)).is_less_equal(HALF.x - CHAOS.zone_radius())

# ------------------------------------------------------------------- bots ---
func test_a_bot_with_the_ball_flies_the_meteor_on_a_clear_lane_in_range() -> void:
	assert_int(CHAOS.bot_special({"has_ball": true, "rim_distance": 6.0, "lane_clear": true})).is_equal(CHAOS.METEORO)
	assert_int(CHAOS.bot_special({"has_ball": true, "rim_distance": 6.0, "lane_clear": false, "marked_by": 0.8})).is_equal(CHAOS.NONE)

func test_a_marked_bot_far_from_the_rim_shoots_the_guided_shot() -> void:
	assert_int(CHAOS.bot_special({"has_ball": true, "rim_distance": 11.0, "marked_by": 0.9})).is_equal(CHAOS.TELEGUIADO)
	assert_int(CHAOS.bot_special({"has_ball": true, "rim_distance": 11.0, "marked_by": 3.0})).is_equal(CHAOS.NONE)

func test_a_defending_bot_blocks_a_reachable_shot_before_dashing() -> void:
	assert_int(CHAOS.bot_special({"shot_reachable": true, "carrier_distance": 2.0, "carrier_to_rim": 3.0})).is_equal(CHAOS.IMA)
	assert_int(CHAOS.bot_special({"carrier_distance": 5.0, "carrier_to_rim": 4.0})).is_equal(CHAOS.RELAMPAGO)
	assert_int(CHAOS.bot_special({"carrier_distance": 5.0, "carrier_to_rim": 11.0})).is_equal(CHAOS.NONE)

# ------------------------------------------------------- fase 3 cards ---
func test_the_new_cards_join_the_deck() -> void:
	assert_array(CHAOS.card_list()).contains(["cesta_movel", "bola_pesada"])

func test_the_moving_basket_slides_sideways_both_rims_out_of_step() -> void:
	# ±1,2 m, there and back in 4 s; the other rim goes the opposite way.
	assert_vector(CHAOS.card_rim_offset("cesta_movel", 0.0, 0)).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)
	assert_float(CHAOS.card_rim_offset("cesta_movel", 1.0, 0).x).is_equal_approx(1.2, 0.001)
	assert_float(CHAOS.card_rim_offset("cesta_movel", 1.0, 1).x).is_equal_approx(-1.2, 0.001)
	assert_float(CHAOS.card_rim_offset("cesta_movel", 3.0, 0).x).is_equal_approx(-1.2, 0.001)
	assert_float(CHAOS.card_rim_offset("cesta_movel", 1.0, 0).z).is_equal(0.0)
	assert_vector(CHAOS.card_rim_offset("lua", 1.0, 0)).is_equal(Vector3.ZERO)

func test_the_heavy_ball_falls_short_on_a_long_pass() -> void:
	var from := Vector3(0, 1.2, 0)
	var short := CHAOS.heavy_pass_target("bola_pesada", from, Vector3(0, 1.2, 5.0))
	assert_vector(short).is_equal_approx(Vector3(0, 1.2, 5.0), Vector3.ONE * 0.001)
	var long := CHAOS.heavy_pass_target("bola_pesada", from, Vector3(0, 1.2, 12.0))
	assert_float(Vector2(long.x - from.x, long.z - from.z).length()).is_equal_approx(8.0, 0.001)
	assert_vector(CHAOS.heavy_pass_target("lua", from, Vector3(0, 1.2, 12.0))).is_equal(Vector3(0, 1.2, 12.0))

func test_the_heavy_ball_makes_threes_twos_and_dunks_worth_one_more() -> void:
	assert_int(CHAOS.heavy_shot_value("bola_pesada", 3)).is_equal(2)
	assert_int(CHAOS.heavy_shot_value("bola_pesada", 2)).is_equal(2)
	assert_int(CHAOS.heavy_shot_value("lua", 3)).is_equal(3)
	assert_int(CHAOS.heavy_dunk_value("bola_pesada", 2)).is_equal(3)
	assert_int(CHAOS.heavy_dunk_value("aro_gigante", 2)).is_equal(2)
