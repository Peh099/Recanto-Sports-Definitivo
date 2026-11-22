extends CanvasLayer
## Startup only decodes the finished film; no sports simulation is loaded.
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const VIDEO := "res://game/ui/boot/films/recanto_sports_intro.ogv"
const TITLE_AT := 7.33
const MENU := "res://game/ui/menu.tscn"
var _video: VideoStreamPlayer
var _root: Control
var _cover: ColorRect
var _skip: Button
var _end_card: Control
var _title_layout: Control
var _brand: VBoxContainer
var _mark: TextureRect
var _play: Button
var _leaving := false
var _ready_for_input := false
var _finished := false
var _title_shown := false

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
	_build_end_card()
	_skip = Button.new()
	_skip.text = "Pular intro  ›"
	VISUAL.button(_skip, "secondary")
	_skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_root.add_child(_skip)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.offset_left = -230
	_skip.offset_top = -68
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
	if not _finished: create_tween().tween_property(_skip, "modulate:a", 0.75, 0.25)

func _process(_delta: float) -> void:
	if not _title_shown and not _leaving and _video.is_playing() and _video.stream_position >= TITLE_AT:
		_show_title()

func _fit_video() -> void:
	if _video == null: return
	var screen := get_viewport().get_visible_rect().size
	var factor := minf(screen.x/1920.0, screen.y/1080.0)
	_video.size = Vector2(1920,1080) * factor
	_video.position = (screen-_video.size)*0.5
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
		_brand.add_child(title)

	_play = Button.new()
	_play.text = "PRESSIONE PARA INICIAR  ›"
	VISUAL.button(_play, "primary")
	_play.add_theme_font_override("font", VISUAL.DISPLAY)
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
	_end_card.modulate.a = 0
	_end_card.show()
	var reveal := create_tween().set_parallel(true)
	reveal.tween_property(_end_card, "modulate:a", 1.0, 0.32)
	_play.modulate.a = 0.0
	reveal.tween_property(_play, "modulate:a", 1.0, 0.24).set_delay(0.18)
	_ready_for_input = true
	for button in _end_card.find_children("*", "Button", true, false):
		button.grab_focus.call_deferred()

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
	var fade := create_tween().set_parallel(true)
	fade.tween_property(_cover, "color:a", 1.0, 0.28)
	fade.tween_property(_video, "volume_db", -80.0, 0.25)
	await fade.finished
	_video.stop()
	Engine.set_meta("recanto_entered", true)
	GameConfig.goto_scene(MENU)
