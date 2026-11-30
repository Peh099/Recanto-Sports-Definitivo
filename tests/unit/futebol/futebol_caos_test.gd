extends GdUnitTestSuite
## Futebol Caos (game/soccer/caos_futebol.gd and its use in soccer.gd): two
## powers at most, the boxes, the special meter's priority, where a burning
## ball stops, the bots' choices, and a match playing each power.

const CHAOS := preload("res://game/soccer/caos_futebol.gd")
const RULES := preload("res://game/soccer/regras_futebol.gd")
const STATE := preload("res://game/soccer/estado_lan_futebol.gd")
const GAME_SCENE := "res://game/soccer/soccer.tscn"
const HALF_LENGTH := 17.0
const HALF_WIDTH := 10.5
const AREA_DEPTH := 4.0
const GRAVITY := 16.0

func _rng(seed_value := 7) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

# ----------------------------------------------------------------- slots ---
func test_an_athlete_keeps_two_powers_at_most() -> void:
	# Arrange
	var kept: Array = []
	# Act
	var first := CHAOS.keep(kept, "gelo")
	var second := CHAOS.keep(kept, "fogo")
	var third := CHAOS.keep(kept, "raio")
	# Assert
	assert_bool(first).is_true()
	assert_bool(second).is_true()
	assert_bool(third).is_false()
	assert_array(kept).is_equal(["gelo", "fogo"])

func test_an_unknown_power_is_never_kept() -> void:
	var kept: Array = []
	assert_bool(CHAOS.keep(kept, "teleporte")).is_false()
	assert_array(kept).is_empty()

func test_using_slot_two_leaves_slot_one_and_an_empty_slot_gives_nothing() -> void:
	# Arrange
	var kept: Array = ["gelo", "luvas"]
	# Act
	var used := CHAOS.take(kept, 1)
	var empty := CHAOS.take(kept, 1)
	# Assert
	assert_str(used).is_equal("luvas")
	assert_str(empty).is_equal("")
	assert_array(kept).is_equal(["gelo"])

# ----------------------------------------------------------------- boxes ---
func test_every_power_can_be_drawn() -> void:
	# Arrange
	var rng := _rng()
	var seen := {}
	# Act
	for i in 400:
		seen[CHAOS.draw_power(rng)] = true
	# Assert
	for power in CHAOS.POWERS:
		assert_bool(seen.has(power)).is_true()

func test_boxes_drop_between_the_areas_inside_the_boards_and_apart() -> void:
	# Arrange
	var rng := _rng(3)
	var taken: Array = []
	# Act
	for i in 3:
		var spot := CHAOS.box_spot(rng, HALF_LENGTH, HALF_WIDTH, AREA_DEPTH, taken)
		# Assert
		assert_bool(spot.is_finite()).is_true()
		assert_float(absf(spot.x)).is_less(HALF_LENGTH - AREA_DEPTH)
		assert_float(absf(spot.z)).is_less(HALF_WIDTH)
		for other in taken:
			assert_float(Vector2(spot.x, spot.z).distance_to(Vector2(other.x, other.z))).is_greater_equal(CHAOS.BOX_GAP)
		taken.append(spot)

func test_a_box_is_picked_only_by_someone_touching_it() -> void:
	assert_bool(CHAOS.picks_box(Vector3(1.0, 0, 0.3), Vector3(1.0, 0, 0))).is_true()
	assert_bool(CHAOS.picks_box(Vector3(3.0, 0, 0), Vector3(1.0, 0, 0))).is_false()

# --------------------------------------------------------------- special ---
func test_the_special_fills_most_by_goal_then_assist_then_tackle_then_shot() -> void:
	# Act
	var goal := CHAOS.merit_points("gol")
	var assist := CHAOS.merit_points("assistencia")
	var tackle := CHAOS.merit_points("roubada")
	var shot := CHAOS.merit_points("chute")
	# Assert
	assert_float(goal).is_greater(assist)
	assert_float(assist).is_greater(tackle)
	assert_float(tackle).is_greater(shot)
	assert_float(shot).is_greater(0.0)

func test_the_meter_never_passes_full() -> void:
	# Arrange
	var meter := 0.0
	# Act
	for i in 10:
		meter = CHAOS.add_merit(meter, "gol")
	# Assert
	assert_float(meter).is_equal(CHAOS.meter_max())
	assert_bool(CHAOS.meter_full(meter)).is_true()
	assert_bool(CHAOS.meter_full(CHAOS.meter_max() - 1.0)).is_false()

