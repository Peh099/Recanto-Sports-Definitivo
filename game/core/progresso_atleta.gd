extends RefCounted
## Athlete progression: XP, level and the daily credit reward.
##
## The math lives in pure static functions that take the tuning dictionary and
## the state as arguments, so tests run without files or clocks. The thin
## wrappers at the bottom read and write the active profile in
## avatar_look.gd's save file (same section as credits, owned items and look).
## Tuning: res://game/data/progressao.json. Formulas: design/progressao-atleta.md.

const TUNING_PATH := "res://game/data/progressao.json"
## Loaded on use, so the pure rules compile without the ProfileStore autoload.
static func _look() -> GDScript:
	return load("res://game/avatar/avatar_look.gd")

static var _tuning: Dictionary = {}

## Tuning values from progressao.json (cached).
static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		_tuning = parsed if parsed is Dictionary else {}
	return _tuning

# --- Pure rules -------------------------------------------------------------

## XP needed to go from [param level] to the next one: base + step * (level - 1).
static func xp_for_level(t: Dictionary, level: int) -> int:
	return int(t.xp_nivel_base) + int(t.xp_nivel_passo) * maxi(level - 1, 0)

## Level and progress inside it for a total amount of XP.
## Returns {level, into, needed}; at the max level "into" == "needed".
static func level_info(t: Dictionary, total_xp: int) -> Dictionary:
	var level := 1
	var rest := maxi(total_xp, 0)
	var top := int(t.nivel_maximo)
	while level < top and rest >= xp_for_level(t, level):
		rest -= xp_for_level(t, level)
		level += 1
	var needed := xp_for_level(t, level)
	return {"level": level, "into": mini(rest, needed) if level < top else needed, "needed": needed}

## Reward for one finished match. Returns {xp, credits, levels, level_credits,
## level_before, level_after}; credits already include the level-up bonus.
static func match_reward(t: Dictionary, total_xp: int, won: bool) -> Dictionary:
	var xp := int(t.xp_vitoria if won else t.xp_derrota)
	var before := int(level_info(t, total_xp).level)
	var after := int(level_info(t, total_xp + xp).level)
	var bonus := (after - before) * int(t.creditos_por_nivel)
	return {"xp": xp, "credits": int(t.creditos_vitoria if won else t.creditos_derrota) + bonus,
		"levels": after - before, "level_credits": bonus, "level_before": before, "level_after": after}

## Day number for a "YYYY-MM-DD" date (days since the Unix epoch).
static func day_number(date: String) -> int:
	var parts := date.split("-")
	if parts.size() != 3:
		return -1
	var unix := Time.get_unix_time_from_datetime_dict({"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]),
		"hour": 12, "minute": 0, "second": 0})
	return int(floor(unix / 86400.0))

## Daily reward state for [param today] given the last claim date and streak.
## Returns {available, streak, credits}: "streak" is the day the claim would be
## (1..dias_max, then it stays at the max) and "credits" its value.
static func daily_state(t: Dictionary, last_claim: String, streak: int, today: String) -> Dictionary:
	var now := day_number(today)
	var last := day_number(last_claim) if not last_claim.is_empty() else -100000
	var available := now > last
	var next := streak + 1 if now - last == 1 else 1
	if not available:
		next = maxi(streak, 1)
	next = mini(next, int(t.diaria_dias_max))
	var credits := int(t.diaria_base) + int(t.diaria_passo) * (next - 1)
	return {"available": available, "streak": next, "credits": credits}

# --- Profile wrappers -------------------------------------------------------

## Local date as "YYYY-MM-DD".
static func today() -> String:
	return Time.get_date_string_from_system()

## Progress of the active profile: {xp, level, into, needed, credits, daily}.
static func snapshot() -> Dictionary:
	var file := ConfigFile.new()
	file.load(_look().SAVE)
	var key: String = _look().profile_key()
	var xp := int(file.get_value(key, "xp", 0))
	var result := level_info(tuning(), xp)
	result.xp = xp
	result.credits = int(file.get_value(key, "credits", _look().START_CREDITS))
	result.daily = daily_state(tuning(), String(file.get_value(key, "daily_last", "")),
		int(file.get_value(key, "daily_streak", 0)), today())
	return result

