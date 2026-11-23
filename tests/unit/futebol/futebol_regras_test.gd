extends GdUnitTestSuite
## Unit tests for the futebol match rules chosen in the menu
## (game/soccer/regras_futebol.gd): defaults, team sizes, the player's seat,
## the end of the match by time or by goals, and the bots of each team.

const RULES := preload("res://game/soccer/regras_futebol.gd")

func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return rng

func test_empty_settings_are_the_old_match_4x4_by_time_player_at_home() -> void:
	var s := RULES.normalize({})
	assert_int(s.size).is_equal(4)
	assert_int(s.side).is_equal(0)
	assert_str(s.mode).is_equal("tempo")
	assert_int(s.duration).is_equal(180)
	assert_str(s.roster[0][2]).is_equal(RULES.YOU)

func test_invalid_values_fall_back_to_defaults() -> void:
	var s := RULES.normalize({"size": 9, "side": 5, "mode": "pênaltis", "roster": [["Ninguém"]]})
	assert_int(s.size).is_equal(4)
	assert_int(s.side).is_equal(1)
	assert_str(s.mode).is_equal("tempo")
	assert_str(s.roster[0][0]).is_equal(RULES.RANDOM)

func test_player_seat_follows_side_and_team_size() -> void:
	for size in RULES.SIZES:
		var s := RULES.normalize({"size": size, "side": 1})
		assert_int(s.roster[0].size()).is_equal(size)
		assert_int(s.roster[1].size()).is_equal(size)
		assert_str(s.roster[1][RULES.own_slot(size)]).is_equal(RULES.YOU)
		assert_bool(RULES.YOU in s.roster[0]).is_false()
		# The player never plays in goal.
		assert_int(RULES.own_slot(size)).is_greater(0)

func test_every_size_has_a_keeper_in_front_of_goal_and_one_spot_per_slot() -> void:
	for size in RULES.SIZES:
		assert_int(RULES.FORMATIONS[size].size()).is_equal(size)
		assert_float(RULES.formation_spot(size, 0).x).is_equal_approx(-16.2, 0.001)

func test_by_time_tie_at_full_time_goes_to_golden_goal() -> void:
	var s := RULES.normalize({"mode": "tempo", "duration": 300})
	assert_float(RULES.start_seconds(s)).is_equal(300.0)
	assert_str(RULES.verdict(s, [1, 1], 10.0, false)).is_equal("play")
	assert_str(RULES.verdict(s, [1, 1], 0.0, false)).is_equal("golden")
	assert_str(RULES.verdict(s, [2, 1], 0.0, false)).is_equal("finish")

func test_by_time_a_lead_does_not_end_the_match_early() -> void:
	var s := RULES.normalize({"mode": "tempo"})
	assert_str(RULES.verdict(s, [9, 0], 60.0, false)).is_equal("play")

func test_golden_goal_ends_on_the_next_goal() -> void:
	var s := RULES.normalize({})
	assert_str(RULES.verdict(s, [2, 2], 0.0, true)).is_equal("golden")
	assert_str(RULES.verdict(s, [2, 3], 0.0, true)).is_equal("finish")

func test_by_goals_first_to_target_wins() -> void:
	var s := RULES.normalize({"mode": "gols", "goals": 3})
	assert_str(RULES.verdict(s, [2, 2], 400.0, false)).is_equal("play")
	assert_str(RULES.verdict(s, [2, 3], 400.0, false)).is_equal("finish")

func test_by_goals_has_a_time_limit_of_10_minutes() -> void:
	var s := RULES.normalize({"mode": "gols", "goals": 5, "duration": 180})
	assert_float(RULES.start_seconds(s)).is_equal(600.0)
	assert_str(RULES.verdict(s, [2, 1], 0.0, false)).is_equal("finish")
	assert_str(RULES.verdict(s, [1, 1], 0.0, false)).is_equal("golden")

func test_chosen_bots_stay_and_random_seats_get_unused_bots() -> void:
	var s := RULES.normalize({"size": 4, "roster": [["Luis", RULES.RANDOM, RULES.YOU, "Marcos"], [RULES.RANDOM, "Hian", RULES.RANDOM, RULES.RANDOM]]})
	var names := RULES.resolve_names(s.roster, _rng())
	assert_str(names[0][0]).is_equal("Luis")
	assert_str(names[0][2]).is_equal(RULES.YOU)
	assert_str(names[0][3]).is_equal("Marcos")
	assert_str(names[1][1]).is_equal("Hian")
	var bots: Array = names[0] + names[1]
	bots.erase(RULES.YOU)
	for name in bots:
		assert_bool(RULES.BOTS.has(name)).is_true()
		assert_int(bots.count(name)).is_equal(1)

