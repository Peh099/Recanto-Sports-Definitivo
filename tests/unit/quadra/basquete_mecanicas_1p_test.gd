extends GdUnitTestSuite
## First-person basketball mechanics (game/basketball/mecanicas_1p.gd): the
## dribble drawn in the player's view, the shot held in both hands, the
## charged jump, the shot's power window (the arc meter) and the aimed poke.

const MEC := preload("res://game/basketball/mecanicas_1p.gd")
const GRAVITY := 9.81
const RIM := Vector3(0.0, 3.05, 11.0)

## The game's shot launch, simplified: power sets the pace and the lift
## (mecanicas_1p.gd shot_lift, the game's own arc).
func _launch(aim: Vector3) -> Callable:
	return func(power: float) -> Vector3:
		var speed := lerpf(6.2, 14.5, power)
		return (aim.normalized() + Vector3.UP * MEC.shot_lift(power)).normalized() * speed

## Aim straight at the rim from [param from].
func _aim_at_rim(from: Vector3) -> Vector3:
	return (RIM - from).normalized()

func test_a_flat_ball_comes_down_too_shallow_and_a_lofted_one_steep_enough() -> void:
	# Arrange
	var from := Vector3(0.0, 1.5, 6.0)
	# Act
	var flat := MEC.entry_angle(from, Vector3(0, 5.6, 8.0), RIM, GRAVITY)
	var lofted := MEC.entry_angle(from, Vector3(0, 8.0, 4.2), RIM, GRAVITY)
	# Assert
	assert_float(flat).is_less(MEC.min_entry_angle())
	assert_float(lofted).is_greater(MEC.min_entry_angle())

# ---------------------------------------------------------- dribble view ---
func test_the_dribble_is_drawn_low_on_the_hands_side_and_leaves_the_view_on_the_floor() -> void:
	# Act
	var top := MEC.view_dribble(1.0, 1.0)
	var floor := MEC.view_dribble(0.0, 1.0)
	var left := MEC.view_dribble(1.0, -1.0)
	# Assert
	assert_float(top.x).is_greater(0.0)
	assert_float(left.x).is_less(0.0)
	assert_float(top.y).is_less(0.0)
	assert_float(floor.y).is_less(top.y)
	assert_float(top.z).is_less(0.0)

func test_crossing_over_carries_the_ball_across_the_middle_of_the_view() -> void:
	assert_float(absf(MEC.view_dribble(1.0, 0.0).x)).is_less(0.001)

func test_the_free_hand_guards_on_the_other_side() -> void:
	assert_float(MEC.view_guard(-1.0).x).is_less(0.0)
	assert_float(MEC.view_guard(1.0).x).is_greater(0.0)

func test_the_shot_rises_from_the_chest_to_the_set_point_near_the_middle() -> void:
	# Act
	var chest := MEC.view_shot(0.0, 1.0)
	var set_point := MEC.view_shot(1.0, 1.0)
	# Assert
	assert_float(set_point.y).is_greater(chest.y)
	assert_float(absf(set_point.x)).is_less(0.2)

# ----------------------------------------------------------- charged jump ---
func test_a_tap_jumps_lower_than_a_full_charge_and_more_holding_never_jumps_lower() -> void:
	# Act
	var tap := MEC.jump_factor(0.05)
	var half := MEC.jump_factor(MEC.jump_full_charge() * 0.5)
	var full := MEC.jump_factor(MEC.jump_full_charge())
	var longer := MEC.jump_factor(MEC.jump_full_charge() * 3.0)
	# Assert
	assert_float(tap).is_less(1.0)
	assert_float(full).is_greater(1.0)
	assert_float(half).is_between(tap, full)
	assert_float(longer).is_equal_approx(full, 0.0001)

# ------------------------------------------------------------- shot window ---
func test_a_long_ball_misses_long_and_a_weak_one_misses_short() -> void:
	# Arrange
	var from := Vector3(0.0, 2.0, 5.0)
	var aim := _aim_at_rim(from)
	# Act
	var weak := MEC.landing_error(from, _launch(aim).call(0.0), RIM, GRAVITY)
	var strong := MEC.landing_error(from, _launch(aim).call(1.0), RIM, GRAVITY)
	# Assert
	assert_float(weak).is_less(0.0)
	assert_float(strong).is_greater(0.0)

