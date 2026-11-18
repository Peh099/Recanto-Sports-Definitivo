extends GdUnitTestSuite

const STATE := preload("res://game/volleyball/lan_state.gd")
const SESSION := preload("res://game/volleyball/lan_session.gd")

func host() -> Node:
	var session: Node = auto_free(SESSION.new())
	session.hosting = true
	session.started = true
	session.generation = 4
	session.players = {2: {"slot": 3}}
	return session

func test_input_rejects_nonfinite_vectors_and_limits_reach() -> void:
	var data := STATE.clean_input({"move": Vector2(INF, 0), "stick": Vector2(50, 50), "aim": Vector3(100, 100, -100)})
	assert_vector(data.move).is_equal(Vector2.ZERO)
	assert_float(data.stick.length()).is_equal_approx(1.0, 0.0001)
	assert_vector(data.aim).is_equal(Vector3(25, 0, -30))

func test_only_current_members_can_control_their_assigned_seat() -> void:
	var session := host()
	session._accept_input(7, 4, 1, {"move": Vector2.ONE}, false)
	session._accept_input(2, 3, 1, {"move": Vector2.ONE}, false)
	assert_dict(session.inputs).is_empty()
	session._accept_input(2, 4, 2, {"move": Vector2.RIGHT, "slot": 0}, false)
	assert_bool(session.inputs.has(0)).is_false()
	assert_vector(session.input_for(3).move).is_equal(Vector2.RIGHT)

func test_delayed_reliable_edges_survive_newer_movement_packets() -> void:
	var session := host()
	session._accept_input(2, 4, 30, {"move": Vector2.RIGHT}, false)
	session._accept_input(2, 4, 28, {"jump": true, "hit": true}, true)
	session._accept_input(2, 4, 29, {"jump": false, "hit": false}, true)
	assert_bool(session.input_for(3).jump).is_true()
	assert_bool(session.input_for(3).hit).is_false()
	session._accept_input(2, 4, 28, {"hit": true}, true)
	assert_bool(session.input_for(3).hit).is_false()

func test_stale_input_releases_all_buttons_and_stops_motion() -> void:
	var session := host()
	session._accept_input(2, 4, 1, {"jump": true, "move": Vector2.RIGHT}, true)
	session.input_times[3] = Time.get_ticks_msec() - 1000
	assert_dict(session.input_for(3)).is_empty()
	assert_bool(session.transitions.has(3)).is_false()
