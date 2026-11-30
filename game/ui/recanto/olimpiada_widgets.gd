extends RefCounted
## The Olympiad's look (design/olimpiada.md): its own emblem (a torch over a
## band in the six sports' colors; deliberately not the Olympic rings), the
## page header, medals, the final podium and the sport cards of the panel.
## Drawn with the menu's theme (recanto_theme.gd); no image files.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const GOLD := Color("#f2c14e")
const SILVER := Color("#c9d1dc")
const BRONZE := Color("#d08a55")
const MEDALS := [GOLD, SILVER, BRONZE]
const GOLF_GREEN := Color("#8fdc6a")
## One stripe per sport, in the menu's order.
const STRIPES := [VISUAL.CORAL, VISUAL.MINT, VISUAL.LAVENDER, VISUAL.YELLOW, Color("#5fc8e8"), GOLF_GREEN]


## The Olympiad emblem: a torch with its flame over the six-color band.
class Emblem extends Control:
	## The flame flickers: its height and lean follow a few mixed waves.
	var _time := randf() * 10.0

	func _init(edge := 64.0) -> void:
		custom_minimum_size = Vector2(edge, edge)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		# A still flame when the player asked for still menus.
		if bool((Engine.get_main_loop() as SceneTree).root.get_node("GameConfig").get("reduce_motion")):
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var c := Vector2(size.x * 0.5, 0.0)
		var flicker := 1.0 + 0.07 * sin(_time * 9.0) + 0.04 * sin(_time * 23.0)
		var lean := sin(_time * 3.1) * s * 0.025
		# Flame: an outer and an inner teardrop.
		_flame(c + Vector2(lean, s * 0.36), s * 0.24, s * 0.34 * flicker, VISUAL.CORAL)
		_flame(c + Vector2(lean * 1.6, s * 0.38), s * 0.13, s * 0.22 * (2.0 - flicker), VISUAL.YELLOW)
		# Cup and handle.
		var cup := PackedVector2Array([c + Vector2(-s * 0.2, s * 0.40), c + Vector2(s * 0.2, s * 0.40),
			c + Vector2(s * 0.12, s * 0.52), c + Vector2(-s * 0.12, s * 0.52)])
		draw_colored_polygon(cup, VISUAL.CREAM)
		var handle := PackedVector2Array([c + Vector2(-s * 0.07, s * 0.52), c + Vector2(s * 0.07, s * 0.52),
			c + Vector2(s * 0.04, s * 0.78), c + Vector2(-s * 0.04, s * 0.78)])
		draw_colored_polygon(handle, VISUAL.MUTED)
		# The band: six short stripes, one per sport.
		var width := s * 0.9 / STRIPES.size()
		for i in STRIPES.size():
			var x := (size.x - s * 0.9) * 0.5 + i * width
			draw_rect(Rect2(x + 1.0, s * 0.84, width - 2.0, s * 0.12), STRIPES[i])

	func _flame(base: Vector2, half_width: float, height: float, tint: Color) -> void:
		var points := PackedVector2Array()
		for i in 25:
			var t := float(i) / 24.0 * TAU
			# A circle stretched upward into a point: the teardrop.
			var p := Vector2(sin(t) * half_width, -cos(t) * height * 0.5)
			if p.y < 0.0:
				p.x *= 1.0 + p.y / (height * 0.5)
			points.append(base + p - Vector2(0, height * 0.18))
		draw_colored_polygon(points, tint)


