extends RefCounted
## Basquete Caos, the pure rules (design/gdd/basquete-caos.md, fase 1): the
## special meter and the comeback bonus, when each special may go, the
## Meteoro and Teleguiado flights, the chaos cards (draw, when they change,
## Bola quente, Zona dourada, Pula-pula) and the bots' choice of special.
## game/basketball/caos_basquete_jogo.gd plays them in the match;
## tests/unit/basquete_caos/caos_basquete_test.gd checks them.
## Numbers: game/data/mecanicas_basquete.json "caos".

const MEC := preload("res://game/basketball/mecanicas_1p.gd")

## Specials by key: Z (1) and R (2), with or without the ball.
const NONE := 0
const METEORO := 1
const TELEGUIADO := 2
const IMA := 3
const RELAMPAGO := 4
const NAMES := {METEORO: "ENTERRADA METEORO", TELEGUIADO: "TELEGUIADO", IMA: "TOCO ÍMÃ", RELAMPAGO: "RELÂMPAGO"}
const CARD_NAMES := {"lua": "LUA", "aro_gigante": "ARO GIGANTE", "bola_quente": "BOLA QUENTE",
	"pula_pula": "PULA-PULA", "zona_dourada": "ZONA DOURADA", "cesta_movel": "CESTA MÓVEL", "bola_pesada": "BOLA PESADA"}
const CARD_HINTS := {"lua": "gravidade baixa: pulos e arremessos voam mais",
	"aro_gigante": "os dois aros cresceram", "bola_quente": "segurou 3 s parado, perdeu a posse",
	"pula_pula": "a bola quica o dobro", "zona_dourada": "cesta de dentro do círculo vale 5",
	"cesta_movel": "os aros deslizam de um lado para o outro",
	"bola_pesada": "passe curto · de 3 vale 2 · enterrada vale +1"}

static func tuning() -> Dictionary:
	return MEC.tuning().get("caos", {})

static func _section(key: String) -> Dictionary:
	return tuning().get(key, {})

static func _card(key: String) -> Dictionary:
	return _section("cartas").get(key, {})

# --- Mode ---------------------------------------------------------------------

## Whether basketball_settings ask for the Caos: only a real `true`, never
## in shooting practice. Since fase 3 it plays on the LAN too (the host
## decides, guests mirror it).
static func enabled(settings: Dictionary) -> bool:
	var value: Variant = settings.get("chaos", false)
	if not (value is bool and bool(value)):
		return false
	return not bool(settings.get("practice", false))

## Points that end a match played to points: [param normal] in the normal
## game, caos.pontos_fim in the Caos.
static func goal(chaos: bool, normal: int) -> int:
	return int(tuning().get("pontos_fim", 21)) if chaos else normal

# --- Energy -------------------------------------------------------------------

## Points the team of [param team] trails by (0 when level or ahead).
static func deficit(score: Array, team: int) -> int:
	return maxi(0, int(score[1 - team]) - int(score[team]))

## Energy after a play of [param kind] (caos.energia: cesta2, cesta3,
## assistencia, rebote, roubo, toco), with the comeback bonus for a team
## trailing by [param behind] points; never above 1.
static func gain(energy: float, kind: String, behind: int) -> float:
	var base := float(_section("energia").get(kind, 0.0))
	var virada: Array = tuning().get("virada", [0.04, 0.60])
	var bonus := 1.0 + minf(maxi(0, behind) * float(virada[0]), float(virada[1]))
	return minf(1.0, energy + base * bonus)

## A full meter can use a special.
static func is_full(energy: float) -> bool:
	return energy >= 1.0 - 0.0001

## The special key [param key] (1 = Z, 2 = R) means, with or without the ball.
static func special_for(key: int, has_ball: bool) -> int:
	if key == 1:
		return METEORO if has_ball else IMA
	if key == 2:
		return TELEGUIADO if has_ball else RELAMPAGO
	return NONE

