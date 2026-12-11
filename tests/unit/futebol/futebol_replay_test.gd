extends GdUnitTestSuite
## Goal replays of the futebol (replay_futebol.gd and its use in soccer.gd):
## the window kept, the timing, and the goal → replay → kick-off flow.

const REPLAY := preload("res://game/soccer/replay_futebol.gd")
const GAME_SCENE := "res://game/soccer/soccer.tscn"
const DT := 1.0 / 60.0

# ------------------------------------------------------------------ rules ---
func test_replay_starts_a_little_before_the_strike() -> void:
	# Arrange
	var r := REPLAY.section()
	# Act
	var from := REPLAY.start_time(0.0, 7.0, 5.0)
	# Assert
	assert_float(from).is_equal_approx(5.0 - float(r.antes_s), 0.001)

func test_replay_is_never_shorter_than_the_minimum() -> void:
	# Arrange: the strike right at the end.
	var r := REPLAY.section()
	# Act
	var from := REPLAY.start_time(0.0, 7.0, 6.9)
	# Assert
	assert_float(7.0 - from).is_greater_equal(float(r.minimo_s) - 0.001)

func test_an_old_strike_does_not_make_a_long_replay() -> void:
	# Arrange
	var r := REPLAY.section()
	# Act
	var from := REPLAY.start_time(0.0, 7.0, 0.2)
	# Assert
	assert_float(7.0 - from).is_less_equal(float(r.maximo_s) + 0.001)

func test_replay_is_slowed() -> void:
	# Arrange / Act
	var seconds := REPLAY.duration(2.0, 5.0)
	# Assert
	assert_float(seconds).is_greater(3.0)

func test_training_also_gets_a_replay() -> void:
	# Arrange / Act / Assert
	assert_bool(REPLAY.wanted(true, 5.0)).is_true()
	assert_bool(REPLAY.wanted(false, 5.0)).is_true()
	assert_bool(REPLAY.wanted(false, 0.1)).is_false()

func test_recorder_keeps_only_the_last_seconds() -> void:
	# Arrange
	var rec := REPLAY.Recorder.new()
	# Act
	for i in 1200:
		rec.add(DT, {"ball": Transform3D(), "bodies": [], "bones": []})
	# Assert
	assert_float(rec.span()).is_less_equal(float(REPLAY.section().guardar_s) + DT)
	assert_float(rec.span()).is_greater(float(REPLAY.section().guardar_s) - 0.1)

func test_recorder_blends_between_frames() -> void:
	# Arrange
	var rec := REPLAY.Recorder.new()
	rec.add(0.1, {"ball": Transform3D(Basis(), Vector3(0, 0, 0))})
	rec.add(0.1, {"ball": Transform3D(Basis(), Vector3(2, 0, 0))})
	# Act
	var pair := rec.around(0.15)
	# Assert
	assert_float(float(pair[2])).is_equal_approx(0.5, 0.001)

# ------------------------------------------------------------------ match ---
func _match() -> Node:
	var court: Node = load(GAME_SCENE).instantiate()
	court.preset_settings = {"size": 3}
	add_child(court)
	court.presenting = false
	court.set_physics_process(false)
	court.state = "play"
	court.state_time = 0.0
	court.owner_index = -1
	return auto_free(court)

## Plays on with the ball rolling into the visitors' net (their team held still).
func _score(court: Node) -> void:
	for a in court.athletes:
		if a.team == 1:
			a.node.position = Vector3(8.0, 0, 9.0)
			a.stun = 5.0
	court.ball.position = Vector3(15.5, court.BALL_R, 0)
	court.ball_velocity = Vector3(9.0, 0, 0)
	court.last_touch_team = 0
	court._replay_mark()
	for i in 240:
		court._physics_process(DT)
		if court.state != "play":
			break

## Plays frames until the replay shows (at most the celebration and a second).
func _until_replay(court: Node) -> void:
	for i in int(ceil(court.restart_time / DT)) + 60:
		court._physics_process(DT)
		if court.state == "replay":
			return

func test_a_goal_is_followed_by_its_replay() -> void:
	# Arrange
	var court := _match()
	_score(court)
	# Act
	_until_replay(court)
	# Assert
	assert_str(court.state).is_equal("replay")
	assert_bool(court._replay_on).is_true()

func test_the_replay_shows_the_ball_before_it_went_in() -> void:
	# Arrange
	var court := _match()
	_score(court)
	# Act: the first frame of the replay.
	_until_replay(court)
	court._physics_process(DT)
	# Assert
	assert_str(court.state).is_equal("replay")
	assert_float(court.ball.position.x).is_less(court.HALF_LENGTH)

func test_pressing_pass_skips_the_replay() -> void:
	# Arrange
	var court := _match()
	court._held_before = {0: {}}
	court._replay_t = 1.0
	# Act
	var skipped: bool = court._replay_skip_from({0: {"pass": true}})
	var held_on: bool = court._replay_skip_from({0: {"pass": true}})
	# Assert: a press skips; holding it on does not count again.
	assert_bool(skipped).is_true()
	assert_bool(held_on).is_false()

func test_replay_ends_in_the_kickoff() -> void:
	# Arrange
	var court := _match()
	_score(court)
	# Act
	for i in 1200:
		court._physics_process(DT)
		if court.state == "kickoff" or court.state == "play" and court.stats.replays > 0:
			break
	# Assert
	assert_int(int(court.stats.replays)).is_equal(1)
	assert_bool(court._replay_on).is_false()
	assert_str(court.state).is_not_equal("replay")

func test_a_training_goal_is_followed_by_its_replay() -> void:
	# Arrange
	var court: Node = load(GAME_SCENE).instantiate()
	court.preset_settings = {"size": 3, "training": true}
	add_child(court)
	court.presenting = false
	court.set_physics_process(false)
	court.state = "play"
	court.state_time = 0.0
	court.owner_index = -1
	auto_free(court)
	_score(court)
	# Act
	_until_replay(court)
	# Assert
	assert_str(court.state).is_equal("replay")
	assert_bool(court._replay_on).is_true()
