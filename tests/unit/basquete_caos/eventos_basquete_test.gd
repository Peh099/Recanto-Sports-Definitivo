extends GdUnitTestSuite
## Basquete Caos, fase 2 (game/basketball/eventos_basquete.gd): each court's
## deck of events, the waits, when an event may start, the 1,2 s cap on
## being out of play, and the geometry of each event (kite line, motorbike
## lane, roots and craters, portals, the orbiting rim, the slippery floor).
## Numbers: mecanicas_basquete.json "caos.eventos".

const EVENTS := preload("res://game/basketball/eventos_basquete.gd")
const HALF := Vector2(7.0, 12.0)

func _rng(seed_value := 7) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

func _calm() -> Dictionary:
	return {"event": false, "special": false, "restart": false, "waited": true}

# ------------------------------------------------------------------ decks ---
func test_each_court_draws_only_its_own_four_events() -> void:
	assert_array(EVENTS.deck("street")).contains_exactly(["apagao", "vira_lata", "pipa", "moto"])
	assert_array(EVENTS.deck("jungle")).contains_exactly(["cipo", "macaco", "chuva", "raiz"])
	assert_array(EVENTS.deck("space")).contains_exactly(["gravidade_zero", "portais", "meteoros", "aro_orbita"])
	assert_array(EVENTS.deck("praia")).is_empty()

func test_the_bag_deals_all_four_before_any_repeats_and_never_twice_in_a_row() -> void:
	var rng := _rng()
	var bag: Array = []
	var previous := ""
	for round_index in 5:
		var seen := {}
		for _i in 4:
			var kind := EVENTS.draw(rng, "jungle", bag, previous)
			assert_str(kind).is_not_equal(previous)
			assert_array(EVENTS.deck("jungle")).contains([kind])
			seen[kind] = true
			previous = kind
		assert_int(seen.size()).is_equal(4)

func test_the_first_event_waits_five_seconds_then_six_to_eleven() -> void:
	assert_float(EVENTS.first_wait()).is_equal_approx(5.0, 0.001)
	var rng := _rng(3)
	for _i in 40:
		assert_float(EVENTS.next_wait(rng)).is_between(6.0, 11.0)

# ------------------------------------------------------------------- gate ---
func test_an_event_starts_only_when_nothing_else_is_going_on() -> void:
	assert_bool(EVENTS.may_start(_calm())).is_true()
	for key in ["event", "special", "restart"]:
		var state := _calm()
		state[key] = true
		assert_bool(EVENTS.may_start(state)).is_false()
	var early := _calm()
	early.waited = false
	assert_bool(EVENTS.may_start(early)).is_false()

func test_nobody_is_out_of_play_longer_than_volta_max() -> void:
	assert_float(EVENTS.knock(1.9)).is_equal_approx(1.9, 0.001)
	assert_float(EVENTS.knock(4.0)).is_equal_approx(2.5, 0.001)
	for kind in ["pipa", "moto", "raiz", "meteoros"]:
		assert_float(EVENTS.knock_of(kind)).is_less_equal(2.5)
		assert_float(EVENTS.knock_of(kind)).is_greater_equal(1.5)

func test_every_event_is_warned_at_least_one_second_ahead() -> void:
	assert_float(EVENTS.warning()).is_greater_equal(1.0)

# ------------------------------------------------------------------- kite ---
func test_running_across_the_kite_line_trips_but_walking_or_jumping_passes() -> void:
	var line := 2.0
	assert_bool(EVENTS.kite_trips(Vector3(0, 0, 1.9), Vector3(0, 0, 2.1), line, 6.0)).is_true()
	assert_bool(EVENTS.kite_trips(Vector3(0, 0, 1.9), Vector3(0, 0, 2.1), line, 3.0)).is_false()
	assert_bool(EVENTS.kite_trips(Vector3(0, 0.6, 1.9), Vector3(0, 0.6, 2.1), line, 6.0)).is_false()
	assert_bool(EVENTS.kite_trips(Vector3(0, 0, 1.0), Vector3(0, 0, 1.5), line, 6.0)).is_false()

# ------------------------------------------------------------------ moto ---
func test_the_bike_hits_inside_its_lane_and_pushes_toward_the_middle() -> void:
	var lane := EVENTS.bike_lane(1.0, HALF)
	assert_float(lane).is_equal_approx(10.6, 0.001)
	assert_bool(EVENTS.bike_hits(Vector3(2.0, 0, 11.2), lane, 2.5)).is_true()
	assert_bool(EVENTS.bike_hits(Vector3(2.0, 0, 9.2), lane, 2.5)).is_false()
	assert_bool(EVENTS.bike_hits(Vector3(5.0, 0, 11.2), lane, 2.5)).is_false()
	var pushed := EVENTS.bike_push(Vector3(2.0, 0, 11.2), lane)
	assert_float(pushed.z).is_equal_approx(11.2 - 2.2, 0.001)
	# Multiple passes span varied regions of the whole court.
	var lanes := EVENTS.bike_lanes(_rng(9), 3, HALF)
	assert_int(lanes.size()).is_equal(3)
	var lo := INF
	var hi := -INF
	for z in lanes:
		assert_float(absf(z)).is_less_equal(HALF.y - 1.4)
		lo = minf(lo, z)
		hi = maxf(hi, z)
	assert_float(hi - lo).is_greater(HALF.y * 0.7)

