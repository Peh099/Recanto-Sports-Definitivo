extends GdUnitTestSuite
## Unit tests for the pure rules of game/core/campeonato.gd
## (design/campeonato.md). Runs with gdUnit4: see tests/README.md.

const CHAMP := preload("res://game/core/campeonato.gd")

## Fixed tuning so the tests do not depend on campeonato.json balance changes.
const T := {"pontos_colocacao": [10, 6, 4, 2], "participantes_min": 2, "participantes_max": 4}
const FOUR := ["Você", "Luis", "Hian", "Edinho"]
const THREE := ["Você", "Luis", "Hian"]
const TWO := ["Você", "Luis"]
const SEED := 1234


## Asserts [param actual] equals [param expected], naming the value in the failure.
func _expect(actual: Variant, expected: Variant, what: String) -> void:
	assert_that(actual).override_failure_message("%s: esperado %s, veio %s" % [what, str(expected), str(actual)]).is_equal(expected)

## {id: points} of a rank() / score_match() result.
func _points(ranks: Dictionary) -> Dictionary:
	var out := {}
	for id in ranks:
		out[id] = ranks[id].points
	return out


func test_team_size_follows_participants_and_sport_minimum() -> void:
	_expect(CHAMP.team_size("tenis", 4), 2, "tênis com 4")
	_expect(CHAMP.team_size("tenis", 2), 1, "tênis com 2")
	_expect(CHAMP.team_size("sinuca", 3), 2, "sinuca com 3")
	_expect(CHAMP.team_size("futebol", 2), 2, "futebol com 2")
	_expect(CHAMP.team_size("volei", 2), 2, "vôlei com 2")

func test_can_start_needs_two_to_four_and_a_sport() -> void:
	_expect(CHAMP.can_start(T, TWO, ["golfe"]), true, "2 participantes")
	_expect(CHAMP.can_start(T, FOUR, ["tenis", "golfe"]), true, "4 participantes")
	_expect(CHAMP.can_start(T, ["Você"], ["golfe"]), false, "1 participante")
	_expect(CHAMP.can_start(T, FOUR + ["Pedro"], ["golfe"]), false, "5 participantes")
	_expect(CHAMP.can_start(T, FOUR, []), false, "sem esportes")
	_expect(CHAMP.can_start(T, FOUR, ["xadrez"]), false, "esporte desconhecido")

func test_lineup_with_three_fills_one_seat() -> void:
	var teams: Array = CHAMP.lineup("tenis", THREE, SEED).teams
	_expect(teams[0].size(), 2, "time 0")
	_expect(teams[1].size(), 2, "time 1")
	var seats: Array = teams[0] + teams[1]
	_expect(seats.count(CHAMP.FILL), 1, "enchimentos")
	for id in THREE:
		_expect(seats.count(id), 1, "vagas de %s" % id)

func test_lineup_with_two_in_soccer_fills_both_teams() -> void:
	var teams: Array = CHAMP.lineup("futebol", TWO, SEED).teams
	_expect(teams[0].count(CHAMP.FILL), 1, "enchimento no time 0")
	_expect(teams[1].count(CHAMP.FILL), 1, "enchimento no time 1")

func test_lineup_is_the_same_for_the_same_seed() -> void:
	_expect(CHAMP.lineup("basquete", FOUR, SEED), CHAMP.lineup("basquete", FOUR, SEED), "mesma semente")

func test_golf_lineup_has_every_participant() -> void:
	var golfers: Array = CHAMP.lineup("golfe", FOUR, SEED).golfers
	golfers.sort()
	var expected := FOUR.duplicate()
	expected.sort()
	_expect(golfers, expected, "golfistas")

func test_two_vs_two_pays_eight_to_winners_and_three_to_losers() -> void:
	var played := {"teams": [["Você", "Luis"], ["Hian", "Edinho"]]}
	var ranks := CHAMP.score_match(T, "basquete", played, {"score": [11, 7]})
	_expect(_points(ranks), {"Você": 8.0, "Luis": 8.0, "Hian": 3.0, "Edinho": 3.0}, "pontos")
	_expect(ranks["Hian"].place, 3, "colocação dos perdedores")

func test_team_draw_splits_every_place() -> void:
	var played := {"teams": [["Você", "Luis"], ["Hian", "Edinho"]]}
	var ranks := CHAMP.score_match(T, "futebol", played, {"score": [2, 2]})
	_expect(_points(ranks), {"Você": 5.5, "Luis": 5.5, "Hian": 5.5, "Edinho": 5.5}, "pontos no empate")