## One line of the match history. [param info] comes from the sport:
## {sport: "basquete"|"tenis"|"volei"|"futebol", mine: int, theirs: int, unit: "pontos"|"sets"|"gols"}.
static func history_entry(info: Dictionary, won: bool, reward: Dictionary, unix: int) -> Dictionary:
	return {"sport": String(info.get("sport", "")), "won": won, "mine": int(info.get("mine", 0)),
		"theirs": int(info.get("theirs", 0)), "unit": String(info.get("unit", "pontos")),
		"xp": int(reward.get("xp", 0)), "credits": int(reward.get("credits", 0)), "at": unix}

## History with [param entry] first, keeping at most [param limit] matches.
static func push_history(history: Array, entry: Dictionary, limit: int) -> Array:
	var result: Array = [entry]
	result.append_array(history)
	return result.slice(0, maxi(limit, 1))

## Latest matches of the active profile, newest first.
static func history() -> Array:
	var file := ConfigFile.new()
	file.load(_look().SAVE)
	return file.get_value(_look().profile_key(), "historico", [])

## Grants a finished match to the active profile and, when [param info] says
## which sport and score, records it in the history (see history_entry).
## Returns the reward (see match_reward) or {} if the save could not be written.
static func award_match(won: bool, info := {}) -> Dictionary:
	var file := ConfigFile.new()
	file.load(_look().SAVE)
	var key: String = _look().profile_key()
	var xp := int(file.get_value(key, "xp", 0))
	var t := tuning()
	var reward := match_reward(t, xp, won)
	file.set_value(key, "xp", xp + int(reward.xp))
	file.set_value(key, "credits", int(file.get_value(key, "credits", _look().START_CREDITS)) + int(reward.credits))
	if not info.is_empty():
		var entry := history_entry(info, won, reward, int(Time.get_unix_time_from_system()))
		file.set_value(key, "historico", push_history(file.get_value(key, "historico", []), entry,
			int(t.get("historico_max", 10))))
	if file.save(_look().SAVE) != OK:
		return {}
	reward.won = won
	return reward

## Claims today's reward. Returns the daily state that was paid, or {} if
## there was nothing to claim or the save failed.
static func claim_daily() -> Dictionary:
	var file := ConfigFile.new()
	file.load(_look().SAVE)
	var key: String = _look().profile_key()
	var state := daily_state(tuning(), String(file.get_value(key, "daily_last", "")),
		int(file.get_value(key, "daily_streak", 0)), today())
	if not state.available:
		return {}
	file.set_value(key, "daily_last", today())
	file.set_value(key, "daily_streak", state.streak)
	file.set_value(key, "credits", int(file.get_value(key, "credits", _look().START_CREDITS)) + int(state.credits))
	return state if file.save(_look().SAVE) == OK else {}

## Called once when a match ends: grants the reward, plays the result music
## and leaves the reward for the menu (GameConfig meta "recanto_reward").
## Headless runs (tests, smoke checks) never touch the saved profile.
## [param info] (sport and score) goes to the match history, see award_match.
static func finish_match(won: bool, info := {}) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root.has_node("MusicManager"):
		var music := tree.root.get_node("MusicManager")
		music.call("stinger", "vitoria" if won else "derrota")
	# Championship mode (design/campeonato.md) scores its matches from here.
	load("res://game/core/campeonato.gd").report_match(won, info)
	if DisplayServer.get_name() == "headless":
		return {}
	var reward := award_match(won, info)
	if not reward.is_empty() and tree != null and tree.root.has_node("GameConfig"):
		tree.root.get_node("GameConfig").set_meta("recanto_reward", reward)
	return reward

## One line for result screens, e.g. "+120 XP  ·  +60 créditos  ·  NÍVEL 3!".
static func reward_text(reward: Dictionary) -> String:
	if reward.is_empty():
		return ""
	var text := "+%d XP  ·  +%d créditos" % [int(reward.xp), int(reward.credits)]
	if int(reward.levels) > 0:
		text += "  ·  NÍVEL %d!" % int(reward.level_after)
	return text
