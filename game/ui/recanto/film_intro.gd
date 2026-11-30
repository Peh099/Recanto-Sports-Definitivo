extends CanvasLayer
## Startup only decodes the finished film; no sports simulation is loaded.
##
## A game HUD plays over the film, synced to its cuts: a stage banner per sport
## ("FASE 1 · BASQUETE"), a stage tracker, flash and speed lines on each cut,
## points pops on the big plays and a score that adds them up. The title card
## then slams in (shake, shockwave, confetti) with every sport of the game
## and a pulsing start button.
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const VIDEO := "res://game/ui/boot/films/recanto_sports_intro.ogv"
const TITLE_AT := 7.33
const MENU := "res://game/ui/menu.tscn"
## The film is authored at 1920x1080; HUD sizes below are in those pixels.
const FILM := Vector2(1920, 1080)
## Sports on the title card besides the film's three (no footage of them).
const EXTRA_SPORTS := [
	{"name": "FUTEBOL", "color": Color("#ffd45d")},
	{"name": "SINUCA", "color": Color("#60e3bb")},
	{"name": "GOLFE", "color": Color("#8fdc6a")},
]

## Film cues, in seconds of recanto_sports_intro.ogv (measured from its cuts:
## basketball 0-3.6 s, tennis 3.6-6.0 s, volleyball from 6.0 s).
var stages := [
	{"at": 0.15, "name": "BASQUETE", "color": VISUAL.CORAL},
	{"at": 3.62, "name": "TÊNIS", "color": VISUAL.MINT},
	{"at": 6.02, "name": "VÔLEI", "color": VISUAL.LAVENDER},
]
var cuts := [3.6, 6.0]
var pops := [
	{"at": 2.3, "text": "CESTA!", "points": 300, "where": Vector2(0.69, 0.2), "color": VISUAL.CORAL},
	{"at": 4.85, "text": "WINNER!", "points": 500, "where": Vector2(0.5, 0.2), "color": VISUAL.MINT},
	{"at": 6.45, "text": "LEVANTADA!", "points": 200, "where": Vector2(0.62, 0.16), "color": VISUAL.LAVENDER},
]

var _video: VideoStreamPlayer
var _root: Control
var _cover: ColorRect
var _skip: Button
var _end_card: Control
var _title_layout: Control
var _brand: VBoxContainer
var _mark: TextureRect
var _play: Button
var _sports: HBoxContainer
var _hud: Control
var _tracker: HBoxContainer
var _progress: ProgressBar
var _score_box: VBoxContainer
var _score_label: Label
var _flash: ColorRect
var _streaks: Control
var _leaving := false
var _ready_for_input := false
var _finished := false
var _title_shown := false
var _stage := -1
var _next_stage := 0
var _next_cut := 0
var _next_pop := 0
var _score := 0
var _streak_power := 0.0
var _k := 1.0

func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = Color.BLACK
	_root.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video = VideoStreamPlayer.new()
	_video.expand = true
	_video.bus = "sfx"
	_root.add_child(_video)
	_video.finished.connect(_end_film)
	_root.resized.connect(_fit_video)
	_build_hud()
	_build_end_card()
	_skip = Button.new()
	_skip.text = "PULAR  ››"
	FX.sport_button(_skip, VISUAL.CREAM, 20, false)
	_skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_root.add_child(_skip)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.offset_left = -200
	_skip.offset_top = -72
	_skip.offset_right = -30
	_skip.offset_bottom = -24
	_skip.modulate.a = 0
	_skip.pressed.connect(_leave)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_root.add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit_video()
	if ResourceLoader.exists(VIDEO):
		_video.stream = load(VIDEO)
		# Start muted under black, then reveal after the first decoded frame.
		_video.volume_db = -80
		_video.play()
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_inside_tree(): return
		_video.volume_db = 0
		create_tween().tween_property(_cover, "color:a", 0.0, 0.25)
	else:
		_end_film()
		_cover.color.a = 0
	await get_tree().create_timer(0.75).timeout
	if _leaving: return
	_ready_for_input = true
	if not _finished: create_tween().tween_property(_skip, "modulate:a", 0.85, 0.25)

