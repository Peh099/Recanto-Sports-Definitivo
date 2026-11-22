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
	if _end_card != null:
		for label in _end_card.find_children("*", "Label", true, false):
			var pixels := clampi(roundi(screen.x*0.036),18,66)
			label.add_theme_font_size_override("font_size",pixels)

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
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.06, 0.12, 0.24)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_card.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_end_card.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.anchor_right = 0.43
	center.anchor_top = 0.17
	center.anchor_bottom = 0.91
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 20)
	center.add_child(stack)
	var mark := TextureRect.new()
	mark.texture = preload("res://game/logo/recanto_icon.svg")
	mark.custom_minimum_size = Vector2(88,88)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stack.add_child(mark)
	var title := VISUAL.label("RECANTO SPORTS", 74, VISUAL.CREAM, VISUAL.DISPLAY)
	title.name = "FilmTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	var play := Button.new()
	play.text = "PRESSIONE PARA INICIAR  ›"
	VISUAL.button(play, "primary")
	play.custom_minimum_size.y = 58
	play.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	play.pressed.connect(_leave)
	stack.add_child(play)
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
	create_tween().tween_property(_end_card, "modulate:a", 1.0, 0.35)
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
