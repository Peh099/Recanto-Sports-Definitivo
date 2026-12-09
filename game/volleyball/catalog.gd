extends RefCounted

const VENUES := [
	["Terraço Neon", Color("#262c56"), Color("#fe79d4"), Color("#161a38")],
	["Jardim Murado", Color("#708452"), Color("#fff0be"), Color("#9eb89b")],
	["Terminal Neon", Color("#244356"), Color("#87f6ee"), Color("#142739")],
	["Praia do Pôr do Sol", Color("#d2a36e"), Color("#303e66"), Color("#f9a570")],
]

# Speed and reach modifiers describe the players' specialties.
const BOTS := {
	"Luis": {"speed": 0.90, "reach": 0.97, "height": 0.9, "weight": -0.65, "skin": "#f3d3be", "hair_style": 1, "safe_serve": true},
	"Hian": {"speed": 0.96, "reach": 1.0, "height": 0.15, "skin": "#f3d3be", "hair_style": 2, "beard": 1, "chase": true, "endurance": true},
	"Anderson": {"speed": 1.16, "reach": 1.02, "height": -0.82, "skin": "#b9825c", "hair_style": 5},
	"Edinho": {"speed": 0.96, "reach": 0.98, "skin": "#b98767", "hair_style": 1, "beard": 1, "receiver": true},
	"Gilvam": {"speed": 0.90, "reach": 1.07, "weight": 0.95, "skin": "#bf8d76", "hair_style": 1, "beard": 3, "talk": true, "safe_serve": true, "set_miss": 0.14},
	"Marcos": {"speed": 0.78, "reach": 1.08, "skin": "#ae785a", "hair_style": 1, "beard": 1, "hold_position": true},
	"Samuel": {"speed": 1.02, "reach": 1.04, "skin": "#9e684d", "hair_style": 0, "jump_serve_miss": 0.11},
	"Pedro": {"speed": 1.0, "reach": 1.04, "skin": "#ae7758", "hair_style": 4, "attack_speed": 1.55, "attack_net_miss": 0.18},
}

## Each friend's face and hair, from their photos (avatar_look.gd clean():
## skin, eyes, hair and beard colours; hair_style, eye_style, mouth,
## brow_style and beard indices; face sliders; worn accessories). Height and
## build stay in BOTS, as they also set how each one plays.
const LOOKS := {
	# Fair, slim and tall; short dark brown cut with a little volume on top; clean-shaven, smiling.
	"Luis": {"skin": Color("#e3b08b"), "eyes": Color("#3b2a20"), "hair": Color("#2a1e17"), "hair_style": 1,
		"brow_style": 0, "mouth": 6, "eye_style": 2, "face": -0.25, "nose_size": 0.0, "ears": 0.1},
	# Fair; dark brown side-swept quiff; short full beard and moustache; dark square glasses; smirk.
	"Hian": {"skin": Color("#e2ae8c"), "eyes": Color("#5f5a3a"), "hair": Color("#3a281d"), "hair_style": 1,
		"beard": 5, "beard_color": Color("#3a281d"), "brow_style": 1, "mouth": 4, "eye_style": 0,
		"face": -0.1, "nose_size": 0.25, "equipped": {"rosto": "glasses_square_preto"}},
	# Light olive; messy dark hair with a fringe; faint moustache; round eyes; neutral.
	"Anderson": {"skin": Color("#d49f78"), "eyes": Color("#3a2418"), "hair": Color("#1f1611"), "hair_style": 17,
		"beard": 1, "beard_color": Color("#2a1d16"), "brow_style": 1, "mouth": 1, "eye_style": 1,
		"face": 0.3, "nose_size": 0.35, "eye_size": 0.2},
	# Light tan; short dark cut, faded sides; clean-shaven; big smile.
	"Edinho": {"skin": Color("#d7a47e"), "eyes": Color("#3a2418"), "hair": Color("#1c1511"), "hair_style": 18,
		"brow_style": 0, "mouth": 7, "eye_style": 2, "face": -0.3},
	# Light tan, heavy; buzz cut; thick full black beard; calm smile.
	"Gilvam": {"skin": Color("#cf9670"), "eyes": Color("#2e1f17"), "hair": Color("#17120f"), "hair_style": 2,
		"beard": 8, "beard_color": Color("#120e0c"), "brow_style": 1, "mouth": 6, "eye_style": 3,
		"face": 0.55, "nose_size": 0.3, "ears": 0.2},
	# Light tan, slim face; short dark cut; moustache and goatee; black square glasses; toothy smile.
	"Marcos": {"skin": Color("#d09872"), "eyes": Color("#3a2418"), "hair": Color("#1d1612"), "hair_style": 1,
		"beard": 4, "beard_color": Color("#1d1612"), "brow_style": 1, "mouth": 7, "eye_style": 0,
		"face": -0.35, "nose_size": 0.2, "ears": 0.25, "equipped": {"rosto": "glasses_square_preto"}},
	# Medium brown; tight black curls high on top; thin metal glasses; silver chains; toothy smile.
	"Samuel": {"skin": Color("#a96f4b"), "eyes": Color("#2a1a12"), "hair": Color("#120e0c"), "hair_style": 13,
		"brow_style": 0, "mouth": 7, "eye_style": 0, "face": -0.15,
		"equipped": {"rosto": "glasses_metal_fino", "pescoço": "corrente_prata_gelo"}},
	# Medium tan, athletic; dark wavy hair with volume on top; thick brows; serious pout.
	"Pedro": {"skin": Color("#bd8159"), "eyes": Color("#2e1d14"), "hair": Color("#1a1310"), "hair_style": 0,
		"brow_style": 1, "mouth": 12, "eye_style": 2, "face": -0.1, "nose_size": 0.15},
}

## The look of friend [param name] in [param shirt]'s team colour: their
## face and hair (LOOKS), their body (BOTS) and the shirt, plus random shop
## items in the slots they leave empty (avatar_look.gd dress_bot()).
static func bot_look(name: String, shirt: Color) -> Dictionary:
	var traits: Dictionary = BOTS[name]
	var look: Dictionary = (LOOKS.get(name, {}) as Dictionary).duplicate(true)
	look.shirt = shirt
	for key in ["height", "weight"]:
		if traits.has(key):
			look[key] = traits[key]
	if not look.has("skin"):
		look.skin = Color(traits.skin)
	if not look.has("hair_style") and traits.has("hair_style"):
		look.hair_style = traits.hair_style
	if not look.has("brow_color") and look.has("hair"):
		look.brow_color = look.hair
	return preload("res://game/avatar/avatar_look.gd").dress_bot(look, name)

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
