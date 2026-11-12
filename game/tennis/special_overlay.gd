extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
var banner := VISUAL.surface(Color(VISUAL.PANEL, 0.96), 12, 0, VISUAL.LAVENDER)
## Shared introduction and attacker-only aiming reticle.
var phase := ""
var target := Vector2.ZERO
var confirm_key := ""
var valid := true
var time_left := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func update_view(value: String, at: Vector2, key: String, inside: bool, remaining: float) -> void:
	if value == phase and at == target and key == confirm_key and inside == valid and remaining == time_left:
		return
	phase = value
	target = at
	confirm_key = key
	valid = inside
	time_left = remaining
	queue_redraw()

func _draw() -> void:
	if phase.is_empty():
		return
	var font := VISUAL.DISPLAY
	var gold := VISUAL.YELLOW
	if phase == "intro":
		var bar := Color(VISUAL.NIGHT, 0.94)
		draw_rect(Rect2(0, 0, size.x, 34), bar)
		draw_rect(Rect2(0, size.y - 34, size.x, 34), bar)
		draw_string(font, Vector2(0, size.y - 10), "GOLPE ESPECIAL", HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, gold)
		return

	var p := target.clamp(Vector2(30, 72), size - Vector2(30, 72))
	gold = VISUAL.MINT if valid else VISUAL.CORAL
	draw_arc(p, 19, 0, TAU, 40, Color(VISUAL.NIGHT, 0.90), 5, true)
	draw_arc(p, 19, 0, TAU, 40, gold, 2, true)
	for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(p + axis * 12, p + axis * 27, gold, 2, true)
	draw_circle(p, 2, VISUAL.CREAM)
	var prompt := "%s   ·   %s PARA REBATER" % ["DENTRO" if valid else "FORA", confirm_key]
	var band := Rect2(size.x * 0.5 - 185, size.y - 100, 370, 30)
	draw_style_box(banner, band)
	draw_string(VISUAL.NUMBERS, band.position + Vector2(0, 21), prompt, HORIZONTAL_ALIGNMENT_CENTER, band.size.x, 15, VISUAL.CREAM)
	draw_rect(Rect2(band.position + Vector2(9, band.size.y - 4), Vector2((band.size.x - 18) * clampf(time_left, 0.0, 1.0), 2)), gold)
