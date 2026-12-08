extends Control
## The golf mini map (game/golf/golfe.gd HUD): the hole seen from above,
## turned so the tee is at the bottom and the cup at the top, with its
## fairway, rough, green, bunkers, water, mud, trees and rocks; over it, live,
## the balls, the line of the aim, the things that move across the hole
## (campo_golfe.gd "movers") and, with the free camera on, where it looks.
##
## The picture of the ground is made once per hole (render()); the markers
## are drawn every frame from the fields golfe.gd sets.

const COURSE := preload("res://game/golf/campo_golfe.gd")
## The Recanto palette (docs/identidade-visual) for the markers and panel.
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

## Screen pixels per sample of the ground picture (bigger: faster, blurrier).
const SAMPLE := 2.0
const PADDING := 8.0
## Map colours of each lie ("fora" is see-through: the hole's shape shows).
const TINTS := {
	"tee": Color("#9fd77a"), "fairway": Color("#79c25a"), "rough": Color("#3f7f39"),
	"green": Color("#b5ef8e"), "bunker": Color("#ecdca6"), "lama": Color("#7a5a38"),
	"agua": Color("#3f8fc0"), "lava": Color("#ff5a1f"), "abismo": Color("#140b18"),
	"fora": Color(0.10, 0.16, 0.12, 0.0),
}

var hole: Dictionary = {}
## Golfers' balls: [{p: Vector3, color: Color, own: bool, playing: bool}].
var balls: Array = []
## Nominal path shown by the aim guide.
var aim_path := PackedVector3Array()
## The free camera: {focus: Vector3, forward: Vector3} (empty: off).
var view: Dictionary = {}
## High tide (Golfe Caos): the bunkers show as water.
var tide := false
## Golfe Caos item boxes still standing (world points).
var boxes: Array = []
## Golfe Caos rooftop cup (Vector3.INF: none): a second, blue flag.
var roof_cup := Vector3.INF
## Live positions of free-roaming animals (mover index -> Vector2).
var mover_overrides: Dictionary = {}
## Local golfer's position while running freely across the map (Vector3.INF when at ball).
var runner_pos := Vector3.INF
var _frame: Dictionary = {}
var _texture: ImageTexture
var _dots: Array = []

func _init() -> void:
	# A safety net under the clipping in _draw(): nothing spills off the panel.
	clip_contents = true

## How a hole fits a box of [param box] pixels: {right, dir: the world axes
## that become the map's x and up (world x, z as Vector2), origin: the map
## corner in turned meters, scale: pixels per meter, offset: where it starts
## in the box}.
static func frame(h: Dictionary, box: Vector2) -> Dictionary:
	var tee: Vector2 = h.path[0]
	var pin: Vector2 = h.path[h.path.size() - 1]
	var dir := (pin - tee).normalized() if tee.distance_to(pin) > 0.01 else Vector2(0, -1)
	var right := Vector2(-dir.y, dir.x)
	var turned := func(p: Vector2) -> Vector2: return Vector2(p.dot(right), -p.dot(dir))
	var rect := Rect2(turned.call(tee), Vector2.ZERO)
	for p in h.path:
		rect = rect.expand(turned.call(p))
	rect = rect.grow(float(h.corridor_half) + 4.0)
	var room := box - Vector2.ONE * PADDING * 2.0
	var scale := minf(room.x / rect.size.x, room.y / rect.size.y)
	var offset := (box - rect.size * scale) * 0.5
	return {"right": right, "dir": dir, "origin": rect.position, "size": rect.size, "scale": scale, "offset": offset}

## Where the world point (x, z) of [param p] falls on the map (pixels).
static func to_map(f: Dictionary, p: Vector3) -> Vector2:
	var flat := Vector2(p.x, p.z)
	var turned := Vector2(flat.dot(f.right), -flat.dot(f.dir))
	return (turned - (f.origin as Vector2)) * float(f.scale) + (f.offset as Vector2)

