extends RefCounted

# Visual presets only. Height, build and gameplay traits stay on the bot setup.
const LOOKS := {
	"Anderson": ["fall", "#211a18", "#b9825c", 3, "", "", 0, 0.58],
	"Edinho": ["topfade", "#221b19", "#b98767", 1, "stache", "", 1, 0.48],
	"Gilvam": ["buzz", "#201b19", "#bf8d76", 2, "fullbeard", "", 0, 0.63],
	"Hian": ["van", "#30221d", "#f3d3be", 1, "goatee_stache", "square_glasses", 0, 0.52],
	"Luis": ["topfade", "#201b1a", "#f3d3be", 1, "", "", 1, 0.47],
	"Marcos": ["buzz", "#322521", "#ae785a", 1, "goatee_stache", "square_glasses", 1, 0.61],
	"Samuel": ["afro", "#241e1c", "#9e684d", 3, "", "square_glasses", 1, 0.54],
	"Pedro": ["swirlyhair", "#211a18", "#ae7758", 2, "", "", 0, 0.65],
}

const CLOTHES := {
	"Anderson": [Color("#4c5969"), Color("#213044")],
	"Edinho": [Color("#aab7c2"), Color("#183c34")],
	"Gilvam": [Color("#842e3e"), Color("#30283f")],
	"Hian": [Color("#178d80"), Color("#263a4a")],
	"Luis": [Color("#126278"), Color("#1f5e95")],
	"Marcos": [Color("#087eae"), Color("#263456")],
	"Samuel": [Color("#343746"), Color("#596480")],
	"Pedro": [Color("#24262c"), Color("#444e58")],
}

static func match_kit(bot_name: String, team_kit: Array) -> Array:
	if not CLOTHES.has(bot_name):
		return team_kit
	var clothes: Array = CLOTHES[bot_name]
	return [clothes[0], clothes[1], team_kit[2] if team_kit.size() >= 3 else Color.WHITE]

static func apply(look: CharacterConfig, bot_name: String) -> void:
	if not LOOKS.has(bot_name):
		return
	var preset: Array = LOOKS[bot_name]
	var clothes: Array = CLOTHES[bot_name]
	look.gym_shirt = 0
	look.gym_tee = clothes[0]
	look.gym_shorts = clothes[1]
	look.shorts_len = 2 if bot_name in ["Gilvam", "Pedro"] else 0
	look.wear_socks = true
	look.skin_custom = true
	look.skin_col = Color(preset[2])
	look.hair = CharacterConfig.hair_index_of(preset[0])
	look.hair_flip = false
	look.hair_cols.clear()
	look.hair_grads.clear()
	look.hair_col = Color(preset[1])
	look.brow_color = look.hair_col
	look.eye_color = Color("#35231b")
	look.head_shape = preset[3]
	look.facial_hair = CharacterConfig.facial_hair_index_of(preset[4])
	look.facial_hair_cols.clear()
	look.reset_facial_transform()
	look.mouth_shape = preset[6]
	look.brow_width = preset[7]
	look.accessories.clear()
	if preset[5] != "":
		look.set_acc_id("face", preset[5])
		if bot_name == "Samuel":
			look.set_acc_color("face", 0, Color("#4a4e59"))
		elif bot_name == "Hian":
			look.set_acc_color("face", 0, Color("#24273b"))
