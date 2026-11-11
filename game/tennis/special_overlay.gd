extends Control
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
	var font := UiStyle.font(UiStyle.FONT_BLACK)
	var gold := Color("#ffdc69")
	if phase == "intro":
		var bar := Color(0.04, 0.08, 0.15, 0.91)
		draw_rect(Rect2(0, 0, size.x, 34), bar)
		draw_rect(Rect2(0, size.y - 34, size.x, 34), bar)
		draw_string(font, Vector2(0, size.y - 10), "GOLPE ESPECIAL", HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, gold)
		return

	var p := target.clamp(Vector2(30, 72), size - Vector2(30, 72))
	gold = Color("#55ceff") if valid else Color("#ff765c")
	draw_arc(p, 19, 0, TAU, 40, Color(0.04, 0.09, 0.14, 0.85), 5, true)
	draw_arc(p, 19, 0, TAU, 40, gold, 2, true)
	for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(p + axis * 12, p + axis * 27, gold, 2, true)
	draw_circle(p, 2, Color.WHITE)
	var prompt := "%s   ·   %s PARA REBATER" % ["DENTRO" if valid else "FORA", confirm_key]
	var band := Rect2(size.x * 0.5 - 185, size.y - 100, 370, 30)
	draw_rect(band, Color(0.04, 0.08, 0.15, 0.86))
	draw_string(font, band.position + Vector2(0, 21), prompt, HORIZONTAL_ALIGNMENT_CENTER, band.size.x, 15, Color.WHITE)
	draw_rect(Rect2(band.position, Vector2(band.size.x * clampf(time_left, 0.0, 1.0), 3)), gold)
