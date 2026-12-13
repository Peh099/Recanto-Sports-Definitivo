extends GdUnitTestSuite
## Futebol plays (game/soccer/jogadas_futebol.gd, 2026-12-10): Q's pick, the
## shot's spin, a person's turning run, lofted passes, the keeper's safe
## distribution, team play against solo runs, strikes in the air, pitches;
## and the Trave Maluca power (caos_futebol.gd).

const PLAYS := preload("res://game/soccer/jogadas_futebol.gd")
const RULES := preload("res://game/soccer/regras_futebol.gd")
const CHAOS := preload("res://game/soccer/caos_futebol.gd")
const GRAVITY := 16.0
## The team defends the goal at x = -17 (attacks +x).
const OWN_GOAL_X := -17.0

func test_switch_picks_the_defender_goal_side_of_the_ball() -> void:
	# Arrange: the ball at x = 0; one mate 2 m away but already beaten (ahead
	# of the ball), one 4 m away between the ball and the own goal.
	var mates := [{"index": 2, "position": Vector3(2.0, 0, 0)}, {"index": 3, "position": Vector3(-4.0, 0, 0)}]
	# Act
	var pick := PLAYS.switch_pick(mates, Vector3.ZERO, OWN_GOAL_X)
	# Assert
	assert_int(pick).is_equal(3)

func test_switch_takes_the_nearest_when_both_are_goal_side() -> void:
	var mates := [{"index": 2, "position": Vector3(-2.0, 0, 1.0)}, {"index": 3, "position": Vector3(-6.0, 0, 0)}]
	assert_int(PLAYS.switch_pick(mates, Vector3.ZERO, OWN_GOAL_X)).is_equal(2)

func test_switch_with_nobody_free_returns_none() -> void:
	assert_int(PLAYS.switch_pick([], Vector3.ZERO, OWN_GOAL_X)).is_equal(-1)

func test_spin_bends_the_shot_toward_the_key_pressed() -> void:
	# Arrange: a shot flying along +x; the screen's "down" key is +z.
	var flight := Vector3(20.0, 2.0, 0.0)
	# Act
	var bend := PLAYS.spin_target(Vector3(0, 0, 1), flight)
	# Assert: sideways toward +z, no dip.
	assert_float(bend.z).is_greater(1.0)
	assert_float(absf(bend.y)).is_less(0.001)

func test_forward_key_dips_the_shot_and_back_key_floats_it() -> void:
	var flight := Vector3(20.0, 2.0, 0.0)
	assert_float(PLAYS.spin_target(Vector3(1, 0, 0), flight).y).is_greater(0.0)
	assert_float(PLAYS.spin_target(Vector3(-1, 0, 0), flight).y).is_less(0.0)

func test_no_keys_no_spin() -> void:
	assert_vector(PLAYS.spin_target(Vector3.ZERO, Vector3(20, 0, 0))).is_equal(Vector3.ZERO)

func test_run_turns_gradually_instead_of_snapping() -> void:
	# Arrange: running along +x, keys turn 90° to +z.
	var dt := 1.0 / 60.0
	# Act
	var after := PLAYS.steer(Vector3(6.0, 0, 0), Vector3(0, 0, 1), 1.0, dt)
	# Assert: one frame turns only part of the way, keeping the keys' length.
	var turned := absf(Vector3.RIGHT.signed_angle_to(after.normalized(), Vector3.UP))
	assert_float(turned).is_greater(0.01)
	assert_float(turned).is_less(PI * 0.25)
	assert_float(after.length()).is_equal_approx(1.0, 0.001)

func test_run_reversal_brakes_straight_back() -> void:
	var after := PLAYS.steer(Vector3(6.0, 0, 0), Vector3(-1, 0, 0), 1.0, 1.0 / 60.0)
	assert_vector(after).is_equal(Vector3(-1, 0, 0))

func test_standing_start_goes_where_the_keys_say() -> void:
	assert_vector(PLAYS.steer(Vector3.ZERO, Vector3(0, 0, 1), 0.0, 1.0 / 60.0)).is_equal(Vector3(0, 0, 1))

