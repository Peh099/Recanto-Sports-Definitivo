extends RefCounted
## The friends' bots (Luis, Hian, Anderson, Edinho, Gilvam, Marcos, Samuel,
## Pedro): one athlete card for every sport. Each one has a fixed play style
## (game/data/atributos.json "estilos"), taken from how they play, and the
## body of the volleyball catalog (game/volleyball/catalog.gd: height and
## build), so the card (game/core/atributos_atleta.gd) is the same in
## basketball, volleyball and futebol. Volleyball keeps their tuned speed and
## reach from the catalog in play; the style sets the rest.

const CATALOG := preload("res://game/volleyball/catalog.gd")

## name -> play style.
const STYLES := {
	"Luis": "saltador",       # tall, safe: wins the high balls
	"Hian": "velocista",      # chases every ball and never tires
	"Anderson": "velocista",  # very fast
	"Edinho": "tecnico",      # good first touch
	"Gilvam": "potencia",     # heavy, strong
	"Marcos": "defensor",     # holds his position
	"Samuel": "equilibrado",
	"Pedro": "potencia",      # strong attack, risky
}

static func is_friend(name: String) -> bool:
	return STYLES.has(name)

## The card of a friend: {"estilo": style} (no specialties, like every bot).
static func card(name: String) -> Dictionary:
	return {"estilo": String(STYLES.get(name, "equilibrado"))}

## The friend's body: {"height", "weight"} sliders from the catalog.
static func body(name: String) -> Dictionary:
	var traits: Dictionary = CATALOG.BOTS.get(name, {})
	return {"height": float(traits.get("height", 0.0)), "weight": float(traits.get("weight", 0.0))}

## Base attributes of a friend (body + style), as atributos_atleta.compute.
static func stats(name: String) -> Dictionary:
	var shape := body(name)
	return preload("res://game/core/atributos_atleta.gd").compute(shape.height, shape.weight, card(name))