func _process(delta: float) -> void:
	if _streak_power > 0.0:
		_streak_power = maxf(0.0, _streak_power - delta * 3.2)
		_streaks.queue_redraw()
	if _leaving or _title_shown or not _video.is_playing():
		return
	var t := _video.stream_position
	_progress.value = clampf(t / TITLE_AT, 0.0, 1.0)
	if _next_stage < stages.size() and t >= float(stages[_next_stage].at):
		_enter_stage(_next_stage)
		_next_stage += 1
	if _next_cut < cuts.size() and t >= float(cuts[_next_cut]):
		_next_cut += 1
		_cut_flash()
	if _next_pop < pops.size() and t >= float(pops[_next_pop].at):
		_points_pop(pops[_next_pop])
		_next_pop += 1
	if t >= TITLE_AT:
		_show_title()

## Pixels of the 1920x1080 film at the current video size.
func _px(value: float) -> int:
	return maxi(1, roundi(value * _k))

func _fit_video() -> void:
	if _video == null: return
	var screen := get_viewport().get_visible_rect().size
	var factor := minf(screen.x / FILM.x, screen.y / FILM.y)
	_video.size = FILM * factor
	_video.position = (screen - _video.size) * 0.5
	_k = factor
	if _hud != null:
		_hud.position = _video.position
		_hud.size = _video.size
		_layout_hud()
	if _title_layout == null: return
	_title_layout.position = _video.position
	_title_layout.size = _video.size
	var width := _video.size.x
	var title_size := clampi(roundi(width * 0.058), 19, 110)
	for title in _brand.get_children():
		if title is Label:
			title.add_theme_font_size_override("font_size", title_size)
	var mark_size := clampf(width * 0.074, 28.0, 142.0)
	_mark.custom_minimum_size = Vector2(mark_size, mark_size)
	_play.add_theme_font_size_override("font_size", clampi(roundi(width * 0.020), 11, 32))
	_play.custom_minimum_size.y = clampf(width * 0.046, 28.0, 82.0)
	for chip in _sports.get_children():
		var label := chip.get_child(0) as Label
		label.add_theme_font_size_override("font_size", clampi(roundi(width * 0.0115), 9, 22))

# ------------------------------------------------------------------ HUD ---
func _build_hud() -> void:
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.clip_contents = true
	_root.add_child(_hud)
	# Speed lines that burst from the center on each cut.
	_streaks = Control.new()
	_streaks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streaks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_streaks.draw.connect(_draw_streaks)
	_hud.add_child(_streaks)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.add_child(_flash)
	# Stage tracker: one slanted chip per sport and the film's progress below.
	var top := VBoxContainer.new()
	top.name = "Tracker"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(top)
	_tracker = HBoxContainer.new()
	_tracker.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(_tracker)
	for i in stages.size():
		_tracker.add_child(_chip("%d  %s" % [i + 1, stages[i].name], stages[i].color, false))
	_progress = ProgressBar.new()
	top.add_child(_progress)
	# Score, arcade style.
	_score_box = VBoxContainer.new()
	_score_box.name = "Score"
	_score_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_box.add_theme_constant_override("separation", 0)
	_hud.add_child(_score_box)
	var caption := VISUAL.label("PONTOS", 20, VISUAL.CREAM, VISUAL.DISPLAY)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_box.add_child(caption)
	_score_label = VISUAL.label("000000", 40, VISUAL.YELLOW, VISUAL.NUMBERS)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_box.add_child(_score_label)
	for label in [caption, _score_label]:
		label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
		label.add_theme_constant_override("outline_size", 8)
	_score_box.modulate.a = 0.0
	top.modulate.a = 0.0

