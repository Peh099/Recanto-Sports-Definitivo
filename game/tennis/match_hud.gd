extends Control
## Energy and racket status, ordered from each player's view.
var energy := [0.0, 0.0]
var rackets := [2, 2]
var durability := [3, 3]
var names := ["VOCÊ", "CPU"]
var simple := false
var own_team := 0
var special_key := ""
var zone_key := ""
var card_style := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_style.bg_color = Color(UiStyle.INK, 0.92)
	card_style.set_corner_radius_all(10)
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
	var font := UiStyle.font(UiStyle.FONT_XBOLD)
	for i in range(2):
		var x := 14.0 if i == 0 else size.x - 132.0
		var origin := Vector2(x, size.y - 61)
		var tint := TeamCard.HOME_C if (own_team + i) % 2 == 0 else TeamCard.AWAY_C
		var full: bool = energy[i] >= 100.0
		draw_style_box(card_style, Rect2(origin, Vector2(118, 47)))
		var center := origin + Vector2(20, 23)
		draw_circle(center, 11, tint.darkened(0.38))
		if not simple:
			var meter := Color("#55ceff") if full else tint
			draw_arc(center, 13, -PI * 0.5, TAU - PI * 0.5, 32, Color("#4c5769"), 3, true)
			if energy[i] > 0.0:
				draw_arc(center, 13, -PI * 0.5, TAU * energy[i] / 100.0 - PI * 0.5, 32, meter, 3, true)
			draw_string(font, origin + Vector2(38, 31), "ESPECIAL" if full else "%d%%" % floori(energy[i]), HORIZONTAL_ALIGNMENT_LEFT, 55, 10, meter)
		draw_string(font, origin + Vector2(38, 16), names[i], HORIZONTAL_ALIGNMENT_LEFT, 72, 11, Color.WHITE)
		draw_string(font, origin + Vector2(93, 31), "×%d" % rackets[i], HORIZONTAL_ALIGNMENT_LEFT, 22, 10, Color.WHITE)
		for pip in range(3):
			draw_rect(Rect2(origin + Vector2(38 + pip * 12, 37), Vector2(9, 3)), tint if pip < durability[i] else Color("#654451"))
	var prompts: PackedStringArray = []
	if not special_key.is_empty(): prompts.append("%s  ·  ESPECIAL" % special_key)
	if not zone_key.is_empty(): prompts.append("%s  ·  ZONE SHOT" % zone_key)
	for i in range(prompts.size()):
		var prompt := prompts[i]
		var y := size.y - 61 - 26 * (prompts.size() - i)
		var width := maxf(118, font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16)
		draw_style_box(card_style, Rect2(14, y, width, 23))
		draw_string(font, Vector2(22, y + 16), prompt, HORIZONTAL_ALIGNMENT_LEFT, width - 12, 11, Color("#ffe079"))
