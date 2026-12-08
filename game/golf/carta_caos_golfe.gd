extends Control
## The card of a Golfe Caos hole (design/gdd/golfe-caos.md) as a playing
## card: a frame in the card's colour, its emblem drawn in the middle
## (no image files), the name on top and the rule underneath. golfe.gd
## flips it in at the start of the hole, then shrinks it to the corner of
## the HUD for the rest of the hole.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const CHAOS := preload("res://game/golf/caos_golfe.gd")

## Size of the card (px) at full scale.
const CARD_SIZE := Vector2(300, 420)
## Each card's colour (frame, emblem, name).
## (Only the Recanto palette, docs/identidade-visual.)
const TINTS := {
	"lua": VISUAL.LAVENDER, "furacao": VISUAL.MUTED, "gelo": VISUAL.CREAM,
	"pulapula": VISUAL.YELLOW, "mare": VISUAL.MINT, "bomba": VISUAL.CORAL,
	"tempestade": VISUAL.YELLOW, "guerra": VISUAL.CORAL, "invasao": VISUAL.MINT,
}
## The back of the card (night) and its inner panel.
const BACK := VISUAL.NIGHT
const INNER := VISUAL.PANEL
## The guide's card corner radius (px).
const RADIUS := 24

## The card shown ("" draws nothing).
var card := "":
	set(value):
		card = value
		queue_redraw()

func _init() -> void:
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if card.is_empty():
		return
	var tint: Color = TINTS.get(card, VISUAL.CREAM)
	var labels: Array = CHAOS.LABELS.get(card, ["", ""])
	var box := Rect2(Vector2.ZERO, CARD_SIZE)
	# Shadow, frame, inner panel, a thin inner line.
	draw_style_box(_rounded(Color(0, 0, 0, 0.35), RADIUS), Rect2(box.position + Vector2(6, 8), box.size))
	draw_style_box(_rounded(tint, RADIUS), box)
	draw_style_box(_rounded(BACK, RADIUS - 8), box.grow(-8))
	draw_style_box(_rounded(INNER, RADIUS - 12, Color(tint, 0.55), 3), box.grow(-16))
	# Corner pips: the card's mark, small, top-left and bottom-right.
	for corner in [Vector2(40, 44), CARD_SIZE - Vector2(40, 44)]:
		draw_circle(corner, 9.0, tint)
		draw_circle(corner, 4.0, BACK)
	# Title.
	var title_font: Font = VISUAL.DISPLAY
	_centered(title_font, String(labels[0]), 40, Vector2(CARD_SIZE.x * 0.5, 92), tint)
	# The emblem, in a disc.
	var centre := Vector2(CARD_SIZE.x * 0.5, 212)
	draw_circle(centre, 82.0, Color(tint, 0.14))
	draw_arc(centre, 82.0, 0, TAU, 48, Color(tint, 0.6), 2.0, true)
	_emblem(centre, tint)
	# The rule, wrapped on up to three lines.
	var rule := String(labels[1])
	var body: Font = VISUAL.BODY
	var lines := _wrap(body, rule, 20, CARD_SIZE.x - 64)
	for i in lines.size():
		_centered(body, lines[i], 20, Vector2(CARD_SIZE.x * 0.5, 330 + i * 24), VISUAL.CREAM)
	# A tag at the bottom.
	_centered(title_font, "CARTA DO CAOS", 15, Vector2(CARD_SIZE.x * 0.5, CARD_SIZE.y - 30), Color(tint, 0.8))

# --------------------------------------------------------------- emblems ---
func _emblem(c: Vector2, tint: Color) -> void:
	match card:
		"lua": _moon(c, tint)
		"furacao": _hurricane(c, tint)
		"gelo": _snowflake(c, tint)
		"pulapula": _bounce(c, tint)
		"mare": _waves(c, tint)
		"bomba": _bomb(c, tint)
		"tempestade": _storm(c, tint)
		"guerra": _war(c, tint)
		"invasao": _invasion(c, tint)

## A crescent moon among stars, a ball floating up past it.
func _moon(c: Vector2, tint: Color) -> void:
	draw_circle(c + Vector2(-8, 0), 46.0, tint)
	draw_circle(c + Vector2(14, -12), 42.0, BACK.lerp(tint, 0.14))
	for star in [Vector2(40, -44), Vector2(52, 20), Vector2(-56, -50), Vector2(30, 52)]:
		_star(c + star, 7.0, VISUAL.CREAM)
	draw_circle(c + Vector2(34, -6), 9.0, VISUAL.CREAM)
	draw_arc(c + Vector2(34, -6), 9.0, 0, TAU, 20, BACK, 1.5, true)

