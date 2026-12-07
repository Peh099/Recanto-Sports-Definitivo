extends RefCounted
## Basquete Caos, the court events' pure rules (design/gdd/basquete-caos.md,
## fase 2): each court's deck and the draw, the waits, when an event may
## start, the cap on time out of play, and each event's geometry (kite line,
## motorbike lane, roots and craters, portals, the orbiting rim, the wet
## floor, the lucky vine, the monkey's throw).
## game/basketball/eventos_basquete_jogo.gd plays them in the match;
## tests/unit/basquete_caos/eventos_basquete_test.gd checks them.
## Numbers: game/data/mecanicas_basquete.json "caos.eventos".

const CHAOS := preload("res://game/basketball/caos_basquete.gd")
const LOCOMOTION := preload("res://game/basketball/locomotion.gd")

const NAMES := {"apagao": "APAGÃO", "vira_lata": "VIRA-LATA", "pipa": "PIPA COM CEROL", "moto": "MOTO NA RUA",
	"cipo": "CIPÓ DA SORTE", "macaco": "MACACO LADRÃO", "chuva": "CHUVA TROPICAL", "raiz": "RAIZ BROTANDO",
	"gravidade_zero": "GRAVIDADE ZERO", "portais": "PORTAIS", "meteoros": "CHUVA DE METEOROS", "aro_orbita": "ARO EM ÓRBITA"}
const HINTS := {"apagao": "só a bola e os aros brilham", "vira_lata": "ele persegue a bola! encoste (E) para recuperar",
	"pipa": "não cruze a linha correndo", "moto": "saia da faixa luminosa",
	"cipo": "enterrada do cipó novo vale 3", "macaco": "ele pega bola solta e passe",
	"chuva": "o piso escorrega", "raiz": "saia da terra tremendo",
	"gravidade_zero": "tudo flutua", "portais": "a bola atravessa de um para o outro",
	"meteoros": "saia das sombras", "aro_orbita": "o aro está girando"}

static func tuning() -> Dictionary:
	return CHAOS.tuning().get("eventos", {})

## The settings of event [param kind].
static func of(kind: String) -> Dictionary:
	return tuning().get(kind, {})

## The four events of court [param arena] (street, jungle, space).
static func deck(arena: String) -> Array:
	return (tuning().get("baralhos", {}) as Dictionary).get(arena, []).duplicate()