# ------------------------------------------------------------------ fire ---
func test_a_burning_ball_stops_on_the_ground_in_front_of_whoever_it_hit() -> void:
	# Arrange: the ball came from the left (-x) of the keeper.
	var keeper := Vector3(16.0, 0, 0.5)
	var from := Vector3(15.0, 0.8, 0.5)
	# Act
	var stop := CHAOS.burn_stop(keeper, from)
	# Assert
	assert_float(stop.y).is_equal(0.0)
	assert_float(stop.x).is_less(keeper.x)
	assert_float(Vector2(stop.x, stop.z).distance_to(Vector2(keeper.x, keeper.z))).is_less(1.0)

func test_only_the_giant_hands_stop_the_special_a_super_shot_stops_at_any_keeper() -> void:
	assert_bool(CHAOS.keeper_stops(CHAOS.FIRE_SPECIAL, false)).is_false()
	assert_bool(CHAOS.keeper_stops(CHAOS.FIRE_SPECIAL, true)).is_true()
	assert_bool(CHAOS.keeper_stops(CHAOS.FIRE_SHOT, false)).is_true()

func test_an_aimed_ball_reaches_the_target_height() -> void:
	# Arrange
	var from := Vector3(0, 0.22, 0)
	var target := Vector3(17.6, 1.0, 1.0)
	var pace := 30.0
	# Act
	var v := CHAOS.aimed_velocity(from, target, pace, GRAVITY)
	var t := Vector2(target.x - from.x, target.z - from.z).length() / pace
	var y := from.y + v.y * t - 0.5 * GRAVITY * t * t
	# Assert
	assert_float(Vector2(v.x, v.z).length()).is_equal_approx(pace, 0.001)
	assert_float(y).is_equal_approx(target.y, 0.001)

# ------------------------------------------------------------------ bots ---
func test_a_bot_with_the_ball_near_goal_fires_the_super_shot() -> void:
	var slot := CHAOS.bot_slot(["raio", "fogo"], {"has_ball": true, "goal_distance": 10.0, "pressure": 5.0, "ball_distance": 0.0})
	assert_int(slot).is_equal(1)

func test_a_bot_freezes_a_rival_shot_at_its_goal() -> void:
	var slot := CHAOS.bot_slot(["gelo"], {"has_ball": false, "rival_shot": true, "ball_distance": 9.0})
	assert_int(slot).is_equal(0)

func test_a_bot_keeps_its_power_when_it_does_not_help() -> void:
	var slot := CHAOS.bot_slot(["luvas", "ginga"], {"has_ball": false, "ball_distance": 3.0, "pressure": 6.0})
	assert_int(slot).is_equal(-1)

func test_a_bot_fires_the_special_only_full_with_the_ball_in_range() -> void:
	assert_bool(CHAOS.bot_special(CHAOS.meter_max(), true, 15.0)).is_true()
	assert_bool(CHAOS.bot_special(CHAOS.meter_max() - 5.0, true, 15.0)).is_false()
	assert_bool(CHAOS.bot_special(CHAOS.meter_max(), false, 15.0)).is_false()
	assert_bool(CHAOS.bot_special(CHAOS.meter_max(), true, 30.0)).is_false()

# ------------------------------------------------------------- settings ---
func test_chaos_is_off_unless_asked_and_only_a_bool_turns_it_on() -> void:
	assert_bool(RULES.normalize({}).chaos).is_false()
	assert_bool(RULES.normalize({"chaos": true}).chaos).is_true()
	assert_bool(RULES.normalize({"chaos": "sim"}).chaos).is_false()

func test_a_guest_sends_the_chaos_buttons() -> void:
	var clean := STATE.clean_input({"power1": true, "special": true})
	assert_bool(clean.power1).is_true()
	assert_bool(clean.power2).is_false()
	assert_bool(clean.special).is_true()

# ----------------------------------------------------------------- match ---
## A Caos match with no intro (headless), the bots playing.
func _match() -> Node:
	var court: Node = load(GAME_SCENE).instantiate()
	court.preset_settings = {"size": 2, "chaos": true}
	add_child(court)
	court.state = "play"
	return auto_free(court)

func test_frozen_ball_leaves_the_carrier_and_hangs_in_place() -> void:
	# Arrange
	var court := _match()
	var carrier = court.athletes[court.owner_index]
	carrier.powers = ["gelo"]
	var at: Vector3 = court.ball.position
	# Act
	court._use_power(carrier, 0)
	court._step_ball(0.5)
	# Assert
	assert_int(court.owner_index).is_equal(-1)
	assert_float(court.ball.position.distance_to(Vector3(at.x, maxf(at.y, 0.22), at.z))).is_less(0.001)
	assert_float(court.ball_frozen).is_greater(0.0)
	assert_array(carrier.powers).is_empty()