func test_lofted_pass_lands_on_its_target_over_the_apex() -> void:
	# Arrange
	var from := Vector3(0.0, 0.22, 0.0)
	var to := Vector3(14.0, 0.0, 3.0)
	var velocity := PLAYS.lofted_velocity(from, to, 3.4, GRAVITY)
	# Act: fly it until it falls back to the ground.
	var p := from
	var v := velocity
	var top := 0.0
	var dt := 1.0 / 240.0
	for i in 2400:
		v.y -= GRAVITY * dt
		p += v * dt
		top = maxf(top, p.y)
		if p.y <= 0.0 and v.y < 0.0:
			break
	# Assert
	assert_float(Vector2(p.x - to.x, p.z - to.z).length()).is_less(0.3)
	assert_float(top).is_equal_approx(3.4, 0.1)

func test_lane_ignores_the_marker_at_the_passers_feet() -> void:
	# Arrange: a rival 0.5 m from the passer, nobody on the rest of the path.
	var rivals := [Vector3(0.5, 0, 0.3)]
	# Act / Assert
	assert_float(PLAYS.lane_gap(Vector3.ZERO, Vector3(10, 0, 0), rivals)).is_greater(1.0)
	# A rival in the middle of the path closes it.
	assert_float(PLAYS.lane_gap(Vector3.ZERO, Vector3(10, 0, 0), [Vector3(5, 0, 0.2)])).is_less(0.5)

func test_keeper_throws_to_the_mate_with_a_free_lane() -> void:
	# Arrange: mate 1 with a rival on the lane; mate 2 free.
	var options := [{"index": 1, "target": Vector3(-8, 0, -4)}, {"index": 2, "target": Vector3(-8, 0, 4)}]
	var rivals := [Vector3(-12, 0, -2), Vector3(5, 0, 0)]
	# Act
	var choice := PLAYS.keeper_choice(Vector3(-16, 1, 0), options, rivals)
	# Assert
	assert_int(int(choice.index)).is_equal(2)
	assert_bool(bool(choice.safe)).is_true()
	assert_bool(bool(choice.lofted)).is_false()

func test_keeper_lofts_over_a_closed_lane_to_an_open_mate() -> void:
	var options := [{"index": 1, "target": Vector3(-8, 0, 0)}]
	var rivals := [Vector3(-12, 0, 0.3)]
	var choice := PLAYS.keeper_choice(Vector3(-16, 1, 0), options, rivals)
	assert_bool(bool(choice.lofted)).is_true()
	assert_bool(bool(choice.safe)).is_true()

func test_keeper_waits_while_every_mate_is_marked() -> void:
	# Arrange: the only mate has a rival at his side.
	var options := [{"index": 1, "target": Vector3(-8, 0, 0)}]
	var rivals := [Vector3(-8, 0, 0.8)]
	# Act / Assert: not safe, so he holds; once time is up he plays it short.
	assert_bool(bool(PLAYS.keeper_choice(Vector3(-16, 1, 0), options, rivals).safe)).is_false()
	assert_int(int(PLAYS.keeper_choice(Vector3(-16, 1, 0), options, rivals, true).index)).is_equal(1)

func test_passing_moves_aim_better_and_beat_the_keeper_more() -> void:
	assert_float(PLAYS.shot_spread(3, 0.0)).is_less(PLAYS.shot_spread(0, 0.0))
	assert_float(PLAYS.keeper_reach(3, 1.0)).is_less(PLAYS.keeper_reach(0, 1.0))
	assert_float(PLAYS.shot_pace(3)).is_greater(PLAYS.shot_pace(0))

func test_first_time_finish_after_a_pass_beats_the_keeper_more() -> void:
	assert_float(PLAYS.keeper_reach(1, 0.2)).is_less(PLAYS.keeper_reach(1, 1.5))

func test_long_solo_run_is_easier_to_stop_slower_and_wider() -> void:
	# Arrange: a short carry costs nothing; a long one costs.
	var short := 1.0
	var long := 6.0
	# Act / Assert
	assert_float(PLAYS.solo_extra(short)).is_equal(0.0)
	assert_float(PLAYS.solo_extra(long)).is_greater(0.0)
	assert_float(PLAYS.solo_pace(long)).is_less(1.0)
	assert_float(PLAYS.shot_spread(0, long)).is_greater(PLAYS.shot_spread(0, short))

