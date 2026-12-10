extends GdUnitTestSuite
## Dribble combos (sainha, elástico, chapéu, caneta), the bicycle kick, a
## pass that always finds a teammate and the ball kept a moment after the
## control (jogadas_futebol.gd and soccer.gd).

const PLAYS := preload("res://game/soccer/jogadas_futebol.gd")
const GAME_SCENE := "res://game/soccer/soccer.tscn"
const DT := 1.0 / 60.0

# ------------------------------------------------------------------ rules ---
func test_combo_after_a_cut_names_the_move() -> void:
	# Arrange
	var cut := Vector3(0, 0, 1)
	# Act / Assert
	assert_str(PLAYS.feint_combo("tackle", Vector3.ZERO, cut)).is_equal("sainha")
	assert_str(PLAYS.feint_combo("tackle", Vector3(0, 0, -1), cut)).is_equal("elastico")
	assert_str(PLAYS.feint_combo("shoot", Vector3.ZERO, cut)).is_equal("chapeu")
	assert_str(PLAYS.feint_combo("pass", Vector3.ZERO, cut)).is_equal("caneta")
	assert_str(PLAYS.feint_combo("switch", Vector3.ZERO, cut)).is_equal("")

func test_better_technique_wrong_foots_more_often() -> void:
	# Arrange / Act
	var good := PLAYS.feint_odds("sainha", 1.2, 0.9)
	var poor := PLAYS.feint_odds("sainha", 0.9, 1.2)
	# Assert
	assert_float(good).is_greater(poor)
	assert_float(poor).is_greater_equal(0.15)
	assert_float(good).is_less_equal(0.9)

func test_bicycle_needs_a_high_ball_and_the_back_to_goal() -> void:
	# Arrange
	var to_goal := Vector3(10, 0, 0)
	# Act / Assert
	assert_bool(PLAYS.bicycle(1.5, Vector3(-1, 0, 0), to_goal, false)).is_true()
	assert_bool(PLAYS.bicycle(1.5, Vector3(1, 0, 0), to_goal, false)).is_false()
	assert_bool(PLAYS.bicycle(1.5, Vector3(1, 0, 0), to_goal, true)).is_true()
	assert_bool(PLAYS.bicycle(0.4, Vector3(-1, 0, 0), to_goal, true)).is_false()

func test_pass_into_empty_space_still_finds_a_teammate() -> void:
	# Arrange: both mates behind, the aim straight ahead.
	var mates := [{"index": 3, "position": Vector3(-6, 0, 2)}, {"index": 5, "position": Vector3(-3, 0, -8)}]
	# Act
	var pick := PLAYS.pass_pick(Vector3.ZERO, Vector3(1, 0, 0), mates)
	# Assert
	assert_int(pick).is_not_equal(-1)

func test_pass_prefers_the_mate_in_the_aim() -> void:
	# Arrange
	var mates := [{"index": 3, "position": Vector3(2, 0, 2)}, {"index": 5, "position": Vector3(12, 0, 0)}]
	# Act / Assert
	assert_int(PLAYS.pass_pick(Vector3.ZERO, Vector3(1, 0, 0), mates)).is_equal(5)

func test_ball_just_controlled_is_shielded() -> void:
	# Arrange
	var p := PLAYS.section("posse")
	# Act / Assert
	assert_float(PLAYS.control_shield(0.1)).is_less(1.0)
	assert_float(PLAYS.control_shield(float(p.protecao_s) + 0.1)).is_equal(1.0)