func test_super_shot_burns_the_keeper_and_stops_in_front_of_him() -> void:
	# Arrange: a burning ball flying at the visiting keeper (team 1, at +x: team 0 attacks +x).
	var court := _match()
	var keeper = court.athletes[court.team_size]
	keeper.node.position = Vector3(16.2, 0, 0)
	court.owner_index = -1
	court.fire_ball = CHAOS.FIRE_SHOT
	court.fire_kicker = 1
	court.ball.position = Vector3(15.9, 0.9, 0)
	court.ball_velocity = Vector3(30, 0, 0)
	# Act
	court._fire_contacts(Vector3(15.0, 0.9, 0))
	# Assert
	assert_float(keeper.burned).is_greater(0.0)
	assert_float(keeper.stun).is_greater(0.0)
	assert_int(court.fire_ball).is_equal(CHAOS.FIRE_NONE)
	assert_float(court.ball_velocity.length()).is_equal(0.0)
	assert_float(court.ball.position.x).is_less(keeper.node.position.x)

func test_the_special_flies_through_outfield_players_and_the_giant_hands_hold_it() -> void:
	# Arrange
	var court := _match()
	var defender = court.athletes[court.team_size + 1]
	defender.node.position = Vector3(8.0, 0, 0)
	court.owner_index = -1
	court.fire_ball = CHAOS.FIRE_SPECIAL
	court.fire_kicker = 1
	court.ball.position = Vector3(8.0, 0.9, 0)
	court.ball_velocity = Vector3(34, 0, 0)
	# Act: through the defender...
	court._fire_contacts(Vector3(7.0, 0.9, 0))
	# Assert
	assert_float(defender.burned).is_equal(0.0)
	assert_int(court.fire_ball).is_equal(CHAOS.FIRE_SPECIAL)
	# Act: ...into a keeper with the giant hands.
	var keeper = court.athletes[court.team_size]
	keeper.node.position = Vector3(16.2, 0, 0)
	court.giant_hands[1] = 5.0
	court.ball.position = Vector3(15.4, 1.2, 0)
	court._fire_contacts(Vector3(14.5, 1.2, 0))
	# Assert
	assert_int(court.owner_index).is_equal(keeper.index)
	assert_float(keeper.burned).is_equal(0.0)

func test_a_super_dribbler_keeps_the_ball_and_the_tackler_falls() -> void:
	# Arrange
	var court := _match()
	var carrier = court.athletes[court.owner_index]
	var tackler = court.athletes[court.team_size + 1]
	carrier.ginga = 3.0
	tackler.node.position = carrier.node.position - Vector3(0.5, 0, 0)
	tackler.facing = Vector3.RIGHT
	tackler.tackle_t = 0.3
	# Act
	court._tackle_contact(tackler)
	# Assert
	assert_int(court.owner_index).is_equal(carrier.index)
	assert_float(tackler.stun).is_greater(0.0)

func test_a_goal_fills_the_scorer_and_the_assist() -> void:
	# Arrange
	var court := _match()
	var striker = court.athletes[1]
	court.team_size = 2
	court.last_kicker = striker.index
	court.assist_from = -1
	court._in_net = 1.0
	court.owner_index = -1
	court.ball.position = Vector3(17.5, 0.5, 0)
	# Act
	court._check_goal()
	# Assert
	assert_float(striker.meter).is_equal(CHAOS.merit_points("gol"))
	assert_int(court.score[0]).is_equal(1)

func test_a_snapshot_carries_the_chaos_to_a_guest() -> void:
	# Arrange
	var host := _match()
	var guest := _match()
	host.athletes[1].powers = ["luvas", "raio"]
	host.athletes[1].meter = 55.0
	host.athletes[2].burned = 2.0
	host.boxes = {4: ["gelo", Vector3(2, 0, 3)]}
	host.giant_hands = [0.0, 6.0]
	host.ball_frozen = 1.5
	# Act
	guest.chaos_apply(host.chaos_pack())
	# Assert
	assert_array(guest.athletes[1].powers).is_equal(["luvas", "raio"])
	assert_float(guest.athletes[1].meter).is_equal(55.0)
	assert_float(guest.athletes[2].burned).is_equal(2.0)
	assert_bool(guest.boxes.has(4)).is_true()
	assert_float(guest.giant_hands[1]).is_equal(6.0)
	assert_float(guest.ball_frozen).is_equal(1.5)
