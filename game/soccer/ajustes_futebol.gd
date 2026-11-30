extends RefCounted
## Futebol tuning values from game/data/futebol.json (cached on first use).
##
##   atletas: corrida / arrancada (m/s of a person's athlete running and
##            sprinting), ritmo_bots (bots' share of that pace), aceleracao
##            (m/s² to reach it)
##   acoes:   carrinho_s (slide tackle), atordoado_s (down after losing the
##            ball to a tackle), carga_chute_s (hold K this long for a full shot)
##   bola:    parada_s (a loose ball nobody reaches is pushed back after this)
##   disputa: slide tackle odds (regras_futebol.gd tackle_odds): chance_base,
##            peso_tecnica (technique gap), peso_forca (carrier's strength
##            shields), chance_min / chance_max; bola_forte (m/s: harder balls
##            fly past outfield players, × reach in "bloqueio" for the defense)
##   gol:     comemoracao_s (celebration, crowd and banner), reinicio_s (from
##            the goal to the next kick-off)
##   caos:    Futebol Caos (game/soccer/caos_futebol.gd reads it): espacos
##            (powers kept at once), itens (boxes: intervalo_s, primeiro_s,
##            max_campo, raio_pegar, pesos by power), gelo.duracao_s,
##            fogo (velocidade, armado_s, queimado_s), raio (duracao_s, ritmo),
##            ginga (duracao_s, queda_s), luvas (duracao_s, alcance,
##            escala_mao), especial (pontos by merit: gol > assistencia >
##            roubada > chute; maximo; velocidade)

const PATH := "res://game/data/futebol.json"
## Every key soccer.gd reads, by section.
const KEYS := {
	"atletas": ["corrida", "arrancada", "ritmo_bots", "aceleracao"],
	"acoes": ["carrinho_s", "atordoado_s", "carga_chute_s"],
	"bola": ["parada_s"],
	"disputa": ["chance_base", "peso_tecnica", "peso_forca", "chance_min", "chance_max", "bola_forte"],
	"gol": ["comemoracao_s", "reinicio_s"],
}
static var _data: Dictionary = {}

## Whole tuning dictionary.
static func all() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {}
	return _data

## One value, e.g. number("acoes", "carrinho_s"); a missing one is an error.
static func number(section: String, key: String) -> float:
	var value: Variant = all().get(section, {}).get(key)
	if not (value is float or value is int):
		push_error("futebol.json: falta %s.%s" % [section, key])
		return 0.0
	return float(value)