# ------------------------------------------------------------------ match ---
## A 3 × 3: the local person on the ball at the centre facing the visitors'
## goal; one rival [param marker] in front (else all far).
func _match(marker := Vector3.INF) -> Node:
	var court: Node = load(GAME_SCENE).instantiate()
	court.preset_settings = {"size": 3}
	add_child(court)
	court.state = "play"
	court.presenting = false
	court.set_physics_process(false)
	court.replays = false
	var me = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)[0]
	court.controllers = {0: me.index}
	court.local_seat = 0
	court._refresh_humans()
	me.node.position = Vector3.ZERO
	me.facing = Vector3(1, 0, 0)
	court.ball.position = Vector3(0.45, court.BALL_R, 0)
	court.owner_index = me.index
	me.held_t = 5.0
	var rivals: Array = court.athletes.filter(func(a): return a.team == 1 and not a.keeper)
	for a in rivals:
		a.node.position = Vector3(-12.0, 0, 6.0 * (1 if a.slot % 2 else -1))
	if marker.is_finite():
		rivals[0].node.position = marker
		rivals[0].facing = Vector3(-1, 0, 0)
	return auto_free(court)

func _me(court: Node):
	return court.athletes[court.controllers[0]]

func test_shift_twice_spins_a_sainha() -> void:
	# Arrange
	var court := _match(Vector3(1.8, 0, 0))
	# Act: Shift, let go, Shift again.
	court._control(0, {"tackle": true}, DT)
	court._control(0, {}, DT)
	court._control(0, {"tackle": true}, DT)
	# Assert
	assert_str(_me(court).anim.substr(0, 10)).is_equal("fut_sainha")
	assert_int(int(court.stats.fintas)).is_equal(1)
	assert_int(court.owner_index).is_equal(_me(court).index)

func test_tackles_miss_during_the_sainha() -> void:
	# Arrange: the sainha on, the marker sliding into him.
	var court := _match(Vector3(1.2, 0, 0))
	court._control(0, {"tackle": true}, DT)
	court._control(0, {}, DT)
	court._control(0, {"tackle": true}, DT)
	var rival = court.athletes.filter(func(a): return a.team == 1 and not a.keeper)[0]
	rival.stun = 0.0
	rival.node.position = _me(court).node.position + Vector3(0.6, 0, 0)
	rival.facing = Vector3(-1, 0, 0)
	rival.tackle_t = 0.3
	# Act
	court._tackle_contact(rival)
	# Assert
	assert_int(court.owner_index).is_equal(_me(court).index)

func test_shift_then_shoot_lifts_a_chapeu_over_the_marker() -> void:
	# Arrange
	var court := _match(Vector3(1.8, 0, 0))
	# Act
	court._control(0, {"tackle": true}, DT)
	court._control(0, {"shoot": true}, DT)
	# Assert: the ball goes up and over, nobody owns it, no shot is counted.
	assert_int(court.owner_index).is_equal(-1)
	assert_float(court.ball_velocity.y).is_greater(3.0)
	assert_int(int(court.stats.chutes)).is_equal(0)

func test_chapeu_shoot_held_does_not_shoot_after() -> void:
	# Arrange
	var court := _match(Vector3(1.8, 0, 0))
	court._control(0, {"tackle": true}, DT)
	court._control(0, {"shoot": true}, DT)
	# Act: he gets the ball back still holding shoot, then lets go.
	court._grab(_me(court))
	for i in 20:
		court._control(0, {"shoot": true}, DT)
	court._control(0, {}, DT)
	# Assert
	assert_int(int(court.stats.chutes)).is_equal(0)

func test_shift_then_pass_rolls_a_caneta_through_his_legs() -> void:
	# Arrange
	var court := _match(Vector3(1.8, 0, 0))
	# Act
	court._control(0, {"tackle": true}, DT)
	court._control(0, {"pass": true}, DT)
	court._control(0, {}, DT)
	# Assert: the ball rolls on toward the marker, no pass is counted.
	var flat: Vector3 = court.ball_velocity
	flat.y = 0
	assert_int(court.owner_index).is_equal(-1)
	assert_float(flat.normalized().dot(Vector3(1, 0, 0))).is_greater(0.9)
	assert_int(int(court.stats.passes)).is_equal(0)

