extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const WIDTH := 166.0
const HEIGHT := 62.0
var energy := [0.0, 0.0]
var rackets := [2, 2]
var durability := [3, 3]
var names := ["VOCÊ", "CPU"]
var simple := false
var own_team := 0
var special_key := ""
var zone_key := ""
var card_style := VISUAL.surface(Color(VISUAL.PANEL, 0.96), 12, 0)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func update_values(values: Array, remaining: Array, health: Array, second_name: String, basic: bool, team: int, key: String, zone: String) -> void:
	energy = values
	rackets = remaining
	durability = health
	names[1] = second_name
	simple = basic
	own_team = team
	special_key = key
	zone_key = zone
	queue_redraw()

func _draw() -> void:
	for i in range(2):
		var origin := Vector2(14.0 if i == 0 else size.x - WIDTH - 14.0, size.y - HEIGHT - 14)
		var tint := VISUAL.CORAL if (own_team + i) % 2 == 0 else VISUAL.MINT
		var full: bool = energy[i] >= 100.0
		var meter := VISUAL.YELLOW if full else tint
		draw_style_box(card_style, Rect2(origin, Vector2(WIDTH, HEIGHT)))
		draw_string(VISUAL.DISPLAY, origin + Vector2(12, 20), names[i], HORIZONTAL_ALIGNMENT_LEFT, 99, 17, tint)
		draw_string(VISUAL.NUMBERS, origin + Vector2(113, 20), "×%d" % rackets[i], HORIZONTAL_ALIGNMENT_RIGHT, 42, 13, VISUAL.CREAM)
		if not simple:
			draw_string(VISUAL.BODY, origin + Vector2(12, 37), "Energia" if not full else "Especial pronto", HORIZONTAL_ALIGNMENT_LEFT, 108, 12, VISUAL.MUTED if not full else meter)
			draw_string(VISUAL.NUMBERS, origin + Vector2(111, 37), "%d%%" % floori(energy[i]), HORIZONTAL_ALIGNMENT_RIGHT, 44, 12, meter)
			draw_rect(Rect2(origin + Vector2(12, 44), Vector2(142, 5)), VISUAL.NIGHT)
			draw_rect(Rect2(origin + Vector2(12, 44), Vector2(142 * clampf(energy[i] / 100.0, 0.0, 1.0), 5)), meter)
		var pip_y := 53.0 if not simple else 44.0
		if simple:
			draw_string(VISUAL.BODY, origin + Vector2(12, 39), "Estado da raquete", HORIZONTAL_ALIGNMENT_LEFT, 142, 12, VISUAL.MUTED)
		for pip in range(3):
			draw_rect(Rect2(origin + Vector2(12 + pip * 15, pip_y), Vector2(11, 3)), tint if pip < durability[i] else VISUAL.LINE)
	var prompts: PackedStringArray = []
	if not special_key.is_empty():
		prompts.append("%s  ·  ESPECIAL" % special_key)
	if not zone_key.is_empty():
		prompts.append("%s  ·  GOLPE DE ZONA" % zone_key)
	for i in range(prompts.size()):
		var prompt := prompts[i]
		var y := size.y - HEIGHT - 19 - 29 * (prompts.size() - i)
		var width := maxf(WIDTH, VISUAL.NUMBERS.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22)
		draw_style_box(card_style, Rect2(14, y, width, 25))
		draw_string(VISUAL.NUMBERS, Vector2(25, y + 17), prompt, HORIZONTAL_ALIGNMENT_LEFT, width - 22, 12, VISUAL.YELLOW)
