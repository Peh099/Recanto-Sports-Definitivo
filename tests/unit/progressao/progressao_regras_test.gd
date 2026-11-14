extends SceneTree
## Unit tests for the pure rules of game/core/progresso_atleta.gd.
## gdUnit4 is not installed in this project yet, so this file runs on its own:
##   godot --headless --path . -s res://tests/unit/progressao/progressao_regras_test.gd
## Every method named test_* is run; the exit code is the number of failures.

const PROGRESS := preload("res://game/core/progresso_atleta.gd")

## Fixed tuning so the tests do not depend on progressao.json balance changes.
const T := {
	"xp_vitoria": 120, "xp_derrota": 50, "creditos_vitoria": 60, "creditos_derrota": 20,
	"xp_nivel_base": 200, "xp_nivel_passo": 100, "creditos_por_nivel": 100, "nivel_maximo": 5,
	"diaria_base": 50, "diaria_passo": 25, "diaria_dias_max": 7,
}

var _failures := 0
var _current := ""
var _ran := 0

func _initialize() -> void:
	for method in get_method_list():
		var name: String = method.name
		if name.begins_with("test_"):
			_current = name
			_ran += 1
			if call(name) != true:
				_failures += 1
				printerr("FALHOU %s — o teste parou com erro de script" % name)
	print("%s: %d teste(s), %d falha(s)" % [get_script().resource_path.get_file(), _ran, _failures])
	quit(_failures)

func _expect(actual: Variant, expected: Variant, what: String) -> void:
	if actual != expected:
		_failures += 1
		printerr("FALHOU %s — %s: esperado %s, veio %s" % [_current, what, str(expected), str(actual)])

func test_xp_for_level_grows_by_step() -> bool:
	_expect(PROGRESS.xp_for_level(T, 1), 200, "nível 1")
	_expect(PROGRESS.xp_for_level(T, 2), 300, "nível 2")
	_expect(PROGRESS.xp_for_level(T, 4), 500, "nível 4")
	return true

func test_level_info_at_zero_is_level_one() -> bool:
	_expect(PROGRESS.level_info(T, 0), {"level": 1, "into": 0, "needed": 200}, "xp 0")
	return true

func test_level_info_exact_threshold_moves_up() -> bool:
	_expect(PROGRESS.level_info(T, 200), {"level": 2, "into": 0, "needed": 300}, "xp 200")
	_expect(PROGRESS.level_info(T, 499), {"level": 2, "into": 299, "needed": 300}, "xp 499")
	_expect(PROGRESS.level_info(T, 500), {"level": 3, "into": 0, "needed": 400}, "xp 500")
	return true

func test_level_info_caps_at_max_level() -> bool:
	# 200 + 300 + 400 + 500 = 1400 reaches level 5, the cap.
	var info := PROGRESS.level_info(T, 99999)
	_expect(info.level, 5, "nível no teto")
	_expect(info.into, info.needed, "barra cheia no teto")
	return true

func test_match_reward_win_without_level_up() -> bool:
	var reward := PROGRESS.match_reward(T, 0, true)
	_expect(reward.xp, 120, "xp")
	_expect(reward.credits, 60, "créditos")
	_expect(reward.levels, 0, "níveis")
	return true

func test_match_reward_loss_crossing_level_adds_bonus() -> bool:
	var reward := PROGRESS.match_reward(T, 180, false)
	_expect(reward.xp, 50, "xp")
	_expect(reward.levels, 1, "níveis")
	_expect(reward.level_credits, 100, "bônus de nível")
	_expect(reward.credits, 120, "créditos com bônus")
	_expect(reward.level_after, 2, "nível depois")
	return true

func test_daily_first_claim_is_day_one() -> bool:
	_expect(PROGRESS.daily_state(T, "", 0, "2026-11-14"), {"available": true, "streak": 1, "credits": 50}, "primeiro dia")
	return true

func test_daily_consecutive_day_increases_streak() -> bool:
	_expect(PROGRESS.daily_state(T, "2026-11-13", 3, "2026-11-14"), {"available": true, "streak": 4, "credits": 125}, "dia 4")
	return true

func test_daily_same_day_is_unavailable() -> bool:
	var state := PROGRESS.daily_state(T, "2026-11-14", 3, "2026-11-14")
	_expect(state.available, false, "já resgatado")
	_expect(state.streak, 3, "sequência mantida")
	return true

func test_daily_missed_day_resets_streak() -> bool:
	_expect(PROGRESS.daily_state(T, "2026-11-11", 5, "2026-11-14").streak, 1, "sequência zerada")
	return true

func test_daily_streak_caps_at_max_days() -> bool:
	_expect(PROGRESS.daily_state(T, "2026-11-13", 7, "2026-11-14"), {"available": true, "streak": 7, "credits": 200}, "teto da sequência")
	return true

func test_daily_month_boundary_counts_as_consecutive() -> bool:
	_expect(PROGRESS.daily_state(T, "2026-10-31", 1, "2026-11-01").streak, 2, "virada de mês")
	return true

