extends RefCounted
## Championship mode (design/campeonato.md): a sequence of sports chosen by
## the host, each match ranking the participants and paying points by place
## into one overall table.
##
## The rules are pure static functions that take the tuning dictionary and the
## state as arguments, so tests run without files. A championship's state is a
## plain Dictionary (see create()), kept in GameConfig meta "campeonato"
## between scenes and written to SAVE_PATH so an unfinished one can resume.
## Tuning: res://game/data/campeonato.json.

const TUNING_PATH := "res://game/data/campeonato.json"
const SAVE_PATH := "user://campeonato.json"
## Participant id of the local player; bots use their friend name.
const YOU := "Você"
## Seat of a filler bot: plays to complete a team, never ranked.
const FILL := ""
## Every sport, in the default order of the setup page.
const SPORTS := ["basquete", "tenis", "volei", "futebol", "sinuca", "golfe"]
const SPORT_NAMES := {"basquete": "Basquete", "tenis": "Tênis", "volei": "Vôlei",
	"futebol": "Futebol", "sinuca": "Sinuca", "golfe": "Golfe"}
## Smallest team each team sport plays with (golf has no teams).
const MIN_TEAM := {"basquete": 1, "tenis": 1, "sinuca": 1, "futebol": 2, "volei": 2}

static var _tuning: Dictionary = {}

## Tuning values from campeonato.json (cached).
static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		_tuning = parsed if parsed is Dictionary else {}
	return _tuning

# --- Pure rules -------------------------------------------------------------

## True for the sports played by two teams (all but golf).
static func is_team_sport(sport: String) -> bool:
	return MIN_TEAM.has(sport)

## Players per team of [param sport] for [param count] participants:
## max(the sport's minimum, ceil(count / 2)).
static func team_size(sport: String, count: int) -> int:
	return maxi(int(MIN_TEAM.get(sport, 1)), ceili(count / 2.0))

## True when [param participants] and [param sports] make a valid championship.
static func can_start(t: Dictionary, participants: Array, sports: Array) -> bool:
	var count := participants.size()
	return count >= int(t.get("participantes_min", 2)) and count <= int(t.get("participantes_max", 4)) \
		and not sports.is_empty() and sports.all(func(s): return s in SPORTS)

## Who plays where in [param sport]. Team sports: {"teams": [[ids], [ids]]},
## participants shuffled with [param seed] and dealt alternately, FILL seats
## completing each team. Golf: {"golfers": [ids]} in shuffled order.
static func lineup(sport: String, participants: Array, seed: int) -> Dictionary:
	var order := shuffled(participants, seed)
	if not is_team_sport(sport):
		return {"golfers": order}
	var size := team_size(sport, order.size())
	var teams: Array = [[], []]
	for i in order.size():
		teams[i % 2].append(order[i])
	for team: Array in teams:
		while team.size() < size:
			team.append(FILL)
	return {"teams": teams}

