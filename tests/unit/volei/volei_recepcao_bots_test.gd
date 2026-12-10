extends GdUnitTestSuite
## Unit tests for the volleyball bots' reception (game/volleyball/sim/volley_bot.gd,
## 2026-12-09): a ball the player is not going for is the bots'; a bot still
## in the air does not take a ball a teammate on the floor gets to first; a
## rival attack is read (dificuldades.*.leitura) before the bots run for it.
## Team 0 plays the +z side. Runs with gdUnit4: see tests/README.md.

const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const BOT := preload("res://game/volleyball/sim/volley_bot.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")

const HALF_W := 4.5
const HALF_L := 9.0

func _member(id: int, at: Vector3, human := false) -> Dictionary:
	var body := BODY.new()
	body.position = at
	body.is_bot = not human
	return {"id": id, "body": body, "traits": {}, "human": human, "home": at}

## A ball served over to team 0, coming down near (1, 0, 6).
func _incoming() -> RefCounted:
	var ball := FLIGHT.new()
	ball.frozen = false
	ball.position = Vector3(1.0, 3.0, 3.0)
	ball.velocity = Vector3(0.0, 0.0, 3.0)
	ball.side = 1.0
	return ball

func _world(members: Array, ball, clock := 0.0, rival_spike := false) -> Dictionary:
	return {"members": members, "opponents": [], "ball": ball, "touches": 0, "touch_team": 1,
		"last_toucher": -1, "half_width": HALF_W, "half_length": HALF_L, "net_height": 2.43,
		"clock": clock, "attackers": [], "rival_spike": rival_spike}

## [param offset] from where [param ball] comes down, on the floor.
func _near_landing(ball, offset: Vector3) -> Vector3:
	var landing: Vector3 = ball.predict_at_height(0.9)
	return Vector3(landing.x, 0.0, landing.z) + offset

func test_ball_the_player_is_not_going_for_is_taken_by_the_bot() -> void:
	# Arrange: the player standing a little nearer than the bot, not moving.
	var brain := BOT.new(0, "normal", 1)
	var ball := _incoming()
	var player := _member(0, _near_landing(ball, Vector3(-2.2, 0.0, 0.0)), true)
	var bot := _member(1, _near_landing(ball, Vector3(2.6, 0.0, 0.0)))
	# Act
	brain._think(_world([player, bot], ball))
	# Assert
	assert_int(brain.receiver).is_equal(1)

func test_ball_the_player_runs_at_stays_the_players() -> void:
	# Arrange: same places, the player running at the ball.
	var brain := BOT.new(0, "normal", 1)
	var ball := _incoming()
	var player := _member(0, _near_landing(ball, Vector3(-2.2, 0.0, 0.0)), true)
	player.body.velocity = Vector3(4.0, 0.0, 0.0)
	var bot := _member(1, _near_landing(ball, Vector3(2.6, 0.0, 0.0)))
	# Act
	brain._think(_world([player, bot], ball))
	# Assert
	assert_int(brain.receiver).is_equal(0)

func test_bot_still_in_the_air_leaves_the_ball_to_a_teammate_on_the_floor() -> void:
	# Arrange: a blocker coming down 1 m from the ball, a digger 2 m away.
	var brain := BOT.new(0, "normal", 1)
	var ball := _incoming()
	var blocker := _member(1, _near_landing(ball, Vector3(-1.0, 1.0, 0.0)))
	blocker.body.airborne = true
	blocker.body.velocity = Vector3(0.0, 6.0, 0.0)
	var digger := _member(2, _near_landing(ball, Vector3(2.0, 0.0, 0.0)))
	# Act
	brain._think(_world([blocker, digger], ball))
	# Assert
	assert_int(brain.receiver).is_equal(2)

func test_rival_attack_is_read_before_the_receiver_runs() -> void:
	# Arrange: a rival spike coming over, the bot 2 m from where it lands.
	var brain := BOT.new(0, "normal", 1)
	var ball := _incoming()
	var bot := _member(1, _near_landing(ball, Vector3(2.0, 0.0, 0.0)))
	var read: Array = TUNING.get_section("bots").dificuldades.normal.leitura
	# Act: the moment it crosses, then after the longest read.
	brain._think(_world([bot], ball, 0.0, true))
	var reading_spot: Vector3 = brain.plans[1].spot
	brain._think(_world([bot], ball, float(read[1]) + 0.01, true))
	var running_spot: Vector3 = brain.plans[1].spot
	# Assert: holds still first, then runs to the ball.
	assert_int(brain.receiver).is_equal(1)
	assert_vector(reading_spot).is_equal(bot.body.position)
	assert_float(running_spot.distance_to(_near_landing(ball, Vector3.ZERO))).is_less(0.01)

func test_ball_that_is_not_an_attack_is_not_read() -> void:
	# Arrange: a free ball over (no spike).
	var brain := BOT.new(0, "normal", 1)
	var ball := _incoming()
	var bot := _member(1, _near_landing(ball, Vector3(2.0, 0.0, 0.0)))
	# Act
	brain._think(_world([bot], ball, 0.0, false))
	# Assert: runs right away.
	assert_float(brain.plans[1].spot.distance_to(_near_landing(ball, Vector3.ZERO))).is_less(0.01)

func test_harder_levels_read_attacks_faster() -> void:
	var levels: Dictionary = TUNING.get_section("bots").dificuldades
	assert_float(float(levels.dificil.leitura[1])).is_less(float(levels.normal.leitura[1]))
	assert_float(float(levels.normal.leitura[1])).is_less(float(levels.facil.leitura[1]))
