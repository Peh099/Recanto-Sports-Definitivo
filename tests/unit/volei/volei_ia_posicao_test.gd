extends GdUnitTestSuite
## Unit tests for the volleyball bot's positions (game/volleyball/sim/volley_bot.gd):
## leaving the player's balls to the player, keeping clear of the player,
## going up to block a rival attack only when its roll says so, keeping the
## block up through the spike, and spreading the diggers.
## Team 0 plays the +z side. Runs with gdUnit4: see tests/README.md.

const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const BOT := preload("res://game/volleyball/sim/volley_bot.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")

const HALF_W := 4.5
const HALF_L := 9.0

func _member(id: int, at: Vector3, human := false, home := Vector3.INF) -> Dictionary:
	var body := BODY.new()
	body.position = at
	return {"id": id, "body": body, "traits": {}, "human": human, "home": at if home == Vector3.INF else home}

## A ball at [param at] moving with [param velocity] (live).
func _ball(at: Vector3, velocity: Vector3) -> RefCounted:
	var ball := FLIGHT.new()
	ball.frozen = false
	ball.position = at
	ball.velocity = velocity
	ball.side = signf(at.z) if at.z != 0.0 else 1.0
	return ball

func _world(members: Array, ball, touch_team: int, touches: int, attackers := []) -> Dictionary:
	return {"members": members, "opponents": [], "ball": ball, "touches": touches, "touch_team": touch_team,
		"last_toucher": -1, "half_width": HALF_W, "half_length": HALF_L, "net_height": 2.43,
		"clock": 0.0, "attackers": attackers}

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## A ball served over to team 0, coming down near (1, 0, 6).
func _incoming() -> RefCounted:
	return _ball(Vector3(1.0, 3.0, 3.0), Vector3(0.0, 0.0, 3.0))

func test_receive_goes_to_the_player_when_about_as_near_as_the_bot() -> void:
	# Arrange: the bot a little nearer the landing than the player.
	var brain := BOT.new(0, "normal", 1)
	var ball := _incoming()
	var landing: Vector3 = ball.predict_at_height(0.9)
	var bot := _member(1, landing + Vector3(0.9, -landing.y, 0.0))
	var player := _member(0, landing + Vector3(-1.4, -landing.y, 0.0), true)
	# Act
	brain._think(_world([player, bot], ball, 1, 0))
	# Assert
	assert_int(brain.receiver).is_equal(0)

func test_receive_goes_to_the_bot_when_clearly_nearer() -> void:
	# Arrange
	var brain := BOT.new(0, "normal", 1)
	var ball := _incoming()
	var landing: Vector3 = ball.predict_at_height(0.9)
	var bot := _member(1, landing + Vector3(0.3, -landing.y, 0.0))
	var player := _member(0, landing + Vector3(-3.0, -landing.y, 0.0), true)
	# Act
	brain._think(_world([player, bot], ball, 1, 0))
	# Assert
	assert_int(brain.receiver).is_equal(1)

func test_bot_never_parks_on_the_player() -> void:
	# Arrange: the ball on the rivals' side; the player stands on the bot's home.
	var brain := BOT.new(0, "normal", 1)
	var home := Vector3(1.5, 0.0, 6.0)
	var player := _member(0, home, true)
	var bot := _member(1, Vector3(-1.0, 0.0, 5.0), false, home)
	var ball := _ball(Vector3(0.0, 2.0, -5.0), Vector3.ZERO)
	# Act
	brain._think(_world([player, bot], ball, 1, 1))
	# Assert
	var spot: Vector3 = brain.plans[1].spot
	assert_float(_flat(spot, home)).is_greater_equal(float(TUNING.get_section("bots").humano_espaco) - 0.001)

