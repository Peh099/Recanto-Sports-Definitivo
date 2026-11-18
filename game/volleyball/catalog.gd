extends RefCounted

const VENUES := [
	["Modo Caos", Color("#312c50"), Color("#78edfa"), Color("#17142c")],
	["Terraço Neon", Color("#262c56"), Color("#fe79d4"), Color("#161a38")],
	["Jardim Murado", Color("#708452"), Color("#fff0be"), Color("#9eb89b")],
	["Terminal Neon", Color("#244356"), Color("#87f6ee"), Color("#142739")],
	["Praia do Pôr do Sol", Color("#d2a36e"), Color("#303e66"), Color("#f9a570")],
]

# Speed and reach modifiers describe the players' specialties.
const BOTS := {
	"Luis": {"speed": 0.80, "reach": 0.91, "height": 0.9, "weight": -0.65, "skin": "#f3d3be", "hair_style": 1, "safe_serve": true},
	"Hian": {"speed": 0.88, "reach": 1.0, "height": 0.15, "skin": "#f3d3be", "hair_style": 2, "beard": 1, "chase": true, "endurance": true},
	"Anderson": {"speed": 1.16, "reach": 1.02, "height": -0.82, "skin": "#b9825c", "hair_style": 5},
	"Edinho": {"speed": 0.93, "reach": 0.96, "skin": "#b98767", "hair_style": 1, "beard": 1, "receiver": true},
	"Gilvam": {"speed": 0.82, "reach": 1.07, "weight": 0.95, "skin": "#bf8d76", "hair_style": 1, "beard": 3, "talk": true, "safe_serve": true, "set_miss": 0.55},
	"Marcos": {"speed": 0.53, "reach": 1.08, "skin": "#ae785a", "hair_style": 1, "beard": 1, "hold_position": true},
	"Samuel": {"speed": 1.02, "reach": 1.04, "skin": "#9e684d", "hair_style": 0, "jump_serve_miss": 0.45},
	"Pedro": {"speed": 1.0, "reach": 1.04, "skin": "#ae7758", "hair_style": 4, "attack_speed": 1.55, "attack_net_miss": 0.70},
}

static func bot_look(name: String, shirt: Color) -> Dictionary:
	var traits: Dictionary = BOTS[name]
	var look := {"shirt": shirt}
	for key in ["height", "weight", "hair_style", "beard"]:
		if traits.has(key):
			look[key] = traits[key]
	look.skin = Color(traits.skin)
	return look

## Shown for a bot that may be any of them (the setup screen's first option).
const RANDOM := "Aleatório"
## Trait descriptions, in the order they are listed (catalog keys -> text).
const TRAIT_WORDS := [["chase", "corre atrás de toda bola"], ["endurance", "não cansa"],
	["receiver", "boa recepção"], ["safe_serve", "saque seguro"], ["hold_position", "segura a posição"],
	["talk", "conversa em quadra"], ["attack_speed", "ataque forte"], ["jump_serve_miss", "saque viagem arriscado"],
	["set_miss", "levantamento irregular"], ["attack_net_miss", "ataque arriscado"]]

## A short description of bot [param name]: speed and reach, then traits.
static func describe(name: String) -> String:
	var traits: Dictionary = BOTS.get(name, {})
	var words: Array[String] = []
	var speed := float(traits.get("speed", 1.0))
	if speed >= 1.1:
		words.append("muito rápido")
	elif speed <= 0.6:
		words.append("lento")
	elif speed <= 0.85:
		words.append("pouco veloz")
	if float(traits.get("reach", 1.0)) >= 1.04:
		words.append("bom alcance")
	for entry in TRAIT_WORDS:
		if traits.has(entry[0]):
			words.append(entry[1])
	return ", ".join(words) if not words.is_empty() else "equilibrado"

## Bot names per team for a match of [param team_size] a side, the human
## taking the home team's first place: [param allies] and [param rivals] are
## the names picked for the home team's other places and the visitors'
## (RANDOM, unknown names or ones already used are drawn at random from the
## bots left). [param shuffled] is every bot's name in a random order.
## Returns [home bot names, visitor bot names].
static func lineup(team_size: int, allies: Array, rivals: Array, shuffled: Array) -> Array:
	var used: Array = []
	var teams := [[], []]
	var wanted := [allies, rivals]
	var places := [team_size - 1, team_size]
	for team in 2:
		for slot in places[team]:
			var pick: String = String(wanted[team][slot]) if slot < wanted[team].size() else RANDOM
			if pick == RANDOM or not BOTS.has(pick) or used.has(pick):
				pick = ""
			teams[team].append(pick)
			if pick != "":
				used.append(pick)
	var spare := shuffled.filter(func(name): return not used.has(name))
	for team in 2:
		for slot in teams[team].size():
			if teams[team][slot] == "":
				# More places than bots (never with 8 bots and 3 a side): repeat.
				teams[team][slot] = spare.pop_front() if not spare.is_empty() else String(shuffled[slot % shuffled.size()])
	return teams