func test_ball_in_the_air_within_reach_can_be_struck() -> void:
	var body := Vector3(5, 0, 0)
	assert_bool(PLAYS.air_strike(body, Vector3(5.5, 1.8, 0))).is_true()
	# Too high, too far, or on the ground: no.
	assert_bool(PLAYS.air_strike(body, Vector3(5.5, 3.5, 0))).is_false()
	assert_bool(PLAYS.air_strike(body, Vector3(9.0, 1.8, 0))).is_false()
	assert_bool(PLAYS.air_strike(body, Vector3(5.5, 0.22, 0))).is_false()

func test_head_height_is_a_header_and_lower_a_volley() -> void:
	assert_str(PLAYS.air_kind(1.9)).is_equal("cabeceio")
	assert_str(PLAYS.air_kind(1.0)).is_equal("voleio")

func test_there_are_five_pitches_with_their_own_names() -> void:
	var names := PLAYS.map_names()
	assert_int(names.size()).is_greater_equal(5)
	var unique := {}
	for n in names:
		unique[n] = true
	assert_int(unique.size()).is_equal(names.size())

func test_settings_keep_a_chosen_pitch_and_fix_a_wrong_one() -> void:
	assert_int(int(RULES.normalize({"map": 2}).map)).is_equal(2)
	assert_int(int(RULES.normalize({"map": 99}).map)).is_equal(PLAYS.maps().size() - 1)
	assert_int(int(RULES.normalize({}).map)).is_equal(0)

func test_trave_maluca_is_a_power_that_grows_the_rival_goal_and_shrinks_the_own() -> void:
	assert_bool("trave" in CHAOS.POWERS).is_true()
	assert_float(CHAOS.goal_grow()).is_greater(1.0)
	assert_float(CHAOS.goal_shrink()).is_less(1.0)
	assert_float(CHAOS.duration("trave")).is_greater(0.0)

func test_bot_uses_trave_maluca_with_the_ball_near_goal() -> void:
	var see := {"has_ball": true, "goal_distance": 14.0}
	assert_int(CHAOS.bot_slot(["trave"], see)).is_equal(0)

func test_giant_hands_are_much_bigger_than_before() -> void:
	# The old scale was 2.8; the request was "muito mais".
	assert_float(CHAOS.hands_scale()).is_greater_equal(5.0)

# ------------------------------------------------- 2026-12-10, second round ---
func test_sprint_turns_ninety_degrees_within_about_a_tenth_of_a_second() -> void:
	# Arrange: sprinting along +x, keys turn to +z (the old curve took ~0.25 s).
	var dt := 1.0 / 60.0
	var heading := Vector3(7.0, 0, 0)
	# Act: 8 frames (0.133 s), the run keeping its pace.
	for i in 8:
		heading = PLAYS.steer(heading, Vector3(0, 0, 1), 1.0, dt) * 7.0
	# Assert
	assert_float(Vector3(0, 0, 1).angle_to(heading.normalized())).is_less(0.05)

func test_slide_from_behind_the_carrier_is_much_less_likely() -> void:
	# Arrange: carrier at the origin running +x; one tackler behind, one in front.
	var facing := Vector3(1, 0, 0)
	# Act / Assert
	assert_float(PLAYS.tackle_factor(Vector3.ZERO, facing, Vector3(-1.0, 0, 0.2))).is_less(0.5)
	assert_float(PLAYS.tackle_factor(Vector3.ZERO, facing, Vector3(1.0, 0, 0.2))).is_equal(1.0)
	assert_float(PLAYS.tackle_factor(Vector3.ZERO, facing, Vector3(0.0, 0, 1.0))).is_equal(1.0)

func test_a_charged_strike_in_the_air_flies_harder() -> void:
	assert_float(PLAYS.air_power(1.0)).is_greater(PLAYS.air_power(0.0))

