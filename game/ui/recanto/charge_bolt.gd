extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const METER_SIZE := Vector2(82, 88)
const BOLT_TOP := 5.0
const BOLT_BOTTOM := 64.0

var _progress := 0.0
var _readout := ""
var _accent := VISUAL.YELLOW
var _bolt := PackedVector2Array([
	Vector2(35, BOLT_TOP), Vector2(72, BOLT_TOP), Vector2(52, 17),
	Vector2(43, 25), Vector2(53, 25), Vector2(33, 43),
	Vector2(24, 55), Vector2(19, BOLT_BOTTOM), Vector2(17, 49),
	Vector2(21, 39), Vector2(28, 29), Vector2(21, 29),
	Vector2(27, 16),
])

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = METER_SIZE

func display(progress: float, readout: String, accent: Color) -> void:
	if _progress == progress and _readout == readout and _accent == accent:
		return
	_progress = clampf(progress, 0.0, 1.0)
	_readout = readout
	_accent = accent
	queue_redraw()

func _draw() -> void:
	draw_colored_polygon(_bolt, Color(0, 0, 0, 0.60))
	if _progress > 0.0:
		var edge := lerpf(BOLT_BOTTOM, BOLT_TOP, _progress)
		var fill_area := PackedVector2Array([
			Vector2(0, edge), Vector2(size.x, edge), Vector2(size.x, BOLT_BOTTOM + 1.0), Vector2(0, BOLT_BOTTOM + 1.0),
		])
		for filled in Geometry2D.intersect_polygons(_bolt, fill_area):
			draw_colored_polygon(filled, Color(VISUAL.YELLOW, 0.80))
	var outline := _bolt.duplicate()
	outline.append(_bolt[0])
	draw_polyline(outline, Color(_accent, 0.72), 1.6, true)
	var label_box := Rect2(16, 67, 50, 19)
	draw_style_box(VISUAL.surface(Color(VISUAL.NIGHT, 0.68), 8, 0, Color.TRANSPARENT), label_box)
	draw_string(VISUAL.DISPLAY, Vector2(0, 81), _readout,
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, VISUAL.CREAM)
