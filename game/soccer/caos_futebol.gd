extends RefCounted
## Futebol Caos, the pure rules: the powers an athlete keeps (two at most),
## the boxes that drop on the pitch, the special meter (a goal fills it most,
## then an assist, a tackle that wins the ball, a shot), where a burning ball
## stops and when a bot uses what it keeps. No nodes: game/soccer/soccer.gd
## plays them, tests/unit/futebol/futebol_caos_test.gd checks them. Numbers:
## game/data/futebol.json "caos".
##
## Powers: gelo (the ball freezes where it is), fogo (super shot: whoever it
## hits first burns, stuck, the ball dead at their feet), raio (super speed),
## ginga (super dribble: no tackle wins the ball, the tackler falls) and
## luvas (the team's keeper gets giant hands that hold any ball) and trave
## (Trave Maluca: the rival goal grows, the own one shrinks for a while).

const TUNING := preload("res://game/soccer/ajustes_futebol.gd")

## Every power, in the order the HUD lists them.
const POWERS := ["gelo", "fogo", "raio", "ginga", "luvas", "trave"]
## The name of each power on the HUD and in messages.
const NAMES := {"gelo": "CONGELAR", "fogo": "SUPER CHUTE", "raio": "SUPER VELOCIDADE", "ginga": "SUPER DRIBLE", "luvas": "MÃOS GIGANTES", "trave": "TRAVE MALUCA"}
## What fills the special, highest first (the priority asked for: goal,
## assist, tackle, shot).
const MERITS := ["gol", "assistencia", "roubada", "chute"]
## Kinds of burning ball: none, a super shot, the special.
const FIRE_NONE := 0
const FIRE_SHOT := 1
const FIRE_SPECIAL := 2
## Boxes keep this far from each other and from the goal lines' areas (m).
const BOX_GAP := 2.5
const BOX_AREA_MARGIN := 1.5
const BOX_BOARD_MARGIN := 1.2
const BOX_TRIES := 16

static func tuning() -> Dictionary:
	return TUNING.all().get("caos", {})

static func _num(section: String, key: String, fallback: float) -> float:
	return float(tuning().get(section, {}).get(key, fallback))

# ----------------------------------------------------------------- slots ---
## Powers one athlete may keep at once.
static func slots() -> int:
	return int(tuning().get("espacos", 2))

## Keeps [param power] in [param kept] when there is room; true if it did.
static func keep(kept: Array, power: String) -> bool:
	if power not in POWERS or kept.size() >= slots():
		return false
	kept.append(power)
	return true

## Takes the power in slot [param slot] (0 or 1) out of [param kept]; ""
## when that slot is empty. The other one moves up to slot 0.
static func take(kept: Array, slot: int) -> String:
	if slot < 0 or slot >= kept.size():
		return ""
	return String(kept.pop_at(slot))

# ----------------------------------------------------------------- boxes ---
## A power drawn by the weights of futebol.json caos.itens.pesos.
static func draw_power(rng: RandomNumberGenerator) -> String:
	var weights: Dictionary = tuning().get("itens", {}).get("pesos", {})
	var total := 0.0
	for power in POWERS:
		total += maxf(0.0, float(weights.get(power, 1.0)))
	var pick := rng.randf() * total
	for power in POWERS:
		pick -= maxf(0.0, float(weights.get(power, 1.0)))
		if pick < 0.0:
			return power
	return POWERS[POWERS.size() - 1]

## Where a new box drops: between the two penalty areas, off the boards and
## [constant BOX_GAP] from the boxes already at [param taken] (Vector3s).
## Vector3.INF when no spot is free.
static func box_spot(rng: RandomNumberGenerator, half_length: float, half_width: float, area_depth: float, taken: Array) -> Vector3:
	var reach_x := half_length - area_depth - BOX_AREA_MARGIN
	var reach_z := half_width - BOX_BOARD_MARGIN
	for attempt in BOX_TRIES:
		var p := Vector3(rng.randf_range(-reach_x, reach_x), 0.0, rng.randf_range(-reach_z, reach_z))
		var free := true
		for other in taken:
			if Vector2(p.x, p.z).distance_to(Vector2((other as Vector3).x, (other as Vector3).z)) < BOX_GAP:
				free = false
				break
		if free:
			return p
	return Vector3.INF

## Whether an athlete at [param body] picks the box at [param box].
static func picks_box(body: Vector3, box: Vector3) -> bool:
	return Vector2(body.x, body.z).distance_to(Vector2(box.x, box.z)) < _num("itens", "raio_pegar", 0.95)

## Seconds between boxes, and before the first.
static func box_interval() -> float:
	return _num("itens", "intervalo_s", 6.0)

static func first_box() -> float:
	return _num("itens", "primeiro_s", 3.0)

## Most boxes lying on the pitch at once.
static func max_boxes() -> int:
	return int(tuning().get("itens", {}).get("max_campo", 3))