func test_the_same_bot_picked_twice_plays_only_once() -> void:
	var s := RULES.normalize({"size": 2, "roster": [["Pedro", RULES.YOU], ["Pedro", "Pedro"]]})
	var names := RULES.resolve_names(s.roster, _rng())
	assert_str(names[0][0]).is_equal("Pedro")
	assert_str(names[1][0]).is_not_equal("Pedro")
	assert_str(names[1][1]).is_not_equal("Pedro")
	assert_str(names[1][0]).is_not_equal(names[1][1])

func test_goal_line_describes_the_end_of_the_match() -> void:
	assert_str(RULES.goal_line(RULES.normalize({"mode": "tempo", "duration": 480}))).is_equal("8 min")
	assert_str(RULES.goal_line(RULES.normalize({"mode": "gols", "goals": 7}))).is_equal("Até 7 gols")

func test_bots_are_the_friends_of_the_other_sports() -> void:
	var volleyball := preload("res://game/volleyball/catalog.gd")
	for name in RULES.BOTS:
		assert_bool(volleyball.BOTS.has(name)).is_true()
	assert_int(RULES.BOTS.size()).is_equal(volleyball.BOTS.size())

func test_4x4_has_enough_bots_for_every_seat_without_repeats() -> void:
	# Arrange: 4x4, every bot seat random.
	var s := RULES.normalize({"size": 4})
	# Act
	var names := RULES.resolve_names(s.roster, _rng())
	# Assert: 7 different friends besides the player.
	var bots: Array = names[0] + names[1]
	bots.erase(RULES.YOU)
	assert_int(bots.size()).is_equal(7)
	for name in bots:
		assert_bool(RULES.BOTS.has(name)).is_true()
		assert_int(bots.count(name)).is_equal(1)

func test_open_seats_are_the_outfield_players_of_both_teams() -> void:
	assert_array(RULES.open_seats(2)).is_equal([1, 3])
	assert_array(RULES.open_seats(4)).is_equal([1, 2, 3, 5, 6, 7])
	assert_int(RULES.seat_team(5, 4)).is_equal(1)
	assert_int(RULES.seat_team(3, 4)).is_equal(0)

func test_people_take_their_seats_and_the_hosts_old_seat_goes_to_a_bot() -> void:
	# Arrange: 3x3 set up by the host at home (YOU in slot 2), Pedro picked as away keeper.
	var s := RULES.normalize({"size": 3, "roster": [[RULES.RANDOM, RULES.RANDOM, RULES.YOU], ["Pedro", RULES.RANDOM, RULES.RANDOM]]})
	# Act: the host moved to seat 1, a guest took seat 5.
	var roster := RULES.with_people(s.roster, [1, 5], 3)
	# Assert
	assert_array(roster[0]).is_equal([RULES.RANDOM, RULES.YOU, RULES.RANDOM])
	assert_array(roster[1]).is_equal(["Pedro", RULES.RANDOM, RULES.YOU])
	var names := RULES.resolve_names(roster, _rng())
	assert_str(names[1][0]).is_equal("Pedro")
	assert_int((names[0] + names[1]).count(RULES.YOU)).is_equal(2)

const DISPUTA := {"chance_base": 0.8, "peso_tecnica": 2.5, "peso_forca": 1.5, "chance_min": 0.45, "chance_max": 0.97, "bola_forte": 17.0}

func test_a_strong_carrier_shields_the_ball_from_a_tackle() -> void:
	# Arrange: same technique on both sides; carrier average vs strong (porte).
	var average := RULES.tackle_odds(1.0, 1.0, 1.0, DISPUTA)
	# Act
	var strong := RULES.tackle_odds(1.0, 1.0, 1.15, DISPUTA)
	var light := RULES.tackle_odds(1.0, 1.0, 0.9, DISPUTA)
	# Assert
	assert_float(average).is_equal_approx(0.8, 0.0001)
	assert_float(strong).is_less(average)
	assert_float(light).is_greater(average)

func test_tackle_odds_stay_between_the_limits() -> void:
	assert_float(RULES.tackle_odds(1.21, 0.88, 0.88, DISPUTA)).is_equal(0.97)
	assert_float(RULES.tackle_odds(0.88, 1.21, 1.21, DISPUTA)).is_equal(0.45)

func test_technique_still_decides_more_than_strength() -> void:
	# A tackler with much better technique beats a strong carrier.
	assert_float(RULES.tackle_odds(1.15, 0.9, 1.15, DISPUTA)).is_greater(RULES.tackle_odds(1.0, 1.0, 1.0, DISPUTA))

func test_reach_in_the_block_stops_harder_balls() -> void:
	assert_float(RULES.stop_pace(1.0, DISPUTA)).is_equal(17.0)
	# Tall Saltador with Muralha (block multiplier 1.203, atributos-atleta.md).
	assert_float(RULES.stop_pace(1.203, DISPUTA)).is_greater(20.0)