## A spiral of wind with streaks.
func _hurricane(c: Vector2, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 90:
		var t := i / 89.0
		var a := t * TAU * 2.6
		points.append(c + Vector2(cos(a), sin(a)) * (6.0 + t * 58.0))
	draw_polyline(points, tint, 7.0, true)
	for k in 3:
		var y := -30.0 + k * 30.0
		draw_line(c + Vector2(-74, y), c + Vector2(-48, y - 6), Color(VISUAL.CREAM, 0.8), 4.0, true)

## A six-armed ice crystal.
func _snowflake(c: Vector2, tint: Color) -> void:
	for k in 6:
		var dir := Vector2.UP.rotated(k * TAU / 6.0)
		var tip := c + dir * 62.0
		draw_line(c, tip, tint, 7.0, true)
		for along in [0.45, 0.72]:
			var at: Vector2 = c + dir * 62.0 * along
			for side in [-1.0, 1.0]:
				draw_line(at, at + dir.rotated(side * 0.8) * 20.0, tint, 5.0, true)
		draw_circle(tip, 5.0, VISUAL.CREAM)
	draw_circle(c, 12.0, VISUAL.CREAM)

## A ball with the arcs of its bounces.
func _bounce(c: Vector2, tint: Color) -> void:
	var ground := c.y + 50.0
	draw_line(Vector2(c.x - 74, ground), Vector2(c.x + 74, ground), Color(VISUAL.CREAM, 0.7), 4.0, true)
	var starts := [-70.0, -24.0, 14.0]
	var spans := [46.0, 38.0, 30.0]
	var heights := [96.0, 70.0, 44.0]
	for k in 3:
		var points := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			points.append(Vector2(c.x + starts[k] + spans[k] * t, ground - 4.0 * heights[k] * t * (1.0 - t)))
		_dashed(points, tint)
	draw_circle(Vector2(c.x + 54, ground - 14), 14.0, VISUAL.CREAM)
	draw_arc(Vector2(c.x + 54, ground - 14), 14.0, 0, TAU, 24, tint, 3.0, true)

## Waves rising over a sand bunker.
func _waves(c: Vector2, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(-64, 50), c + Vector2(64, 50), c + Vector2(40, 30), c + Vector2(-44, 28)]), VISUAL.YELLOW.lerp(VISUAL.CREAM, 0.6))
	for k in 3:
		var points := PackedVector2Array()
		for i in 33:
			var x := -70.0 + i * 140.0 / 32.0
			points.append(c + Vector2(x, -34.0 + k * 22.0 + sin(x * 0.09 + k) * 8.0))
		draw_polyline(points, tint if k != 1 else VISUAL.CREAM, 7.0, true)

## A round bomb with a lit fuse.
func _bomb(c: Vector2, tint: Color) -> void:
	var body := c + Vector2(-6, 12)
	draw_circle(body, 46.0, VISUAL.LINE.darkened(0.35))
	draw_arc(body, 46.0, 0, TAU, 40, tint, 4.0, true)
	draw_circle(body + Vector2(-16, -16), 10.0, Color(VISUAL.CREAM, 0.35))
	draw_rect(Rect2(body + Vector2(18, -50), Vector2(18, 14)), VISUAL.LINE)
	var fuse := PackedVector2Array([body + Vector2(27, -50), body + Vector2(40, -66), body + Vector2(56, -68)])
	draw_polyline(fuse, VISUAL.MUTED, 4.0, true)
	_star(body + Vector2(60, -70), 14.0, VISUAL.YELLOW)
	_star(body + Vector2(60, -70), 7.0, tint)

## A jagged lightning bolt flashing beneath a storm cloud.
func _storm(c: Vector2, tint: Color) -> void:
	for puff in [Vector2(-28, -32), Vector2(0, -40), Vector2(28, -30), Vector2(-12, -24), Vector2(14, -22)]:
		draw_circle(c + puff, 22.0, VISUAL.MUTED.darkened(0.25))
	var bolt := PackedVector2Array([
		c + Vector2(8, -22), c + Vector2(-22, 12), c + Vector2(2, 12),
		c + Vector2(-16, 56), c + Vector2(28, 4), c + Vector2(4, 4), c + Vector2(22, -22)
	])
	draw_colored_polygon(bolt, tint)
	draw_polyline(bolt, VISUAL.CREAM, 2.5, true)

## Crosshair and fiery starburst for the War Zone bombardment card.
func _war(c: Vector2, tint: Color) -> void:
	_star(c, 50.0, tint)
	_star(c, 28.0, VISUAL.YELLOW)
	draw_arc(c, 58.0, 0, TAU, 40, VISUAL.CREAM, 3.0, true)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + dir * 44.0, c + dir * 68.0, VISUAL.CREAM, 4.0, true)

## A bold animal paw emblem for Animal Invasion.
func _invasion(c: Vector2, tint: Color) -> void:
	draw_circle(c + Vector2(0, 18), 26.0, tint)
	draw_circle(c + Vector2(-14, 24), 16.0, tint)
	draw_circle(c + Vector2(14, 24), 16.0, tint)
	for toe in [Vector2(-38, -14), Vector2(-14, -34), Vector2(14, -34), Vector2(38, -14)]:
		draw_circle(c + toe, 13.0, VISUAL.YELLOW)
		draw_arc(c + toe, 13.0, 0, TAU, 20, tint, 2.5, true)

# ---------------------------------------------------------------- helpers ---
func _star(at: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var radius := r if i % 2 == 0 else r * 0.42
		points.append(at + Vector2.UP.rotated(i * TAU / 10.0) * radius)
	draw_colored_polygon(points, color)

func _dashed(points: PackedVector2Array, color: Color) -> void:
	for i in range(0, points.size() - 1, 2):
		draw_line(points[i], points[i + 1], color, 4.0, true)

func _centered(font: Font, text: String, px: int, at: Vector2, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(at.x - width * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

## [param text] broken into lines no wider than [param width] px.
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
