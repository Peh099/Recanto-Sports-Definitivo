extends RefCounted
## Rules of golfe (game/golf/golfe.gd), as pure functions: the clubs, the
## three-click swing meter, how a swing becomes a ball launch (club, power,
## timing error, the lie, spin, wind and the athlete's card), the order of
## play, the score names and penalties. Values: game/data/golfe.json.
##
## The swing meter: the 1st press starts the mark at the impact zone (0);
## it rises to 1 (full power) and the 2nd press sets the power (at 1 it
## stops there). Then it comes back down past 0: the 3rd press near 0 sets
## the accuracy. Pressing early (above 0) pulls the ball left, late (below 0)
## pushes it right; inside the perfect zone it flies straight. Missing the
## 3rd press (past -erro_max) is a mishit: weak and crooked.
##
## The athlete's card (game/core/atributos_atleta.gd), as multipliers: força
## carries farther (Canhão off the tee), técnica widens the perfect zone and
## straightens mistakes (Defensor nato on putts), alcance takes the bite out
## of the rough and bunkers (Muralha), fôlego steadies the ball in the wind,
## velocidade puts more spin on it.

const BALL := preload("res://game/golf/bola_golfe.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
const PUTTER := "putter"

static var _speeds: Dictionary = {}


static func tuning() -> Dictionary:
	return BALL.tuning()

static func clubs() -> Array:
	return tuning().get("tacos", [])

static func club(index: int) -> Dictionary:
	var list := clubs()
	return list[clampi(index, 0, list.size() - 1)] if not list.is_empty() else {}

static func putter_index() -> int:
	for i in clubs().size():
		if clubs()[i].id == PUTTER:
			return i
	return clubs().size() - 1

static func lie_info(lie: String) -> Dictionary:
	return tuning().get("terrenos", {}).get(lie, {"forca": 1.0, "erro": 1.0})

## Clubs allowed from [param lie]: the putter only on the green (and only
## the putter there), the driver only from the tee.
static func allowed(index: int, lie: String) -> bool:
	var id := String(club(index).id)
	if lie == "green":
		return id == PUTTER
	if id == PUTTER:
		return false
	return id != "driver" or lie == "tee"

## The club for a shot of [param distance] m from [param lie]: the
## shortest allowed one that gets there (the longest if none does).
static func best_club(distance: float, lie: String) -> int:
	if lie == "green":
		return putter_index()
	var reach := float(lie_info(lie).get("forca", 1.0))
	var choice := -1
	for i in clubs().size():
		if not allowed(i, lie):
			continue
		if float(club(i).distancia) * reach >= distance * 0.97:
			choice = i   # the list goes from long to short clubs
		elif choice < 0:
			choice = i
	return maxi(choice, 0)

## The next allowed club after [param index] in [param step] direction.
static func cycle(index: int, step: int, lie: String) -> int:
	var n := clubs().size()
	for k in range(1, n + 1):
		var candidate := posmod(index + step * k, n)
		if allowed(candidate, lie):
			return candidate
	return index


## Effective max distance (m) of [param index] from [param lie] for an athlete
## with [param card] multipliers ({forca, alcance}).
static func club_reach(index: int, lie: String, card: Dictionary = {}) -> float:
	var c := club(index)
	var ground := lie_info(lie)
	var lie_keep := float(ground.get("forca", 1.0))
	if lie == "bunker" and String(c.id) == "wedge":
		lie_keep = float(tuning().get("areia_wedge", 0.85))
	lie_keep = 1.0 - (1.0 - lie_keep) / maxf(float(card.get("alcance", 1.0)), 0.5)
	var reach := float(c.distancia) * lie_keep
	if String(c.id) != PUTTER:
		reach *= ATTR.power_scale(float(card.get("forca", 1.0)), 1.25)
	return reach

## Width of the meter's perfect zone for [param technique] multiplier.
static func perfect_zone(technique: float) -> float:
	var m: Dictionary = tuning().get("medidor", {})
	return float(m.get("zona_perfeita", 0.02)) * ATTR.precision_window(technique)

# ------------------------------------------------------------ the meter ---
## The swing from the meter: [param power_mark] (2nd press, 0..1) and
## [param accuracy_mark] (3rd press: 0 is the impact zone, + early, -
## late; null = never pressed). [param technique]: the card multiplier.
## Returns {power, error (signed, bar fractions), perfect, missed}.
static func swing(power_mark: float, accuracy_mark: Variant, technique: float) -> Dictionary:
	var m: Dictionary = tuning().get("medidor", {})
	var limit := float(m.get("erro_max", 0.13))
	var zone := perfect_zone(technique)
	var power := clampf(power_mark, 0.0, 1.0)
	if accuracy_mark == null or float(accuracy_mark) < -limit:
		return {"power": power * float(m.get("errou_forca", 0.35)), "error": -limit, "perfect": false, "missed": true}
	var error := float(accuracy_mark)
	var perfect := absf(error) <= zone
	return {"power": power, "error": 0.0 if perfect else clampf(error, -limit, limit), "perfect": perfect, "missed": false}


# --------------------------------------------------------------- launch ---
## Launch speed (m/s) of [param index] for a shot of [param fraction] of its
## distance on a flat fairway with no wind (calibrated on the ball's own
## physics, then cached).
static func speed_for(index: int, fraction: float) -> float:
	var c := club(index)
	fraction = clampf(fraction, 0.02, 1.4)
	if String(c.id) == PUTTER:
		var friction := float(lie_info("green").get("atrito", 0.55))
		return sqrt(2.0 * friction * float(c.distancia) * fraction)
	var key := "%s" % c.id
	if not _speeds.has(key):
		var full := _calibrate(index, float(c.distancia))
		var half := _calibrate(index, float(c.distancia) * 0.5)
		# distance ~ speed^k between those two shots.
		var k := log(2.0) / log(full / maxf(half, 0.01))
		_speeds[key] = [full, k]
	var entry: Array = _speeds[key]
	return float(entry[0]) * pow(fraction, 1.0 / float(entry[1]))

static func _calibrate(index: int, target: float) -> float:
	var low := 5.0
	var high := 120.0
	for i in 28:
		var mid := (low + high) * 0.5
		var reach := _flat_distance(index, mid)
		if reach < target:
			low = mid
		else:
			high = mid
	return (low + high) * 0.5

static func _flat_distance(index: int, speed: float) -> float:
	var c := club(index)
	var angle := deg_to_rad(float(c.angulo))
	var velocity := Vector3(0.0, sin(angle), -cos(angle)) * speed
	var ball := BALL.simulate(Vector3.ZERO, velocity, float(c.giro), 0.0, keep_for(index, 0.0),
		Vector3.ZERO, Callable(BALL, "flat"), Vector3(0, 0, 9999))
	return Vector2(ball.pos.x, ball.pos.z).length()

## Share of the ball's run kept at the first landing: low clubs roll more;
## [param spin] +1 topspin (runs), -1 backspin (stops).
static func keep_for(index: int, spin: float) -> float:
	var e: Dictionary = tuning().get("efeito", {})
	var keep := clampf(0.62 - float(club(index).get("giro", 1.0)) * 0.14, 0.25, 0.9)
	if spin > 0.0:
		keep += float(e.get("topspin_rolagem", 0.5)) * (1.0 - keep) * spin
	elif spin < 0.0:
		keep *= 1.0 - float(e.get("backspin_rolagem", 0.6)) * -spin
	return keep

## The ball's launch for a swing: {velocity, back, side, keep}.
## [param aim]: horizontal direction of the shot. [param spin]: x curve
## (-1 draw .. +1 fade), y (+1 topspin .. -1 backspin), as chosen during
## the swing. [param card]: multipliers {forca, tecnica, alcance, velocidade}
## (1.0 each without a card) and the shot's "loft" (degrees, launch_angle()).
static func shot(index: int, result: Dictionary, aim: Vector3, lie: String, spin: Vector2, card: Dictionary) -> Dictionary:
	var c := club(index)
	var flat_aim := Vector3(aim.x, 0.0, aim.z).normalized()
	var m: Dictionary = tuning().get("medidor", {})
	var technique := float(card.get("tecnica", 1.0))
	var ground := lie_info(lie)
	var reach := float(ground.get("forca", 1.0))
	if lie == "bunker" and String(c.id) == "wedge":
		reach = float(tuning().get("areia_wedge", 0.85))
	# Alcance takes part of the rough / bunker penalty away.
	reach = 1.0 - (1.0 - reach) / maxf(float(card.get("alcance", 1.0)), 0.5)
	var fraction := float(result.power) * reach
	if String(c.id) != PUTTER:
		fraction *= ATTR.power_scale(float(card.get("forca", 1.0)), 1.25)
	var speed := speed_for(index, fraction)
	# Timing error: the ball starts off line and curves the same way (scaled by technique spread).
	var error_deg := float(result.error) * float(m.get("curva_por_erro", 42.0)) * float(ground.get("erro", 1.0)) * ATTR.spread_scale(technique)
	if String(c.id) == PUTTER:
		error_deg *= 0.2
	var direction := flat_aim.rotated(Vector3.UP, deg_to_rad(error_deg))
	if String(c.id) == PUTTER:
		return {"velocity": direction * speed, "back": 0.0, "side": 0.0, "keep": 1.0}
	var curve_deg := float(tuning().get("efeito", {}).get("curva_graus", 9.0)) * spin.x
	var side := (curve_deg - error_deg * 0.6) * 0.12 * float(card.get("velocidade", 1.0))
	var angle := deg_to_rad(launch_angle(index, float(card.get("loft", 0.0))))
	var back := float(c.giro) * (1.0 - 0.35 * spin.y) * float(card.get("velocidade", 1.0))
	return {"velocity": direction * cos(angle) * speed + Vector3.UP * sin(angle) * speed,
		"back": back, "side": side, "keep": keep_for(index, spin.y)}


## The launch angle (degrees) of [param index] tilted by [param loft]
## degrees (the shot's inclination chosen at the aim: + higher, - lower),
## kept within game/data/golfe.json "inclinacao" {min, max} of the club and
## never under 2°.
static func launch_angle(index: int, loft: float) -> float:
	var tilt: Dictionary = tuning().get("inclinacao", {})
	var chosen := clampf(loft, float(tilt.get("min", -10.0)), float(tilt.get("max", 25.0)))
	return clampf(float(club(index).angulo) + chosen, 2.0, float(tilt.get("teto", 62.0)))

## The inclination range the aim offers (degrees): Vector2(min, max).
static func loft_range() -> Vector2:
	var tilt: Dictionary = tuning().get("inclinacao", {})
	return Vector2(float(tilt.get("min", -10.0)), float(tilt.get("max", 25.0)))


# ----------------------------------------------------------------- wind ---
## A wind for a hole: horizontal, up to vento.max m/s.
static func wind(rng: RandomNumberGenerator) -> Vector3:
	var top := float(tuning().get("vento", {}).get("max", 6.0))
	return Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI)) * rng.randf_range(0.0, top)

