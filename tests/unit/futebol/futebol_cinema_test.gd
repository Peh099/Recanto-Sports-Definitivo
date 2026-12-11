extends GdUnitTestSuite
## Cinematic plays of the futebol (cinema_futebol.gd and its use in
## soccer.gd): the superchute, the cinematic volley, the epic save, the slow
## motion and the LAN snapshot.

const CINEMA := preload("res://game/soccer/cinema_futebol.gd")
const GAME_SCENE := "res://game/soccer/soccer.tscn"
const DT := 1.0 / 60.0

# ------------------------------------------------------------------ rules ---
func test_superchute_freezes_for_the_juggling_and_the_strike() -> void:
	var c := CINEMA.of("superchute")
	var plan := CINEMA.plan("superchute")
	assert_float(float(plan.freeze)).is_equal_approx(float(c.embaixadinhas_s) + float(c.toque_s), 0.001)
	assert_float(float(plan.slow)).is_greater(0.0)
	assert_float(float(plan.scale)).is_less(1.0)

func test_a_header_has_its_own_name() -> void:
	assert_str(String(CINEMA.plan("voleio", true).title)).is_not_equal(String(CINEMA.plan("voleio").title))

func test_superchute_needs_the_hold_and_room() -> void:
	var hold := float(CINEMA.of("superchute").segurar_s)
	assert_bool(CINEMA.superchute_ready(hold, 5.0)).is_true()
	assert_bool(CINEMA.superchute_ready(hold * 0.5, 5.0)).is_false()
	assert_bool(CINEMA.superchute_ready(hold, 0.8)).is_false()

func test_only_hard_shots_or_cinematic_ones_make_an_epic_save() -> void:
	var line := float(CINEMA.of("defesa").velocidade_min)
	var chance := float(CINEMA.of("defesa").chance)
	assert_bool(CINEMA.epic_save(line + 1.0, false, chance * 0.5)).is_true()
	assert_bool(CINEMA.epic_save(line + 1.0, false, minf(1.0, chance + 0.1))).is_false()
	assert_bool(CINEMA.epic_save(line - 5.0, false, 0.0)).is_false()
	assert_bool(CINEMA.epic_save(10.0, true, 1.0)).is_true()

func test_a_block_is_epic_only_near_the_own_goal() -> void:
	assert_bool(CINEMA.epic_block(25.0, 4.0)).is_true()
	assert_bool(CINEMA.epic_block(25.0, 25.0)).is_false()
	assert_bool(CINEMA.epic_block(5.0, 4.0)).is_false()

func test_close_up_camera_is_near_the_actor() -> void:
	var view := CINEMA.close_up(Vector3(3, 0, 1), Vector3(1, 0, 0), 0.4, "superchute")
	var gap: float = (view.from as Vector3).distance_to(Vector3(3, 1, 1))
	assert_float(gap).is_less(6.0)
	assert_float(gap).is_greater(1.5)

# ------------------------------------------------------------------ match ---
## A 3 × 3 with the local person on the ball at the centre, rivals far.
func _match() -> Node:
	var court: Node = load(GAME_SCENE).instantiate()
	court.preset_settings = {"size": 3}
	add_child(court)
	court.state = "play"
	court.presenting = false
	court.set_physics_process(false)
	var me = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)[0]
	court.controllers = {0: me.index}
	court.local_seat = 0
	court._refresh_humans()
	me.node.position = Vector3.ZERO
	me.facing = Vector3(1, 0, 0)
	court.ball.position = Vector3(0.4, court.BALL_R, 0)
	court.owner_index = me.index
	for a in court.athletes:
		if a.team == 1 and not a.keeper:
			a.node.position = Vector3(-12.0, 0, 6.0 * (1 if a.slot % 2 else -1))
	return auto_free(court)