func test_filler_is_never_ranked() -> void:
	var played := {"teams": [["Você", CHAMP.FILL], ["Luis", "Hian"]]}
	var ranks := CHAMP.score_match(T, "tenis", played, {"score": [2, 0]})
	_expect(_points(ranks), {"Você": 10.0, "Luis": 5.0, "Hian": 5.0}, "pontos com enchimento")

func test_golf_fewer_strokes_wins_and_ties_share() -> void:
	var played := {"golfers": ["Você", "Luis", "Hian"]}
	var ranks := CHAMP.score_match(T, "golfe", played, {"totals": {"Você": 14, "Luis": 12, "Hian": 14}, "lower_better": true})
	_expect(_points(ranks), {"Luis": 10.0, "Você": 5.0, "Hian": 5.0}, "pontos no golfe")

func test_golf_race_more_points_wins() -> void:
	var played := {"golfers": ["Você", "Luis"]}
	var ranks := CHAMP.score_match(T, "golfe", played, {"totals": {"Você": 3, "Luis": 5}, "lower_better": false})
	_expect(_points(ranks), {"Luis": 10.0, "Você": 6.0}, "pontos na corrida")

func test_standings_break_ties_by_first_places() -> void:
	# Arrange: Você 10 + 2 = 12, Luis 6 + 6 = 12; Você has a 1st place.
	var results := [
		{"ranks": {"Você": {"points": 10.0, "place": 1}, "Luis": {"points": 6.0, "place": 2}}},
		{"ranks": {"Você": {"points": 2.0, "place": 4}, "Luis": {"points": 6.0, "place": 2}}},
	]
	var table := CHAMP.standings(["Luis", "Você"], results)
	_expect(table.map(func(r): return r.id), ["Você", "Luis"], "ordem")
	_expect(table.map(func(r): return r.position), [1, 2], "posições")

func test_standings_share_position_when_fully_tied() -> void:
	var results := [{"ranks": {"Você": {"points": 8.0, "place": 1}, "Luis": {"points": 8.0, "place": 1}}}]
	var table := CHAMP.standings(["Você", "Luis"], results)
	_expect(table.map(func(r): return r.position), [1, 1], "posições empatadas")

func test_record_advances_and_finishes() -> void:
	var state := CHAMP.create(TWO, ["tenis", "golfe"], 1, SEED)
	var tennis: Dictionary = CHAMP.next_lineup(state)
	var winner: String = tennis.teams[0][0]
	CHAMP.record(T, state, {"score": [2, 1]})
	_expect(CHAMP.next_sport(state), "golfe", "próximo esporte")
	CHAMP.record(T, state, {"totals": {"Você": 10, "Luis": 10}, "lower_better": true})
	_expect(CHAMP.is_finished(state), true, "terminou")
	var table := CHAMP.standings(state.participants, state.results)
	_expect(table[0].id, winner, "líder")
	_expect(table[0].points, 18.0, "pontos do líder")

func test_seats_split_mates_and_rivals_around_you() -> void:
	var seats := CHAMP.seats({"teams": [["Luis", "Hian"], ["Edinho", "Você"]]})
	_expect(seats, {"you_team": 1, "mates": ["Edinho"], "rivals": ["Luis", "Hian"]}, "assentos")

func test_match_outcome_puts_your_score_on_your_team() -> void:
	# Arrange: find which team the seed put the player on.
	var state := CHAMP.create(FOUR, ["basquete"], 1, SEED)
	state.playing = "basquete"
	var you_team: int = CHAMP.seats(CHAMP.next_lineup(state)).you_team
	# Act
	var outcome := CHAMP.match_outcome(state, true, {"sport": "basquete", "mine": 11, "theirs": 4})
	# Assert
	_expect(outcome.score[you_team], 11.0, "placar do seu time")
	_expect(outcome.score[1 - you_team], 4.0, "placar do outro time")

func test_match_outcome_uses_the_win_when_there_is_no_score() -> void:
	var state := CHAMP.create(TWO, ["sinuca"], 1, SEED)
	state.playing = "sinuca"
	var you_team: int = CHAMP.seats(CHAMP.next_lineup(state)).you_team
	var outcome := CHAMP.match_outcome(state, false, {"sport": "sinuca"})
	_expect(outcome.score[you_team], 0.0, "derrota")
	_expect(outcome.score[1 - you_team], 1.0, "vitória do rival")

func test_match_outcome_ignores_a_match_outside_the_championship() -> void:
	var state := CHAMP.create(TWO, ["tenis", "golfe"], 1, SEED)
	_expect(CHAMP.match_outcome(state, true, {"sport": "tenis", "mine": 2, "theirs": 0}), {}, "sem partida em jogo")
	state.playing = "tenis"
	_expect(CHAMP.match_outcome(state, true, {"sport": "golfe", "totals": {}}), {}, "outro esporte")

