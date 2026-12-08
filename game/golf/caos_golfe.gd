extends RefCounted
## Golfe Caos (design/gdd/golfe-caos.md), the pure rules: the card of each
## hole and what it does to the ball, the Terremoto's energy, a moving ball
## knocking a resting one and the Terremoto's shock wave. No nodes: golfe.gd
## plays them, the tests check them. Numbers: game/data/golfe.json "caos".

const BALL := preload("res://game/golf/bola_golfe.gd")

## The cards, in draw order.
const CARDS := ["lua", "furacao", "gelo", "pulapula", "mare", "bomba", "tempestade", "guerra", "invasao"]
## Each card's name and a short line for the HUD.
const LABELS := {
	"lua": ["LUA", "gravidade baixa"],
	"furacao": ["FURACÃO", "vento forte que muda a cada tacada"],
	"gelo": ["GREEN DE GELO", "a bola corre muito mais"],
	"pulapula": ["PULA-PULA", "a bola quica alto"],
	"mare": ["MARÉ ALTA", "bunker virou água"],
	"bomba": ["BOLA-BOMBA", "acerte até o par ou a bola explode"],
	"tempestade": ["TEMPESTADE", "raios caem do céu sobre o campo"],
	"guerra": ["ZONA DE GUERRA", "bombardeios explodem pelo campo"],
	"invasao": ["INVASÃO ANIMAL", "capivaras e caramelos pegam de ainda mais longe"],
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

# ------------------------------------------------------- phase 2: boxes ---
const COURSE := preload("res://game/golf/campo_golfe.gd")
## Non-weapon powers available in both Caos Normal and Caos Corrida.
const POWER_ITEMS := ["foguete", "ima", "fantasma", "escudo"]
## Weapons exclusive to Caos Corrida (can knock enemies far into deep water or eliminate them).
const WEAPON_ITEMS := ["canhao", "raio", "guerra", "escopeta", "sniper", "bazuca"]
## All items a box can give, and their names.
const ITEMS := ["foguete", "ima", "fantasma", "escudo", "canhao", "raio", "guerra", "escopeta", "sniper", "bazuca"]
## Instant-use tactical items (fire/activate immediately on {item} press instead of arming the next swing).
const INSTANT_ITEMS := ["escudo", "canhao", "raio", "guerra", "escopeta", "sniper", "bazuca"]
const ITEM_NAMES := {
	"foguete": "FOGUETE",
	"ima": "ÍMÃ",
	"fantasma": "FANTASMA",
	"canhao": "CANHÃO",
	"escudo": "ESCUDO",
	"raio": "RAIO",
	"guerra": "GUERRA",
	"escopeta": "ESCOPETA DE CHOQUE",
	"sniper": "SNIPER LASER",
	"bazuca": "BAZUCA",
}
## Animals capable of snatching and carrying away a ball.
const THIEF_ANIMALS := ["capivara", "caramelo"]
## Tries per box to find a dry spot of fairway (or rough) beside the path.
const BOX_TRIES := 14

static func is_instant_item(item: String) -> bool:
	return item in INSTANT_ITEMS

static func is_weapon_item(item: String) -> bool:
	return item in WEAPON_ITEMS

## Respawn delay (s) for a collected item box.
static func box_respawn(race_on := false) -> float:
	var cfg: Dictionary = tuning().get("caixas", {})
	if race_on:
		return float(cfg.get("respawn_corrida", 12.0))
	return float(cfg.get("respawn", 20.0))

## Where the item boxes of hole [param h] stand (x, z): along its path at
## the tuned fractions, right across the playable fairway so players almost
## always pass through them, never on water, sand or the green nor near the
## tee or the cup. Deterministic per hole name (safe on LAN).
static func boxes(h: Dictionary, race_on := false) -> Array:
	var box: Dictionary = tuning().get("caixas", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.get("name", "")) + ("caixas_corrida" if race_on else "caixas"))
	var path: Array = h.path
	var tee: Vector2 = path[0]
	var pin: Vector2 = path[path.size() - 1]
	var margin := float(box.get("margem", 18.0))
	var fw := float(h.get("fairway_half", 12.0))
	var corr := float(h.get("corridor_half", 36.0))
	var side := float(box.get("lado", 0.32)) * fw
	var default_fracs := [0.12, 0.20, 0.28, 0.36, 0.44, 0.52, 0.60, 0.68, 0.76, 0.85]
	var count := int(box.get("por_buraco_corrida", 8)) if race_on else int(box.get("por_buraco", 10))
	var spots: Array = []
	for fraction in (box.get("fracoes", default_fracs) as Array).slice(0, count):
		var at := _along_path(path, float(fraction))
		var ahead := _path_dir(path, float(fraction))
		var across := Vector2(-ahead.y, ahead.x)
		for attempt in BOX_TRIES:
			var spread := 0.0 if attempt == 0 else (1.0 if attempt < BOX_TRIES / 2 else 0.45)
			var p := at + across * rng.randf_range(-side, side) * spread
			var lie := COURSE.lie(h, p.x, p.y)
			if lie in ["fairway", "rough"] and p.distance_to(tee) > margin and p.distance_to(pin) > margin:
				spots.append(p)
				break
	# Extra boxes spread across the flanks so Caos Normal has plenty of power boxes
	# and Race mode has exploration boxes on every mountain.
	var extras := int(box.get("extras_laterais_corrida", 5)) if race_on else int(box.get("extras_laterais", 6))
	var side_sign := 1.0
	for k in extras:
		var frac := lerpf(0.16, 0.84, float(k) / maxf(1.0, float(extras - 1)))
		var at := _along_path(path, frac)
		var ahead := _path_dir(path, frac)
		var across := Vector2(-ahead.y, ahead.x)
		for attempt in BOX_TRIES:
			var reach := rng.randf_range(fw * 0.85, maxf(fw * 1.15, corr * 0.82))
			var p := at + across * side_sign * reach
			var lie := COURSE.lie(h, p.x, p.y)
			if lie in ["fairway", "rough"] and p.distance_to(tee) > margin and p.distance_to(pin) > margin:
				spots.append(p)
				break
		side_sign *= -1.0
	return spots