func _hold_until_superchute(court: Node) -> bool:
	for i in 300:
		court._control(0, {"shoot": true, "z": -0.6, "x": 0.8}, DT)
		if not court.cinema.is_empty():
			return true
	return false

func test_holding_a_full_shot_starts_the_superchute() -> void:
	# Arrange
	var court := _match()
	# Act
	var started := _hold_until_superchute(court)
	# Assert
	assert_bool(started).is_true()
	assert_str(String(court.cinema.kind)).is_equal("superchute")

func test_the_world_stands_still_while_he_juggles() -> void:
	# Arrange
	var court := _match()
	_hold_until_superchute(court)
	var rival = court.athletes.filter(func(a): return a.team == 1 and not a.keeper)[0]
	rival.velocity = Vector3(5, 0, 0)
	var at: Vector3 = rival.node.position
	var clock: float = court.match_seconds
	# Act: half a second of the wind-up.
	for i in 30:
		court._physics_process(DT)
	# Assert
	assert_vector(rival.node.position).is_equal(at)
	assert_float(court.match_seconds).is_equal(clock)
	assert_int(court.owner_index).is_equal(court.controllers[0])

func test_the_superchute_flies_where_aimed_harder_than_any_shot() -> void:
	# Arrange
	var court := _match()
	_hold_until_superchute(court)
	var aim: Vector3 = court.cinema.aim
	var shots: int = court.stats.chutes
	# Act: through the wind-up.
	var frames := int(ceil(float(court.cinema.freeze) / DT)) + 2
	for i in frames:
		court._physics_process(DT)
	# Assert
	var flat: Vector3 = court.ball_velocity
	flat.y = 0
	assert_int(court.owner_index).is_equal(-1)
	assert_int(int(court.stats.chutes)).is_equal(shots + 1)
	assert_float(flat.normalized().dot(aim)).is_greater(0.95)
	assert_float(flat.length()).is_greater(27.0)

func test_after_the_strike_the_match_runs_slowed() -> void:
	# Arrange: a finta has no wind-up, only slow motion.
	var court := _match()
	var me = court.athletes[court.controllers[0]]
	court._cinema_start("finta", me)
	# Act
	var step: float = court._cinema_time(0.1)
	# Assert
	assert_float(step).is_equal_approx(0.1 * float(CINEMA.of("finta").escala), 0.0001)

func test_a_keeper_saving_a_cinematic_shot_gets_the_epic_save() -> void:
	# Arrange: a 30 m/s cinematic shot reaching the visiting keeper's chest.
	var court := _match()
	var keeper = court.athletes.filter(func(a): return a.team == 1 and a.keeper)[0]
	keeper.node.position = Vector3(16.2, 0, 0)
	keeper.stun = 0.0
	court.owner_index = -1
	court.last_touch_team = 0
	court.last_kicker = court.controllers[0]
	court.ball.position = Vector3(15.7, 1.0, 0)
	court.ball_velocity = Vector3(30, 0, 0)
	court._cinema_shot = true
	# Act
	court._keeper(keeper, DT)
	# Assert
	assert_str(String(court.cinema.get("kind", ""))).is_equal("defesa")
	assert_int(int(court.cinema.actor)).is_equal(keeper.index)

func test_a_charged_volley_stops_time_then_flies_harder() -> void:
	# Arrange: a teammate's cross at head height beside him.
	var court := _match()
	var me = court.athletes[court.controllers[0]]
	court.owner_index = -1
	court.last_touch_team = 0
	court._last_kick_pass = true
	court.last_kicker = court.athletes.filter(func(a): return a.team == 0 and a.keeper)[0].index
	court.ball.position = me.node.position + Vector3(0.4, 1.2, 0)
	# Act
	court._air_strike(me, false, 1.0)
	var held: Vector3 = court.ball_velocity
	var flight: Vector3 = court.cinema.velocity
	for i in int(ceil(float(court.cinema.freeze) / DT)) + 2:
		court._physics_process(DT)
	# Assert
	assert_vector(held).is_equal(Vector3.ZERO)
	assert_float(court.ball_velocity.length()).is_greater(0.0)
	assert_float(flight.length()).is_greater(20.0)

