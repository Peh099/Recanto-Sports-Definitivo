extends RefCounted
## Athlete card ("ficha do atleta"): five attributes from 1 to 10 that every
## sport turns into gameplay. Pure rules here; the tuning values live in
## game/data/atributos.json and the formulas in design/gdd/atributos-atleta.md.
##
##   value = base + body (height, build sliders) + play style points
##
## Body and style points add up to zero, so every gain costs something.
## In a match an attribute becomes a multiplier around 1.0
## (multiplier()), and [Live] adds what changes while playing: specialties
## that switch on ("EM CHAMAS", "VIRADA", decisive moments) and fatigue.
## The card travels inside the look ({"ficha": {"estilo", "especialidades"}}),
## so the profile save and LAN share it with the avatar.

const DATA_PATH := "res://game/data/atributos.json"
const STATS := ["velocidade", "forca", "tecnica", "alcance", "folego"]
const NAMES := {"velocidade": "Velocidade", "forca": "Força", "tecnica": "Técnica", "alcance": "Alcance", "folego": "Fôlego"}
const SHORT := {"velocidade": "VEL", "forca": "FOR", "tecnica": "TÉC", "alcance": "ALC", "folego": "FÔL"}
const DEFAULT_STYLE := "equilibrado"

static var _tuning: Dictionary = {}


## Tuning from atributos.json (read once).
static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var text := FileAccess.get_file_as_string(DATA_PATH)
		var parsed: Variant = JSON.parse_string(text)
		_tuning = parsed if parsed is Dictionary else {}
	return _tuning

## A valid card: a known style and up to especialidades_max known,
## distinct specialties. Anything else falls back to the default.
static func clean_ficha(raw: Variant, t: Dictionary = {}) -> Dictionary:
	if t.is_empty():
		t = tuning()
	var source: Dictionary = raw if raw is Dictionary else {}
	var styles: Dictionary = t.get("estilos", {})
	var style := String(source.get("estilo", DEFAULT_STYLE))
	if not styles.has(style):
		style = DEFAULT_STYLE
	var known: Dictionary = t.get("especialidades", {})
	var picked: Array[String] = []
	var wanted: Variant = source.get("especialidades", [])
	if wanted is Array:
		for id in wanted:
			var key := String(id)
			if known.has(key) and not picked.has(key) and picked.size() < int(t.get("especialidades_max", 2)):
				picked.append(key)
	return {"estilo": style, "especialidades": picked}

## Attributes for a height and build (sliders -1..1) and a card.
## Returns {velocidade, forca, tecnica, alcance, folego}, each in minimo..maximo.
static func compute(height: float, build: float, ficha: Dictionary, t: Dictionary = {}) -> Dictionary:
	if t.is_empty():
		t = tuning()
	var card := clean_ficha(ficha, t)
	var result := {}
	for stat in STATS:
		result[stat] = float(t.get("base", 5.0))
	var body: Dictionary = t.get("corpo", {})
	for entry in [["altura", clampf(height, -1.0, 1.0)], ["porte", clampf(build, -1.0, 1.0)]]:
		var shifts: Dictionary = body.get(entry[0], {})
		for stat in shifts:
			result[stat] += float(shifts[stat]) * float(entry[1])
	var style: Dictionary = t.estilos[card.estilo]
	var points: Dictionary = style.get("pontos", {})
	for stat in points:
		result[stat] += float(points[stat])
	for stat in STATS:
		result[stat] = clampf(result[stat], float(t.get("minimo", 1.0)), float(t.get("maximo", 10.0)))
	return result

## Attributes of a look (its height, weight and "ficha").
static func of_look(look: Dictionary, t: Dictionary = {}) -> Dictionary:
	return compute(float(look.get("height", 0.0)), float(look.get("weight", 0.0)), look.get("ficha", {}), t)

## Gameplay multiplier of an attribute value: 1.0 at the base, up to
## 1 + efeito_maximo at the maximum (and as much below it at 0).
static func multiplier(value: float, t: Dictionary = {}) -> float:
	if t.is_empty():
		t = tuning()
	var base := float(t.get("base", 5.0))
	var span := float(t.get("maximo", 10.0)) - base
	return 1.0 + (value - base) / maxf(span, 0.001) * float(t.get("efeito_maximo", 0.15))