## The next event from [param bag] (dealt from a shuffled deck, refilled when
## empty), never [param previous] twice in a row.
static func draw(rng: RandomNumberGenerator, arena: String, bag: Array, previous: String) -> String:
	if bag.is_empty():
		var cards := deck(arena)
		for i in range(cards.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var keep: Variant = cards[i]
			cards[i] = cards[j]
			cards[j] = keep
		bag.append_array(cards)
	if bag.is_empty():
		return ""
	if String(bag[0]) == previous and bag.size() > 1:
		var keep: Variant = bag[0]
		bag[0] = bag[1]
		bag[1] = keep
	return String(bag.pop_front())

static func first_wait() -> float:
	return float(tuning().get("espera_inicial", 5.0))

static func next_wait(rng: RandomNumberGenerator) -> float:
	var span: Array = tuning().get("espera", [6.0, 11.0])
	return rng.randf_range(float(span[0]), float(span[1]))

## The warning before an event touches anyone.
static func warning() -> float:
	return float(tuning().get("aviso", 1.0))

## Seconds after a dead ball with no new event.
static func restart_quiet() -> float:
	return float(tuning().get("reposicao", 1.0))

## [param state]: event (one going on), special (a special in flight),
## restart (a basket shown, the tip-off or a fresh restart), waited (the
## wait is over).
static func may_start(state: Dictionary) -> bool:
	return bool(state.get("waited", false)) and not bool(state.get("event", false)) \
		and not bool(state.get("special", false)) and not bool(state.get("restart", false))

## Time out of play, capped at caos.eventos.volta_max.
static func knock(seconds: float) -> float:
	return minf(seconds, float(tuning().get("volta_max", 2.5)))

## The knock of event [param kind].
static func knock_of(kind: String) -> float:
	var key: String = {"pipa": "tropeco", "moto": "queda", "raiz": "tropeco", "meteoros": "queda"}.get(kind, "")
	return knock(float(of(kind).get(key, 0.0)))

static func duration(kind: String) -> float:
	return float(of(kind).get("duracao", 5.0))

# --- Pipa ---------------------------------------------------------------------

## Crossing the line at z = [param line] between [param before] and
## [param now], on the ground and at [param speed] above a walk, trips.
static func kite_trips(before: Vector3, now: Vector3, line: float, speed: float) -> bool:
	var p := of("pipa")
	var crossed := signf(before.z - line) != signf(now.z - line)
	return crossed and speed > float(p.get("corrida", 3.9)) and maxf(before.y, now.y) < float(p.get("pulo", 0.35))

# --- Moto ---------------------------------------------------------------------

## The z of the lane by the baseline on [param side] (±1).
static func bike_lane(side: float, half: Vector2) -> float:
	return side * (half.y - float(of("moto").get("do_fundo", 1.4)))

## [param count] distinct lanes spread across the whole court (baselines, wings, mid-court).
static func bike_lanes(rng: RandomNumberGenerator, count: int, half: Vector2) -> Array[float]:
	var margin := float(of("moto").get("do_fundo", 1.4))
	var reach := maxf(1.0, half.y - margin)
	var lanes: Array[float] = []
	var n := maxi(1, count)
	for i in n:
		var lo := lerpf(-reach, reach, float(i) / float(n))
		var hi := lerpf(-reach, reach, float(i + 1) / float(n))
		var pad := (hi - lo) * 0.15
		lanes.append(rng.randf_range(lo + pad, hi - pad))
	# Shuffle so the bike crosses varied zones unpredictably.
	for i in range(lanes.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := lanes[i]
		lanes[i] = lanes[j]
		lanes[j] = tmp
	return lanes

static func bike_hits(at: Vector3, lane: float, bike_x: float) -> bool:
	return absf(at.z - lane) < float(of("moto").get("faixa", 1.8)) * 0.5 and absf(at.x - bike_x) < 1.15

## Where an athlete hit in the lane ends up: pushed toward the middle when near
## a baseline, or away from the lane when near mid-court.
static func bike_push(at: Vector3, lane: float) -> Vector3:
	var push := float(of("moto").get("empurra", 2.2))
	var dir := -signf(lane) if absf(lane) >= 3.0 else (signf(at.z - lane) if absf(at.z - lane) > 0.05 else 1.0)
	return at + Vector3(0, 0, dir * push)

# --- Roots and craters --------------------------------------------------------

## [param count] spots on the court, [param gap] m apart.
static func spots(rng: RandomNumberGenerator, count: int, half: Vector2, gap: float) -> Array:
	var found: Array = []
	var tries := 0
	while found.size() < count and tries < 400:
		tries += 1
		var spot := Vector3(rng.randf_range(-half.x + 1.0, half.x - 1.0), 0.0, rng.randf_range(-half.y + 1.5, half.y - 1.5))
		if found.all(func(other: Vector3): return Vector2(other.x - spot.x, other.z - spot.z).length() >= gap):
			found.append(spot)
	return found

static func _inside(at: Vector3, centers: Array, radius: float) -> bool:
	for center: Vector3 in centers:
		if Vector2(at.x - center.x, at.z - center.z).length() < radius:
			return true
	return false

## Pace inside a crater (× [param slow]), 1 elsewhere.
static func speed_scale(at: Vector3, craters: Array, radius: float, slow: float) -> float:
	return slow if _inside(at, craters, radius) else 1.0

## A standing root (body included) blocks [param at].
static func blocked(at: Vector3, roots: Array, radius: float) -> bool:
	return _inside(at, roots, radius + 0.3)

static func hit(at: Vector3, centers: Array, radius: float) -> bool:
	return _inside(at, centers, radius)

# --- Portals ------------------------------------------------------------------

## A ball from [param before] to [param now] crossing portal [param a]'s
## plane (facing z) within [param radius]: {"at": the same spot on portal
## [param b]}; {} otherwise.
static func portal_exit(before: Vector3, now: Vector3, a: Vector3, b: Vector3, radius: float) -> Dictionary:
	if signf(before.z - a.z) == signf(now.z - a.z) or is_equal_approx(before.z, now.z):
		return {}
	var share := (a.z - before.z) / (now.z - before.z)
	var cross := before.lerp(now, share)
	var offset := Vector2(cross.x - a.x, cross.y - a.y)
	if offset.length() > radius:
		return {}
	return {"at": Vector3(b.x + offset.x, b.y + offset.y, b.z)}

# --- Orbiting rim -------------------------------------------------------------

## The rim's offset [param time] s into the orbit: a circle of
## [param radius] that touches the rim's own spot and lies toward the court
## (the board is behind it), one turn per [param period] s.
static func rim_offset(time: float, side: float, radius: float, period: float) -> Vector3:
	var angle := TAU * time / maxf(period, 0.01)
	return Vector3(radius * sin(angle), 0.0, -side * radius * (1.0 - cos(angle)))

# --- Rain ---------------------------------------------------------------------

## Velocity after a step toward [param desired]: the braking × [param braking].
static func slide(previous: Vector3, desired: Vector3, dt: float, braking: float) -> Vector3:
	return LOCOMOTION.velocity(previous, desired, dt, braking)

# --- Vine and monkey ----------------------------------------------------------

## A dunk off the lucky vine, released [param rim_distance] m from the rim.
static func vine_dunk_value(normal: int, rim_distance: float, lucky: bool) -> int:
	var c := of("cipo")
	if lucky and rim_distance <= float(c.get("perto_aro", 2.4)):
		return int(c.get("pontos", 3))
	return normal

## The launch velocity that lands at [param to] in [param time] s.
static func throw_velocity(from: Vector3, to: Vector3, time: float, gravity: float) -> Vector3:
	return (to - from) / time + Vector3.UP * (0.5 * gravity * time)