## The world point (x, z) under the map pixel [param pixel].
static func to_world(f: Dictionary, pixel: Vector2) -> Vector2:
	var turned: Vector2 = (pixel - (f.offset as Vector2)) / float(f.scale) + (f.origin as Vector2)
	return (f.right as Vector2) * turned.x - (f.dir as Vector2) * turned.y

## The ground picture of [param h] for frame [param f]: one sample every
## SAMPLE pixels, coloured by the lie.
static func render(h: Dictionary, f: Dictionary, flooded := false) -> Image:
	var pixels: Vector2 = (f.size as Vector2) * float(f.scale)
	var w := maxi(2, ceili(pixels.x / SAMPLE))
	var hgt := maxi(2, ceili(pixels.y / SAMPLE))
	var image := Image.create_empty(w, hgt, false, Image.FORMAT_RGBA8)
	for j in hgt:
		for i in w:
			var spot := (f.offset as Vector2) + Vector2(i + 0.5, j + 0.5) * pixels / Vector2(w, hgt)
			var world := to_world(f, spot)
			var lie := COURSE.lie(h, world.x, world.y)
			if flooded and lie == "bunker":
				lie = "agua"
			var col: Color = TINTS.get(lie, TINTS.rough)
			if col.a > 0.05 and lie not in ["agua", "lava", "abismo"]:
				var h_val := COURSE.height(h, world.x, world.y)
				var sl := COURSE.slope(h, world.x, world.y)
				var steep := sl.length()
				# Directional mountain hillshade + rock tint on steep inclines + contour lines.
				var light := clampf(1.0 + sl.dot(Vector2(-0.7, -0.7)) * 1.65, 0.58, 1.38)
				col = Color(col.r * light, col.g * light, col.b * light, col.a)
				if steep > 0.24:
					var rock_w := clampf((steep - 0.24) * 2.2, 0.0, 0.58)
					col = col.lerp(Color("#6f675e"), rock_w)
				var band := absf(fposmod(h_val, 6.0) - 3.0)
				if steep > 0.09 and band < 0.26:
					col = col.darkened(0.24)
			image.set_pixel(i, j, col)
	return image

## The part of the segment [param a]-[param b] inside [param rect]
## (Liang-Barsky): [from, to], or empty when it misses it.
static func clip_segment(a: Vector2, b: Vector2, rect: Rect2) -> Array:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for side in [[-d.x, a.x - rect.position.x], [d.x, rect.end.x - a.x], [-d.y, a.y - rect.position.y], [d.y, rect.end.y - a.y]]:
		var q := float(side[1])
		var pp := float(side[0])
		if is_zero_approx(pp):
			if q < 0.0:
				return []
			continue
		var t := q / pp
		if pp < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return []
	return [a + d * t0, a + d * t1]

## Shows hole [param h] (call once per hole, after the map has its size).
func set_hole(h: Dictionary) -> void:
	hole = h
	_frame = frame(h, size)
	_texture = ImageTexture.create_from_image(render(h, _frame, tide))
	# Trees and rocks inside the play area, as dots.
	_dots.clear()
	for tree in COURSE.all_trees(h):
		if float(COURSE.along(h, tree.p.x, tree.p.y).d) <= float(h.corridor_half) + 3.0:
			_dots.append([Vector3(tree.p.x, 0, tree.p.y), 1.5 * float(tree.size), Color("#1f4a25")])
	for rock in h.get("rocks", []):
		_dots.append([Vector3(rock[0].x, 0, rock[0].y), float(rock[1]), Color("#9a958c")])
	for prop in h.get("props", []):
		var spot: Vector2 = prop[0]
		var radius := float(COURSE.COURSE_PROPS[prop[1]].r)
		var color := VISUAL.MINT if prop[1] == "rebatedor" else VISUAL.YELLOW
		_dots.append([Vector3(spot.x, 0, spot.y), radius, color])
	queue_redraw()