## A 2 × 2 with the local person on a field player of team 0, a teammate's
## pass in flight toward him.
func _pass_coming() -> Node:
	var court: Node = load("res://game/soccer/soccer.tscn").instantiate()
	court.preset_settings = {"size": 2}
	add_child(court)
	court.state = "play"
	court.set_physics_process(false)
	var me = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)[0]
	var passer = court.athletes.filter(func(a): return a.team == 0 and a.keeper)[0]
	court.controllers = {0: me.index}
	court.owner_index = -1
	court._last_kick_pass = true
	court.last_touch_team = 0
	court.last_kicker = passer.index
	me.kick_cool = 0.0
	court.ball.position = me.node.position + Vector3(-6.0, 0.22, 0)
	court.ball_velocity = Vector3(10, 0, 0)
	return auto_free(court)

func test_shoot_held_while_the_pass_comes_charges_the_finish() -> void:
	# Arrange
	var court := _pass_coming()
	var dt := 1.0 / 60.0
	# Act: hold shoot 0.3 s while the ball is still on its way.
	for i in 18:
		court._control(0, {"shoot": true}, dt)
	# Assert
	assert_float(float(court.charges[0])).is_greater(0.1)

func test_a_charge_released_on_the_way_shoots_as_the_ball_arrives() -> void:
	# Arrange: charge, let go, then the ball reaches him.
	var court := _pass_coming()
	var dt := 1.0 / 60.0
	for i in 18:
		court._control(0, {"shoot": true}, dt)
	court._control(0, {}, dt)
	var me = court.athletes[court.controllers[0]]
	var shots := int(court.stats.chutes)
	# Act
	court._grab(me, true)
	court._control(0, {}, dt)
	# Assert: first-time shot, no extra press.
	assert_int(int(court.stats.chutes)).is_equal(shots + 1)

func test_a_charged_header_goes_as_the_cross_reaches_him() -> void:
	# Arrange: charge on the way, then the lofted ball at head height beside him.
	var court := _pass_coming()
	var dt := 1.0 / 60.0
	for i in 30:
		court._control(0, {"shoot": true}, dt)
	var me = court.athletes[court.controllers[0]]
	court.ball.position = me.node.position + Vector3(0.4, 1.8, 0)
	court.ball_velocity = Vector3(4, -2, 0)
	var shots := int(court.stats.aereos)
	# Act: still holding shoot as it comes in reach.
	court._control(0, {"shoot": true}, dt)
	# Assert
	assert_int(int(court.stats.aereos)).is_equal(shots + 1)
	assert_str(String(court.last_shot_kind)).is_equal("cabeceio")

# ------------------------------------------------- 2026-12-10, third round ---
func test_pass_bar_fills_to_the_lofted_pass() -> void:
	var need := float(PLAYS.section("passe").alto_segurar_s)
	assert_float(PLAYS.pass_loft(0.0)).is_equal(0.0)
	assert_float(PLAYS.pass_loft(need * 0.5)).is_equal_approx(0.5, 0.01)
	assert_float(PLAYS.pass_loft(need * 3.0)).is_equal(1.0)

## A 3 × 3 with the local person on the ball, the others still.
func _on_the_ball() -> Node:
	var court: Node = load("res://game/soccer/soccer.tscn").instantiate()
	court.preset_settings = {"size": 3}
	add_child(court)
	court.state = "play"
	court.set_physics_process(false)
	var me = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)[0]
	court.controllers = {0: me.index}
	court._refresh_humans()
	me.node.position = Vector3.ZERO
	me.facing = Vector3(1, 0, 0)
	court.ball.position = Vector3(0.4, court.BALL_R, 0)
	court.owner_index = me.index
	return auto_free(court)

func test_pass_goes_to_the_mate_aimed_at_not_the_nearer_one() -> void:
	# Arrange: a mate 3 m away 30° off the aim, and one 14 m straight on it.
	var court := _on_the_ball()
	var me = court.athletes[court.controllers[0]]
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and a != me)
	mates[0].node.position = Vector3(2.6, 0, 1.5)
	mates[1].node.position = Vector3(14.0, 0, 0.0)
	# Act: pass straight along +x.
	court._pass(me, Vector3(1, 0, 0))
	# Assert
	assert_int(int(court.pass_target)).is_equal(mates[1].index)