func test_farther_from_the_rim_the_window_asks_for_more_power() -> void:
	# Arrange
	var near := Vector3(0.0, 2.0, 7.5)
	var far := Vector3(0.0, 2.0, 4.0)
	# Act
	var near_span := MEC.shot_window(_launch(_aim_at_rim(near)), near, RIM, GRAVITY, 0.2)
	var far_span := MEC.shot_window(_launch(_aim_at_rim(far)), far, RIM, GRAVITY, 0.2)
	# Assert
	assert_bool(near_span.is_empty()).is_false()
	assert_bool(far_span.is_empty()).is_false()
	assert_float(float(far_span.best)).is_greater(float(near_span.best))
	assert_float(float(near_span.lo)).is_less_equal(float(near_span.best))
	assert_float(float(near_span.hi)).is_greater_equal(float(near_span.best))

func test_a_ball_aimed_away_from_the_rim_has_no_window() -> void:
	# Arrange: aiming straight back, away from the rim.
	var from := Vector3(0.0, 2.0, 5.0)
	# Act
	var span := MEC.shot_window(_launch(Vector3(0, 0.5, -1).normalized()), from, RIM, GRAVITY, 0.2)
	# Assert
	assert_bool(span.is_empty()).is_true()

func test_the_green_band_surrounds_the_power_that_reaches_the_rim() -> void:
	# Arrange
	var from := Vector3(0.0, 2.0, 6.0)
	# Act
	var zone := MEC.shot_zone(_launch(_aim_at_rim(from)), from, RIM, GRAVITY, 1.0)
	# Assert
	assert_bool(zone.is_empty()).is_false()
	assert_float(float(zone.lo)).is_less(float(zone.best))
	assert_float(float(zone.hi)).is_greater(float(zone.best))
	assert_float(float(zone.hi) - float(zone.lo)).is_greater(0.08)

func test_a_shot_let_go_in_the_band_flies_with_the_best_power_and_outside_it_does_not() -> void:
	# Arrange
	var zone := {"best": 0.5, "lo": 0.44, "hi": 0.56}
	# Act / Assert
	assert_float(MEC.snap_power(0.46, zone)).is_equal(0.5)
	assert_float(MEC.snap_power(0.70, zone)).is_equal(0.70)
	assert_float(MEC.snap_power(0.30, {})).is_equal(0.30)

func test_technique_widens_the_window() -> void:
	assert_float(MEC.shot_slack(1.3)).is_greater(MEC.shot_slack(1.0))
	assert_float(MEC.shot_slack(0.8)).is_less(MEC.shot_slack(1.0))

# ------------------------------------------------------------------ poke ---
func test_a_poke_aimed_at_the_ball_counts_and_one_aimed_away_does_not() -> void:
	# Arrange
	var eye := Vector3(0.0, 1.6, 0.0)
	var ball := Vector3(0.2, 0.7, -0.9)
	# Act
	var on_ball := MEC.poke_aimed(eye, ball - eye, ball)
	var away := MEC.poke_aimed(eye, Vector3(0, 0, -1), ball)
	# Assert
	assert_bool(on_ball).is_true()
	assert_bool(away).is_false()

# ------------------------------------------------------- spin and weight ---
func test_a_shot_spins_backward_the_top_turning_toward_the_shooter() -> void:
	# Arrange: a shot flying forward (-z).
	var velocity := Vector3(0, 4, -8)
	# Act
	var omega := MEC.spin(velocity, "shot", 0.23)
	var top_moves := omega.cross(Vector3.UP)
	# Assert: the top of the ball moves back (+z), against the flight.
	assert_float(top_moves.z).is_greater(0.0)

func test_a_ball_rolling_on_the_floor_turns_the_way_it_goes() -> void:
	# Arrange
	var velocity := Vector3(0, 0, -3)
	# Act
	var omega := MEC.spin(velocity, "roll", 0.23)
	var top_moves := omega.cross(Vector3.UP)
	# Assert: the top runs ahead (-z) at the rolling speed.
	assert_float(top_moves.z).is_less(0.0)
	assert_float(omega.length() * 0.23).is_equal_approx(3.0, 0.001)

func test_a_resting_ball_does_not_spin() -> void:
	assert_vector(MEC.spin(Vector3.ZERO, "shot", 0.23)).is_equal(Vector3.ZERO)

func test_a_pass_leaves_quick_and_harder_the_longer_it_is_held() -> void:
	assert_float(MEC.pass_speed(0.0)).is_greater(10.0)
	assert_float(MEC.pass_speed(0.72)).is_greater(MEC.pass_speed(0.1))

