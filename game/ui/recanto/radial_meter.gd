extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const ARC_START := PI * 0.72
const ARC_SWEEP := PI * 1.56

var _progress := 0.0
var _caption := ""
var _readout := ""
var _tint := VISUAL.MINT

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(110, 112)
	resized.connect(queue_redraw)

func display(progress: float, caption: String, readout: String, tint: Color) -> void:
	if _progress == progress and _caption == caption and _readout == readout and _tint == tint:
		return
	_progress = clampf(progress, 0.0, 1.0)
	_caption = caption
	_readout = readout
	_tint = tint
	queue_redraw()

func _draw() -> void:
	var center := Vector2(size.x * 0.5, 45.0)
	var radius := 34.0
	draw_circle(center + Vector2(0, 3), 43.0, Color(VISUAL.NIGHT, 0.48), true, -1.0, true)
	draw_circle(center, 43.0, Color(VISUAL.PANEL, 0.98), true, -1.0, true)
	draw_arc(center, 43.0, 0.0, TAU, 80, VISUAL.LINE, 1.25, true)
	draw_arc(center, radius, ARC_START, ARC_START + ARC_SWEEP, 64, VISUAL.LINE, 6.0, true)
	if _progress > 0.0:
		var end := ARC_START + ARC_SWEEP * _progress
		draw_arc(center, radius, ARC_START, end, maxi(3, ceili(64 * _progress)), _tint, 6.0, true)
		for angle in [ARC_START, end]:
			draw_circle(center + Vector2.from_angle(angle) * radius, 3.0, _tint, true, -1.0, true)
	var font_size := 17 if _readout.length() > 4 else 21
	draw_string(VISUAL.NUMBERS, Vector2(0, 51), _readout, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, VISUAL.CREAM)
	var title_box := VISUAL.surface(Color(VISUAL.NIGHT, 0.96), 8, 0)
	var label_width := clampf(VISUAL.DISPLAY.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 17.0, 72.0, size.x)
	draw_style_box(title_box, Rect2((size.x - label_width) * 0.5, 90, label_width, 22))
	draw_string(VISUAL.DISPLAY, Vector2(0, 106), _caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, _tint)