func test_a_guest_sees_the_host_cinematic() -> void:
	# Arrange
	var host := _match()
	var guest := _match()
	var me = host.athletes[host.controllers[0]]
	host._cinema_start("finta", me)
	# Act
	guest.cinema_apply(host.cinema_pack())
	# Assert
	assert_str(String(guest.cinema.kind)).is_equal("finta")
	assert_int(int(guest.cinema.actor)).is_equal(me.index)
	guest.cinema_apply({})
	assert_bool(guest.cinema.is_empty()).is_true()

func test_a_teammate_ahead_of_the_superchute_cannot_steal_the_goal() -> void:
	# Arrange: striker shoots a superchute with a teammate standing 5 m ahead
	# in the shot's path (beyond the old 3 m repique_raio).
	var court := _match()
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)
	var striker = mates[0]
	var mate = mates[1]
	for a in court.athletes:
		if a.team == 1:
			a.node.position = Vector3(-12.0, 0, 8.0)
			a.stun = 5.0
	striker.node.position = Vector3(8.0, 0, 0)
	striker.facing = Vector3(1, 0, 0)
	mate.node.position = Vector3(13.5, 0, 0)
	mate.facing = Vector3(1, 0, 0)
	court.owner_index = striker.index
	court.ball.position = striker.node.position + Vector3(0.4, court.BALL_R, 0)
	assert_bool(court._cinema_superchute(striker, Vector3(1, 0, 0))).is_true()
	# Act: through the wind-up and flight into the net.
	for i in 240:
		court._physics_process(DT)
		if court.state == "goal":
			break
	# Assert: the goal belongs to the cinematic striker, not the teammate ahead.
	assert_str(court.state).is_equal("goal")
	assert_int(int(court.score[0])).is_equal(1)
	assert_int(court.last_kicker).is_equal(striker.index)

func test_a_teammate_ahead_of_the_bicycle_cannot_steal_the_goal() -> void:
	# Arrange: striker performs a cinematic bicycle with a teammate bot 4.5 m
	# ahead right in front of the goal.
	var court := _match()
	court.controllers = {}
	court._refresh_humans()
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)
	var striker = mates[0]
	var mate = mates[1]
	for a in court.athletes:
		if a.team == 1:
			a.node.position = Vector3(-12.0, 0, 8.0)
			a.stun = 5.0
	striker.node.position = Vector3(9.0, 0, 0)
	striker.facing = Vector3(-1, 0, 0)
	mate.node.position = Vector3(13.5, 0, 0)
	mate.facing = Vector3(1, 0, 0)
	court.owner_index = -1
	court.last_touch_team = 0
	court._cinema_cool = 0.0
	court.ball.position = striker.node.position + Vector3(-0.3, 1.6, 0)
	court.ball_velocity = Vector3.ZERO
	court._air_strike(striker, false, -1.0, true)
	# Act: through the wind-up and flight into the net.
	for i in 240:
		court._physics_process(DT)
		if court.state == "goal":
			break
	# Assert: the bicycle striker scores without the teammate touching it.
	assert_str(court.state).is_equal("goal")
	assert_int(int(court.score[0])).is_equal(1)
	assert_int(court.last_kicker).is_equal(striker.index)

func test_a_human_teammate_cannot_air_strike_a_cinematic_shot() -> void:
	# Arrange: another teammate fired a cinematic shot; the local player is
	# right under the ball and presses shoot.
	var court := _match()
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)
	var me = mates[0]
	var striker = mates[1]
	court.owner_index = -1
	court.last_touch_team = 0
	court.last_kicker = striker.index
	court._cinema_shot = true
	court._cinema_shot_actor = striker.index
	court.ball.position = me.node.position + Vector3(0.4, 1.2, 0)
	court.ball_velocity = Vector3(22.0, 0.5, 0)
	# Act
	court._control(0, {"shoot": true}, DT)
	# Assert
	assert_int(court.last_kicker).is_equal(striker.index)