## Standardized dispersion multiplier from a técnica multiplier: 1.0 at the
## base (5/10), shrinking toward pinpoint control at high técnica (0.35 at 10)
## and widening substantially at low técnica (1.80 at 1) so unskilled athletes
## cannot match skilled precision.
static func spread_scale(tecnica_mult: float, t: Dictionary = {}) -> float:
	if t.is_empty():
		t = tuning()
	var effect := maxf(float(t.get("efeito_maximo", 0.15)), 0.001)
	var norm := (tecnica_mult - 1.0) / effect
	if norm >= 0.0:
		return clampf(1.0 - norm * 0.65, 0.15, 1.0)
	return clampf(1.0 - norm * 1.0, 1.0, 2.2)

## Standardized sweet-spot / timing-window width multiplier from a técnica
## multiplier: 1.0 at base, noticeably wider at high técnica and tighter below.
static func precision_window(tecnica_mult: float, t: Dictionary = {}) -> float:
	if t.is_empty():
		t = tuning()
	var effect := maxf(float(t.get("efeito_maximo", 0.15)), 0.001)
	return clampf(1.0 + ((tecnica_mult - 1.0) / effect) * 0.45, 0.55, 1.65)

## Normalized precision deficit (0 at base or above, up to ~0.8 at técnica 1):
## drives execution scatter on human releases for low-technique athletes.
static func skill_deficit(tecnica_mult: float, t: Dictionary = {}) -> float:
	if t.is_empty():
		t = tuning()
	var effect := maxf(float(t.get("efeito_maximo", 0.15)), 0.001)
	return clampf((1.0 - tecnica_mult) / effect, 0.0, 1.0)

## Amplifies a força/power multiplier around 1.0 by [param gain] so physical
## launch speed and reachable distance feel unmistakable across builds.
static func power_scale(forca_mult: float, gain := 1.0) -> float:
	return clampf(1.0 + (forca_mult - 1.0) * gain, 0.55, 1.75)

## Attributes for display from existing speed and reach multipliers (bots
## of the volleyball catalog keep their own tuned multipliers in play).
static func from_multipliers(speed: float, reach: float, look: Dictionary, t: Dictionary = {}) -> Dictionary:
	if t.is_empty():
		t = tuning()
	var result := of_look(look, t)
	var base := float(t.get("base", 5.0))
	var span := float(t.get("maximo", 10.0)) - base
	var effect := float(t.get("efeito_maximo", 0.15))
	result.velocidade = clampf(base + (speed - 1.0) / effect * span, float(t.minimo), float(t.maximo))
	result.alcance = clampf(base + (reach - 1.0) / effect * span, float(t.minimo), float(t.maximo))
	return result

## Display name of a style or specialty id.
static func style_name(id: String) -> String:
	return String(tuning().get("estilos", {}).get(id, {}).get("nome", id))

static func specialty_name(id: String) -> String:
	return String(tuning().get("especialidades", {}).get(id, {}).get("nome", id))

## A new live state for one athlete in a match.
static func live(base_stats: Dictionary, ficha: Dictionary, t: Dictionary = {}) -> Live:
	if t.is_empty():
		t = tuning()
	return Live.new(base_stats, clean_ficha(ficha, t), t)