## The wind as fôlego feels it (a steadier athlete is pushed less).
static func felt_wind(w: Vector3, stamina: float) -> Vector3:
	return w / maxf(stamina, 0.5)


# -------------------------------------------------------- order, score ---
## Who plays next: everyone off the tee in order, then the ball farthest
## from the hole. [param players]: [{holed, strokes, distance}]; -1 when
## every ball is in.
static func next_turn(players: Array) -> int:
	for i in players.size():
		if not players[i].holed and int(players[i].strokes) == 0:
			return i
	var best := -1
	var far := -1.0
	for i in players.size():
		if not players[i].holed and float(players[i].distance) > far:
			far = float(players[i].distance)
			best = i
	return best

## The name of [param strokes] on a hole of [param par].
static func score_name(strokes: int, par: int) -> String:
	if strokes == 1:
		return "Hole in one!"
	match strokes - par:
		-3: return "Albatroz"
		-2: return "Eagle"
		-1: return "Birdie"
		0: return "Par"
		1: return "Bogey"
		2: return "Duplo bogey"
	return "%+d" % (strokes - par)

## Most strokes on a hole before the ball is picked up.
static func max_strokes() -> int:
	return int(tuning().get("regras", {}).get("max_tacadas", 8))

## Strokes added by water or out of bounds.
static func penalty() -> int:
	return int(tuning().get("regras", {}).get("penalidade", 1))
