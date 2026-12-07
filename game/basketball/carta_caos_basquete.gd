extends Control
## The active card of a Basquete Caos match (design/gdd/basquete-caos.md) as a
## playing card: a frame in the card's colour, its emblem drawn in the middle
## (no image files), the name on top and the rule underneath. caos_basquete_jogo.gd
## flips it in when the match starts and on each card change, then shrinks it
## to the top-left corner of the HUD.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const RULES := preload("res://game/basketball/caos_basquete.gd")

## Size of the card (px) at full scale (matches Golfe Caos).
const CARD_SIZE := Vector2(300, 420)
## Each card's colour (frame, emblem, name) — strictly the Recanto palette.
const TINTS := {
	"lua": VISUAL.LAVENDER,
	"aro_gigante": VISUAL.MINT,
	"bola_quente": VISUAL.CORAL,
	"pula_pula": VISUAL.GOLF,
	"zona_dourada": VISUAL.YELLOW,
	"cesta_movel": VISUAL.CREAM,
	"bola_pesada": VISUAL.MUTED,
}
const BACK := VISUAL.NIGHT
const INNER := VISUAL.PANEL
const RADIUS := 24

## The card shown ("" draws nothing).
var card := "":
	set(value):
		if card == value:
			return
		card = value
		queue_redraw()

## Optional live note (e.g. Bola Quente countdown) replacing the rule text.
var note := "":
	set(value):
		if note == value:
			return
		note = value
		queue_redraw()

## Highlights the card frame when a countdown is burning.
var urgent := false:
	set(value):
		if urgent == value:
			return
		urgent = value
		queue_redraw()

func _init() -> void:
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if card.is_empty():
		return
	var tint: Color = VISUAL.CORAL if urgent else TINTS.get(card, VISUAL.YELLOW)
	var title := String(RULES.CARD_NAMES.get(card, card.to_upper()))
	var rule := String(RULES.CARD_HINTS.get(card, ""))
	var box := Rect2(Vector2.ZERO, CARD_SIZE)
	# Shadow, frame, inner panel, a thin inner line.
	draw_style_box(_rounded(Color(0, 0, 0, 0.38), RADIUS), Rect2(box.position + Vector2(6, 8), box.size))
	draw_style_box(_rounded(tint, RADIUS), box)
	draw_style_box(_rounded(BACK, RADIUS - 8), box.grow(-8))
	draw_style_box(_rounded(INNER, RADIUS - 12, Color(tint, 0.85 if urgent else 0.55), 4 if urgent else 3), box.grow(-16))
	# Corner pips: small basketball-card marks, top-left and bottom-right.
	for corner in [Vector2(40, 44), CARD_SIZE - Vector2(40, 44)]:
		draw_circle(corner, 9.0, tint)
		draw_circle(corner, 4.0, BACK)
	# Title, auto-fitted so longer Portuguese names stay inside the inner frame.
	var title_font: Font = VISUAL.DISPLAY
	var title_px := _fit_px(title_font, title, 38, 24, CARD_SIZE.x - 60)
	_centered(title_font, title, title_px, Vector2(CARD_SIZE.x * 0.5, 92), tint)
	# The emblem, in a circular disc.
	var centre := Vector2(CARD_SIZE.x * 0.5, 210)
	draw_circle(centre, 80.0, Color(tint, 0.14))
	draw_arc(centre, 80.0, 0, TAU, 48, Color(tint, 0.6), 2.0, true)
	_emblem(centre, tint)
	# Rule text (or live countdown when urgent).
	if not note.is_empty():
		var note_px := _fit_px(title_font, note, 24, 17, CARD_SIZE.x - 56)
		_centered(title_font, note, note_px, Vector2(CARD_SIZE.x * 0.5, 348), VISUAL.YELLOW if urgent else VISUAL.CREAM)
	else:
		var body: Font = VISUAL.BODY
		var lines := _wrap(body, rule, 19, CARD_SIZE.x - 60)
		var base_y := 346.0 if lines.size() == 1 else (334.0 if lines.size() == 2 else 322.0)
		for i in lines.size():
			_centered(body, lines[i], 19, Vector2(CARD_SIZE.x * 0.5, base_y + i * 22.0), VISUAL.CREAM)
	# Bottom tag.
	_centered(title_font, "CARTA DO CAOS", 15, Vector2(CARD_SIZE.x * 0.5, CARD_SIZE.y - 26), Color(tint, 0.82))

# --------------------------------------------------------------- emblems ---
func _emblem(c: Vector2, tint: Color) -> void:
	match card:
		"lua": _moon(c, tint)
		"aro_gigante": _giant_rim(c, tint)
		"bola_quente": _hot_ball(c, tint)
		"pula_pula": _bounce(c, tint)
		"zona_dourada": _golden_zone(c, tint)
		"cesta_movel": _moving_rim(c, tint)
		"bola_pesada": _heavy_ball(c, tint)