func test_the_passer_does_not_chase_his_own_pass() -> void:
	# Arrange: he passed to a mate far ahead (control went with the ball),
	# the ball rolls past 4 m to his side (+z, his lane is -z); nobody else
	# is nearer to it.
	var court := _on_the_ball()
	var passer = court.athletes[court.controllers[0]]
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and a != passer and not a.keeper)
	mates[0].node.position = Vector3(14.0, 0, 0)
	court.owner_index = -1
	court._last_kick_pass = true
	court.last_kicker = passer.index
	court.last_touch_team = 0
	court.pass_target = mates[0].index
	court.controllers = {0: mates[0].index}
	court._refresh_humans()
	passer.home = Vector3(-8.0, 0, -3.2)
	court.ball.position = Vector3(1.0, court.BALL_R, 4.0)
	court.ball_velocity = Vector3(10, 0, 0)
	# Act
	court._think(passer, 1.0 / 60.0)
	# Assert: not heading at where the ball is going.
	var to_ball: Vector3 = court.ball.position + court.ball_velocity * 0.25 - passer.node.position
	to_ball.y = 0
	assert_float(passer.intent.length()).is_greater(0.1)
	assert_float(passer.intent.normalized().dot(to_ball.normalized())).is_less(0.5)

func test_a_person_s_shot_goes_where_aimed_even_wide_of_the_goal() -> void:
	# Arrange: aiming straight up the screen (-z), far from the goal mouth.
	var court := _on_the_ball()
	var me = court.athletes[court.controllers[0]]
	# Act
	court._shoot(me, 0.6, -1.0, Vector3(0, 0, -1))
	court._release(me)
	# Assert: the ball flies mostly along -z, not turned toward the goal (+x).
	var flat: Vector3 = court.ball_velocity
	flat.y = 0
	assert_float(flat.normalized().dot(Vector3(0, 0, -1))).is_greater(0.95)

func test_lofted_pass_goes_to_the_teammate_not_back_to_the_passer() -> void:
	# Arrange: passer gives a lofted pass to a teammate 6 m ahead who was
	# jogging back toward the passer; control moves to the teammate and the
	# passer becomes a bot.
	var court := _on_the_ball()
	var passer = court.athletes[court.controllers[0]]
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and a != passer and not a.keeper)
	var target = mates[0]
	for a in court.athletes:
		if a.team == 1:
			a.node.position = Vector3(-14.0, 0, 8.0)
			a.stun = 5.0
	passer.node.position = Vector3(0.0, 0, 0.0)
	passer.facing = Vector3(1, 0, 0)
	target.node.position = Vector3(6.0, 0, 0.0)
	target.velocity = Vector3(-5.0, 0, 0.0)
	court.ball.position = Vector3(0.4, court.BALL_R, 0.0)
	# Act: lofted pass and simulate until someone controls it.
	court._pass(passer, Vector3(1, 0, 0), true)
	assert_int(int(court.pass_target)).is_equal(target.index)
	assert_int(int(court.controllers[0])).is_equal(target.index)
	for i in 150:
		court._physics_process(1.0 / 60.0)
		if court.owner_index >= 0 and court.owner_index != passer.index:
			break
	# Assert: the teammate received it, never returned to the passer.
	assert_int(court.owner_index).is_equal(target.index)

func test_the_passer_cannot_pick_up_his_own_short_lofted_pass() -> void:
	# Arrange: a short lofted pass with low horizontal speed right next to the
	# passer, even after kick_cool expired.
	var court := _on_the_ball()
	var passer = court.athletes[court.controllers[0]]
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and a != passer and not a.keeper)
	var target = mates[0]
	target.node.position = Vector3(4.0, 0, 0)
	court.owner_index = -1
	court._last_kick_pass = true
	court._pass_t = 0.5
	court.last_kicker = passer.index
	court.last_touch_team = 0
	court.pass_target = target.index
	passer.kick_cool = 0.0
	court.ball.position = passer.node.position + Vector3(0.3, 0.6, 0)
	court.ball_velocity = Vector3(1.8, -1.0, 0)
	# Act
	court._pickups()
	# Assert
	assert_int(court.owner_index).is_equal(-1)