## A medal: a colored disc with a ribbon notch and, if given, a count.
class Medal extends Control:
	var tint: Color
	var count := -1

	func _init(color: Color, amount := -1, edge := 26.0) -> void:
		tint = color
		count = amount
		custom_minimum_size = Vector2(edge, edge)
		mouse_filter = MOUSE_FILTER_IGNORE

	func set_count(amount: int) -> void:
		count = amount
		queue_redraw()

	## The medal jumps: it grows and settles back (a new medal was won).
	func pop(delay := 0.0) -> void:
		pivot_offset = size * 0.5
		var tween := create_tween()
		tween.tween_interval(delay)
		tween.tween_property(self, "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 1.8)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5
		var c := size * 0.5
		var faded := tint if count != 0 else Color(tint, 0.25)
		draw_circle(c, r, faded.darkened(0.35))
		draw_circle(c, r * 0.8, faded)
		if count >= 0:
			var font: Font = VISUAL.NUMBERS
			var text := str(count)
			var font_size := int(r * 1.1)
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_string(font, c + Vector2(-width * 0.5, font_size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				font_size, VISUAL.NIGHT if count != 0 else Color(VISUAL.NIGHT, 0.4))


## The six-color band under a header.
class Band extends Control:
	func _init(height := 6.0) -> void:
		custom_minimum_size.y = height
		size_flags_horizontal = SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var width := size.x / STRIPES.size()
		for i in STRIPES.size():
			draw_rect(Rect2(i * width, 0, width - 3.0, size.y), STRIPES[i])


## Header of every Olympiad page: emblem, title, subtitle and the band.
static func header(subtitle: String, title := "OLIMPÍADA DO RECANTO") -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	row.add_child(Emblem.new(50.0))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	words.add_child(VISUAL.label(title, 36, VISUAL.CREAM, VISUAL.DISPLAY))
	if not subtitle.is_empty():
		words.add_child(VISUAL.label(subtitle, 16, VISUAL.MUTED, VISUAL.NUMBERS))
	column.add_child(Band.new())
	return column

## Gold, silver and bronze medals with the counts of [param places]
## (index 0 = 1st places), as olimpiada.gd standings rows carry.
static func medal_row(places: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for i in 3:
		row.add_child(Medal.new(MEDALS[i], int(places[i]) if i < places.size() else 0))
	return row

## The final podium: 2nd, 1st and 3rd standing on blocks of their height.
## [param rows] are olimpiada.gd standings (shared positions share a block
## color), [param name_of] turns an id into the name shown. With
## [param animate], the blocks rise one by one (3rd, 2nd, 1st) once the podium
## is in the tree, then each athlete shows up and the medal drops into place;
## the 1st place column is the stage's meta "champion" (for the confetti).
static func podium(rows: Array, name_of: Callable, points_text: Callable, animate := false) -> HBoxContainer:
	var stage := HBoxContainer.new()
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_theme_constant_override("separation", 10)
	# A fixed height: a growing block never moves the other columns.
	stage.custom_minimum_size.y = 250
	var order := [1, 0, 2]
	var heights := {0: 120.0, 1: 86.0, 2: 62.0}
	var parts: Array = []
	for at in order:
		if at >= rows.size():
			continue
		var row: Dictionary = rows[at]
		var place := clampi(int(row.position) - 1, 0, 2)
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_END
		column.add_theme_constant_override("separation", 4)
		column.custom_minimum_size.x = 150
		stage.add_child(column)
		var medal := Medal.new(MEDALS[place], -1, 38.0)
		medal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(medal)
		var name := VISUAL.label(String(name_of.call(row.id)), 24, VISUAL.CREAM, VISUAL.DISPLAY)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.clip_text = true
		column.add_child(name)
		var points := VISUAL.label("%s pts" % points_text.call(row.points), 16, VISUAL.MUTED, VISUAL.NUMBERS)
		points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(points)
		var block := PanelContainer.new()
		block.custom_minimum_size.y = heights[at]
		var style := VISUAL.surface(MEDALS[place].darkened(0.15), 10, 6, MEDALS[place])
		style.corner_radius_bottom_left = 0
		style.corner_radius_bottom_right = 0
		block.add_theme_stylebox_override("panel", style)
		column.add_child(block)
		var number := VISUAL.label("%dº" % int(row.position), 40, VISUAL.NIGHT, VISUAL.DISPLAY)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		block.add_child(number)
		if at == 0:
			stage.set_meta("champion", column)
		if animate:
			# Flat block, nobody on it yet (a hidden label adds no height).
			block.custom_minimum_size.y = 6.0
			number.visible = false
			for part in [medal, name, points]:
				part.modulate.a = 0.0
			parts.append({"at": at, "block": block, "height": heights[at], "number": number,
				"medal": medal, "words": [name, points]})
	if animate:
		stage.ready.connect(func(): _raise_podium(parts), CONNECT_ONE_SHOT)
	return stage

## The podium's entrance (see podium()): about 3 s in all.
static func _raise_podium(parts: Array) -> void:
	for part in parts:
		# Starts late enough for the loading cover and the page curtain to clear.
		var start: float = {2: 1.0, 1: 1.55, 0: 2.1}[part.at]
		var block: Control = part.block
		var medal: Control = part.medal
		var tween := block.create_tween()
		tween.tween_interval(start)
		tween.tween_property(block, "custom_minimum_size:y", float(part.height), 0.45)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func():
			part.number.visible = true
			medal.pivot_offset = medal.size * 0.5)
		for word in part.words:
			tween.parallel().tween_property(word, "modulate:a", 1.0, 0.25)
		tween.parallel().tween_property(medal, "modulate:a", 1.0, 0.2)
		tween.parallel().tween_property(medal, "scale", Vector2.ONE, 0.4).from(Vector2.ONE * 1.9)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A sport's card on the panel. [param status]: "done" (with [param detail],
## e.g. your points), "next" (highlighted) or "later" (dimmed).
static func sport_card(title: String, art: Texture2D, accent: Color, status: String, detail := "") -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(100, 104)
	var border := accent if status == "next" else (VISUAL.MINT if status == "done" else VISUAL.LINE)
	var style := VISUAL.surface(VISUAL.NIGHT, 12, 5, border)
	style.set_border_width_all(3 if status == "next" else 2)
	card.add_theme_stylebox_override("panel", style)
	card.modulate = Color(1, 1, 1, 0.55) if status == "later" else Color.WHITE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)
	var image := TextureRect.new()
	image.texture = art
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.custom_minimum_size = Vector2(88, 48)
	column.add_child(image)
	var name := VISUAL.label(title.to_upper(), 16, accent, VISUAL.DISPLAY)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name)
	var line: String = {"done": "✓ " + detail, "next": "PRÓXIMO", "later": "a seguir"}.get(status, "")
	var caption := VISUAL.label(line, 13, VISUAL.MINT if status == "done" else (VISUAL.YELLOW if status == "next" else VISUAL.MUTED), VISUAL.NUMBERS)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(caption)
	return card