## A copy of [param items] in an order fixed by [param seed] (Fisher-Yates).
static func shuffled(items: Array, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = out[i]
		out[i] = out[j]
		out[j] = swap
	return out

## Each ranked participant's team score: {id: score}. FILL seats are left out.
static func team_values(teams: Array, score: Array) -> Dictionary:
	var out := {}
	for side in 2:
		for id in teams[side]:
			if String(id) != FILL:
				out[String(id)] = float(score[side])
	return out

## Places and points of one match. [param values] is {id: result}; better is
## higher unless [param lower_better]. Tied participants (teammates included)
## hold places p..q together and each gets the mean of the table's points for
## those places. Returns {id: {"points": float, "place": p}}.
static func rank(t: Dictionary, values: Dictionary, lower_better := false) -> Dictionary:
	var table: Array = t.get("pontos_colocacao", [])
	var ids: Array = values.keys()
	ids.sort_custom(func(a, b): return values[a] < values[b] if lower_better else values[a] > values[b])
	var out := {}
	var first := 0
	while first < ids.size():
		var last := first
		while last + 1 < ids.size() and is_equal_approx(float(values[ids[last + 1]]), float(values[ids[first]])):
			last += 1
		var total := 0.0
		for place in range(first, last + 1):
			total += float(table[place]) if place < table.size() else 0.0
		for k in range(first, last + 1):
			out[ids[k]] = {"points": total / (last - first + 1), "place": first + 1}
		first = last + 1
	return out

## Ranks one finished match of [param sport] played with [param played] (a
## lineup()). [param outcome]: team sports {"score": [team 0, team 1]}; golf
## {"totals": {id: total}, "lower_better": bool} (strokes, or points in Corrida).
static func score_match(t: Dictionary, sport: String, played: Dictionary, outcome: Dictionary) -> Dictionary:
	if is_team_sport(sport):
		return rank(t, team_values(played.teams, outcome.score))
	var totals := {}
	for id in played.golfers:
		totals[String(id)] = float(outcome.totals.get(id, 0))
	return rank(t, totals, bool(outcome.get("lower_better", true)))

## Overall table from the recorded matches ([param results], each with
## "ranks" as score_match returns). Sorted by points, then more 1st places,
## then more 2nd and so on. Each row: {"id", "points", "places" (count per
## place, index 0 = 1st), "position"}; fully tied rows share a position.
static func standings(participants: Array, results: Array) -> Array:
	var rows: Array = []
	for id in participants:
		var row := {"id": String(id), "points": 0.0, "places": []}
		row.places.resize(participants.size())
		row.places.fill(0)
		for result in results:
			var mine: Variant = result.ranks.get(id)
			if mine is Dictionary:
				row.points += float(mine.points)
				var place := int(mine.place) - 1
				if place < row.places.size():
					row.places[place] += 1
		rows.append(row)
	rows.sort_custom(func(a, b): return _compare(a, b) < 0)
	for i in rows.size():
		rows[i].position = rows[i - 1].position if i > 0 and _compare(rows[i - 1], rows[i]) == 0 else i + 1
	return rows

## -1 when [param a] ranks above [param b], 1 below, 0 fully tied.
static func _compare(a: Dictionary, b: Dictionary) -> int:
	if not is_equal_approx(a.points, b.points):
		return -1 if a.points > b.points else 1
	for i in a.places.size():
		if a.places[i] != b.places[i]:
			return -1 if a.places[i] > b.places[i] else 1
	return 0

## Points as the tables show them: "8", "6,7" (one decimal, comma).
static func points_text(points: float) -> String:
	if is_equal_approx(points, roundf(points)):
		return str(int(roundf(points)))
	return ("%.1f" % points).replace(".", ",")

# --- State ------------------------------------------------------------------

## A new championship. [param participants] are ids (YOU and bot names),
## [param sports] in play order.
static func create(participants: Array, sports: Array, bot_level: int, seed: int) -> Dictionary:
	return {"participants": participants.duplicate(), "sports": sports.duplicate(),
		"bot_level": bot_level, "seed": seed, "current": 0, "results": [], "settings": {}, "playing": ""}

## The sport to play next, or "" when the championship is over.
static func next_sport(state: Dictionary) -> String:
	var at := int(state.current)
	return String(state.sports[at]) if at < state.sports.size() else ""

static func is_finished(state: Dictionary) -> bool:
	return int(state.current) >= state.sports.size()

## The lineup of the next sport (fixed by the championship's seed and the
## sport's position, so resuming draws the same teams).
static func next_lineup(state: Dictionary) -> Dictionary:
	var sport := next_sport(state)
	if sport.is_empty():
		return {}
	return lineup(sport, state.participants, hash([int(state.seed), int(state.current), sport]))

## Where the local player sits in a team lineup: {"you_team", "mates" (the
## rest of YOU's team), "rivals" (the other team)}. FILL seats are kept.
static func seats(played: Dictionary) -> Dictionary:
	var you_team := 0 if YOU in played.teams[0] else 1
	var mates: Array = played.teams[you_team].filter(func(id): return id != YOU)
	return {"you_team": you_team, "mates": mates, "rivals": played.teams[1 - you_team].duplicate()}

## The outcome of a finished match as score_match takes it, from what the
## sport hands progresso_atleta.finish_match ([param won] and [param info]:
## "sport", "mine"/"theirs" from the local player's side, or "totals" by
## participant for golf). {} unless the championship is playing that sport.
static func match_outcome(state: Dictionary, won: bool, info: Dictionary) -> Dictionary:
	var sport := String(info.get("sport", ""))
	if sport.is_empty() or sport != String(state.get("playing", "")) or sport != next_sport(state):
		return {}
	if info.has("totals"):
		return {"totals": info.totals, "lower_better": bool(info.get("lower_better", true))}
	var played := next_lineup(state)
	if not played.has("teams"):
		return {}
	var you_team: int = seats(played).you_team
	var score := [0.0, 0.0]
	score[you_team] = float(info.get("mine", 1 if won else 0))
	score[1 - you_team] = float(info.get("theirs", 0 if won else 1))
	return {"score": score}

## Called by progresso_atleta.finish_match when any match ends: if it is the
## championship's match (GameConfig meta "campeonato" playing that sport),
## records it, saves and returns the result row; otherwise {}.
static func report_match(won: bool, info: Dictionary) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not tree.root.has_node("GameConfig"):
		return {}
	var config := tree.root.get_node("GameConfig")
	if not config.has_meta("campeonato"):
		return {}
	var state: Dictionary = config.get_meta("campeonato")
	var outcome := match_outcome(state, won, info)
	if outcome.is_empty():
		return {}
	var result := record(tuning(), state, outcome)
	state.playing = ""
	save(state)
	return result

## Records the next sport's match ([param outcome] as score_match takes it)
## and moves on. Returns the new result row {"sport", "lineup", "ranks"}.
static func record(t: Dictionary, state: Dictionary, outcome: Dictionary) -> Dictionary:
	var sport := next_sport(state)
	if sport.is_empty():
		return {}
	var played := next_lineup(state)
	var result := {"sport": sport, "lineup": played, "ranks": score_match(t, sport, played, outcome)}
	state.results.append(result)
	state.current = int(state.current) + 1
	return result

# --- Save file --------------------------------------------------------------

## Writes [param state] so the championship can resume after a restart.
static func save(state: Dictionary) -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(state, "\t"))

## The saved championship, or {} when there is none.
static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (parsed is Dictionary and parsed.has("participants") and parsed.has("sports")):
		return {}
	parsed.current = int(parsed.current)
	parsed.seed = int(parsed.seed)
	parsed.bot_level = int(parsed.bot_level)
	return parsed

static func clear_saved() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