## Crescent moon among stars with a basketball floating upward.
func _moon(c: Vector2, tint: Color) -> void:
	draw_circle(c + Vector2(-10, 2), 44.0, tint)
	draw_circle(c + Vector2(12, -10), 40.0, INNER.lerp(tint, 0.14))
	for star in [Vector2(38, -44), Vector2(52, 22), Vector2(-54, -46), Vector2(24, 52)]:
		_star(c + star, 7.0, VISUAL.CREAM)
	_basketball(c + Vector2(30, -8), 16.0, VISUAL.CORAL, BACK)

## Oversized rim and net with outward growth arrows and a small ball dropping in.
func _giant_rim(c: Vector2, tint: Color) -> void:
	# Backboard hint behind the rim.
	draw_rect(Rect2(c + Vector2(-38, -50), Vector2(76, 36)), Color(VISUAL.CREAM, 0.16), true)
	draw_rect(Rect2(c + Vector2(-38, -50), Vector2(76, 36)), Color(VISUAL.CREAM, 0.72), false, 3.0)
	draw_rect(Rect2(c + Vector2(-16, -34), Vector2(32, 20)), Color(tint, 0.85), false, 2.5)
	# Wide net trapezoid.
	var top_l := c + Vector2(-52, -2)
	var top_r := c + Vector2(52, -2)
	var bot_l := c + Vector2(-34, 48)
	var bot_r := c + Vector2(34, 48)
	for i in 5:
		var t := i / 4.0
		var p0 := top_l.lerp(top_r, t)
		var p1 := bot_l.lerp(bot_r, clampf(t + 0.18, 0.0, 1.0))
		var p2 := bot_l.lerp(bot_r, clampf(t - 0.18, 0.0, 1.0))
		draw_line(p0, p1, Color(VISUAL.CREAM, 0.75), 2.5, true)
		draw_line(p0, p2, Color(VISUAL.CREAM, 0.75), 2.5, true)
	draw_line(bot_l, bot_r, Color(VISUAL.CREAM, 0.65), 2.5, true)
	# Huge rim ellipse.
	_ellipse(c + Vector2(0, -2), Vector2(54, 13), tint, 6.0)
	# Outward expand chevrons.
	_chevron(c + Vector2(-68, -2), Vector2.LEFT, 10.0, VISUAL.YELLOW)
	_chevron(c + Vector2(68, -2), Vector2.RIGHT, 10.0, VISUAL.YELLOW)
	# Small ball falling through.
	_basketball(c + Vector2(0, -24), 13.0, VISUAL.CORAL, BACK)

## Flaming basketball radiating heat.
func _hot_ball(c: Vector2, tint: Color) -> void:
	# Outer flame silhouette behind the ball.
	var outer := PackedVector2Array([
		c + Vector2(-42, 16), c + Vector2(-48, -14), c + Vector2(-24, -44),
		c + Vector2(-12, -28), c + Vector2(4, -64), c + Vector2(22, -32),
		c + Vector2(38, -46), c + Vector2(48, -6), c + Vector2(40, 22),
		c + Vector2(0, 44),
	])
	draw_colored_polygon(outer, tint)
	var inner := PackedVector2Array([
		c + Vector2(-28, 18), c + Vector2(-26, -12), c + Vector2(-8, -32),
		c + Vector2(4, -46), c + Vector2(18, -22), c + Vector2(30, -10),
		c + Vector2(24, 22), c + Vector2(0, 36),
	])
	draw_colored_polygon(inner, VISUAL.YELLOW)
	_basketball(c + Vector2(0, 14), 32.0, VISUAL.CORAL.darkened(0.08), BACK)

## Basketball bouncing twice as high along dashed parabolic arcs.
func _bounce(c: Vector2, tint: Color) -> void:
	var ground := c.y + 48.0
	draw_line(Vector2(c.x - 66, ground), Vector2(c.x + 66, ground), Color(VISUAL.CREAM, 0.72), 4.0, true)
	var starts := [-62.0, -18.0, 18.0]
	var spans := [44.0, 36.0, 28.0]
	var heights := [94.0, 74.0, 50.0]
	for k in 3:
		var points := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			points.append(Vector2(c.x + starts[k] + spans[k] * t, ground - 4.0 * heights[k] * t * (1.0 - t)))
		_dashed(points, tint)
	_basketball(Vector2(c.x + 48, ground - 20), 16.0, VISUAL.CORAL, BACK)

## Golden court circle worth 5 points.
func _golden_zone(c: Vector2, tint: Color) -> void:
	# Perspective glowing rings on the court.
	_ellipse(c + Vector2(0, 22), Vector2(62, 24), Color(tint, 0.45), 3.0)
	_ellipse(c + Vector2(0, 22), Vector2(44, 16), tint, 4.5)
	# Big "5" badge floating above the ring.
	var display: Font = VISUAL.DISPLAY
	_centered(display, "+5", 58, c + Vector2(0, 12), tint)
	for star in [Vector2(-44, -36), Vector2(46, -30), Vector2(0, -54)]:
		_star(c + star, 9.0, VISUAL.CREAM)

