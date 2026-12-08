extends GdUnitTestSuite
## Unit tests for the volleyball bots' dive in defense
## (game/volleyball/sim/volley_bot.gd should_dive / dive_now): a rival
## attack is dug with a dive sooner, and the dive is timed to meet the ball
## instead of going off as soon as it is planned.

const BOT := preload("res://game/volleyball/sim/volley_bot.gd")

## Fixed values, so the tests do not depend on volei.json's bots section.
const VALUES := {"folga": [1.0, 0.65, 0.25], "distancia_min": [1.25, 0.95], "alem": 1.5,
	"ataque_velocidade": 12.0, "frente": 0.7, "antecipa": 0.1, "altura": 0.35}
const FULL_STAMINA := 100.0

func test_attack_out_of_running_reach_is_dug_with_a_dive() -> void:
	# Arrange: the spike comes down 3 m away; running gets 2.6 m in time.
	var gap := 3.0
	var run_reach := 2.6
	# Act / Assert: against an attack the receiver dives...
	assert_bool(BOT.should_dive(VALUES, gap, run_reach, true, false, FULL_STAMINA)).is_true()
	# ...a slow ball that far is still run down.
	assert_bool(BOT.should_dive(VALUES, gap, run_reach, false, false, FULL_STAMINA)).is_false()

func test_no_dive_without_stamina_for_it() -> void:
	assert_bool(BOT.should_dive(VALUES, 3.0, 1.0, true, false, 10.0)).is_false()

func test_no_dive_for_a_ball_the_dive_cannot_reach() -> void:
	assert_bool(BOT.should_dive(VALUES, 9.0, 1.0, true, false, FULL_STAMINA)).is_false()

func test_dive_waits_for_the_ball_and_goes_as_it_arrives() -> void:
	# Arrange: the ball comes down 2.5 m away.
	var gap := 2.5
	# Act / Assert: a second before it gets low the bot does not dive yet...
	assert_bool(BOT.dive_now(VALUES, gap, 1.0)).is_false()
	# ...a moment before it does.
	assert_bool(BOT.dive_now(VALUES, gap, 0.2)).is_true()
