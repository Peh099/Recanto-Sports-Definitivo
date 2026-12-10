extends GdUnitTestSuite
## Treino do futebol (regras_futebol.gd training, soccer.gd): only your team
## on the pitch, no clock and no end, every goal back at your feet.

const RULES := preload("res://game/soccer/regras_futebol.gd")
const GAME_SCENE := "res://game/soccer/soccer.tscn"

func test_training_puts_you_at_home_without_caos() -> void:
	# Arrange: picked the visiting side and Caos before pressing Treino.
	var asked := {"training": true, "side": 1, "chaos": true, "size": 3}
	# Act
	var settings := RULES.normalize(asked)
	# Assert
	assert_bool(bool(settings.training)).is_true()
	assert_int(int(settings.side)).is_equal(0)
	assert_bool(bool(settings.chaos)).is_false()
	assert_bool(RULES.YOU in settings.roster[0]).is_true()
	assert_bool(RULES.YOU in settings.roster[1]).is_false()

func test_training_never_ends() -> void:
	var settings := RULES.normalize({"training": true, "mode": "gols", "goals": 3})
	assert_str(RULES.verdict(settings, [30, 0], 0.0, false)).is_equal("play")

func test_a_normal_match_still_ends() -> void:
	var settings := RULES.normalize({"mode": "gols", "goals": 3})
	assert_str(RULES.verdict(settings, [3, 0], 100.0, false)).is_equal("finish")

func _training(size: int) -> Node:
	var court: Node = load(GAME_SCENE).instantiate()
	court.preset_settings = {"size": size, "training": true}
	add_child(court)
	court.set_physics_process(false)
	return auto_free(court)

func test_training_pitch_has_only_your_team() -> void:
	# Arrange / Act
	var court := _training(4)
	# Assert
	assert_int(court.athletes.size()).is_equal(4)
	assert_bool(court.athletes.all(func(a): return a.team == 0)).is_true()
	assert_bool(court.athletes[court.human_index].human).is_true()

func test_a_training_goal_restarts_with_the_ball_at_your_team() -> void:
	# Arrange: the ball goes into the goal team 0 attacks (+x).
	var court := _training(3)
	court.state = "play"
	court.owner_index = -1
	court.last_kicker = court.human_index
	court.last_touch_team = 0
	court._in_net = 1.0
	court.ball.position = Vector3(court.HALF_LENGTH + 0.5, court.BALL_R, 0)
	# Act
	court._check_goal()
	court._reset_kickoff(court.kickoff_team)
	# Assert
	assert_int(int(court.score[0])).is_equal(1)
	assert_int(int(court.kickoff_team)).is_equal(0)
	assert_int(int(court.athletes[court.owner_index].team)).is_equal(0)

func test_training_clock_does_not_run() -> void:
	# Arrange
	var court := _training(2)
	court.state = "play"
	court.autoplay = true
	var before: float = court.match_seconds
	# Act
	for i in 30:
		court._physics_process(1.0 / 60.0)
	# Assert
	assert_float(court.match_seconds).is_equal(before)
