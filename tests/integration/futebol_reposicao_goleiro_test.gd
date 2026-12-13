extends GdUnitTestSuite
## Futebol: the keeper's distribution (soccer.gd _keeper_distribute,
## jogadas_futebol.gd keeper_choice) never sends the ball back toward his
## own goal, even to a mate running back in front of him, and his own throw
## is turned wide of the post (_away_from_own_goal ignores him as the
## "keeper in the way" when he is the one kicking). Team 0 defends x = -17.

const GAME_SCENE := "res://game/soccer/soccer.tscn"

## A 3-a-side match with no intro (headless); team 0's keeper holds the ball.
func _match() -> Node:
	var court: Node = load(GAME_SCENE).instantiate()
	court.preset_settings = {"size": 3}
	add_child(court)
	court.state = "play"
	var keeper = court.athletes[0]
	keeper.node.position = Vector3(-16.2, 0, 0)
	court.owner_index = keeper.index
	court.ball.position = Vector3(-15.8, 1.0, 0)
	court.ball_velocity = Vector3.ZERO
	return auto_free(court)

## Puts every rival far up the field, out of the way.
func _rivals_far(court: Node) -> void:
	for a in court.athletes:
		if a.team == 1:
			a.node.position = Vector3(12.0, 0, float(a.index) - 4.0)
			a.velocity = Vector3.ZERO

func test_keeper_never_throws_back_to_a_mate_running_at_the_own_goal() -> void:
	# Arrange: both mates right beside the keeper, running back at the goal.
	var court := _match()
	_rivals_far(court)
	court.athletes[1].node.position = Vector3(-15.5, 0, 2.5)
	court.athletes[1].velocity = Vector3(-6, 0, 0)
	court.athletes[2].node.position = Vector3(-15.0, 0, -3.0)
	court.athletes[2].velocity = Vector3(-6, 0, 0)
	var keeper = court.athletes[0]
	keeper.hold = 10.0
	# Act
	court._keeper_distribute(keeper)
	# Assert: he played it, and up the field.
	assert_bool(keeper.pending.is_empty()).is_false()
	assert_float(Vector3(keeper.pending.velocity).x).is_greater(2.0)

func test_keeper_clears_long_when_no_mate_is_ahead_in_time() -> void:
	# Arrange: the only mates are level with him; out of time.
	var court := _match()
	_rivals_far(court)
	court.athletes[1].node.position = Vector3(-16.0, 0, 4.0)
	court.athletes[2].node.position = Vector3(-16.0, 0, -4.0)
	var keeper = court.athletes[0]
	keeper.hold = 10.0
	# Act
	court._keeper_distribute(keeper)
	# Assert: a lofted ball forward to nobody in particular.
	var velocity := Vector3(keeper.pending.velocity)
	assert_float(velocity.x).is_greater(4.0)
	assert_float(velocity.y).is_greater(3.0)
	assert_int(court.pass_target).is_equal(-1)

func test_keepers_own_ball_at_his_goal_is_turned_wide_of_the_post() -> void:
	# Arrange: a ball leaving the keeper straight into his own goal mouth.
	var court := _match()
	var from: Vector3 = court.ball.position
	# Act
	var out: Vector3 = court._away_from_own_goal(0, from, Vector3(-10, 0.5, 0.2), 0)
	# Assert: it crosses the goal line outside the post.
	var cross_z := from.z + out.z * (-17.0 - from.x) / out.x
	assert_float(absf(cross_z)).is_greater(court._goal_half(0))

## The keeper's ball (from athlete 0) rolling at [param receiver] from
## [param at] with [param velocity].
func _keeper_ball_to(court: Node, receiver: int, at: Vector3, velocity: Vector3) -> void:
	court.owner_index = -1
	court.last_kicker = 0
	court.last_touch_team = 0
	court.pass_target = receiver
	court.athletes[0].pending = {}
	court.ball.position = at
	court.ball_velocity = velocity

func test_a_person_not_steering_runs_to_meet_the_keepers_ball() -> void:
	# Arrange: seat 0 plays mate 1, standing off the ball's path, no keys held.
	var court := _match()
	_rivals_far(court)
	court._give_control(0, 1)
	var mate = court.athletes[1]
	mate.node.position = Vector3(-8.0, 0, 3.0)
	mate.velocity = Vector3.ZERO
	_keeper_ball_to(court, 1, Vector3(-14.0, 0.22, 0.0), Vector3(12.0, 0, 0))
	# Act
	court._control(0, {}, 1.0 / 60.0)
	# Assert: he heads for the ball's path (toward z = 0).
	assert_float(Vector3(mate.intent).z).is_less(-0.3)

func test_the_mate_always_controls_the_keepers_ball_that_reaches_him() -> void:
	# Arrange: a hard keeper's ball arriving right at mate 1's feet.
	var court := _match()
	_rivals_far(court)
	var mate = court.athletes[1]
	mate.node.position = Vector3(-8.0, 0, 0.0)
	mate.facing = Vector3(-1, 0, 0)
	mate.velocity = Vector3.ZERO
	mate.kick_cool = 0.0
	_keeper_ball_to(court, 1, Vector3(-8.6, 0.22, 0.0), Vector3(26.0, 0, 0))
	# Act
	court._pickups()
	# Assert
	assert_int(court.owner_index).is_equal(1)