func test_his_own_chapeu_picked_up_keeps_the_passing_move() -> void:
	# Arrange
	var court := _match(Vector3(1.8, 0, 0))
	court.pass_chain[0] = 3
	court._control(0, {"tackle": true}, DT)
	court._control(0, {"shoot": true}, DT)
	var me = _me(court)
	me.kick_cool = 0.0
	me.stun = 0.0
	# Act: the ball comes down at his feet.
	court.ball.position = me.node.position + me.facing * 0.3 + Vector3.UP * court.BALL_R
	court.ball_velocity = Vector3.ZERO
	court._pickups()
	# Assert
	assert_int(court.owner_index).is_equal(me.index)
	assert_int(int(court.pass_chain[0])).is_equal(3)

func test_back_to_goal_high_ball_is_a_bicycle() -> void:
	# Arrange: the ball above him, his back to the visitors' goal.
	var court := _match()
	var me = _me(court)
	me.facing = Vector3(-1, 0, 0)
	court.owner_index = -1
	court.ball.position = me.node.position + Vector3(-0.3, 1.6, 0)
	court.ball_velocity = Vector3.ZERO
	# Act
	court._air_strike(me, false)
	for i in 120:
		court._physics_process(DT)
		if court.cinema.is_empty() and court.ball_velocity.length() > 1.0:
			break
	# Assert: it flies toward the goal behind him.
	assert_str(court.last_shot_kind).is_equal("bicicleta")
	assert_int(int(court.stats.bicicletas)).is_equal(1)
	assert_float(court.ball_velocity.x).is_greater(10.0)

func test_shift_at_a_high_ball_is_a_bicycle_not_a_slide() -> void:
	# Arrange: facing the goal, the ball up beside him.
	var court := _match()
	var me = _me(court)
	court.owner_index = -1
	court.ball.position = me.node.position + Vector3(0.3, 1.6, 0)
	court.ball_velocity = Vector3.ZERO
	# Act
	court._control(0, {"tackle": true}, DT)
	# Assert
	assert_float(me.tackle_t).is_equal(0.0)
	assert_str(court.last_shot_kind).is_equal("bicicleta")

func test_a_ball_just_controlled_is_hard_to_slide_away() -> void:
	# Arrange: the same two athletes, 200 slides on him just after he got the
	# ball and 200 once he has had it a while (alternating).
	var court := _match()
	court._rng.seed = 7
	var me = _me(court)
	var rival = court.athletes.filter(func(a): return a.team == 1 and not a.keeper)[0]
	var won := {0.1: 0, 5.0: 0}
	# Act
	for i in 400:
		var held := 0.1 if i % 2 == 0 else 5.0
		court.owner_index = me.index
		me.held_t = held
		me.stun = 0.0
		me.cut_t = 0.0
		rival.node.position = me.node.position + Vector3(1.0, 0, 0)
		rival.facing = Vector3(-1, 0, 0)
		rival.stun = 0.0
		rival.tackle_t = 0.3
		court._tackle_contact(rival)
		if court.owner_index != me.index:
			won[held] += 1
	# Assert
	assert_int(int(won[0.1])).is_less(int(won[5.0] * 0.7))

func test_a_teammate_beside_the_bicycle_does_not_strike_it_again() -> void:
	# Arrange: a bot bicycle with a teammate bot right at the ball.
	var court := _match()
	court.controllers = {}
	court._refresh_humans()
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)
	var striker = mates[0]
	var mate = mates[1]
	striker.node.position = Vector3(11.0, 0, 0)
	striker.facing = Vector3(-1, 0, 0)
	mate.node.position = Vector3(11.2, 0, 0.5)
	mate.facing = Vector3(1, 0, 0)
	court.owner_index = -1
	court.last_touch_team = 0
	court._cinema_cool = 0.0
	court.ball.position = striker.node.position + Vector3(-0.3, 1.6, 0)
	court.ball_velocity = Vector3.ZERO
	court._air_strike(striker, false, -1.0, true)
	# Act: through the frozen wind-up and the slow motion after it.
	for i in 150:
		court._physics_process(DT)
	# Assert: the strike stays his.
	assert_int(court.last_kicker).is_equal(striker.index)
	assert_str(court.last_shot_kind).is_equal("bicicleta")