# ----------------------------------------------------- roots and craters ---
func test_the_spots_stay_on_the_court_and_apart() -> void:
	var rng := _rng(11)
	for _i in 20:
		var spots := EVENTS.spots(rng, 3, HALF, 2.4)
		assert_int(spots.size()).is_equal(3)
		for a in spots.size():
			assert_float(absf(spots[a].x)).is_less_equal(HALF.x - 1.0)
			assert_float(absf(spots[a].z)).is_less_equal(HALF.y - 1.5)
			for b in range(a + 1, spots.size()):
				assert_float(Vector2(spots[a].x - spots[b].x, spots[a].z - spots[b].z).length()).is_greater_equal(2.4)

func test_a_crater_slows_whoever_walks_in_it() -> void:
	var craters := [Vector3(1, 0, 1)]
	assert_float(EVENTS.speed_scale(Vector3(1.5, 0, 1), craters, 1.3, 0.6)).is_equal_approx(0.6, 0.001)
	assert_float(EVENTS.speed_scale(Vector3(4, 0, 1), craters, 1.3, 0.6)).is_equal(1.0)

func test_a_root_blocks_the_way_while_it_stands() -> void:
	var roots := [Vector3(0, 0, 3)]
	assert_bool(EVENTS.blocked(Vector3(0.5, 0, 3), roots, 0.7)).is_true()
	assert_bool(EVENTS.blocked(Vector3(2.0, 0, 3), roots, 0.7)).is_false()

# --------------------------------------------------------------- portals ---
func test_a_ball_through_one_portal_comes_out_of_the_other_at_the_same_offset() -> void:
	var a := Vector3(1.0, 1.9, -5.0)
	var b := Vector3(-2.0, 1.9, 5.5)
	var out := EVENTS.portal_exit(Vector3(1.2, 2.0, -5.2), Vector3(1.2, 2.0, -4.8), a, b, 0.9)
	assert_bool(out.has("at")).is_true()
	assert_vector(out.at).is_equal_approx(Vector3(-1.8, 2.0, 5.5), Vector3.ONE * 0.01)
	assert_bool(EVENTS.portal_exit(Vector3(3.0, 2.0, -5.2), Vector3(3.0, 2.0, -4.8), a, b, 0.9).is_empty()).is_true()
	assert_bool(EVENTS.portal_exit(Vector3(1.2, 2.0, -4.0), Vector3(1.2, 2.0, -3.8), a, b, 0.9).is_empty()).is_true()

# ----------------------------------------------------------- orbit, rain ---
func test_the_orbiting_rim_circles_on_the_court_side_of_the_board() -> void:
	# A circle of radius 0,6 m that touches the rim's own spot, in front of the board.
	for step in 30:
		var offset := EVENTS.rim_offset(step * 0.1, 1.0, 0.6, 3.0)
		assert_float((offset - Vector3(0, 0, -0.6)).length()).is_equal_approx(0.6, 0.001)
		assert_float(offset.z).is_less_equal(0.001)
	assert_float(EVENTS.rim_offset(1.5, 1.0, 0.6, 3.0).z).is_equal_approx(-1.2, 0.001)
	assert_float(EVENTS.rim_offset(1.5, -1.0, 0.6, 3.0).z).is_equal_approx(1.2, 0.001)
	assert_vector(EVENTS.rim_offset(0.0, 1.0, 0.6, 3.0)).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)

func test_the_rain_halves_the_braking() -> void:
	var previous := Vector3(6, 0, 0)
	var dry := EVENTS.slide(previous, Vector3.ZERO, 0.1, 1.0)
	var wet := EVENTS.slide(previous, Vector3.ZERO, 0.1, 0.5)
	assert_float(previous.length() - dry.length()).is_equal_approx(2.8, 0.001)
	assert_float(previous.length() - wet.length()).is_equal_approx(1.4, 0.001)

func test_the_lucky_vine_dunk_is_worth_three_only_near_the_rim() -> void:
	assert_int(EVENTS.vine_dunk_value(2, 1.5, true)).is_equal(3)
	assert_int(EVENTS.vine_dunk_value(2, 3.0, true)).is_equal(2)
	assert_int(EVENTS.vine_dunk_value(2, 1.5, false)).is_equal(2)

func test_the_monkey_throws_the_ball_back_to_its_spot() -> void:
	var from := Vector3(5.5, 8.0, 2.0)
	var to := Vector3(-1.0, 0.23, -3.0)
	var velocity := EVENTS.throw_velocity(from, to, 1.1, 9.0)
	var t := 1.1
	var landing := from + velocity * t + Vector3.DOWN * 0.5 * 9.0 * t * t
	assert_vector(landing).is_equal_approx(to, Vector3.ONE * 0.01)
