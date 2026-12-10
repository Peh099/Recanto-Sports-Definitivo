extends RefCounted
## Rules of a futebol match chosen in the menu, as pure functions: team size,
## formations, the end of the match (by time or by goals) and the bots of
## each team. game/soccer/soccer.gd plays them; game/ui/sports_launcher.gd
## builds the setup page from these lists.
##
## Settings (GameConfig meta "futebol_settings"), all optional:
##   {map: pitch index (futebol.json mapas), size: 2|3|4, side: 0 casa | 1 visitante, mode: "tempo"|"gols",
##    duration: seconds (tempo), goals: target (gols),
##    roster: [[team 0 picks], [team 1 picks]],
##    chaos: true for Futebol Caos (game/soccer/caos_futebol.gd),
##    training: true for Treino (only your team on the pitch, no clock, no end)}
## A pick is a bot name, RANDOM or YOU; slot 0 of each team is the keeper.

const SIZES := [2, 3, 4]
const SIZE_LABELS := ["2 × 2", "3 × 3", "4 × 4"]
const DURATIONS := [180, 300, 480, 600]
const DURATION_LABELS := ["3 min", "5 min", "8 min", "10 min"]
const GOAL_TARGETS := [3, 5, 7]
const GOAL_LABELS := ["3 gols", "5 gols", "7 gols"]
## Clock of a match by goals: nobody reaching the target by then, the one
## ahead wins; a tie goes to golden goal.
const GOALS_TIME_LIMIT := 600
const RANDOM := "Aleatório"
const YOU := "Você"
## The friends' bots and their play style, the same in every sport
## (game/core/bots_amigos.gd).
const BOTS = preload("res://game/core/bots_amigos.gd").STYLES
const PLAYS := preload("res://game/soccer/jogadas_futebol.gd")
## Spots of the team attacking +x, keeper first (mirrored for the other team).
const FORMATIONS := {
	2: [Vector3(-16.2, 0, 0), Vector3(-5.0, 0, 0)],
	3: [Vector3(-16.2, 0, 0), Vector3(-8.0, 0, -3.2), Vector3(-3.5, 0, 3.2)],
	4: [Vector3(-16.2, 0, 0), Vector3(-9.0, 0, 0), Vector3(-3.5, 0, -4.6), Vector3(-3.5, 0, 4.6)],
}

## [param settings] with every key present and in range.
static func normalize(settings: Dictionary) -> Dictionary:
	var size := int(settings.get("size", 4))
	if size not in SIZES:
		size = 4
	var mode := String(settings.get("mode", "tempo"))
	if mode not in ["tempo", "gols"]:
		mode = "tempo"
	var result := {
		"size": size,
		"side": clampi(int(settings.get("side", 0)), 0, 1),
		"mode": mode,
		"duration": maxi(30, int(settings.get("duration", 180))),
		"goals": maxi(1, int(settings.get("goals", 5))),
		"chaos": settings.get("chaos", false) is bool and bool(settings.get("chaos", false)),
		"training": settings.get("training", false) is bool and bool(settings.get("training", false)),
		"map": clampi(int(settings.get("map", 0)), 0, PLAYS.maps().size() - 1),
	}
	var roster: Array = settings.get("roster", [])
	var teams: Array = []
	for team in 2:
		var picks: Array = []
		var given: Array = roster[team] if team < roster.size() and roster[team] is Array else []
		for slot in size:
			var pick := String(given[slot]) if slot < given.size() else RANDOM
			if pick != RANDOM and not BOTS.has(pick):
				pick = RANDOM
			picks.append(pick)
		teams.append(picks)
	# Treino: only the home team plays (you in it); no Caos.
	if result.training:
		result.side = 0
		result.chaos = false
		for slot in size:
			if teams[1][slot] == YOU:
				teams[1][slot] = RANDOM
		if YOU not in teams[0]:
			teams[0][own_slot(size)] = YOU
	# Local play: the player's seat, unless a LAN roster already placed people.
	if not (YOU in teams[0] or YOU in teams[1]):
		teams[result.side][own_slot(size)] = YOU
	result.roster = teams
	return result

## Slot of the player's own athlete: the forward who takes the kick-off.
static func own_slot(size: int) -> int:
	return mini(2, size - 1)