## Attributes of one athlete during a match: base values plus what the
## specialties switch on and what fatigue takes away. Sports call the event
## methods (scored, team_won_point, team_lost_point, set_decisive,
## set_stamina) and read value()/mult(); tick() counts timers down.
class Live:
	signal triggered(kind: String)     ## "chamas" | "virada" | "decisivo"

	var base: Dictionary
	var ficha: Dictionary
	var t: Dictionary
	var timers := {}
	var streak := 0
	var losses := 0
	var decisive := false
	var fatigue := 0.0

	func _init(base_stats: Dictionary, card: Dictionary, tuning_data: Dictionary) -> void:
		base = base_stats
		ficha = card
		t = tuning_data

	func has(id: String) -> bool:
		return id in ficha.get("especialidades", [])

	func _d(key: String) -> float:
		return float(t.get("dinamica", {}).get(key, 0.0))

	## Attribute now. [param context]: "bloqueio" (block/blocked shot),
	## "recepcao" (receive, steal, return), "saque" (serve, long shot).
	func value(stat: String, context := "") -> float:
		var v := float(base.get(stat, t.get("base", 5.0)))
		if has("arranque") and stat == "velocidade":
			v += _d("arranque_bonus")
		if has("muralha") and stat == "alcance" and context == "bloqueio":
			v += _d("muralha_bonus")
		if has("defensor_nato") and stat == "tecnica" and context == "recepcao":
			v += _d("defensor_bonus")
		if has("canhao") and stat == "forca" and context == "saque":
			v += _d("canhao_bonus")
		if on_fire() and stat in ["forca", "tecnica"]:
			v += _d("chamas_bonus")
		if decisive and has("decisivo") and stat in ["forca", "tecnica"]:
			v += _d("decisivo_bonus")
		if comeback():
			v += _d("virada_bonus")
		if not has("pulmao_de_aco") and stat in ["velocidade", "forca"]:
			v -= fatigue * _d("fadiga_maxima")
		return clampf(v, float(t.get("minimo", 1.0)), float(t.get("maximo", 10.0)) + 2.0)

	## Same formula as the outer multiplier() (inner classes cannot call it).
	func mult(stat: String, context := "") -> float:
		var middle := float(t.get("base", 5.0))
		var span := float(t.get("maximo", 10.0)) - middle
		return 1.0 + (value(stat, context) - middle) / maxf(span, 0.001) * float(t.get("efeito_maximo", 0.15))

	## Standardized dispersion scale for this athlete's técnica right now.
	func spread(context := "") -> float:
		var effect := maxf(float(t.get("efeito_maximo", 0.15)), 0.001)
		var norm := (mult("tecnica", context) - 1.0) / effect
		if norm >= 0.0:
			return clampf(1.0 - norm * 0.65, 0.15, 1.0)
		return clampf(1.0 - norm * 1.0, 1.0, 2.2)

	## Standardized sweet-spot / timing-window width scale for técnica now.
	func window(context := "") -> float:
		var effect := maxf(float(t.get("efeito_maximo", 0.15)), 0.001)
		return clampf(1.0 + ((mult("tecnica", context) - 1.0) / effect) * 0.45, 0.55, 1.65)

	## Normalized precision deficit (0 at base or above, >0 below base técnica).
	func deficit(context := "") -> float:
		var effect := maxf(float(t.get("efeito_maximo", 0.15)), 0.001)
		return clampf((1.0 - mult("tecnica", context)) / effect, 0.0, 1.0)

	## Multiplier of the stamina spent (fôlego and Pulmão de aço).
	func stamina_cost() -> float:
		var cost := 2.0 - mult("folego")
		if has("pulmao_de_aco"):
			cost *= _d("pulmao_gasto")
		return cost

	## Multiplier of endurance gains in sports without a stamina bar (tênis
	## special energy, golfe wind stability): fôlego plus Pulmão de aço bonus.
	func endurance_gain() -> float:
		var gain := mult("folego")
		if has("pulmao_de_aco"):
			gain *= 2.0 - _d("pulmao_gasto")
		return gain

	func on_fire() -> bool:
		return float(timers.get("chamas", 0.0)) > 0.0

	func comeback() -> bool:
		return float(timers.get("virada", 0.0)) > 0.0

	func tick(dt: float) -> void:
		for key in timers.keys():
			timers[key] = maxf(0.0, float(timers[key]) - dt)

	## Stamina as a fraction 0..1: below fadiga_inicio the athlete tires.
	func set_stamina(fraction: float) -> void:
		var start := _d("fadiga_inicio")
		fatigue = clampf((start - fraction) / maxf(start, 0.001), 0.0, 1.0)

	## This athlete scored (kill, basket, winner). May switch on EM CHAMAS.
	func scored() -> void:
		streak += 1
		losses = 0
		if has("mao_quente") and streak >= int(_d("chamas_acertos")) and not on_fire():
			timers["chamas"] = _d("chamas_duracao")
			triggered.emit("chamas")

	## The point went to this athlete's team (not by this athlete's play).
	func team_won_point() -> void:
		losses = 0

	## The point went to the other team: the streak ends; may trigger VIRADA.
	func team_lost_point() -> void:
		streak = 0
		losses += 1
		if has("resiliente") and losses >= int(_d("virada_derrotas")) and not comeback():
			timers["virada"] = _d("virada_duracao")
			losses = 0
			triggered.emit("virada")

	## Set/match point or last minute (Decisivo).
	func set_decisive(on: bool) -> void:
		if on and not decisive and has("decisivo"):
			triggered.emit("decisivo")
		decisive = on