func test_rising_lofted_pass_clears_a_marker_in_front_of_the_passer() -> void:
	# Arrange: a rival stands right in front of the ball as a lofted pass rises.
	var court := _on_the_ball()
	var passer = court.athletes[court.controllers[0]]
	var rival = court.athletes.filter(func(a): return a.team == 1 and not a.keeper)[0]
	rival.node.position = Vector3(0.7, 0, 0)
	rival.facing = Vector3(-1, 0, 0)
	rival.kick_cool = 0.0
	court.owner_index = -1
	court._last_kick_pass = true
	court.last_kicker = passer.index
	court.last_touch_team = 0
	court.ball.position = Vector3(0.4, 0.45, 0)
	court.ball_velocity = Vector3(6.0, 8.5, 0)
	# Act
	court._pickups()
	# Assert: the climbing lofted ball clears the marker at boot height.
	assert_int(court.owner_index).is_equal(-1)

func test_contested_lofted_cross_is_a_balanced_aerial_duel() -> void:
	# Arrange: an attacker and a defender both right under a descending cross.
	var court := _on_the_ball()
	var attacker = court.athletes[court.controllers[0]]
	var defender = court.athletes.filter(func(a): return a.team == 1 and not a.keeper)[0]
	attacker.node.position = Vector3(11.0, 0, 0.4)
	defender.node.position = Vector3(11.0, 0, -0.4)
	var cleared := 0
	for i in 60:
		court.owner_index = -1
		court.last_touch_team = 0
		court.last_kicker = attacker.index
		court._last_kick_pass = true
		court.ball.position = Vector3(11.0, 1.6, 0.0)
		court.ball_velocity = Vector3(4.0, -2.5, 0.0)
		defender.kick_cool = 0.0
		defender.stun = 0.0
		court._think(defender, 1.0 / 60.0)
		if court.last_touch_team == 1:
			cleared += 1
	# Assert: neither 0% nor 100% — genuine aerial duel.
	assert_int(cleared).is_greater(5)
	assert_int(cleared).is_less(50)

func test_keeper_skips_a_free_mate_behind_the_ball() -> void:
	# Arrange: mate 1 free but between the ball and the own goal; mate 2 ahead.
	var options := [{"index": 1, "target": Vector3(-16.8, 0, 2)}, {"index": 2, "target": Vector3(-6, 0, 4)}]
	var rivals := [Vector3(10, 0, 0)]
	# Act
	var choice := PLAYS.keeper_choice(Vector3(-16, 1, 0), options, rivals, false, 1.0)
	# Assert
	assert_int(int(choice.index)).is_equal(2)

func test_keeper_skips_a_mate_right_on_top_of_him() -> void:
	# Arrange: the only mate 2 m ahead of the ball (a short throw into pressure).
	var options := [{"index": 1, "target": Vector3(-14, 0, 0)}]
	# Act / Assert: nobody to throw to; out of time he clears it long instead.
	assert_bool(bool(PLAYS.keeper_choice(Vector3(-16, 1, 0), options, [Vector3(10, 0, 0)], false, 1.0).safe)).is_false()
	var late := PLAYS.keeper_choice(Vector3(-16, 1, 0), options, [Vector3(10, 0, 0)], true, 1.0)
	assert_int(int(late.index)).is_equal(-1)
	assert_bool(bool(late.clear)).is_true()

func test_a_long_throw_needs_more_room_around_the_mate() -> void:
	# Arrange: a rival 3 m from the mate: open for a short throw, not a long one.
	var short := [{"index": 1, "target": Vector3(-10, 0, 0)}]
	var long := [{"index": 1, "target": Vector3(2, 0, 0)}]
	# Act / Assert
	assert_bool(bool(PLAYS.keeper_choice(Vector3(-16, 1, 0), short, [Vector3(-10, 0, 3)], false, 1.0).safe)).is_true()
	assert_bool(bool(PLAYS.keeper_choice(Vector3(-16, 1, 0), long, [Vector3(2, 0, 3)], false, 1.0).safe)).is_false()

func test_keeper_clearance_goes_up_the_field_to_the_emptiest_flank() -> void:
	# Arrange: rivals in the middle and on the left (z < 0).
	var rivals := [Vector3(-1, 0, 0), Vector3(-1, 0, -6)]
	# Act
	var spot := PLAYS.clearance_target(Vector3(-16, 1, 0), rivals, 1.0, 17.0)
	# Assert
	assert_float(spot.x).is_greater(-16.0 + 10.0)
	assert_float(spot.z).is_greater(3.0)