## Spot of [param slot] for the team attacking +x.
static func formation_spot(size: int, slot: int) -> Vector3:
	var spots: Array = FORMATIONS.get(size, FORMATIONS[4])
	return spots[clampi(slot, 0, spots.size() - 1)]

## Seconds on the clock at kick-off.
static func start_seconds(settings: Dictionary) -> float:
	return float(GOALS_TIME_LIMIT if settings.mode == "gols" else settings.duration)

## What the rules say now: "play" (keep going), "golden" (tie when the clock
## runs out: next goal wins) or "finish". [param golden] is true once the
## match is in golden goal.
static func verdict(settings: Dictionary, score: Array, seconds_left: float, golden: bool) -> String:
	if bool(settings.get("training", false)):
		return "play"
	var tied: bool = score[0] == score[1]
	if golden:
		return "golden" if tied else "finish"
	if settings.mode == "gols" and maxi(score[0], score[1]) >= int(settings.goals):
		return "finish"
	if seconds_left <= 0.0:
		return "golden" if tied else "finish"
	return "play"

## The name of each bot seat: chosen names stay, RANDOM draws a bot nobody
## else has; YOU stays YOU. No name repeats.
static func resolve_names(roster: Array, rng: RandomNumberGenerator) -> Array:
	var taken := {}
	for team in roster:
		for pick in team:
			if BOTS.has(pick):
				if taken.has(pick):
					continue
				taken[pick] = true
	var free: Array = BOTS.keys().filter(func(name): return not taken.has(name))
	var used := {}
	var result: Array = []
	for team in roster:
		var names: Array = []
		for pick in team:
			var name := String(pick)
			if name == YOU:
				names.append(YOU)
				continue
			if BOTS.has(name) and not used.has(name):
				used[name] = true
				names.append(name)
				continue
			var draw: String = free.pop_at(rng.randi_range(0, free.size() - 1)) if not free.is_empty() else "Bot"
			used[draw] = true
			names.append(draw)
		result.append(names)
	return result

## Label of the match's end for the presentation and the HUD.
static func goal_line(settings: Dictionary) -> String:
	if settings.mode == "gols":
		return "Até %d gols" % int(settings.goals)
	return "%d min" % roundi(float(settings.duration) / 60.0)

## The pitches' names, in the menu's order.
static func map_names() -> Array:
	return PLAYS.map_names()

## Seats people can take (athlete indices, team 0 first): the outfield
## players of both teams; keepers are always bots.
static func open_seats(size: int) -> Array:
	var seats: Array = []
	for team in 2:
		for slot in range(1, size):
			seats.append(team * size + slot)
	return seats

## Team of athlete [param seat] in a match of [param size] a side.
static func seat_team(seat: int, size: int) -> int:
	return 0 if seat < size else 1

## [param roster] with people in [param seats] (athlete indices): those
## seats become YOU, any other YOU goes back to RANDOM for a bot.
static func with_people(roster: Array, seats: Array, size: int) -> Array:
	var result: Array = []
	for team in 2:
		var picks: Array = []
		for slot in size:
			var pick: String = String(roster[team][slot]) if team < roster.size() and slot < roster[team].size() else RANDOM
			if team * size + slot in seats:
				pick = YOU
			elif pick == YOU:
				pick = RANDOM
			picks.append(pick)
		result.append(picks)
	return result


## Chance of a slide tackle winning the ball (0..1): the tackler's technique
## (Defensor nato counts) against the carrier's, and the carrier's strength
## shields the ball, as possession in basketball. Arguments are card
## multipliers (atributos_atleta mult); [param tuning] is futebol.json "disputa".
static func tackle_odds(tackler_tecnica: float, carrier_tecnica: float, carrier_forca: float, tuning: Dictionary) -> float:
	var odds := float(tuning.get("chance_base", 0.8)) \
		+ (tackler_tecnica - carrier_tecnica) * float(tuning.get("peso_tecnica", 2.5)) \
		- (carrier_forca - 1.0) * float(tuning.get("peso_forca", 1.5))
	return clampf(odds, float(tuning.get("chance_min", 0.45)), float(tuning.get("chance_max", 0.97)))

## Hardest ball (relative m/s) an outfield player stops: against the other
## team's pass or shot, reach in the "bloqueio" context (Muralha) scales it.
static func stop_pace(alcance_bloqueio: float, tuning: Dictionary) -> float:
	return float(tuning.get("bola_forte", 17.0)) * alcance_bloqueio
