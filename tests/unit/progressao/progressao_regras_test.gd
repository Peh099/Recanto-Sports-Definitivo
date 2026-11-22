extends GdUnitTestSuite
## Unit tests for the pure rules of game/core/progresso_atleta.gd.
## Runs with gdUnit4: see tests/README.md.

const PROGRESS := preload("res://game/core/progresso_atleta.gd")

## Fixed tuning so the tests do not depend on progressao.json balance changes.
const T := {
	"xp_vitoria": 120, "xp_derrota": 50, "creditos_vitoria": 60, "creditos_derrota": 20,
	"xp_nivel_base": 200, "xp_nivel_passo": 100, "creditos_por_nivel": 100, "nivel_maximo": 5,
	"diaria_base": 50, "diaria_passo": 25, "diaria_dias_max": 7,
}


## Asserts [param actual] equals [param expected], naming the value in the failure.
func _expect(actual: Variant, expected: Variant, what: String) -> void:
	assert_that(actual).override_failure_message("%s: esperado %s, veio %s" % [what, str(expected), str(actual)]).is_equal(expected)

func test_xp_for_level_grows_by_step() -> void:
	_expect(PROGRESS.xp_for_level(T, 1), 200, "nível 1")
	_expect(PROGRESS.xp_for_level(T, 2), 300, "nível 2")
	_expect(PROGRESS.xp_for_level(T, 4), 500, "nível 4")

func test_level_info_at_zero_is_level_one() -> void:
	_expect(PROGRESS.level_info(T, 0), {"level": 1, "into": 0, "needed": 200}, "xp 0")

func test_level_info_exact_threshold_moves_up() -> void:
	_expect(PROGRESS.level_info(T, 200), {"level": 2, "into": 0, "needed": 300}, "xp 200")
	_expect(PROGRESS.level_info(T, 499), {"level": 2, "into": 299, "needed": 300}, "xp 499")
	_expect(PROGRESS.level_info(T, 500), {"level": 3, "into": 0, "needed": 400}, "xp 500")

func test_level_info_caps_at_max_level() -> void:
	# 200 + 300 + 400 + 500 = 1400 reaches level 5, the cap.
	var info := PROGRESS.level_info(T, 99999)
	_expect(info.level, 5, "nível no teto")
	_expect(info.into, info.needed, "barra cheia no teto")

func test_match_reward_win_without_level_up() -> void:
	var reward := PROGRESS.match_reward(T, 0, true)
	_expect(reward.xp, 120, "xp")
	_expect(reward.credits, 60, "créditos")
	_expect(reward.levels, 0, "níveis")

func test_match_reward_loss_crossing_level_adds_bonus() -> void:
	var reward := PROGRESS.match_reward(T, 180, false)
	_expect(reward.xp, 50, "xp")
	_expect(reward.levels, 1, "níveis")
	_expect(reward.level_credits, 100, "bônus de nível")
	_expect(reward.credits, 120, "créditos com bônus")
	_expect(reward.level_after, 2, "nível depois")

func test_daily_first_claim_is_day_one() -> void:
	_expect(PROGRESS.daily_state(T, "", 0, "2026-11-14"), {"available": true, "streak": 1, "credits": 50}, "primeiro dia")

func test_daily_consecutive_day_increases_streak() -> void:
	_expect(PROGRESS.daily_state(T, "2026-11-13", 3, "2026-11-14"), {"available": true, "streak": 4, "credits": 125}, "dia 4")

func test_daily_same_day_is_unavailable() -> void:
	var state := PROGRESS.daily_state(T, "2026-11-14", 3, "2026-11-14")
	_expect(state.available, false, "já resgatado")
	_expect(state.streak, 3, "sequência mantida")

func test_daily_missed_day_resets_streak() -> void:
	_expect(PROGRESS.daily_state(T, "2026-11-11", 5, "2026-11-14").streak, 1, "sequência zerada")

func test_daily_streak_caps_at_max_days() -> void:
	_expect(PROGRESS.daily_state(T, "2026-11-13", 7, "2026-11-14"), {"available": true, "streak": 7, "credits": 200}, "teto da sequência")

func test_daily_month_boundary_counts_as_consecutive() -> void:
	_expect(PROGRESS.daily_state(T, "2026-10-31", 1, "2026-11-01").streak, 2, "virada de mês")

func test_history_entry_keeps_sport_score_and_reward() -> void:
	# Arrange
	var info := {"sport": "tenis", "mine": 2, "theirs": 1, "unit": "sets"}
	var reward := {"xp": 120, "credits": 60}
	# Act
	var entry := PROGRESS.history_entry(info, true, reward, 1700000000)
	# Assert
	_expect(entry, {"sport": "tenis", "won": true, "mine": 2, "theirs": 1, "unit": "sets",
		"xp": 120, "credits": 60, "at": 1700000000}, "linha do histórico")

func test_history_push_puts_newest_first() -> void:
	# Arrange
	var old := [{"at": 1}, {"at": 2}]
	# Act
	var history := PROGRESS.push_history(old, {"at": 3}, 10)
	# Assert
	_expect(history.map(func(e): return e.at), [3, 1, 2], "mais recente primeiro")
	_expect(old.size(), 2, "histórico original intacto")

func test_history_push_drops_oldest_beyond_limit() -> void:
	# Arrange
	var old := [{"at": 3}, {"at": 2}, {"at": 1}]
	# Act
	var history := PROGRESS.push_history(old, {"at": 4}, 3)
	# Assert
	_expect(history.map(func(e): return e.at), [4, 3, 2], "limite de 3 partidas")