# --- Specials -----------------------------------------------------------------

## The Meteoro goes from up to caos.meteoro.alcance metres of the rim (flat).
static func meteor_in_range(flat_distance: float) -> bool:
	return flat_distance <= float(_section("meteoro").get("alcance", 10.0))

static func meteor_windup() -> float:
	return float(_section("meteoro").get("preparo", 0.25))

static func meteor_flight() -> float:
	return float(_section("meteoro").get("voo", 0.9))

static func meteor_points() -> int:
	return int(_section("meteoro").get("pontos", 3))

static func meteor_knock_radius() -> float:
	return float(_section("meteoro").get("raio_queda", 2.2))

static func meteor_knock_time() -> float:
	return float(_section("meteoro").get("queda", 0.7))

## Where the Meteoro ball is at [param t] (0 to 1 of the flight) from
## [param from] to [param rim]: flat straight to the rim; the height rises
## on a sine to the peak (caos.meteoro.pico_acima_aro over the rim) at
## pico_em of the flight, then eases down to the rim's height.
static func meteor_point(from: Vector3, rim: Vector3, t: float) -> Vector3:
	var c := _section("meteoro")
	var u := clampf(t, 0.0, 1.0)
	var peak_at := clampf(float(c.get("pico_em", 0.6)), 0.05, 0.95)
	var peak := rim.y + float(c.get("pico_acima_aro", 0.4))
	var flat := Vector3(from.x, 0.0, from.z).lerp(Vector3(rim.x, 0.0, rim.z), u)
	var y: float
	if u <= peak_at:
		y = from.y + (peak - from.y) * sin(PI * 0.5 * u / peak_at)
	else:
		y = lerpf(peak, rim.y, smoothstep(0.0, 1.0, (u - peak_at) / (1.0 - peak_at)))
	return Vector3(flat.x, y, flat.z)

## The Teleguiado ball leaves under the normal physics; for this long it
## can still take an ordinary block.
static func guided_block_window() -> float:
	return float(_section("teleguiado").get("janela_toco", 0.25))

## Flight time of the guided part, by the flat distance to the rim.
static func guided_flight(flat_distance: float) -> float:
	var span: Array = _section("teleguiado").get("voo", [1.0, 1.6])
	return lerpf(float(span[0]), float(span[1]), clampf(flat_distance / 12.0, 0.0, 1.0))

## Where the guided ball is at [param t] (0 to 1) from [param from] to just
## over [param rim]: a curve that bows [param side] (±1) around whoever is in
## the way and comes down onto the rim from above.
static func guided_point(from: Vector3, rim: Vector3, t: float, side: float) -> Vector3:
	var u := clampf(t, 0.0, 1.0)
	var over := rim + Vector3.UP * 0.55
	var flat := Vector3(over.x - from.x, 0.0, over.z - from.z)
	var across := Vector3(-flat.z, 0.0, flat.x).normalized() * float(_section("teleguiado").get("curva", 1.6)) * side
	var top := maxf(from.y, rim.y) + 1.6 + flat.length() * 0.12
	var c1 := from + flat * 0.3 + across + Vector3.UP * (top - from.y)
	var c2 := over + Vector3.UP * 1.4 - flat * 0.08
	return from.bezier_interpolate(c1, c2, over, u)

static func magnet_reach() -> float:
	return float(_section("ima").get("alcance", 4.5))

static func magnet_time() -> float:
	return float(_section("ima").get("tempo", 0.22))

## The Toco Ímã's jump takeoff speed: the normal one × caos.ima.pulo
## (the height grows with its square root, so the speed takes sqrt).
static func magnet_takeoff(normal_speed: float) -> float:
	return normal_speed * sqrt(float(_section("ima").get("pulo", 1.6)))

## A Toco Ímã reaches a ball within caos.ima.alcance of the defender's chest.
static func magnet_reaches(chest: Vector3, ball: Vector3) -> bool:
	return chest.distance_to(ball) <= magnet_reach()

