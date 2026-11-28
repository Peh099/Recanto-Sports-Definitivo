extends GdUnitTestSuite
## Unit tests for the base-game block (sim/athlete_body.gd lanes and window,
## sim/flight.gd deflections), the dead ball that keeps its path after the
## point (flight walls) and the volleyball animation clip choice.
## Expected values follow design/gdd/volei-mecanicas.md §2, §5 and §9.

const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const ANIMATOR := preload("res://game/volleyball/volley_animation.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const DT := 1.0 / 120.0

## A home blocker (team 0, facing −z) in the air at the net.
func _blocker() -> RefCounted:
	var body := BODY.new()
	body.team = 0
	body.facing = Vector3(0, 0, -1)
	body.position = Vector3(0.0, 0.0, 0.6)
	body.velocity.y = 9.0
	body.airborne = true
	return body

## Holds the block button (in the air) for one step; the returned intent
## keeps it held.
func _press_block(body: RefCounted, lane: float) -> RefCounted:
	var intent := BODY.Intent.new()
	intent.lane = lane
	intent.block_held = true
	body.step(DT, intent, 22.0)
	return intent

func test_dead_ball_keeps_rolling_after_its_first_bounce() -> void:
	# Arrange: a dead ball (walls on) dropping fast toward the floor.
	var ball := FLIGHT.new()
	ball.hold(Vector3(0.0, 2.0, 4.0))
	ball.release(Vector3(0.0, -6.0, 5.0))
	ball.walls = true
	# Act
	var after_bounce := Vector3.INF
	for i in 120:
		ball.step(DT)
		if ball.grounded and after_bounce == Vector3.INF:
			after_bounce = ball.position
	# Assert: it went on past the bounce spot instead of stopping there.
	assert_float(ball.position.z - after_bounce.z).is_greater(1.0)

func test_dead_ball_bounces_off_the_arena_wall() -> void:
	var ball := FLIGHT.new()
	ball.hold(Vector3(0.0, 1.0, 14.0))
	ball.release(Vector3(0.0, 2.0, 12.0))
	ball.walls = true
	var half_z := float((TUNING.get_section("bola").paredes as Array)[1])
	for i in 240:
		ball.step(DT)
	assert_float(ball.position.z).is_less_equal(half_z)
	assert_float(ball.velocity.z).is_less_equal(0.0)

func test_block_lane_comes_from_a_d_and_points_to_the_team_right() -> void:
	var body := _blocker()
	_press_block(body, 1.0)
	var center: Vector3 = body.block_center(-1.0)
	assert_bool(body.blocking).is_true()
	assert_float(center.x).is_equal_approx(float(TUNING.get_section("bloqueio").faixa), 0.001)

func test_block_is_not_live_while_the_lane_slides() -> void:
	# Arrange: block in the centre, live after the windup.
	var body := _blocker()
	var intent := _press_block(body, 0.0)
	for i in 20:
		body.step(DT, intent, 22.0)
	assert_bool(body.block_live()).is_true()
	# Act: one change to the left lane.
	intent.lane = -1.0
	body.step(DT, intent, 22.0)
	# Assert: sliding (not live), then live on the new lane; no second change.
	assert_bool(body.block_live()).is_false()
	for i in 40:
		body.step(DT, intent, 22.0)
	assert_bool(body.block_live()).is_true()
	intent.lane = 1.0
	body.step(DT, intent, 22.0)
	assert_float(body.block_center(-1.0).x).is_less(0.0)

func test_block_ends_after_a_touch_and_cannot_restart_in_that_jump() -> void:
	var body := _blocker()
	var intent := _press_block(body, 0.0)
	body.end_block()
	body.step(DT, intent, 22.0)
	assert_bool(body.blocking).is_false()

func test_releasing_the_block_button_lowers_the_arms() -> void:
	var body := _blocker()
	var intent := _press_block(body, 0.0)
	assert_bool(body.blocking).is_true()
	intent.block_held = false
	body.step(DT, intent, 22.0)
	assert_bool(body.blocking).is_false()

func test_block_held_before_take_off_raises_the_arms_in_the_air() -> void:
	# Arrange: on the floor, charging the jump with the block button held.
	var body := BODY.new()
	body.team = 0
	body.facing = Vector3(0, 0, -1)
	var intent := BODY.Intent.new()
	intent.jump_held = true
	intent.block_held = true
	for i in 30:
		body.step(DT, intent, 22.0)
	assert_bool(body.blocking).is_false()
	# Act: release the jump (take-off), keep the block held.
	intent.jump_held = false
	body.step(DT, intent, 22.0)
	body.step(DT, intent, 22.0)
	# Assert
	assert_bool(body.airborne).is_true()
	assert_bool(body.blocking).is_true()

func test_centred_block_of_a_hard_spike_is_stuffed_toward_the_aim() -> void:
	# Arrange: hard spike (power 1.0) from the far side hitting the block centre.
	var ball := FLIGHT.new()
	ball.launch(KIND.SPIKE, Vector3(0.0, 3.2, -1.0), Vector3(0.0, 0.0, 6.0), 1.0)
	var center := Vector3(0.0, 2.6, 0.25)
	ball.position = center
	# Act
	var style: String = ball.block_deflect(center, Vector3(1.0, 0.0, -4.0), 0.0, KIND.SPIKE)
	# Assert: back over the net toward the aim.
	assert_str(style).is_equal("stuff")
	assert_float(ball.velocity.z).is_less(0.0)

func test_off_centre_block_is_tooled_and_keeps_going() -> void:
	var ball := FLIGHT.new()
	ball.launch(KIND.SPIKE, Vector3(0.0, 3.2, -1.0), Vector3(0.0, 0.0, 6.0), 1.0)
	var center := Vector3(0.0, 2.6, 0.25)
	ball.position = center + Vector3(0.8, 0.0, 0.0)
	var style: String = ball.block_deflect(center, Vector3(0.0, 0.0, -4.0), 0.0, KIND.SPIKE)
	assert_str(style).is_equal("tool")
	assert_float(ball.velocity.z).is_greater(0.0)
	assert_float(ball.velocity.y).is_greater(2.0)

func test_soft_attack_into_the_block_drops_dead() -> void:
	var ball := FLIGHT.new()
	ball.launch(KIND.SPIKE, Vector3(0.0, 3.2, -1.0), Vector3(0.0, 0.0, 6.0), 0.3)
	var center := Vector3(0.0, 2.6, 0.25)
	ball.position = center
	var style: String = ball.block_deflect(center, Vector3(0.0, 0.0, -6.0), 0.0, KIND.SPIKE)
	var dead: Dictionary = TUNING.get_section("bloqueio").morta
	assert_str(style).is_equal("soft")
	assert_float(Vector2(ball.velocity.x, ball.velocity.z).length()).is_less_equal(float(dead.max) + 0.01)

func test_broken_block_lets_the_spike_through_and_down() -> void:
	var ball := FLIGHT.new()
	ball.launch(KIND.SPIKE, Vector3(0.0, 3.2, -1.0), Vector3(0.0, 0.0, 6.0), 1.0)
	var before := Vector2(ball.velocity.x, ball.velocity.z).length()
	ball.power_through()
	assert_float(Vector2(ball.velocity.x, ball.velocity.z).length()).is_less(before)
	assert_float(ball.velocity.y).is_less(0.0)

func test_blocking_on_several_jumps_never_knocks_down() -> void:
	# A bot blocks on several jumps in a row and stays on its feet.
	var body := _blocker()
	for jump in 3:
		body.position = Vector3(0.0, 0.0, 0.6)
		body.velocity = Vector3(0, 9.0, 0)
		body.airborne = true
		var intent := _press_block(body, 0.0)
		while body.airborne:
			body.step(DT, intent, 22.0)
	assert_float(body.down).is_equal(0.0)

## Minimal seat for the animator: body, intent, action.
class FakeSeat:
	var id := 0
	var body: RefCounted
	var intent: RefCounted
	var motion = null
	var action := ""
	var action_time := 0.0

func _seat() -> FakeSeat:
	var s := FakeSeat.new()
	s.body = BODY.new()
	s.intent = BODY.Intent.new()
	return s

func test_animator_crouches_while_charging_the_jump() -> void:
	var s := _seat()
	s.intent.jump_held = true
	for i in 30:
		s.body.step(DT, s.intent, 22.0)
	assert_str(ANIMATOR.new().pose(s)[0]).is_equal("charge")

func test_animator_plays_the_side_dive_and_the_block() -> void:
	var animator := ANIMATOR.new()
	var s := _seat()
	s.body.endless_stamina = true
	s.body.facing = Vector3(0, 0, -1)
	s.body.start_dive(Vector3(1, 0, 0))  # +x is the right of an athlete facing −z
	assert_str(animator.pose(s)[0]).is_equal("dive_r")
	var b := _seat()
	b.body = _blocker()
	_press_block(b.body, 0.0)
	assert_str(animator.pose(b)[0]).is_equal("block")

func test_animator_one_shot_phase_follows_the_clip_length() -> void:
	var s := _seat()
	s.action = "spike"
	s.action_time = 0.3
	var pose: Array = ANIMATOR.new().pose(s)
	assert_str(pose[0]).is_equal("spike")
	assert_float(float(pose[1])).is_equal_approx(0.5, 0.001)

func test_moving_blocker_absorbs_landing_before_resuming_stride() -> void:
	var animator := ANIMATOR.new()
	var s := _seat()
	s.body.velocity = Vector3(4.0, 0.0, 0.0)
	s.intent.move = Vector2.RIGHT
	s.action = "land"
	s.action_time = 0.04
	assert_str(animator.pose(s)[0]).is_equal("land")
	s.action_time = 0.14
	assert_str(animator.pose(s)[0]).is_equal("jog")

func test_replay_interpolates_landing_phase_without_advancing_the_transition() -> void:
	var replay := preload("res://game/volleyball/volley_replay.gd").new()
	var fall := {"pos": Vector3.UP, "facing": Vector3.FORWARD, "clip": "jump_fall", "phase": -1.0, "grounded": false}
	var land := {"pos": Vector3.ZERO, "facing": Vector3.FORWARD, "clip": "land", "phase": 0.0, "grounded": true}
	var absorb := land.duplicate()
	absorb.phase = 0.2
	replay.record(0.0, Vector3.ZERO, [fall])
	replay.record(0.02, Vector3.ZERO, [land])
	replay.record(0.04, Vector3.ZERO, [absorb])
	assert_bool(replay.start(0.0, 0.04, 0.5)).is_true()
	replay.advance(0.02)
	assert_str(replay.current().seats[0].clip).is_equal("jump_fall")
	replay.advance(0.04)
	assert_str(replay.current().seats[0].clip).is_equal("land")
	assert_float(replay.current().seats[0].phase).is_equal_approx(0.1, 0.001)
	replay.advance(0.04)
	assert_float(replay.current().seats[0].phase).is_equal_approx(0.2, 0.001)