func test_front_bot_blocks_a_rival_attack_when_its_roll_says_so() -> void:
	# Arrange: the rivals' set in the air on their side; the block roll is yes.
	var brain := BOT.new(0, "normal", 1)
	brain._block_try = true
	var front := _member(1, Vector3(0.0, 0.0, 1.8))
	var back := _member(2, Vector3(-2.0, 0.0, 6.0))
	var ball := _ball(Vector3(1.0, 3.5, -1.5), Vector3(0.0, 1.0, 0.0))
	# Act
	brain._think(_world([front, back], ball, 1, 2))
	# Assert: on the net, on the ball's lane.
	var plan = brain.plans[1]
	assert_bool(plan.block).is_true()
	assert_float(plan.spot.z).is_equal_approx(float(TUNING.get_section("bots").bloqueio_z), 0.001)
	assert_float(plan.spot.x).is_equal_approx(1.0, 0.001)
	assert_bool(brain.plans[2].block).is_false()

func test_no_block_when_the_roll_says_no() -> void:
	# Arrange
	var brain := BOT.new(0, "normal", 1)
	brain._block_try = false
	var front := _member(1, Vector3(0.0, 0.0, 1.8))
	var ball := _ball(Vector3(1.0, 3.5, -1.5), Vector3(0.0, 1.0, 0.0))
	# Act
	brain._think(_world([front], ball, 1, 2))
	# Assert
	assert_bool(brain.plans[1].block).is_false()

func test_blocker_in_the_air_keeps_blocking_as_the_spike_comes_over() -> void:
	# Arrange: the bot already up in its block; the spike now flies our way.
	var brain := BOT.new(0, "normal", 1)
	var front := _member(1, Vector3(0.5, 1.0, 1.1))
	front.body.airborne = true
	brain._blocker_up = 1
	var ball := _ball(Vector3(0.5, 3.0, -0.5), Vector3(0.0, -4.0, 14.0))
	# Act
	brain._think(_world([front], ball, 1, 3))
	# Assert
	assert_bool(brain.plans[1].block).is_true()

func test_diggers_spread_out_against_a_rival_attack() -> void:
	# Arrange: two back bots whose homes are the same spot; no blocker.
	var brain := BOT.new(0, "normal", 1)
	brain._block_try = false
	var a := _member(1, Vector3(0.0, 0.0, 6.0))
	var b := _member(2, Vector3(0.0, 0.0, 6.0))
	var ball := _ball(Vector3(0.0, 3.5, -1.5), Vector3(0.0, 1.0, 0.0))
	# Act
	brain._think(_world([a, b], ball, 1, 2))
	# Assert: apart, each on its own half of the width.
	var spot_a: Vector3 = brain.plans[1].spot
	var spot_b: Vector3 = brain.plans[2].spot
	assert_float(_flat(spot_a, spot_b)).is_greater(2.0)
	assert_float(signf(spot_a.x) * signf(spot_b.x)).is_less(0.0)

func test_bots_hold_initial_formation_before_serve_and_clear_stale_plans_on_reset() -> void:
	# Arrange: previous rally leaves an active receive plan and blocker state.
	var brain := BOT.new(0, "normal", 1)
	var home := Vector3(-1.5, 0.0, 5.5)
	var mate := _member(1, home, false, home)
	var tossed := _ball(Vector3(1.5, 2.2, 9.8), Vector3(0.0, 4.0, 0.0))
	brain._blocker_up = 1
	brain._think(_world([mate], _incoming(), 1, 0))
	assert_int(brain.receiver).is_equal(1)
	# Act: reset for the new rally, then think while the serve is still being prepared/tossed.
	brain.reset()
	assert_bool(brain.plans.is_empty()).is_true()
	assert_int(brain.receiver).is_equal(-1)
	var w := _world([mate], tossed, 0, 0)
	w["serving"] = true
	brain._think(w)
	# Assert: bot stays on its exact initial home spot without chasing the toss.
	var plan = brain.plans[1]
	assert_int(plan.mode).is_equal(BOT.Mode.IDLE)
	assert_vector(plan.spot).is_equal(home)
	assert_bool(plan.sprint).is_false()
	assert_bool(plan.dive).is_false()
	assert_bool(plan.block).is_false()
	assert_int(brain.receiver).is_equal(-1)