# ---------------------------------------------------------------- powers ---
## How long [param power] lasts once used (s): the freeze, the speed, the
## dribble, the hands; for fogo, how long a shot stays armed.
static func duration(power: String) -> float:
	match power:
		"gelo": return _num("gelo", "duracao_s", 2.5)
		"fogo": return _num("fogo", "armado_s", 10.0)
		"raio": return _num("raio", "duracao_s", 5.0)
		"ginga": return _num("ginga", "duracao_s", 6.0)
		"luvas": return _num("luvas", "duracao_s", 8.0)
		"trave": return _num("trave", "duracao_s", 9.0)
	return 0.0

## Trave Maluca: the rival goal's width multiplier, and the own goal's.
static func goal_grow() -> float:
	return _num("trave", "maior", 1.6)

static func goal_shrink() -> float:
	return _num("trave", "menor", 0.55)

## Pace multiplier while super speed lasts.
static func speed_boost() -> float:
	return _num("raio", "ritmo", 1.6)

## How long a burned athlete stays black and stuck.
static func burn_time() -> float:
	return _num("fogo", "queimado_s", 3.0)

## How long a tackler who slid at a super dribbler stays down.
static func fall_time() -> float:
	return _num("ginga", "queda_s", 1.2)

## The giant hands: the keeper's reach multiplier and the hands' scale.
static func hands_reach() -> float:
	return _num("luvas", "alcance", 2.2)

static func hands_scale() -> float:
	return _num("luvas", "escala_mao", 2.8)

## Pace (m/s) of a burning ball of [param kind].
static func fire_pace(kind: int) -> float:
	return _num("especial", "velocidade", 34.0) if kind == FIRE_SPECIAL else _num("fogo", "velocidade", 30.0)

## Where a burning ball that touched someone standing at [param victim]
## stops: on the ground just in front of them, on the side it came from
## ([param from], the ball's position a moment before).
static func burn_stop(victim: Vector3, from: Vector3) -> Vector3:
	var back := Vector2(from.x - victim.x, from.z - victim.z)
	var dir := back.normalized() if back.length() > 0.01 else Vector2(1, 0)
	return Vector3(victim.x + dir.x * 0.6, 0.0, victim.z + dir.y * 0.6)

## Whether a burning ball of [param kind] stops at [param keeper] (a keeper)
## or flies on: the special only stops at a keeper with the giant hands; a
## super shot stops at anyone (and burns them unless they have the hands).
static func keeper_stops(kind: int, hands: bool) -> bool:
	return hands or kind == FIRE_SHOT

## Velocity that takes a ball from [param from] to [param target] at
## [param pace] (flat m/s) arriving at the target's height, under
## [param gravity].
static func aimed_velocity(from: Vector3, target: Vector3, pace: float, gravity: float) -> Vector3:
	var flat := Vector3(target.x - from.x, 0.0, target.z - from.z)
	var t := maxf(flat.length() / maxf(pace, 0.1), 0.05)
	var up := (target.y - from.y + 0.5 * gravity * t * t) / t
	return flat.normalized() * pace + Vector3.UP * up

# --------------------------------------------------------------- special ---
## Points [param merit] (gol, assistencia, roubada, chute) adds to the special.
static func merit_points(merit: String) -> float:
	return float(tuning().get("especial", {}).get("pontos", {}).get(merit, 0.0))

## A full special meter.
static func meter_max() -> float:
	return _num("especial", "maximo", 100.0)

## [param meter] after [param merit], never past full.
static func add_merit(meter: float, merit: String) -> float:
	return clampf(meter + merit_points(merit), 0.0, meter_max())

static func meter_full(meter: float) -> bool:
	return meter >= meter_max() - 0.001

# ------------------------------------------------------------------ bots ---
## The slot (0 or 1) a bot uses now, or -1. [param see] tells what the bot
## sees: has_ball, goal_distance (m to the goal it attacks), pressure (m to
## the nearest rival), ball_distance (m), rival_shot (a rival's ball flying
## at its goal), rival_near_area (a rival carrying the ball near its area),
## rival_has_ball.
static func bot_slot(kept: Array, see: Dictionary) -> int:
	for slot in kept.size():
		if _bot_wants(String(kept[slot]), see):
			return slot
	return -1

static func _bot_wants(power: String, see: Dictionary) -> bool:
	var has_ball := bool(see.get("has_ball", false))
	match power:
		"gelo":
			return bool(see.get("rival_shot", false)) or (bool(see.get("rival_near_area", false)) and float(see.get("ball_distance", INF)) > 4.0)
		"fogo":
			return has_ball and float(see.get("goal_distance", INF)) < 16.0
		"raio":
			return (not has_ball and float(see.get("ball_distance", 0.0)) > 7.0) \
				or (has_ball and float(see.get("goal_distance", INF)) > 14.0)
		"ginga":
			return has_ball and float(see.get("pressure", INF)) < 2.5
		"luvas":
			return bool(see.get("rival_near_area", false)) or bool(see.get("rival_shot", false))
		"trave":
			return (has_ball and float(see.get("goal_distance", INF)) < 20.0) or bool(see.get("rival_near_area", false))
	return false

## Whether a bot with the ball and a full meter fires the special now.
static func bot_special(meter: float, has_ball: bool, goal_distance: float) -> bool:
	return meter_full(meter) and has_ball and goal_distance < 22.0
