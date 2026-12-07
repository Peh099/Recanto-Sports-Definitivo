extends Control
## The basketball's first-person meters, drawn beside the rim on screen:
## the shot's power arc (fills from the bottom; the green band is the power
## that reaches the rim from where the player stands and aims, so it climbs
## the farther away) and the charged jump's bar. basketball.gd places and
## fills them every frame (game/basketball/mecanicas_1p.gd has the rules).
##
## Drawn in the HUD's identity (docs/identidade-visual, "Medidores"; the same
## parts as radial_meter.gd): a PANEL body with a NIGHT drop shadow and a fine
## LINE edge, a 6 px LINE track, the fill in the state's tint with round dots
## at its ends, the reading in JetBrains Mono Bold ice-white and the caption on a dark
## Outfit ExtraBold tag. Tints: YELLOW charging, MINT in the band (or a full
## jump), CORAL past it.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
## "arco" (shot power) or "barra" (jump charge).
var mode := "arco"
var value := 0.0
## Power window (0..1) that reaches the rim; x < 0 when there is none.
var window := Vector2(-1.0, -1.0)
## Shown under the arc when no power reaches the rim (aim higher / lower).
var hint := ""
const RADIUS := 58.0
## The arc's body (panel) and its track, as the radial meters'.
const BODY := 22.0
const TRACK := 6.0
## The arc spans from below to above the middle on the right (")").
const ARC_FROM := deg_to_rad(62.0)
const ARC_TO := deg_to_rad(-62.0)
const BAR := Vector2(22.0, 118.0)
const CAPTION_SIZE := 15

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(150, 206)
	size = custom_minimum_size

## Shows [param power] (0..1) against the [param lo]..[param hi] window.
func display_arc(power: float, lo: float, hi: float, aim_hint := "") -> void:
	mode = "arco"
	hint = aim_hint
	value = clampf(power, 0.0, 1.0)
	window = Vector2(lo, hi)
	queue_redraw()

## Shows the jump charge [param amount] (0..1).
func display_bar(amount: float) -> void:
	mode = "barra"
	value = clampf(amount, 0.0, 1.0)
	queue_redraw()

## Whether [param power] is inside the window.
func in_window(power: float) -> bool:
	return window.x >= 0.0 and power >= window.x and power <= window.y

## The tint of the fill now (the identity's state colors).
func tint() -> Color:
	if mode == "barra":
		return VISUAL.MINT if value >= 0.999 else VISUAL.YELLOW
	if in_window(value):
		return VISUAL.MINT
	return VISUAL.CORAL if window.x >= 0.0 and value > window.y else VISUAL.YELLOW

func _angle(t: float) -> float:
	return lerpf(ARC_FROM, ARC_TO, clampf(t, 0.0, 1.0))

func _draw() -> void:
	if mode == "barra":
		_draw_bar()
	else:
		_draw_arc()

## A dark tag with [param text] in [param color], centered on [param middle_x].
func _tag(text: String, middle_x: float, top: float, color: Color) -> void:
	var width := VISUAL.DISPLAY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION_SIZE).x + 17.0
	draw_style_box(VISUAL.surface(Color(VISUAL.NIGHT, 0.96), 8, 0), Rect2(middle_x - width * 0.5, top, width, 22))
	draw_string(VISUAL.DISPLAY, Vector2(middle_x - width * 0.5, top + 16), text, HORIZONTAL_ALIGNMENT_CENTER, width, CAPTION_SIZE, color)

func _draw_arc() -> void:
	var center := Vector2(14.0, 82.0)
	var color := tint()
	# Body: a rounded panel strip along the arc, its shadow and fine edge.
	draw_arc(center + Vector2(0, 3), RADIUS, ARC_FROM, ARC_TO, 48, Color(VISUAL.NIGHT, 0.48), BODY, true)
	draw_arc(center, RADIUS, ARC_FROM, ARC_TO, 48, VISUAL.LINE, BODY + 2.5, true)
	draw_arc(center, RADIUS, ARC_FROM, ARC_TO, 48, Color(VISUAL.PANEL, 0.98), BODY, true)
	for end in [ARC_FROM, ARC_TO]:
		var cap := center + Vector2.from_angle(end) * RADIUS
		draw_circle(cap, BODY * 0.5 + 1.25, VISUAL.LINE, true, -1.0, true)
		draw_circle(cap, BODY * 0.5, Color(VISUAL.PANEL, 0.98), true, -1.0, true)
	# Track, the band that reaches the rim, then the fill.
	draw_arc(center, RADIUS, ARC_FROM, ARC_TO, 48, VISUAL.LINE, TRACK, true)
	if window.x >= 0.0:
		draw_arc(center, RADIUS, _angle(window.x), _angle(maxf(window.y, window.x + 0.02)), 16, Color(VISUAL.MINT, 0.7), TRACK + 6.0, true)
	if value > 0.0:
		draw_arc(center, RADIUS, ARC_FROM, _angle(value), maxi(3, ceili(48 * value)), color, TRACK, true)
		for angle in [ARC_FROM, _angle(value)]:
			draw_circle(center + Vector2.from_angle(angle) * RADIUS, TRACK * 0.5 + 0.5, color, true, -1.0, true)
	# The reading on a dark tag (it sits over the scenery, not the panel).
	var reading := "%d%%" % roundi(value * 100.0)
	var at := center + Vector2(RADIUS + 16.0, -11.0)
	var wide := VISUAL.NUMBERS.get_string_size(reading, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14.0
	draw_style_box(VISUAL.surface(Color(VISUAL.NIGHT, 0.96), 8, 0), Rect2(at, Vector2(wide, 22)))
	draw_string(VISUAL.NUMBERS, at + Vector2(0, 16), reading, HORIZONTAL_ALIGNMENT_CENTER, wide, 16, VISUAL.CREAM)
	_tag("FORÇA", center.x + RADIUS * 0.45, center.y + RADIUS + 10.0, color)
	if hint != "":
		_tag(hint, center.x + RADIUS * 0.45, center.y + RADIUS + 36.0, VISUAL.CORAL)

func _draw_bar() -> void:
	var at := Vector2(size.x * 0.5 - BAR.x * 0.5, 22.0)
	var body := Rect2(at - Vector2(7, 7), BAR + Vector2(14, 14))
	var style := VISUAL.surface(Color(VISUAL.PANEL, 0.98), 12, 0, VISUAL.LINE)
	draw_style_box(VISUAL.surface(Color(VISUAL.NIGHT, 0.48), 12, 0), body.grow_individual(0, -3, 0, 3))
	draw_style_box(style, body)
	var track := Rect2(at.x + BAR.x * 0.5 - TRACK * 0.5, at.y, TRACK, BAR.y)
	draw_style_box(VISUAL.surface(VISUAL.LINE, 3, 0), track)
	if value > 0.0:
		var filled := maxf(BAR.y * value, TRACK)
		draw_style_box(VISUAL.surface(tint(), 3, 0), Rect2(track.position.x, track.end.y - filled, TRACK, filled))
		draw_circle(Vector2(track.get_center().x, track.end.y - filled), TRACK * 0.5 + 0.5, tint(), true, -1.0, true)
	_tag("PULO", size.x * 0.5, body.end.y + 8.0, tint())
