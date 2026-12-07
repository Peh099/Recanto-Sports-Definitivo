extends GdUnitTestSuite
## Unit tests for the volleyball rules: launch solver (sim/flight.gd), referee
## (sim/referee.gd) and touch/block resolution (sim/contact.gd).
## Expected values follow design/gdd/volei-mecanicas.md.

const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const REFEREE := preload("res://game/volleyball/sim/referee.gd")
const CONTACT := preload("res://game/volleyball/sim/contact.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const DT := 1.0 / 120.0

## Simulates until the ball first touches the floor; returns where.
func _land(ball: RefCounted) -> Vector3:
	for i in 2400:
		ball.step(DT)
		if ball.grounded:
			return ball.position
	return Vector3.INF

func test_bump_lands_on_target_same_side() -> void:
	var ball := FLIGHT.new()
	ball.launch(KIND.BUMP, Vector3(1.0, 0.8, 6.0), Vector3(-1.0, 0.0, 2.0), 0.6)
	var at := _land(ball)
	assert_float(Vector2(at.x, at.z).distance_to(Vector2(-1.0, 2.0))).is_less(0.15)

func test_serve_clears_net_and_lands_across() -> void:
	var ball := FLIGHT.new()
	ball.launch(KIND.BUMP, Vector3(1.5, 1.0, 9.8), Vector3(0.0, 0.0, -5.0), 0.5, {"serve": true})
	var at := _land(ball)
	assert_float(at.z).is_less(0.0)
	assert_str(ball.net_event).is_empty()

func test_spike_is_faster_than_bump() -> void:
	var spike := FLIGHT.new()
	spike.launch(KIND.SPIKE, Vector3(0, 3.0, 1.0), Vector3(0, 0, -6.0), 0.9)
	var bump := FLIGHT.new()
	bump.launch(KIND.BUMP, Vector3(0, 1.0, 1.0), Vector3(0, 0, -6.0), 0.9)
	assert_float(spike.velocity.length()).is_greater(bump.velocity.length())

func test_spike_sets_lock_window() -> void:
	var spike := FLIGHT.new()
	spike.launch(KIND.SPIKE, Vector3(0, 3.0, 1.0), Vector3(0, 0, -7.0), 1.0)
	assert_float(spike.spike_lock).is_greater_equal(0.5)

func test_low_ball_into_net_is_caught_back() -> void:
	var ball := FLIGHT.new()
	ball.hold(Vector3(0, 1.2, 1.0))
	ball.release(Vector3(0, 0.5, -8.0))
	var events := []
	for i in 120:
		ball.step(DT)
		if ball.net_event != "":
			events.append(ball.net_event)
	assert_array(events).contains(["catch"])
	assert_float(ball.position.z).is_greater(0.0)

func test_crossing_outside_antenna_is_flagged() -> void:
	var ball := FLIGHT.new()
	ball.hold(Vector3(5.5, 3.0, 1.0))
	ball.release(Vector3(0, 0, -6.0))
	for i in 60:
		ball.step(DT)
	assert_bool(ball.crossed_outside).is_true()

func test_line_ball_is_in() -> void:
	var ref := REFEREE.new()
	assert_bool(ref.is_in(Vector3(4.5 + 0.2, 0, 0), 0.26)).is_true()
	assert_bool(ref.is_in(Vector3(4.5 + 0.4, 0, 0), 0.26)).is_false()

func test_ball_landing_in_loses_that_side() -> void:
	var ref := REFEREE.new()
	ref.new_rally(false)
	ref.on_land(Vector3(0, 0, 3.0), 0.26)
	assert_array(ref.score).is_equal([0, 1])

func test_ball_out_loses_last_toucher() -> void:
	var ref := REFEREE.new()
	ref.new_rally(false)
	ref.on_touch(5, 1, KIND.SPIKE)
	ref.on_land(Vector3(0, 0, 14.0), 0.26)
	assert_array(ref.score).is_equal([1, 0])

func test_fourth_touch_is_fault() -> void:
	var ref := REFEREE.new()
	ref.new_rally(false)
	ref.on_touch(1, 0, KIND.BUMP)
	ref.on_touch(2, 0, KIND.SET)
	ref.on_touch(3, 0, KIND.BUMP)
	assert_str(ref.check_touch(1, 0, KIND.SPIKE, false, false)).is_equal("quatro toques")

func test_same_player_twice_is_fault_but_block_resets() -> void:
	var ref := REFEREE.new()
	ref.new_rally(false)
	ref.on_touch(1, 0, KIND.BUMP)
	assert_str(ref.check_touch(1, 0, KIND.SET, false, false)).is_equal("dois toques")
	ref.on_touch(1, 0, KIND.BLOCK)
	assert_int(ref.touches).is_equal(0)
	assert_str(ref.check_touch(1, 0, KIND.BUMP, false, false)).is_empty()

func test_attacking_the_serve_is_fault() -> void:
	var ref := REFEREE.new()
	ref.new_rally(false)
	ref.serving_team = 0
	ref.on_serve(1)
	ref.on_cross(1)
	assert_str(ref.check_touch(4, 1, KIND.SPIKE, true, false)).is_equal("ataque no saque")

func test_set_needs_two_point_lead_and_switches_server() -> void:
	var ref := REFEREE.new()
	ref.points_to_win = 7
	ref.score = [6, 6]
	ref.new_rally(false)
	ref.award(0, "x")
	assert_array(ref.sets).is_equal([0, 0])
	ref.new_rally(false)
	ref.award(0, "x")
	assert_array(ref.sets).is_equal([1, 0])
	assert_int(ref.serving_team).is_equal(1)

func test_rotation_server_is_last_slot() -> void:
	var ref := REFEREE.new()
	ref.rotation = [[0, 1, 2], [3, 4, 5]]
	ref.first_serve = false
	ref.serving_team = 1
	assert_int(ref.server_of(1)).is_equal(5)
	ref.new_rally(true)
	assert_int(ref.server_of(1)).is_equal(4)

func test_perfect_window_never_breaks_block() -> void:
	assert_bool(CONTACT.block_breaks(1.3, 0.2, 0.2, 4.6)).is_false()

func test_spike_against_block_facing_always_breaks() -> void:
	assert_bool(CONTACT.block_breaks(0.3, -0.5, 0.1, 0.0)).is_true()

func test_late_powerful_offline_spike_breaks_block() -> void:
	assert_bool(CONTACT.block_breaks(1.0, 0.5, 0.7, 4.6)).is_true()
	assert_bool(CONTACT.block_breaks(0.7, 0.5, 0.7, 4.6)).is_false()

func test_spike_at_apex_is_perfect() -> void:
	var result := CONTACT.spike_power(0.4, 0.0, 0.2, false, false)
	assert_float(result[0]).is_equal(1.0)
	assert_bool(result[1]).is_true()

func test_receive_quality_drops_with_speed_and_heat() -> void:
	var calm := CONTACT.receive_quality(0.0, 5.9, 5.0, false, false)
	var rushed := CONTACT.receive_quality(5.9, 5.9, 18.0, false, false)
	assert_float(calm).is_equal(1.0)
	assert_float(rushed).is_less(0.3)

func test_auto_kind_by_height_and_side() -> void:
	assert_int(CONTACT.auto_kind(true, true, 2.4, 0.6, false)).is_equal(KIND.SPIKE)
	assert_int(CONTACT.auto_kind(true, true, 1.5, 0.5, false)).is_equal(KIND.DUMP)
	assert_int(CONTACT.auto_kind(true, false, 1.0, 0.0, false)).is_equal(KIND.BUMP)
	assert_int(CONTACT.auto_kind(false, true, 2.5, 0.6, false)).is_equal(KIND.BLOCK)
	assert_int(CONTACT.auto_kind(false, false, 1.0, 0.0, false)).is_equal(-1)

func test_weak_long_bump_still_reaches_target() -> void:
	# A rushed receive (low power, short flight) aimed deep across the court
	# must stretch its flight to respect the speed cap, not fall short.
	var ball := FLIGHT.new()
	ball.launch(KIND.BUMP, Vector3(0.0, 0.9, 8.0), Vector3(2.0, 0.0, -7.0), 0.1)
	var at := _land(ball)
	assert_float(Vector2(at.x, at.z).distance_to(Vector2(2.0, -7.0))).is_less(0.3)

func test_dive_toward_ball_stops_on_its_spot() -> void:
	var body := BODY.new()
	body.endless_stamina = true
	var intent := BODY.Intent.new()
	intent.dive = true
	intent.dive_to = Vector3(2.0, 0.0, 5.0)
	intent.aim = Vector3(0.0, 0.0, -6.0)
	body.position = Vector3(0.0, 0.0, 5.0)
	body.step(DT, intent, 22.0)
	intent.dive = false
	for i in 120:
		body.step(DT, intent, 22.0)
	# Slides toward the ball (+x), not toward the aim, and does not pass it.
	assert_float(body.position.x).is_between(1.4, 2.0)
	assert_float(absf(body.position.z - 5.0)).is_less(0.2)

func test_spike_at_jump_apex_is_perfect_and_strongest() -> void:
	var apex: Array = CONTACT.spike_power(0.3, 3.0, 0.1, false, false)
	var rising: Array = CONTACT.spike_power(0.3, 3.0, 5.0, false, false)
	assert_bool(bool(apex[1])).is_true()
	assert_bool(bool(rising[1])).is_false()
	assert_float(float(apex[0])).is_greater(float(rising[0]))

func test_overdriven_spike_is_faster_by_its_power() -> void:
	var normal := FLIGHT.new()
	normal.launch(KIND.SPIKE, Vector3(0.0, 3.4, 1.2), Vector3(1.0, 0.0, -7.0), 1.0)
	var combo := FLIGHT.new()
	combo.launch(KIND.SPIKE, Vector3(0.0, 3.4, 1.2), Vector3(1.0, 0.0, -7.0), 1.2)
	var ratio: float = Vector2(combo.velocity.x, combo.velocity.z).length() / Vector2(normal.velocity.x, normal.velocity.z).length()
	assert_float(ratio).is_between(1.15, 1.25)

func test_only_assisted_spikes_are_lifted_over_the_net() -> void:
	# A low, hard spike from right at the net toward a short target.
	var from := Vector3(0.0, 2.3, 0.8)
	var player := FLIGHT.new()
	player.launch(KIND.SPIKE, from, Vector3(0.0, 0.0, -3.0), 1.0)
	var bot := FLIGHT.new()
	bot.launch(KIND.SPIKE, from, Vector3(0.0, 0.0, -3.0), 1.0, {"clear": true})
	assert_float(_height_at_net(bot)).is_greater_equal(float(TUNING.get_section("rede").altura) + bot.radius())
	assert_float(_height_at_net(player)).is_less(_height_at_net(bot))

func _height_at_net(ball: RefCounted) -> float:
	var t: float = absf(ball.position.z) / absf(ball.velocity.z)
	return ball.position.y + ball.velocity.y * t - 0.5 * ball.gravity() * t * t

func test_jump_rise_matches_the_simulated_jump() -> void:
	var body := BODY.new()
	var intent := BODY.Intent.new()
	var predicted: Vector2 = body.jump_rise(11.2)
	body.velocity.y = 11.2
	body.airborne = true
	var t := 0.0
	var top := 0.0
	while body.velocity.y > 0.0:
		body.step(DT, intent, 22.0)
		t += DT
		top = maxf(top, body.position.y)
	assert_float(absf(t - predicted.x)).is_less(0.03)
	assert_float(absf(top - predicted.y)).is_less(0.08)

func test_serve_zone_never_invades_the_court_and_foot_fault_calls_any_line_touch() -> void:
	var sv: Dictionary = TUNING.get_section("saque")
	assert_float(float(sv.zona_tolerancia)).is_equal(0.0)
	var ref := REFEREE.new()
	ref.new_rally(false)
	# Inside court, on the endline, and toes reaching the endline are all faults.
	assert_bool(ref.foot_fault(8.5)).is_true()
	assert_bool(ref.foot_fault(9.0)).is_true()
	assert_bool(ref.foot_fault(9.025)).is_true()
	assert_bool(ref.foot_fault(9.12)).is_true()
	assert_bool(ref.foot_fault(-9.0)).is_true()
	# Standing clearly behind the endline is legal.
	assert_bool(ref.foot_fault(9.25)).is_false()
	assert_bool(ref.foot_fault(-9.8)).is_false()
	# Foot fault by serving team 0 awards the point to team 1.
	ref.fault(0, "pé na linha")
	assert_array(ref.score).is_equal([0, 1])
