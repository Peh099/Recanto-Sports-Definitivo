extends RefCounted
## Golfe Caos (design/gdd/golfe-caos.md), the pure rules: the card of each
## hole and what it does to the ball, the Terremoto's energy, a moving ball
## knocking a resting one and the Terremoto's shock wave. No nodes: golfe.gd
## plays them, the tests check them. Numbers: game/data/golfe.json "caos".

const BALL := preload("res://game/golf/bola_golfe.gd")

## The cards, in draw order.
const CARDS := ["lua", "furacao", "gelo", "pulapula", "mare", "bomba"]
## Each card's name and a short line for the HUD.
const LABELS := {
	"lua": ["LUA", "gravidade baixa"],
	"furacao": ["FURACÃO", "vento forte que muda a cada tacada"],
	"gelo": ["GREEN DE GELO", "a bola corre muito mais"],
	"pulapula": ["PULA-PULA", "a bola quica alto"],
	"mare": ["MARÉ ALTA", "bunker virou água"],
	"bomba": ["BOLA-BOMBA", "acerte até o par + 1 ou volta ao tee"],
}

static func tuning() -> Dictionary:
	return BALL.tuning().get("caos", {})

static func _num(section: String, key: String, fallback: float) -> float:
	return float(tuning().get(section, {}).get(key, fallback))

# ------------------------------------------------------------------ cards ---
## Whether [param card] fits hole [param h] (the tide needs a bunker).
static func fits(card: String, h: Dictionary) -> bool:
	if card == "mare":
		return not (h.get("bunkers", []) as Array).is_empty()
	return true

## The card of a hole: any that fits [param h], never [param previous].
static func draw(rng: RandomNumberGenerator, previous: String, h: Dictionary) -> String:
	var pool: Array = []
	for card in CARDS:
		if card != previous and fits(card, h):
			pool.append(card)
	return String(pool[rng.randi_range(0, pool.size() - 1)])

## The ball's physics multipliers under [param card] (bola_golfe.gd mods).
static func ball_mods(card: String) -> Dictionary:
	var cards: Dictionary = tuning().get("cartas", {})
	match card:
		"lua":
			return {"gravidade": float(cards.get("lua", {}).get("gravidade", 0.55))}
		"gelo":
			var ice: Dictionary = cards.get("gelo", {})
			return {"atrito": (ice.get("atrito", {"green": 0.35}) as Dictionary).duplicate(), "inclinacao": float(ice.get("inclinacao", 0.35))}
		"pulapula":
			var bounce: Dictionary = cards.get("pulapula", {})
			return {"quique": float(bounce.get("quique", 2.5)), "quique_max": float(bounce.get("quique_max", 0.8)),
				"retencao": float(bounce.get("retencao", 1.0))}
	return {}

## How much the hole's wind is multiplied (the hurricane).
static func wind_scale(card: String) -> float:
	if card == "furacao":
		return float(tuning().get("cartas", {}).get("furacao", {}).get("vento", 3.0))
	return 1.0

## The lie as the card has it: at high tide a bunker is water.
static func lie_for(card: String, lie: String) -> String:
	return "agua" if card == "mare" and lie == "bunker" else lie

## Swings a ball may take on a hole before the bomb goes off.
static func fuse(par: int) -> int:
	return par + int(tuning().get("bomba_pavio_extra", 0))

# ----------------------------------------------------------------- energy ---
## Energy gained from [param base] by someone [param behind] strokes behind
## the leader (the comeback bonus).
static func energy_gain(base: float, behind: int) -> float:
	var bonus := minf(maxi(behind, 0) * _num("energia", "virada_por_tacada", 0.15), _num("energia", "virada_max", 0.75))
	return base * (1.0 + bonus)

## The energy bases: "perfeita", "bom_lugar", "consolo".
static func energy_base(kind: String) -> float:
	return _num("energia", kind, 0.0)

# -------------------------------------------------------------- collisions ---
## A ball moving at [param moving_vel] from [param moving_pos] meets one at
## rest at [param rest_pos]: {} when they do not touch (too far apart, the
## mover too high above it or moving away), else {moving: new velocity of
## the mover, rest: velocity given to the one at rest}.
static func collide(moving_pos: Vector3, moving_vel: Vector3, rest_pos: Vector3) -> Dictionary:
	var gap := Vector2(rest_pos.x - moving_pos.x, rest_pos.z - moving_pos.z)
	if gap.length() >= _num("colisao", "raio", 0.35) or absf(moving_pos.y - rest_pos.y) > _num("colisao", "altura", 0.5):
		return {}
	var n := gap.normalized() if gap.length() > 0.001 else Vector2(moving_vel.x, moving_vel.z).normalized()
	var flat := Vector2(moving_vel.x, moving_vel.z)
	var into := flat.dot(n)
	if into <= 0.0:
		return {}
	var share := _num("colisao", "transfere", 0.9)
	var given := n * into * share
	var kept := (flat - n * into) * share
	return {"moving": Vector3(kept.x, 0.0, kept.y), "rest": Vector3(given.x, 0.0, given.y)}

## How many balls a pushed ball may push on in a row.
static func chain() -> int:
	return int(tuning().get("colisao", {}).get("cadeia", 3))

# ------------------------------------------------------------------- quake ---
## The Terremoto's reach (m).
static func quake_radius() -> float:
	return _num("terremoto", "raio", 14.0)

## The velocity the wave at [param centre] gives a ball at rest at
## [param at]: away from the centre, faster the closer; Vector3.INF out of
## reach.
static func quake_velocity(centre: Vector3, at: Vector3) -> Vector3:
	var away := Vector2(at.x - centre.x, at.z - centre.z)
	var d := away.length()
	var reach := quake_radius()
	if d >= reach:
		return Vector3.INF
	var dir := away / d if d > 0.01 else Vector2(1, 0)
	var speed := lerpf(_num("terremoto", "forca_perto", 20.0), _num("terremoto", "forca_longe", 7.0), d / reach)
	return Vector3(dir.x * speed, _num("terremoto", "altura", 7.0), dir.y * speed)