func test_a_missed_cinematic_shot_unblocks_teammates_after_end_wall() -> void:
	# Arrange: a cinematic shot flying wide into the end wall outside the goal.
	var court := _match()
	var mates: Array = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)
	var striker = mates[0]
	var mate = mates[1]
	court.owner_index = -1
	court.last_touch_team = 0
	court.last_kicker = striker.index
	court._cinema_shot = true
	court._cinema_shot_actor = striker.index
	court.ball.position = Vector3(court.HALF_LENGTH - 0.5, 0.6, 8.0)
	court.ball_velocity = Vector3(25.0, 0.0, 0.0)
	assert_bool(court._cinema_blocks(mate)).is_true()
	# Act
	for i in 10:
		court._step_free_ball(DT)
	# Assert
	assert_bool(court._cinema_shot).is_false()
	assert_bool(court._cinema_blocks(mate)).is_false()

func test_a_forced_bicycle_always_turns_back_to_the_goal() -> void:
	# Arrange: facing toward the rival goal (+x) and forcing a bicycle with Shift.
	var court := _match()
	var me = court.athletes[court.controllers[0]]
	me.node.position = Vector3(11.0, 0, 0)
	me.facing = Vector3(1, 0, 0)
	court.owner_index = -1
	court.last_touch_team = 0
	court._cinema_cool = 0.0
	court.ball.position = me.node.position + Vector3(0.2, 1.7, 0)
	court.ball_velocity = Vector3.ZERO
	# Act
	court._air_strike(me, false, -1.0, true)
	# Assert: back to the goal (+x -> facing -x) and full bicycle pose active.
	assert_str(me.anim).is_equal("fut_bicicleta")
	assert_float(me.facing.x).is_less(-0.85)
	assert_float(float(court.cinema.velocity.x)).is_greater(10.0)

func test_a_cinematic_volley_uses_the_side_volley_pose() -> void:
	# Arrange: high cross in front of the player, charged for a cinematic volley.
	var court := _match()
	var me = court.athletes[court.controllers[0]]
	me.node.position = Vector3(10.0, 0, 0)
	me.facing = Vector3(1, 0, 0)
	court.owner_index = -1
	court.last_touch_team = 0
	court._last_kick_pass = true
	court.last_kicker = court.athletes.filter(func(a): return a.team == 0 and a.keeper)[0].index
	court.ball.position = me.node.position + Vector3(0.4, 1.15, 0)
	# Act
	court._air_strike(me, false, 1.0)
	# Assert
	assert_str(me.anim).is_equal("fut_voleio")
	assert_float(me.facing.x).is_greater(0.85)

func test_volley_picks_the_kicking_leg_from_the_ball_side() -> void:
	# Arrange: facing +x, right side is +z and left side is -z.
	var court := _match()
	var me = court.athletes[court.controllers[0]]
	me.node.position = Vector3(10.0, 0, 0)
	me.facing = Vector3(1, 0, 0)
	court.owner_index = -1
	court.last_touch_team = 0
	# Act & Assert: ball on right -> right leg (+1.0).
	court.ball.position = me.node.position + Vector3(0.4, 1.15, 0.5)
	court._air_strike(me, false, 1.0)
	assert_float(me.kick_side).is_equal(1.0)
	# Act & Assert: ball on left -> left leg (-1.0).
	court._cinema_end()
	court._cinema_cool = 0.0
	me.kick_cool = 0.0
	court.ball.position = me.node.position + Vector3(0.4, 1.15, -0.5)
	court._air_strike(me, false, 1.0)
	assert_float(me.kick_side).is_equal(-1.0)
