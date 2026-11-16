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
