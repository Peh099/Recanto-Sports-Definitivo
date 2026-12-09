extends GdUnitTestSuite
## Unit tests for the volleyball feel adjustments of 2026-11-17: spike
## reaction time, short dive, set to the human attacker, jump meter and the
## instant replay buffer. Expected values follow design/gdd/volei-mecanicas.md.

const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const BOT := preload("res://game/volleyball/sim/volley_bot.gd")
const REPLAY := preload("res://game/volleyball/volley_replay.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const DT := 1.0 / 120.0

## Seconds until the ball first touches the floor.
func _flight_time(ball: RefCounted) -> float:
	var t := 0.0
	for i in 2400:
		ball.step(DT)
		t += DT
		if ball.grounded:
			return t
	return INF

func test_strongest_spike_leaves_reaction_time_of_at_least_0_5_s() -> void:
	# Arrange: perfect spike with combo (power 1.2) from the net to mid court.
	var ball := FLIGHT.new()
	# Act
	ball.launch(KIND.SPIKE, Vector3(0.0, 3.2, 1.0), Vector3(1.0, 0.0, -6.0), 1.2)
	# Assert
	assert_float(_flight_time(ball)).is_greater_equal(0.5)

func test_spike_still_travels_downward_and_faster_than_10_m_s() -> void:
	var ball := FLIGHT.new()
	ball.launch(KIND.SPIKE, Vector3(0.0, 3.2, 1.0), Vector3(1.0, 0.0, -6.0), 1.0)
	assert_float(ball.velocity.y).is_less(0.0)
	assert_float(ball.velocity.length()).is_greater(10.0)

## 2026-12-09: the dive goes a little farther (was under 2.5 m, ~2.1 m).
func test_dive_slides_2_3_to_2_8_m_and_stops_dead() -> void:
	# Arrange: a full-strength dive toward the aim (no ball target).
	var body := BODY.new()
	body.endless_stamina = true
	body.position = Vector3(0.0, 0.0, 6.0)
	var intent := BODY.Intent.new()
	intent.dive = true
	intent.aim = Vector3(5.0, 0.0, 6.0)
	# Act
	body.step(DT, intent, 22.0)
	intent.dive = false
	while body.diving > 0.0:
		body.step(DT, intent, 22.0)
	var end_x := body.position.x
	for i in 60:
		body.step(DT, intent, 22.0)
	# Assert
	assert_float(end_x).is_between(2.3, 2.8)
	assert_float(body.position.x - end_x).is_less(0.02)

func test_bot_set_lands_where_the_human_attacker_stands() -> void:
	# Arrange: bot setter on the home side (+z), human at (2.0, 0, 3.0).
	var brain := BOT.new(0, "normal", 1)
	var human := BODY.new()
	human.position = Vector3(2.0, 0.0, 3.0)
	var setter := BODY.new()
	setter.position = Vector3(-1.0, 0.0, 2.0)
	var world := {"members": [{"id": 0, "body": human, "traits": {}, "human": true},
		{"id": 1, "body": setter, "traits": {}, "human": false}], "half_width": 4.5, "half_length": 9.0, "clock": 0.0}
	# Act
	var choice: Dictionary = brain.touch_choice(2, {"id": 1, "traits": {}, "body": setter}, world)
	var ball := FLIGHT.new()
	ball.launch(KIND.SET, setter.position + Vector3.UP * 1.0, choice.target, float(choice.power), choice.options)
	var cfg: Dictionary = TUNING.get_section("bots").levantamento_jogador
	for i in roundi(float(cfg.tempo) / DT):
		ball.step(DT)
	# Assert: after the set's hang time the ball is over the player at altura.
	assert_int(int(choice.kind)).is_equal(KIND.SET)
	assert_float(Vector2(ball.position.x - 2.0, ball.position.z - 3.0).length()).is_less(0.2)
	assert_float(absf(ball.position.y - float(cfg.altura))).is_less(0.2)

func test_bot_set_without_human_mate_keeps_the_old_target() -> void:
	var brain := BOT.new(0, "normal", 1)
	var mate := BODY.new()
	mate.position = Vector3(2.0, 0.0, 6.0)
	var setter := BODY.new()
	var world := {"members": [{"id": 0, "body": mate, "traits": {}, "human": false},
		{"id": 1, "body": setter, "traits": {}, "human": false}], "half_width": 4.5, "half_length": 9.0, "clock": 0.0}
	var choice: Dictionary = brain.touch_choice(2, {"id": 1, "traits": {}, "body": setter}, world)
	assert_float(absf(choice.target.x)).is_less_equal(0.8)
	assert_bool(choice.options.has("set_time")).is_false()

func test_jump_meter_fills_and_shows_the_bam_window() -> void:
	# Arrange
	var body := BODY.new()
	var intent := BODY.Intent.new()
	intent.jump_held = true
	var full_at := float(TUNING.get_section("atleta").pulo_carga)
	var bam: Array = TUNING.get_section("atleta").bam
	# Act + Assert: half charge, then full, then inside the BAM window.
	for i in roundi(full_at * 0.5 / DT):
		body.step(DT, intent, 22.0)
	var half: Dictionary = body.jump_meter()
	assert_bool(half.charging).is_true()
	assert_float(float(half.charge)).is_between(0.4, 0.6)
	assert_bool(half.bam).is_false()
	for i in roundi((full_at * 0.5 + (float(bam[0]) + float(bam[1])) * 0.5) / DT):
		body.step(DT, intent, 22.0)
	var window: Dictionary = body.jump_meter()
	assert_float(float(window.charge)).is_equal(1.0)
	assert_bool(window.bam).is_true()

func test_replay_keeps_only_the_last_seconds() -> void:
	var replay := REPLAY.new()
	replay.keep = 2.0
	for i in 100:
		replay.record(i * 0.1, Vector3.ZERO, [])
	assert_float(float(replay.frames[0].t)).is_greater_equal(9.9 - 2.0 - 0.001)

func test_replay_plays_the_window_interpolated_in_slow_motion() -> void:
	# Arrange: ball moving 1 m per recorded frame (0.1 s apart).
	var replay := REPLAY.new()
	for i in 30:
		var pose := {"pos": Vector3(i, 0, 0), "facing": Vector3.FORWARD, "clip": "jog", "phase": -1.0, "grounded": true}
		pose["arms"] = [{"side": 1.0, "wrist": Vector3(i, 1, 0), "elbow": Vector3(i, 0.7, 0),
			"fingers": Vector3.UP, "palm": Vector3.FORWARD}]
		replay.record(i * 0.1, Vector3(i, 2, 0), [pose])
	# Act
	var started := replay.start(1.0, 2.0, 0.5)
	replay.advance(0.1)   # 0.05 s of rally time
	var frame := replay.current()
	# Assert
	assert_bool(started).is_true()
	assert_float(frame.ball.x).is_equal_approx(10.5, 0.01)
	assert_float(frame.seats[0].pos.x).is_equal_approx(10.5, 0.01)
	assert_float(frame.seats[0].arms[0].wrist.x).is_equal_approx(10.5, 0.01)
	assert_float(frame.seats[0].arms[0].elbow.x).is_equal_approx(10.5, 0.01)
	replay.advance(5.0)
	assert_bool(replay.playing).is_false()

func test_replay_does_not_start_without_frames_in_the_window() -> void:
	var replay := REPLAY.new()
	replay.record(0.0, Vector3.ZERO, [])
	assert_bool(replay.start(5.0, 6.0, 0.5)).is_false()
	assert_bool(replay.playing).is_false()

## A jumping athlete of team 0 facing sideways, with [param aim].
func _sideways_jumper(is_bot: bool, aim: Vector3) -> Array:
	var body := BODY.new()
	body.team = 0
	body.is_bot = is_bot
	body.position = Vector3(0.0, 0.0, 2.0)
	body.facing = Vector3(1.0, 0.0, 0.0)
	body.velocity = Vector3(4.0, 9.0, 0.0)
	body.airborne = true
	var intent := BODY.Intent.new()
	intent.aim = aim
	return [body, intent]

func test_attacker_in_the_air_turns_to_face_the_net() -> void:
	# Arrange: a bot jumping while running sideways.
	var pair := _sideways_jumper(true, Vector3(5.0, 0.0, 2.0))
	# Act
	for i in 24:
		pair[0].step(DT, pair[1], 22.0)
	# Assert: facing the net (−z for team 0) within 0.2 s.
	assert_float(pair[0].facing.dot(Vector3(0, 0, -1))).is_greater(0.99)

func test_human_attacker_faces_the_aim_across_the_net() -> void:
	var aim := Vector3(3.0, 0.0, -5.0)
	var pair := _sideways_jumper(false, aim)
	for i in 30:
		pair[0].step(DT, pair[1], 22.0)
	var want: Vector3 = (aim - pair[0].position)
	want.y = 0.0
	assert_float(pair[0].facing.dot(want.normalized())).is_greater(0.98)

func test_human_aim_on_own_side_still_faces_the_net() -> void:
	var pair := _sideways_jumper(false, Vector3(4.0, 0.0, 6.0))
	for i in 30:
		pair[0].step(DT, pair[1], 22.0)
	assert_float(pair[0].facing.dot(Vector3(0, 0, -1))).is_greater(0.99)

func test_bot_nerf_rates_are_toned_down() -> void:
	var catalog := preload("res://game/volleyball/catalog.gd")
	assert_float(float(catalog.BOTS["Gilvam"].set_miss)).is_between(0.10, 0.16)
	assert_float(float(catalog.BOTS["Samuel"].jump_serve_miss)).is_between(0.08, 0.14)
	assert_float(float(catalog.BOTS["Pedro"].attack_net_miss)).is_between(0.14, 0.20)
	for name in catalog.BOTS:
		assert_float(float(catalog.BOTS[name].speed)).is_greater_equal(0.75)
		assert_float(float(catalog.BOTS[name].reach)).is_greater_equal(0.95)

func test_chase_bot_runs_instead_of_spamming_dive_on_reachable_ball() -> void:
	var brain := BOT.new(0, "normal", 7)
	var hian := BODY.new()
	hian.team = 0
	hian.position = Vector3(0.0, 0.0, 5.0)
	hian.endless_stamina = true
	# Slow high ball landing 1.6 m away with > 1.2 s of hang time: easily reachable on foot.
	var ball := FLIGHT.new()
	ball.launch(KIND.BUMP, Vector3(0.0, 1.0, -4.0), Vector3(1.6, 0.0, 5.0), 0.7)
	ball.side = 1.0
	var world := {
		"members": [{"id": 1, "body": hian, "traits": {"chase": true, "endurance": true}, "home": Vector3(0, 0, 5), "human": false}],
		"opponents": [], "ball": ball, "touches": 0, "touch_team": 1, "last_toucher": 4,
		"half_width": 4.5, "half_length": 9.0, "net_height": 2.2, "clock": 1.0, "attackers": []
	}
	brain.tick(0.25, world)
	var plan = brain.plans[1]
	assert_bool(plan.sprint).is_true()
	assert_bool(plan.dive).is_false()

func test_jumping_costs_stamina_and_prevents_jump_spam() -> void:
	var body := BODY.new()
	var start_stamina: float = body.stamina
	# First full jump succeeds and spends pulo_custo[1].
	assert_bool(body.spend_jump(1.0)).is_true()
	assert_float(body.stamina).is_less(start_stamina - 20.0)
	# Repeated full jumps eventually exhaust stamina and block further jumping.
	var jumps := 1
	while body.spend_jump(1.0):
		jumps += 1
	assert_int(jumps).is_between(3, 4)
	assert_bool(body.can_jump(1.0)).is_false()
	# Landing also applies a brief jump cooldown (even with endless stamina).
	var endless := BODY.new()
	endless.endless_stamina = true
	endless.airborne = true
	endless.position = Vector3(0.0, 0.05, 0.0)
	endless.velocity = Vector3(0.0, -5.0, 0.0)
	for i in 3:
		endless.step(DT, BODY.Intent.new(), 22.0)
	assert_bool(endless.airborne).is_false()
	assert_bool(endless.can_jump(0.0)).is_false()

func test_jump_scale_raises_takeoff_velocity_with_alcance() -> void:
	var low := BODY.new()
	var high := BODY.new()
	low.jump_scale = sqrt(0.88)
	high.jump_scale = sqrt(1.15)
	var charge_intent := BODY.Intent.new()
	charge_intent.jump_held = true
	for i in 12:
		low.step(DT, charge_intent, 22.0)
		high.step(DT, charge_intent, 22.0)
	var release_intent := BODY.Intent.new()
	low.step(DT, release_intent, 22.0)
	high.step(DT, release_intent, 22.0)
	assert_bool(low.airborne).is_true()
	assert_bool(high.airborne).is_true()
	assert_float(high.velocity.y).is_greater(low.velocity.y * 1.1)