func _layout_hud() -> void:
	var top := _tracker.get_parent() as VBoxContainer
	top.add_theme_constant_override("separation", _px(8))
	_tracker.add_theme_constant_override("separation", _px(10))
	for i in _tracker.get_child_count():
		_paint_chip(_tracker.get_child(i), stages[i].color, i == _stage, i < _stage)
	VISUAL.meter(_progress, VISUAL.YELLOW, _px(8))
	_progress.max_value = 1.0
	_progress.custom_minimum_size.x = _px(560)
	_progress.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top.reset_size()
	top.position = Vector2((_hud.size.x - top.get_combined_minimum_size().x) * 0.5, _px(28))
	_score_box.get_child(0).add_theme_font_size_override("font_size", _px(22))
	_score_label.add_theme_font_size_override("font_size", _px(44))
	_score_box.reset_size()
	_score_box.position = Vector2(_hud.size.x - _score_box.get_combined_minimum_size().x - _px(40), _px(22))

func _chip(text: String, color: Color, solid: bool) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := VISUAL.label(text, 22, VISUAL.NIGHT if solid else VISUAL.CREAM, VISUAL.DISPLAY)
	chip.add_child(label)
	_paint_chip(chip, color, solid, false)
	return chip

func _paint_chip(chip: PanelContainer, color: Color, active: bool, done: bool) -> void:
	var style := StyleBoxFlat.new()
	style.skew = Vector2(-0.2, 0)
	style.set_corner_radius_all(_px(5))
	style.content_margin_left = _px(18)
	style.content_margin_right = _px(18)
	style.content_margin_top = _px(3)
	style.content_margin_bottom = _px(3)
	style.border_width_bottom = _px(4)
	if active:
		style.bg_color = color
		style.border_color = color.darkened(0.45)
		style.shadow_color = Color(color, 0.5)
		style.shadow_size = _px(12)
	elif done:
		style.bg_color = Color(color.darkened(0.35), 0.85)
		style.border_color = color.darkened(0.6)
	else:
		style.bg_color = Color(VISUAL.NIGHT, 0.72)
		style.border_color = Color(color, 0.7)
	chip.add_theme_stylebox_override("panel", style)
	var label := chip.get_child(0) as Label
	label.add_theme_font_size_override("font_size", _px(26 if active else 22))
	label.add_theme_color_override("font_color", VISUAL.NIGHT if active else (VISUAL.CREAM if not done else Color(VISUAL.CREAM, 0.7)))