func test_the_ball_is_heavier_than_plain_gravity() -> void:
	assert_float(MEC.ball_gravity()).is_greater(GRAVITY)

func test_the_defensive_stance_shows_both_hands_wide_and_low() -> void:
	# Act
	var left := MEC.view_defense(-1.0)
	var right := MEC.view_defense(1.0)
	# Assert
	assert_float(left.x).is_less(-0.2)
	assert_float(right.x).is_greater(0.2)
	assert_float(right.y).is_less(0.0)

func test_higher_forca_reaches_the_rim_from_farther_out() -> void:
	# Arrange: a deep heave from well behind half-court (14.5 m away).
	var from := Vector3(0.0, 2.0, -3.5)
	var aim := _aim_at_rim(from)
	var weak_launch := func(power: float) -> Vector3:
		var speed := MEC.shot_launch_speed(power, 0.88)
		return (aim + Vector3.UP * MEC.shot_lift(power)).normalized() * speed
	var strong_launch := func(power: float) -> Vector3:
		var speed := MEC.shot_launch_speed(power, 1.15)
		return (aim + Vector3.UP * MEC.shot_lift(power)).normalized() * speed
	# Act
	var weak_zone := MEC.shot_zone(weak_launch, from, RIM, GRAVITY, 1.0)
	var strong_zone := MEC.shot_zone(strong_launch, from, RIM, GRAVITY, 1.0)
	# Assert: weak athlete cannot reach the rim even at full power; strong athlete can.
	assert_bool(weak_zone.is_empty()).is_true()
	assert_bool(strong_zone.is_empty()).is_false()
	assert_float(MEC.pass_speed(0.5, 1.15)).is_greater(MEC.pass_speed(0.5, 0.88))

func test_lower_tecnica_has_more_dispersion_and_narrower_green_band() -> void:
	# Arrange
	var from := Vector3(0.0, 2.0, 5.0)
	var aim := _aim_at_rim(from)
	# Act
	var low_disp := MEC.shot_dispersion(0.88, 6.0)
	var high_disp := MEC.shot_dispersion(1.15, 6.0)
	var low_zone := MEC.shot_zone(_launch(aim), from, RIM, GRAVITY, 0.88)
	var high_zone := MEC.shot_zone(_launch(aim), from, RIM, GRAVITY, 1.15)
	# Assert
	assert_float(float(low_disp.angle)).is_greater(float(high_disp.angle) * 5.0)
	assert_float(float(low_disp.speed)).is_greater(float(high_disp.speed) * 5.0)
	assert_float(float(high_zone.hi) - float(high_zone.lo)).is_greater(float(low_zone.hi) - float(low_zone.lo))

func test_dribble_hand_clearance_pushes_palm_wrist_and_fingertips_outside_ball() -> void:
	# Arrange: hand accidentally placed too close to the ball so fingertips penetrate.
	var ball := Vector3(0.26, -0.33, -0.66)
	var radius := 0.23
	var clearance := 0.036
	var surface := Vector3(0.12, 0.96, 0.25).normalized()
	var palm_normal := -surface
	var grip_axis := Vector3(-0.10, 0.0, -1.0).slide(surface).normalized()
	var clipped_palm := ball + Vector3(0.0, 0.19, 0.14)
	# Act
	var safe_palm := MEC.keep_hand_outside_ball(clipped_palm, grip_axis, palm_normal, ball, radius, clearance)
	# Assert: palm, wrist, and fingertips are all strictly outside ball_radius + clearance.
	var min_r := radius + clearance - 0.001
	assert_float(safe_palm.distance_to(ball)).is_greater_equal(min_r)
	assert_float((safe_palm - grip_axis * 0.070).distance_to(ball)).is_greater_equal(min_r)
	assert_float((safe_palm + grip_axis * 0.094 + palm_normal * 0.016).distance_to(ball)).is_greater_equal(min_r)

func test_dribble_hand_clearance_leaves_already_clear_hand_untouched() -> void:
	var ball := Vector3(0.26, -0.60, -0.68)
	var surface := Vector3(0.10, 0.96, 0.25).normalized()
	var grip_axis := Vector3(0.0, 0.0, -1.0).slide(surface).normalized()
	var far_palm := ball + surface * 0.45
	var result := MEC.keep_hand_outside_ball(far_palm, grip_axis, -surface, ball, 0.23, 0.036)
	assert_vector(result).is_equal_approx(far_palm, Vector3(0.0001, 0.0001, 0.0001))
