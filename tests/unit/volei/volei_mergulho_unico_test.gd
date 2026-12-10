extends GdUnitTestSuite
## Regression (2026-12-10): two bots of the same team dived for the same ball.
## When the first diver left is_free(), the brain made the next bot the
## receiver and it dived too. match.gd _bot_intent now lets one dive per ball
## and team (_team_dived), cleared on the next touch. Team 0 plays +z.

const MATCH := preload("res://game/volleyball/match.gd")
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const BOT := preload("res://game/volleyball/sim/volley_bot.gd")

## A match node (not in the tree: no _ready) with two team-0 bots; the ball
## comes down 2.5 m to the right of bot 1 and is about to get low.
func _scene() -> Node:
	var m: Node = auto_free(MATCH.new())
	m.phase = m.Phase.LIVE
	for id in 2:
		var s = MATCH.Seat.new()
		s.id = id
		s.team = 0
		s.controller = "bot"
		s.body = BODY.new()
		s.body.is_bot = true
		s.body.position = Vector3(-2.0 + 2.5 * id, 0.0, 5.0)
		s.intent = BODY.Intent.new()
		m.seats.append(s)
	m.bots = [BOT.new(0, "normal", 1), BOT.new(1, "normal", 2)]
	m.ball.frozen = false
	m.ball.side = 1.0
	m.ball.position = Vector3(3.0, 0.6, 5.0)
	m.ball.velocity = Vector3(0.0, -2.0, 0.0)
	# The brain chose bot 1 to dig it with a dive.
	var plan = BOT.Plan.new()
	plan.mode = BOT.Mode.RECEIVE
	plan.spot = Vector3(3.0, 0.0, 5.0)
	plan.dive = true
	m.bots[0].plans[1] = plan
	return m

func test_bot_dives_when_no_teammate_dived() -> void:
	# Arrange
	var m := _scene()
	# Act
	m._bot_intent(m.seats[1])
	# Assert: the fixture does make a bot dive.
	assert_bool(m.seats[1].intent.dive).is_true()

func test_bot_does_not_dive_while_a_teammate_is_diving() -> void:
	# Arrange: bot 0 is mid-dive for this ball.
	var m := _scene()
	m.seats[0].body.diving = 0.2
	# Act
	m._bot_intent(m.seats[1])
	# Assert
	assert_bool(m.seats[1].intent.dive).is_false()

func test_bot_does_not_dive_after_a_teammates_dive_for_the_same_ball() -> void:
	# Arrange: bot 0 dived (seen mid-dive), then the dive ended without a touch.
	var m := _scene()
	m.seats[0].body.diving = 0.2
	m._bot_intent(m.seats[1])
	m.seats[0].body.diving = 0.0
	# Act
	m._bot_intent(m.seats[1])
	# Assert
	assert_bool(m.seats[1].intent.dive).is_false()