static func dash_speed() -> float:
	return float(_section("relampago").get("velocidade", 14.0))

static func dash_reach() -> float:
	return float(_section("relampago").get("alcance", 7.0))

static func dash_arrive() -> float:
	return float(_section("relampago").get("chegada", 0.9))

static func dash_stagger() -> float:
	return float(_section("relampago").get("cambaleia", 0.5))

## The Roubo Relâmpago goes at a carrier within reach who is not shooting
## nor flying a Meteoro.
static func dash_allowed(flat_distance: float, carrier_busy: bool) -> bool:
	return not carrier_busy and flat_distance <= dash_reach()

# --- Cards --------------------------------------------------------------------

static func card_list() -> Array:
	return _section("cartas").get("lista", CARD_NAMES.keys())

## A card other than [param previous], drawn from caos.cartas.lista.
static func draw_card(rng: RandomNumberGenerator, previous: String) -> String:
	var pool: Array = card_list().filter(func(card): return String(card) != previous)
	if pool.is_empty():
		return previous
	return String(pool[rng.randi_range(0, pool.size() - 1)])

## A new card is due after caos.cartas.troca_cestas baskets (both teams),
## or, in a match played to time, troca_tempo seconds without a change.
static func card_due(baskets: int, seconds: float, timed: bool) -> bool:
	var c := _section("cartas")
	if baskets >= int(c.get("troca_cestas", 4)):
		return true
	return timed and seconds >= float(c.get("troca_tempo", 75.0))

## Gravity of the ball and of the jumps under [param card].
static func gravity_scale(card: String) -> float:
	return float(_card("lua").get("gravidade", 0.55)) if card == "lua" else 1.0

## Rim radius under [param card].
static func rim_scale(card: String) -> float:
	return float(_card("aro_gigante").get("raio", 1.5)) if card == "aro_gigante" else 1.0

## Pula-pula: the upward speed after a floor bounce that took [param impact]
## (downward speed) and normally left [param up]: × quique, at most
## quique_max of the impact. Other cards leave it.
static func floor_bounce(card: String, impact: float, up: float) -> float:
	if card != "pula_pula" or up <= 0.0:
		return up
	var c := _card("pula_pula")
	return minf(up * float(c.get("quique", 2.0)), impact * float(c.get("quique_max", 0.92)))

## Pula-pula: the rim gives back this much more.
static func rim_bounce_scale(card: String) -> float:
	return float(_card("pula_pula").get("aro", 1.4)) if card == "pula_pula" else 1.0

## Bola quente: the held time after [param dt]. It runs while the carrier
## holds the ball still, 1.5× protecting; moving with the dribble (faster
## than drible_movendo m/s) sets it back to 0.
static func hot_step(held: float, dt: float, protecting: bool, speed: float) -> float:
	var c := _card("bola_quente")
	if not protecting and speed > float(c.get("drible_movendo", 1.0)):
		return 0.0
	return held + dt * (float(c.get("protegendo", 1.5)) if protecting else 1.0)

static func hot_limit() -> float:
	return float(_card("bola_quente").get("limite", 3.0))

static func hot_smoke() -> float:
	return float(_card("bola_quente").get("fumaca", 2.0))

static func zone_radius() -> float:
	return float(_card("zona_dourada").get("raio", 1.4))

## Zona dourada: a centre in the attacking half of [param rim], caos
## distancia metres from it, inside the court of [param half] (x, z).
static func zone_spot(rng: RandomNumberGenerator, rim: Vector3, half: Vector2) -> Vector3:
	var span: Array = _card("zona_dourada").get("distancia", [3.0, 8.0])
	var toward := -signf(rim.z)
	var radius := zone_radius()
	for _attempt in 24:
		var distance := rng.randf_range(float(span[0]), float(span[1]))
		var angle := rng.randf_range(-1.2, 1.2)
		var spot := Vector3(rim.x + sin(angle) * distance, 0.0, rim.z + toward * cos(angle) * distance)
		if absf(spot.x) <= half.x - radius and absf(spot.z) <= half.y - radius and spot.z * rim.z > 0.0:
			return spot
	return Vector3(rim.x, 0.0, rim.z + toward * float(span[0]))