## The point [param t] (0..1) of the way along [param path].
static func _along_path(path: Array, t: float) -> Vector2:
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i - 1] as Vector2).distance_to(path[i])
	var left := total * clampf(t, 0.0, 1.0)
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var seg := a.distance_to(b)
		if left <= seg:
			return a.lerp(b, left / maxf(seg, 0.001))
		left -= seg
	return path[path.size() - 1]

static func _path_dir(path: Array, t: float) -> Vector2:
	var a := _along_path(path, maxf(0.0, t - 0.02))
	var b := _along_path(path, minf(1.0, t + 0.02))
	return (b - a).normalized() if a.distance_to(b) > 0.001 else Vector2(0, -1)

## Whether a ball at [param ball] takes the box at [param box] (x, z) on
## ground at height [param ground_y]: near it and low (rolling, at rest or
## flying just over it).
static func takes_box(ball: Vector3, box: Vector2, ground_y: float) -> bool:
	var info: Dictionary = tuning().get("caixas", {})
	return Vector2(ball.x, ball.z).distance_to(box) < float(info.get("raio", 7.5)) and ball.y < ground_y + float(info.get("altura", 6.0))

## An item from a box: Caos Normal only draws non-weapon powers; Race mode
## includes all weapons (weighted toward weapons for active combat).
static func draw_item(rng: RandomNumberGenerator, allow_weapons := false) -> String:
	if not allow_weapons:
		return String(POWER_ITEMS[rng.randi_range(0, POWER_ITEMS.size() - 1)])
	if rng.randf() < 0.65:
		return String(WEAPON_ITEMS[rng.randi_range(0, WEAPON_ITEMS.size() - 1)])
	return String(POWER_ITEMS[rng.randi_range(0, POWER_ITEMS.size() - 1)])

## What an armed [param item] does to the ball (bola_golfe.gd mods).
static func item_mods(item: String) -> Dictionary:
	var items: Dictionary = tuning().get("itens", {})
	match item:
		"foguete":
			return {"foguete": float(items.get("foguete", 1.35))}
		"ima":
			return {"ima": (items.get("ima", {"raio": 12.0, "puxao": 0.8, "guia": 3.0, "captura": 1.6}) as Dictionary).duplicate()}
		"fantasma":
			return {"fantasma": true}
	return {}

## The traffic of the Caos (vehicles throw the ball): its ball mods.
static func traffic_mods() -> Dictionary:
	return {"transito": (tuning().get("transito", {"multiplica": 2.2, "sobe": 6.0}) as Dictionary).duplicate()}

# ---------------------------------------------------- phase 2: capybara ---
## The ball-stealing animal (capivara or caramelo) of [param h] closest within
## reach of a ball at [param at] at [param time] (its mover index), or -1.
## Under the "invasao" card, animal grab range grows further.
static func capybara_near(h: Dictionary, at: Vector3, time: float, card := "") -> int:
	var cfg: Dictionary = tuning().get("capivara", {})
	var mult := float(cfg.get("invasao_mult", 1.45)) if card == "invasao" else 1.0
	var cap_reach := float(cfg.get("raio", 14.0)) * mult
	var dog_reach := float(cfg.get("raio_caramelo", 11.5)) * mult
	var movers: Array = h.get("movers", [])
	var best := -1
	var best_d := INF
	var ball2 := Vector2(at.x, at.z)
	for k in movers.size():
		var kind := String(movers[k][2])
		if kind not in THIEF_ANIMALS:
			continue
		var reach := cap_reach if kind == "capivara" else dog_reach
		var now := COURSE.mover_at(h, k, time)
		var d := (now.p as Vector2).distance_to(ball2)
		if d < reach and d < best_d:
			best_d = d
			best = k
	return best

## How long (s) a capybara or caramelo carries a ball.
static func ride_time() -> float:
	return float(tuning().get("capivara", {}).get("tempo", 6.5))

## Cooldown (s) after a ball is dropped by an animal before it can be snatched again.
static func ride_cooldown() -> float:
	return float(tuning().get("capivara", {}).get("espera", 6.0))

## Knockback velocity for an offensive chaos item (canhao, raio, guerra) hitting a rival ball.
static func attack_velocity(kind: String, from: Vector3, target: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var cfg: Dictionary = tuning().get("itens", {}).get(kind, {})
	var speed := float(cfg.get("forca", 20.0))
	var lift := float(cfg.get("altura", 10.5))
	var dir2 := Vector2(target.x - from.x, target.z - from.z)
	if kind == "canhao" and dir2.length() > 0.1:
		dir2 = dir2.normalized().rotated(rng.randf_range(-0.35, 0.35))
	else:
		dir2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
	return Vector3(dir2.x * speed, lift, dir2.y * speed)