func _draw() -> void:
	draw_style_box(_panel(), Rect2(Vector2.ZERO, size))
	if hole.is_empty() or _texture == null:
		return
	var f := _frame
	# Nothing is drawn past the panel's inner edge (a street crossing the
	# hole runs far beyond it).
	var inner := Rect2(Vector2.ONE * PADDING, size - Vector2.ONE * PADDING * 2.0)
	var picture := Rect2(f.offset, (f.size as Vector2) * float(f.scale))
	draw_texture_rect(_texture, picture, false)
	var scale := float(f.scale)
	for dot in _dots:
		draw_circle(to_map(f, dot[0]), maxf(1.6, float(dot[1]) * scale), dot[2])
	for pad in hole.get("pads", []):
		var c: Vector2 = pad[0]
		var d: Vector2 = (pad[1] as Vector2).normalized() * float(pad[2]) * 0.5
		draw_line(to_map(f, Vector3(c.x - d.x, 0, c.y - d.y)), to_map(f, Vector3(c.x + d.x, 0, c.y + d.y)), VISUAL.YELLOW, 3.0)
	for jump in hole.get("jumps", []):
		var jc := to_map(f, Vector3(jump[0].x, 0, jump[0].y))
		if inner.grow(-4.0).has_point(jc):
			draw_circle(jc, 4.0, VISUAL.MINT)
			draw_arc(jc, 4.5, 0, TAU, 12, VISUAL.YELLOW, 1.5)
	for ring in hole.get("rings", []):
		draw_arc(to_map(f, Vector3(ring[0].x, 0, ring[0].y)), maxf(3.0, float(ring[3]) * scale), 0, TAU, 16, VISUAL.MINT, 1.5)
	# The things passing across: their track, and where they are now.
	for k in (hole.get("movers", []) as Array).size():
		var mover: Array = hole.movers[k]
		var track := clip_segment(to_map(f, Vector3(mover[0].x, 0, mover[0].y)), to_map(f, Vector3(mover[1].x, 0, mover[1].y)), inner)
		if not track.is_empty():
			draw_line(track[0], track[1], Color(1, 1, 1, 0.18), 2.0)
		var now := COURSE.mover_at(hole, k, COURSE.clock)
		var p: Vector2 = mover_overrides.get(k, now.p)
		var radius := maxf(2.5, float(now.r) * scale * 1.4)
		var spot := to_map(f, Vector3(p.x, 0, p.y))
		if inner.grow(-radius).has_point(spot):
			var animal: bool = String(mover[2]) in ["capivara", "caramelo", "tatu"]
			draw_circle(spot, radius, Color("#f5a623") if animal else VISUAL.CORAL)
	# Item boxes (Golfe Caos): small yellow squares.
	for box in boxes:
		var spot := to_map(f, box)
		if inner.grow(-4.0).has_point(spot):
			draw_rect(Rect2(spot - Vector2(3.5, 3.5), Vector2(7, 7)), VISUAL.YELLOW)
			draw_rect(Rect2(spot - Vector2(3.5, 3.5), Vector2(7, 7)), VISUAL.NIGHT, false, 1.0)
	# The rooftop cup (Golfe Caos): highlighted pad, dashed aerial shortcut from tee, and flag.
	if roof_cup.is_finite():
		var top := to_map(f, roof_cup)
		var tee_map := to_map(f, COURSE.tee(hole))
		var shortcut := clip_segment(tee_map, top, inner)
		if not shortcut.is_empty():
			draw_dashed_line(shortcut[0], shortcut[1], Color(VISUAL.MINT, 0.72), 1.8, 5.0)
		if inner.grow(-8.0).has_point(top):
			var pad := Rect2(top - Vector2(6.5, 6.5), Vector2(13.0, 13.0))
			draw_rect(pad, Color(VISUAL.MINT, 0.32))
			draw_rect(pad, VISUAL.YELLOW, false, 1.5)
			draw_line(top, top + Vector2(0, -12), VISUAL.CREAM, 1.5)
			draw_colored_polygon(PackedVector2Array([top + Vector2(0, -12), top + Vector2(8, -9), top + Vector2(0, -6)]), VISUAL.MINT)
			draw_circle(top, 2.0, VISUAL.NIGHT)
			draw_string(VISUAL.BODY_BOLD, top + Vector2(-22, 16), "TELHADO", HORIZONTAL_ALIGNMENT_CENTER, 46, 10, VISUAL.MINT)
	# The cup.
	var pin := to_map(f, COURSE.pin(hole))
	draw_line(pin, pin + Vector2(0, -13), VISUAL.CREAM, 1.5)
	draw_colored_polygon(PackedVector2Array([pin + Vector2(0, -13), pin + Vector2(8, -10), pin + Vector2(0, -7)]), VISUAL.CORAL)
	draw_circle(pin, 2.0, VISUAL.NIGHT)
	# The aim line.
	if aim_path.size() > 1:
		var previous := to_map(f, aim_path[0])
		for i in range(1, aim_path.size()):
			var next := to_map(f, aim_path[i])
			var segment := clip_segment(previous, next, inner)
			if not segment.is_empty():
				draw_line(segment[0], segment[1], VISUAL.YELLOW, 2.0, true)
			previous = next
		if inner.grow(-4.0).has_point(previous):
			draw_arc(previous, 4.0, 0, TAU, 12, VISUAL.YELLOW, 2.0)
	# Where the free camera looks: a small cone toward its forward.
	if not view.is_empty():
		var at := to_map(f, view.focus)
		var forward: Vector3 = view.forward
		var ahead := to_map(f, (view.focus as Vector3) + forward * 10.0) - at
		ahead = ahead.normalized() if ahead.length() > 0.01 else Vector2.UP
		var side := Vector2(-ahead.y, ahead.x)
		draw_colored_polygon(PackedVector2Array([at - ahead * 6.0, at + ahead * 12.0 + side * 8.0, at + ahead * 12.0 - side * 8.0]), Color(1, 1, 1, 0.35))
		draw_arc(at, 5.0, 0, TAU, 14, Color.WHITE, 2.0)
	# The balls: the one at play bigger, the own one with a white ring.
	# The own ball last, on top, bigger, with a pulsing white ring (seen at a
	# glance among the others).
	var mine: Array = balls.filter(func(b: Dictionary) -> bool: return bool(b.own))
	var others: Array = balls.filter(func(b: Dictionary) -> bool: return not bool(b.own))
	for ball in others + mine:
		var at := to_map(f, ball.p)
		var radius := 4.5 if ball.playing else 3.5
		if ball.own:
			radius = 5.5
			var pulse := 0.5 + 0.5 * sin(COURSE.clock * 5.0)
			draw_arc(at, radius + 4.0 + pulse * 3.0, 0, TAU, 20, Color(1, 1, 1, 0.35 + 0.4 * (1.0 - pulse)), 2.0)
		draw_circle(at, radius + 1.5, VISUAL.NIGHT)
		draw_circle(at, radius, ball.color)
		if ball.own:
			draw_arc(at, radius + 2.0, 0, TAU, 16, Color.WHITE, 2.0)
	if runner_pos.is_finite():
		var rp := to_map(f, runner_pos)
		# The way from the athlete on foot to the own ball.
		for ball in mine:
			var way := clip_segment(rp, to_map(f, ball.p), inner)
			if not way.is_empty():
				draw_dashed_line(way[0], way[1], Color(1, 1, 1, 0.6), 1.5, 4.0)
		if inner.grow(-5.0).has_point(rp):
			draw_circle(rp, 5.5, VISUAL.NIGHT)
			draw_circle(rp, 4.0, VISUAL.MINT)
			draw_arc(rp, 6.5, 0, TAU, 14, VISUAL.YELLOW, 1.5)

static var _box: StyleBoxFlat

static func _panel() -> StyleBoxFlat:
	if _box == null:
		_box = StyleBoxFlat.new()
		# The HUD panel of the other sports (recanto_theme.hud_panel).
		_box.bg_color = Color(VISUAL.PANEL, 0.96)
		_box.border_color = VISUAL.LINE
		_box.set_border_width_all(2)
		_box.set_corner_radius_all(12)
	return _box