## A basket's value: caos zona_dourada.pontos when the shooter's feet were in
## the zone (and the shot is not a Meteoro), else [param normal].
static func basket_value(normal: int, feet: Vector3, zone: Vector3, zone_on: bool) -> int:
	if zone_on and Vector2(feet.x - zone.x, feet.z - zone.z).length() <= zone_radius():
		return int(_card("zona_dourada").get("pontos", 5))
	return normal

# --- Bots ---------------------------------------------------------------------

## Seconds a bot waits before using a ready special.
static func bot_delay(difficulty: String) -> float:
	return float(_section("bots").get("atraso", {}).get(difficulty, 0.35))

## The special a bot with a full meter uses now, from what it sees
## ([param see]): has_ball, rim_distance (flat, to its own attacking rim),
## lane_clear (no defender within meteoro_corredor of the way), marked_by
## (nearest defender, m), shot_reachable (a rival shot or Meteoro its magnet
## reaches), carrier_distance (rival carrier, m; INF without one),
## carrier_to_rim (that carrier's flat distance to the rim it attacks),
## carrier_busy (shooting or flying a Meteoro).
static func bot_special(see: Dictionary) -> int:
	var c := _section("bots")
	if bool(see.get("has_ball", false)):
		var to_rim := float(see.get("rim_distance", INF))
		if meteor_in_range(to_rim) and bool(see.get("lane_clear", false)):
			return METEORO
		if not meteor_in_range(to_rim) and float(see.get("marked_by", INF)) < float(c.get("teleguiado_marcado", 1.2)):
			return TELEGUIADO
		return NONE
	if bool(see.get("shot_reachable", false)):
		return IMA
	if dash_allowed(float(see.get("carrier_distance", INF)), bool(see.get("carrier_busy", false))) \
			and float(see.get("carrier_to_rim", INF)) < float(c.get("relampago_perto_aro", 9.0)):
		return RELAMPAGO
	return NONE

# --- Fase 3 cards ---------------------------------------------------------------

## Cesta móvel: where the rim of [param team] slides to [param time] s into
## the card, along the baseline (x), ±amplitude, one there-and-back per
## period; the other rim goes the opposite way.
static func card_rim_offset(card: String, time: float, team: int) -> Vector3:
	if card != "cesta_movel":
		return Vector3.ZERO
	var c := _card("cesta_movel")
	var swing := float(c.get("amplitude", 1.2)) * sin(TAU * time / maxf(float(c.get("periodo", 4.0)), 0.01))
	return Vector3(swing if team == 0 else -swing, 0.0, 0.0)

## Bola pesada: a pass longer than caos.cartas.bola_pesada.passe_max falls
## short, at that distance along the same line.
static func heavy_pass_target(card: String, from: Vector3, target: Vector3) -> Vector3:
	if card != "bola_pesada":
		return target
	var reach := float(_card("bola_pesada").get("passe_max", 8.0))
	var flat := Vector2(target.x - from.x, target.z - from.z)
	if flat.length() <= reach:
		return target
	var kept := flat.normalized() * reach
	return Vector3(from.x + kept.x, target.y, from.z + kept.y)

## Bola pesada: a shot from beyond the arc is worth 2.
static func heavy_shot_value(card: String, normal: int) -> int:
	return mini(normal, int(_card("bola_pesada").get("de_longe", 2))) if card == "bola_pesada" else normal

## Bola pesada: a dunk is worth one more.
static func heavy_dunk_value(card: String, normal: int) -> int:
	return normal + int(_card("bola_pesada").get("enterrada_bonus", 1)) if card == "bola_pesada" else normal