## Rim sliding left and right with motion arrows.
func _moving_rim(c: Vector2, tint: Color) -> void:
	# Motion track arrows left and right.
	draw_line(c + Vector2(-64, 0), c + Vector2(-36, 0), VISUAL.YELLOW, 4.5, true)
	_chevron(c + Vector2(-64, 0), Vector2.LEFT, 10.0, VISUAL.YELLOW)
	draw_line(c + Vector2(36, 0), c + Vector2(64, 0), VISUAL.YELLOW, 4.5, true)
	_chevron(c + Vector2(64, 0), Vector2.RIGHT, 10.0, VISUAL.YELLOW)
	# Speed streaks above/below.
	draw_line(c + Vector2(-54, -22), c + Vector2(-26, -22), Color(tint, 0.55), 3.0, true)
	draw_line(c + Vector2(26, 24), c + Vector2(54, 24), Color(tint, 0.55), 3.0, true)
	# Rim and net in the center.
	var top_l := c + Vector2(-28, -4)
	var top_r := c + Vector2(28, -4)
	var bot_l := c + Vector2(-18, 38)
	var bot_r := c + Vector2(18, 38)
	for i in 4:
		var t := i / 3.0
		draw_line(top_l.lerp(top_r, t), bot_l.lerp(bot_r, t), Color(VISUAL.CREAM, 0.8), 2.5, true)
	draw_line(bot_l, bot_r, Color(VISUAL.CREAM, 0.7), 2.5, true)
	_ellipse(c + Vector2(0, -4), Vector2(30, 9), VISUAL.CORAL, 5.5)

## Heavy iron basketball pressing downward with impact cracks.
func _heavy_ball(c: Vector2, tint: Color) -> void:
	# Downward weight arrows at top.
	for x in [-30.0, 0.0, 30.0]:
		draw_line(c + Vector2(x, -56), c + Vector2(x, -34), tint, 4.0, true)
		_chevron(c + Vector2(x, -34), Vector2.DOWN, 8.0, tint)
	# Heavy dark basketball with steel sheen.
	var ball_c := c + Vector2(0, 6)
	_basketball(ball_c, 34.0, VISUAL.LINE.darkened(0.28), BACK)
	draw_arc(ball_c, 34.0, 0, TAU, 36, tint, 3.5, true)
	draw_circle(ball_c + Vector2(-12, -12), 7.5, Color(VISUAL.CREAM, 0.35))
	# Floor impact crack lines underneath.
	var y := c.y + 48.0
	draw_line(Vector2(c.x - 56, y), Vector2(c.x + 56, y), Color(tint, 0.75), 3.5, true)
	draw_line(Vector2(c.x - 24, y), Vector2(c.x - 34, y + 11), Color(tint, 0.65), 2.5, true)
	draw_line(Vector2(c.x + 20, y), Vector2(c.x + 30, y + 11), Color(tint, 0.65), 2.5, true)

# ---------------------------------------------------------------- helpers ---
func _basketball(at: Vector2, r: float, fill: Color, seam: Color) -> void:
	draw_circle(at, r, fill)
	draw_arc(at, r, 0, TAU, 32, seam, maxf(1.8, r * 0.09), true)
	var w := maxf(1.6, r * 0.08)
	draw_line(at + Vector2(-r, 0), at + Vector2(r, 0), seam, w, true)
	draw_line(at + Vector2(0, -r), at + Vector2(0, r), seam, w, true)
	draw_arc(at + Vector2(-r * 0.85, 0), r * 0.85, -0.78, 0.78, 16, seam, w, true)
	draw_arc(at + Vector2(r * 0.85, 0), r * 0.85, PI - 0.78, PI + 0.78, 16, seam, w, true)

func _ellipse(at: Vector2, radii: Vector2, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 37:
		var a := i * TAU / 36.0
		pts.append(at + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_polyline(pts, color, width, true)

func _chevron(tip: Vector2, dir: Vector2, length: float, color: Color) -> void:
	var back := -dir.normalized() * length
	draw_line(tip, tip + back.rotated(0.65), color, 4.0, true)
	draw_line(tip, tip + back.rotated(-0.65), color, 4.0, true)

func _star(at: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var radius := r if i % 2 == 0 else r * 0.42
		points.append(at + Vector2.UP.rotated(i * TAU / 10.0) * radius)
	draw_colored_polygon(points, color)

func _dashed(points: PackedVector2Array, color: Color) -> void:
	for i in range(0, points.size() - 1, 2):
		draw_line(points[i], points[i + 1], color, 4.0, true)

func _fit_px(font: Font, text: String, max_px: int, min_px: int, max_width: float) -> int:
	var px := max_px
	while px > min_px and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > max_width:
		px -= 2
	return px

func _centered(font: Font, text: String, px: int, at: Vector2, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(at.x - width * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _wrap(font: Font, text: String, px: int, width: float) -> Array:
	var lines: Array = []
	var line := ""
	for word in text.split(" "):
		var next := word if line.is_empty() else line + " " + word
		if font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width and not line.is_empty():
			lines.append(line)
			line = word
		else:
			line = next
	if not line.is_empty():
		lines.append(line)
	return lines.slice(0, 3)

static func _rounded(color: Color, radius: int, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	if width > 0:
		box.border_color = border
		box.set_border_width_all(width)
	return box
