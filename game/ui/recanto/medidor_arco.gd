extends Control
## The basketball's first-person meters, drawn beside the rim on screen:
## the shot's power arc (fills from the bottom; the green band is the power
## that reaches the rim from where the player stands and aims, so it climbs
## the farther away) and the charged jump's bar. basketball.gd places and
## fills them every frame (game/basketball/mecanicas_1p.gd has the rules).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
## "arco" (shot power) or "barra" (jump charge).
var mode := "arco"
var value := 0.0
## Power window (0..1) that reaches the rim; x < 0 when there is none.
var window := Vector2(-1.0, -1.0)
## Shown under the arc when no power reaches the rim (aim higher / lower).
var hint := ""
const RADIUS := 64.0
const WIDTH := 11.0
## The arc spans from below to above the middle on the right (")").
const ARC_FROM := deg_to_rad(62.0)
const ARC_TO := deg_to_rad(-62.0)
const BAR := Vector2(12.0, 120.0)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120, 170)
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

func _angle(t: float) -> float:
	return lerpf(ARC_FROM, ARC_TO, clampf(t, 0.0, 1.0))

func _draw() -> void:
	if mode == "barra":
		_draw_bar()
	else:
		_draw_arc()

func _draw_arc() -> void:
	var center := Vector2(10.0, size.y * 0.5)
	var outline := Color(VISUAL.NIGHT, 0.85)
	draw_arc(center, RADIUS, ARC_FROM, ARC_TO, 40, outline, WIDTH + 6.0, true)
	draw_arc(center, RADIUS, ARC_FROM, ARC_TO, 40, Color(1, 1, 1, 0.22), WIDTH, true)
	if window.x >= 0.0:
		draw_arc(center, RADIUS, _angle(window.x), _angle(maxf(window.y, window.x + 0.02)), 12, Color(VISUAL.MINT, 0.45), WIDTH, true)
	if value > 0.0:
		var tint := VISUAL.MINT if in_window(value) else (VISUAL.CORAL if window.x >= 0.0 and value > window.y else VISUAL.YELLOW)
		draw_arc(center, RADIUS, ARC_FROM, _angle(value), 32, tint, WIDTH - 4.0, true)
		var tip := center + Vector2.from_angle(_angle(value)) * RADIUS
		draw_circle(tip, WIDTH * 0.62, outline)
		draw_circle(tip, WIDTH * 0.45, tint)
	if window.x >= 0.0:
		# The band again on its own outer rail, never covered by the fill.
		var rail := RADIUS + WIDTH * 0.5 + 6.0
		draw_arc(center, rail, _angle(window.x), _angle(maxf(window.y, window.x + 0.02)), 12, outline, 9.0, true)
		draw_arc(center, rail, _angle(window.x), _angle(maxf(window.y, window.x + 0.02)), 12, VISUAL.MINT, 5.0, true)
	draw_string(VISUAL.DISPLAY, center + Vector2(RADIUS * 0.35, RADIUS + 34.0), "FORÇA",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, VISUAL.CREAM)
	if hint != "":
		draw_string(VISUAL.DISPLAY, center + Vector2(RADIUS * 0.35 - 30.0, RADIUS + 56.0), hint,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, VISUAL.CORAL)

func _draw_bar() -> void:
	var at := Vector2(size.x * 0.5 - BAR.x * 0.5, size.y * 0.5 - BAR.y * 0.5)
	draw_rect(Rect2(at - Vector2(3, 3), BAR + Vector2(6, 6)), Color(VISUAL.NIGHT, 0.85))
	draw_rect(Rect2(at, BAR), Color(1, 1, 1, 0.22))
	var filled := BAR.y * value
	draw_rect(Rect2(at + Vector2(0, BAR.y - filled), Vector2(BAR.x, filled)), VISUAL.MINT if value >= 0.999 else VISUAL.YELLOW)
	draw_string(VISUAL.DISPLAY, at + Vector2(-14.0, BAR.y + 26.0), "PULO",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, VISUAL.CREAM)