func _enter_stage(index: int) -> void:
	var first := _stage < 0
	_stage = index
	_layout_hud()
	var chip: Control = _tracker.get_child(index)
	chip.pivot_offset = chip.size * 0.5
	chip.scale = Vector2.ONE * 1.35
	chip.create_tween().tween_property(chip, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if first:
		var show := create_tween().set_parallel(true)
		show.tween_property(_tracker.get_parent(), "modulate:a", 1.0, 0.3)
		show.tween_property(_score_box, "modulate:a", 1.0, 0.3)
	_stage_banner(index)

## "FASE 2 · TÊNIS": a slanted banner that slides in at the lower left.
func _stage_banner(index: int) -> void:
	var stage: Dictionary = stages[index]
	var color: Color = stage.color
	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.skew = Vector2(-0.22, 0)
	style.bg_color = color
	style.border_width_bottom = _px(8)
	style.border_color = color.darkened(0.45)
	style.shadow_color = Color(Color.BLACK, 0.35)
	style.shadow_size = _px(10)
	style.shadow_offset = Vector2(_px(6), _px(6))
	style.content_margin_left = _px(44)
	style.content_margin_right = _px(54)
	style.content_margin_top = _px(6)
	style.content_margin_bottom = _px(10)
	banner.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _px(18))
	banner.add_child(row)
	var phase := VISUAL.label("FASE %d/%d" % [index + 1, stages.size()], _px(30), Color(VISUAL.NIGHT, 0.75), VISUAL.DISPLAY)
	phase.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(phase)
	var name := VISUAL.label(String(stage.name), _px(76), VISUAL.NIGHT, VISUAL.DISPLAY)
	row.add_child(name)
	_hud.add_child(banner)
	_hud.move_child(banner, _flash.get_index())
	banner.add_to_group(&"intro_stage_banner")
	banner.reset_size()
	var rest := Vector2(_px(-20), _hud.size.y * 0.66)
	banner.position = Vector2(-banner.size.x - _px(40), rest.y)
	var slide := banner.create_tween()
	slide.tween_property(banner, "position:x", rest.x + _px(30), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide.tween_property(banner, "position:x", rest.x, 0.12)
	slide.tween_interval(1.25)
	slide.tween_property(banner, "position:x", -banner.size.x - _px(40), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	slide.tween_callback(banner.queue_free)
	FX.play(self, FX.SFX_WHOOSH, -14.0, 1.1)

func _cut_flash() -> void:
	_flash.color = Color(1, 1, 1, 0.55)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.28)
	_streak_power = 1.0

func _draw_streaks() -> void:
	if _streak_power <= 0.0:
		return
	var area := _streaks.size
	var c := area * 0.5
	var reach := area.length() * 0.6
	# Fixed pseudo-random spokes, so every cut draws the same burst.
	var r := 7
	for i in 46:
		r = (r * 1103515245 + 12345) & 0x7fffffff
		var dir := Vector2.from_angle(TAU * float(r % 1000) / 1000.0)
		var inner := reach * (0.42 + 0.3 * float((r >> 10) % 100) / 100.0)
		var width := float(_px(3 + (r >> 4) % 6))
		_streaks.draw_line(c + dir * inner, c + dir * reach, Color(1, 1, 1, 0.5 * _streak_power), width, true)

## Big play: a word slams in, a ring bursts and the points fly to the score.
func _points_pop(pop: Dictionary) -> void:
	var color: Color = pop.color
	var at: Vector2 = _hud.size * Vector2(pop.where)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = at
	_hud.add_child(holder)
	_hud.move_child(holder, _flash.get_index())
	var ring := Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_meta("t", 0.0)
	ring.draw.connect(func():
		var t := float(ring.get_meta("t"))
		ring.draw_arc(Vector2.ZERO, _px(40) + _px(170) * t, 0.0, TAU, 48, Color(color, 0.8 * (1.0 - t)), _px(12) * (1.0 - t) + 1.0, true))
	holder.add_child(ring)
	ring.create_tween().tween_method(func(v: float):
		ring.set_meta("t", v)
		ring.queue_redraw(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var word := VISUAL.label(String(pop.text), _px(84), color, VISUAL.DISPLAY)
	word.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	word.add_theme_constant_override("outline_size", _px(18))
	holder.add_child(word)
	word.reset_size()
	word.position = -word.size * 0.5
	word.pivot_offset = word.size * 0.5
	word.rotation = -0.12
	word.scale = Vector2.ONE * 0.2
	var points := VISUAL.label("+%d" % int(pop.points), _px(44), VISUAL.YELLOW, VISUAL.NUMBERS)
	points.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	points.add_theme_constant_override("outline_size", _px(12))
	holder.add_child(points)
	points.reset_size()
	points.position = Vector2(-points.size.x * 0.5, word.size.y * 0.42)
	points.modulate.a = 0.0
	var tween := holder.create_tween()
	tween.tween_property(word, "scale", Vector2.ONE * 1.15, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(word, "scale", Vector2.ONE, 0.1)
	tween.parallel().tween_property(points, "modulate:a", 1.0, 0.1)
	tween.tween_interval(0.35)
	# The points fly into the score box, which then counts up.
	var target := _score_box.position + Vector2(_score_box.size.x * 0.4, _score_box.size.y * 0.6) - at
	tween.tween_property(points, "position", target, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(points, "scale", Vector2.ONE * 0.6, 0.32)
	tween.parallel().tween_property(word, "modulate:a", 0.0, 0.25)
	tween.tween_callback(func(): _add_score(int(pop.points)))
	tween.tween_callback(holder.queue_free)
	FX.play(self, FX.SFX_REWARD, -15.0, 1.15)

func _add_score(points: int) -> void:
	var before := _score
	_score += points
	FX.count_up(_score_label, before, _score, 0.35, "%06d")
	_score_label.pivot_offset = _score_label.size * Vector2(1.0, 0.5)
	var bump := _score_label.create_tween()
	_score_label.scale = Vector2.ONE * 1.25
	bump.tween_property(_score_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ----------------------------------------------------------- title card ---
func _build_end_card() -> void:
	_end_card = Control.new()
	_root.add_child(_end_card)
	_end_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := TextureRect.new()
	background.texture = preload("res://game/ui/boot/films/recanto_intro_final.png")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_card.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_title_layout = Control.new()
	_end_card.add_child(_title_layout)
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array([0.0, 0.28, 0.55, 1.0])
	tint.colors = PackedColorArray([
		Color(VISUAL.NIGHT, 0.96), Color(VISUAL.NIGHT, 0.82),
		Color(VISUAL.NIGHT, 0.15), Color(VISUAL.NIGHT, 0.0)
	])
	var gradient := GradientTexture2D.new()
	gradient.gradient = tint
	gradient.width = 512
	gradient.height = 1
	var shade := TextureRect.new()
	shade.texture = gradient
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_layout.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_title_layout.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.anchor_right = 0.43
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	center.add_child(stack)
	_mark = TextureRect.new()
	_mark.texture = preload("res://game/logo/recanto_icon.svg")
	_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(_mark)

	_brand = VBoxContainer.new()
	_brand.add_theme_constant_override("separation", -15)
	stack.add_child(_brand)
	var name_top := VISUAL.label("RECANTO", 74, VISUAL.CREAM, VISUAL.DISPLAY)
	var name_bottom := VISUAL.label("SPORTS", 74, VISUAL.YELLOW, VISUAL.DISPLAY)
	for title in [name_top, name_bottom]:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
		title.add_theme_constant_override("outline_size", 10)
		_brand.add_child(title)

	# The four sports, as stage chips (the film shows three; futebol joins them).
	_sports = HBoxContainer.new()
	_sports.alignment = BoxContainer.ALIGNMENT_CENTER
	_sports.add_theme_constant_override("separation", 8)
	# Every sport of the game: the film's three, then the ones it has no
	# footage of.
	for stage in stages + EXTRA_SPORTS:
		var chip := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.skew = Vector2(-0.2, 0)
		style.bg_color = stage.color
		style.border_width_bottom = 3
		style.border_color = Color(stage.color).darkened(0.45)
		style.set_corner_radius_all(4)
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		chip.add_theme_stylebox_override("panel", style)
		chip.add_child(VISUAL.label(String(stage.name), 18, VISUAL.NIGHT, VISUAL.DISPLAY))
		_sports.add_child(chip)
	stack.add_child(_sports)

	_play = Button.new()
	_play.text = "PRESSIONE PARA INICIAR  ›"
	FX.sport_button(_play, VISUAL.YELLOW, 26)
	_play.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_play.pressed.connect(_leave)
	stack.add_child(_play)
	_end_card.hide()

func _end_film() -> void:
	if _leaving or _finished: return
	_finished = true
	_show_title()

func _show_title() -> void:
	if _title_shown: return
	_title_shown = true
	_skip.hide()
	_progress.value = 1.0
	_stage = stages.size()
	_layout_hud()
	create_tween().tween_property(_tracker.get_parent(), "modulate:a", 0.0, 0.3)
	# A stage banner still on screen leaves before the title lands.
	for banner in get_tree().get_nodes_in_group(&"intro_stage_banner"):
		banner.remove_from_group(&"intro_stage_banner")
		var out := create_tween()
		out.tween_property(banner, "position:x", -banner.size.x - _px(40), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		out.tween_callback(banner.queue_free)
	_end_card.modulate.a = 0
	_end_card.show()
	_end_card.move_to_front()
	_hud.move_to_front()
	_cover.move_to_front()
	_ready_for_input = true
	# Hide the pieces that slam in, let the containers lay them out first.
	for part in [_mark, _brand, _sports, _play]:
		part.modulate.a = 0.0
	for chip in _sports.get_children():
		chip.modulate.a = 0.0
	create_tween().tween_property(_end_card, "modulate:a", 1.0, 0.2)
	await get_tree().process_frame
	if _leaving or not is_inside_tree(): return
	var tween := create_tween()
	# Logo spins in.
	_mark.pivot_offset = _mark.size * 0.5
	_mark.scale = Vector2.ZERO
	_mark.rotation = -PI
	tween.tween_callback(func(): _mark.modulate.a = 1.0)
	tween.tween_property(_mark, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_mark, "rotation", 0.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# The name slams down: flash, shake, shockwave and confetti.
	_brand.pivot_offset = _brand.size * 0.5
	_brand.scale = Vector2.ONE * 2.2
	tween.tween_callback(func(): _brand.modulate.a = 1.0)
	tween.tween_property(_brand, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_title_impact)
	# Sports chips pop one by one, then the start button.
	for chip in _sports.get_children():
		tween.tween_callback(func():
			_sports.modulate.a = 1.0
			chip.pivot_offset = chip.size * 0.5
			chip.scale = Vector2.ONE * 1.6
			chip.modulate.a = 1.0
			chip.create_tween().tween_property(chip, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			FX.play(self, FX.SFX_HOVER, -10.0, 1.0 + 0.15 * chip.get_index()))
		tween.tween_interval(0.09)
	tween.tween_property(_play, "modulate:a", 1.0, 0.2)
	tween.tween_callback(_pulse_play)
	for button in _end_card.find_children("*", "Button", true, false):
		button.grab_focus.call_deferred()

func _title_impact() -> void:
	_flash.color = Color(1, 1, 1, 0.6)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.3)
	_streak_power = 1.0
	var center := _brand.get_global_rect().get_center() - _hud.global_position
	FX.confetti(_hud, center, 110, 900.0 * _k + 300.0)
	# Shockwave ring out of the name.
	var ring := Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.position = center
	ring.set_meta("t", 0.0)
	ring.draw.connect(func():
		var t := float(ring.get_meta("t"))
		ring.draw_arc(Vector2.ZERO, _px(80) + _px(700) * t, 0.0, TAU, 72, Color(VISUAL.YELLOW, 0.75 * (1.0 - t)), _px(16) * (1.0 - t) + 1.0, true))
	_hud.add_child(ring)
	var wave := ring.create_tween()
	wave.tween_method(func(v: float):
		ring.set_meta("t", v)
		ring.queue_redraw(), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	wave.tween_callback(ring.queue_free)
	# Screen shake on the title layout, then back in place.
	var shake := create_tween()
	for i in 7:
		var power := (7 - i) * 2.4 * _k + 1.0
		shake.tween_property(_title_layout, "position", _video.position + Vector2(randf_range(-power, power), randf_range(-power, power)), 0.035)
	shake.tween_callback(_fit_video)
	FX.play(self, FX.SFX_LEVEL, -9.0)

## The start button breathes and the logo glints until the player starts.
func _pulse_play() -> void:
	_play.pivot_offset = _play.size * 0.5
	var breathe := _play.create_tween().set_loops()
	breathe.tween_property(_play, "scale", Vector2.ONE * 1.06, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	breathe.tween_property(_play, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var name_bottom := _brand.get_child(1) as Label
	var glint := name_bottom.create_tween().set_loops()
	glint.tween_interval(2.2)
	glint.tween_property(name_bottom, "modulate", Color(1.5, 1.5, 1.5), 0.12)
	glint.tween_property(name_bottom, "modulate", Color.WHITE, 0.35)
	var bob := _mark.create_tween().set_loops()
	bob.tween_property(_mark, "rotation", 0.06, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(_mark, "rotation", -0.06, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _input(event: InputEvent) -> void:
	if not _ready_for_input or _leaving: return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed)
	if press:
		get_viewport().set_input_as_handled()
		_leave()

func _leave() -> void:
	if _leaving or not _ready_for_input: return
	_leaving = true
	_skip.disabled = true
	FX.play(self, FX.SFX_PRESS, -6.0)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(_cover, "color:a", 1.0, 0.28)
	fade.tween_property(_video, "volume_db", -80.0, 0.25)
	await fade.finished
	_video.stop()
	Engine.set_meta("recanto_entered", true)
	GameConfig.goto_scene(MENU)