func test_match_outcome_passes_golf_totals() -> void:
	var state := CHAMP.create(TWO, ["golfe"], 1, SEED)
	state.playing = "golfe"
	var outcome := CHAMP.match_outcome(state, true, {"sport": "golfe", "totals": {"Você": 9, "Luis": 11}, "lower_better": true})
	_expect(outcome, {"totals": {"Você": 9, "Luis": 11}, "lower_better": true}, "totais do golfe")

func test_unique_name_adds_a_number_and_avoids_bots_and_you() -> void:
	_expect(CHAMP.unique_name("Ana", []), "Ana", "livre")
	_expect(CHAMP.unique_name("Ana", ["Ana"]), "Ana 2", "repetido")
	_expect(CHAMP.unique_name("Ana", ["Ana", "Ana 2"]), "Ana 3", "repetido duas vezes")
	_expect(CHAMP.unique_name("Pedro", []), "Pedro 2", "nome de bot amigo")
	_expect(CHAMP.unique_name("Você", []), "Você 2", "nome reservado")
	_expect(CHAMP.unique_name("  ", []), "Jogador", "vazio")

func test_playable_keeps_the_order_and_every_lan_sport() -> void:
	_expect(CHAMP.playable(["golfe", "basquete", "sinuca"], true), ["golfe", "basquete", "sinuca"], "na LAN")
	_expect(CHAMP.playable(["basquete", "futebol"], false), ["basquete", "futebol"], "local")
	_expect(CHAMP.playable(CHAMP.SPORTS, true), CHAMP.SPORTS, "os seis esportes na LAN")

func test_soccer_lan_lineup_grows_a_team_with_two_people() -> void:
	# Arrange: two people on the same 2-a-side team leave nobody for the goal.
	var played := {"teams": [["Ana", "Bia"], ["Luis", "Hian"]]}
	# Act
	var padded := CHAMP.soccer_lan_lineup(played, ["Ana", "Bia"])
	# Assert
	_expect(padded.teams, [["Ana", "Bia", CHAMP.FILL], ["Luis", "Hian", CHAMP.FILL]], "times")

func test_soccer_lan_lineup_keeps_size_when_a_bot_can_keep_goal() -> void:
	var played := {"teams": [["Ana", "Luis"], ["Bia", "Hian"]]}
	_expect(CHAMP.soccer_lan_lineup(played, ["Ana", "Bia"]).teams, played.teams, "times")

func test_soccer_seats_never_put_a_person_in_goal() -> void:
	var played := {"teams": [["Ana", "Bia", CHAMP.FILL], ["Luis", "Hian", CHAMP.FILL]]}
	var seats := CHAMP.soccer_seats(played, ["Ana", "Bia"])
	for id in ["Ana", "Bia", "Luis", "Hian"]:
		_expect(seats.has(id), true, "vaga de %s" % id)
	_expect(int(seats.Ana) % 3 != 0 and int(seats.Bia) % 3 != 0, true, "pessoas fora do gol")
	_expect(seats.values().map(func(s): return int(s) / 3), [0, 0, 1, 1], "times das vagas")

func test_soccer_seats_put_a_bot_participant_in_goal_when_there_is_no_filler() -> void:
	var seats := CHAMP.soccer_seats({"teams": [["Ana", "Luis"], ["Bia", "Hian"]]}, ["Ana", "Bia"])
	_expect(seats, {"Luis": 0, "Ana": 1, "Hian": 2, "Bia": 3}, "vagas")

func test_lan_match_outcome_uses_the_host_side() -> void:
	# Arrange: a LAN championship recorded on Ana's computer.
	var state := CHAMP.create(["Ana", "Bia", "Luis", "Hian"], ["futebol"], 1, SEED, "Ana", ["Ana", "Bia"])
	state.playing = "futebol"
	var ana_team: int = CHAMP.seats(CHAMP.next_lineup(state), "Ana").you_team
	# Act
	var outcome := CHAMP.match_outcome(state, true, {"sport": "futebol", "mine": 2, "theirs": 1})
	# Assert
	_expect(outcome.score[ana_team], 2.0, "placar do time da Ana")

func test_lan_state_is_never_saved_to_disk_flagged() -> void:
	var state := CHAMP.create(["Ana", "Luis"], ["golfe"], 1, SEED, "Ana", ["Ana"])
	_expect(state.lan, true, "campeonato LAN")
	_expect(CHAMP.create(TWO, ["golfe"], 1, SEED).lan, false, "campeonato local")

func test_points_text_uses_comma_for_fractions() -> void:
	_expect(CHAMP.points_text(8.0), "8", "inteiro")
	_expect(CHAMP.points_text(20.0 / 3.0), "6,7", "fração")
