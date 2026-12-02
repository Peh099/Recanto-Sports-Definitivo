extends CanvasLayer
## Startup only decodes the finished film; no sports simulation is loaded.
##
## The film ("SEIS ESPORTES", tools/cinema/render_intro_esportes.ps1) is shot
## inside the six games and plays clean, with no HUD over it: basketball,
## tennis, football, pool, golf and, last, the volleyball spike the title
## card continues on the beach, two seconds each, cut on the
## bar of the track. On the next downbeat the title card slams in (shake,
## shockwave, confetti) with every sport of the game and a pulsing start
## button, while the film's last bars ring out under it.
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const VIDEO := "res://game/ui/boot/films/recanto_sports_intro.ogv"
## Six cuts of 58 frames at 30 fps (render_intro_esportes.ps1): the title
## lands on the downbeat right after the golf drive.
const TITLE_AT := 6 * 58 / 30.0
const MENU := "res://game/ui/menu.tscn"
## The film is authored at 1920x1080; sizes below are in those pixels.
const FILM := Vector2(1920, 1080)
const FILM_FPS := 30.0
const ATHLETE := preload("res://game/ui/recanto/intro_atleta.gd")
const CARD_TRACK := "res://game/ui/boot/films/recanto_intro_final_atleta.res"
## Sounds over the film (its own audio is the track and the voice): each
## sport's play at the film frame it happens (30 fps, measured on the frames
## of recanto_sports_intro.ogv) as [frame, sound, dB]. Basketball keeps its
## recorded sounds; the others are game/audio/sfx (tools/audio/gerar_sfx.py).
const CUES := [
	[47, "res://game/basketball/audio/score.ogg", -3.0],
	[88, "res://game/audio/sfx/tenis/raquetada.wav", -2.0],
	[141, "res://game/audio/sfx/futebol/chute.wav", -1.0],
	[157, "res://game/audio/sfx/futebol/rede.wav", -3.0],
	[158, "res://game/audio/sfx/comum/torcida_vibra.wav", -12.0],
	[205, "res://game/audio/sfx/sinuca/taco.wav", -4.0],
	[209, "res://game/audio/sfx/sinuca/quebra.wav", -2.0],
	[266, "res://game/audio/sfx/golfe/tacada_drive.wav", -2.0],
	[304, "res://game/audio/sfx/volei/toque.wav", -8.0],
	[320, "res://game/audio/sfx/volei/cortada.wav", 0.0],
]
## A whoosh on every white cut between sports (each CUT_FRAMES), its loudest
## WHOOSH_PEAK seconds after it starts, right on the cut.
const CUT_FRAMES := 58
const WHOOSH := "res://game/audio/sfx/intro/whoosh.wav"
const WHOOSH_PEAK := 0.47
const WHOOSH_DB := -9.0
const TITLE_BOOM := "res://game/audio/sfx/comum/impacto.wav"
## A cue more than this late (s) is skipped instead of played out of sync.
const CUE_LATE := 0.25
## Every sport of the game, in the film's order, in the identity's colors
## (docs/identidade-visual/tokens.json).
const SPORTS := [
	{"name": "BASQUETE", "color": Color("#ff806d")},
	{"name": "TÊNIS", "color": Color("#60e3bb")},
	{"name": "FUTEBOL", "color": Color("#ffd45d")},
	{"name": "SINUCA", "color": Color("#60e3bb")},
	{"name": "GOLFE", "color": Color("#8fdc6a")},
	{"name": "VÔLEI", "color": Color("#b7a2ff")},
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
## Flash and speed lines of the title's impact, over the film.
var _hud: Control
## The player's athlete over the film.
var _athlete: Control
## The player's athlete on the title card's beach.
var _card_athlete: Control
var _flash: ColorRect
var _streaks: Control
var _leaving := false
var _ready_for_input := false
var _finished := false
var _title_shown := false
var _streak_power := 0.0
var _k := 1.0
## The film's cues as [seconds, stream, dB], in time order, and the next one.
var _cues: Array = []
var _next_cue := 0
var _cue_voices: Array[AudioStreamPlayer] = []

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
	# The player's own athlete, drawn live over the film (intro_atleta.gd).
	_athlete = ATHLETE.new()
	_athlete.visible = false
	_root.add_child(_athlete)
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
	if _athlete != null and _video.is_playing() and _cover.color.a < 1.0:
		_athlete.show_frame(floori(_video.stream_position * FILM_FPS))
		_athlete.visible = _athlete.ready_to_play()
	if _leaving or _title_shown or not _video.is_playing():
		return
	_play_cues(_video.stream_position)
	if _video.stream_position >= TITLE_AT:
		_show_title()

## The film's cues in time order: CUES and a whoosh into every cut.
static func cue_times() -> Array:
	var cues: Array = []
	for cue in CUES:
		cues.append([float(cue[0]) / FILM_FPS, String(cue[1]), float(cue[2])])
	for cut in range(1, SPORTS.size()):
		cues.append([cut * CUT_FRAMES / FILM_FPS - WHOOSH_PEAK, WHOOSH, WHOOSH_DB])
	cues.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	return cues

## Plays every cue reached by the film at [param at] (s) once; one
## already more than CUE_LATE behind is passed over.
func _play_cues(at: float) -> void:
	if _cues.is_empty():
		_cues = cue_times()
	while _next_cue < _cues.size() and float(_cues[_next_cue][0]) <= at:
		var cue: Array = _cues[_next_cue]
		_next_cue += 1
		if at - float(cue[0]) <= CUE_LATE:
			_play_cue(load(String(cue[1])), float(cue[2]))

func _play_cue(stream: AudioStream, volume_db: float) -> void:
	if stream == null or DisplayServer.get_name() == "headless":
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.bus = "sfx" if AudioServer.get_bus_index("sfx") >= 0 else "Master"
	add_child(voice)
	_cue_voices.append(voice)
	voice.finished.connect(func():
		_cue_voices.erase(voice)
		voice.queue_free())
	voice.play()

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
	if _athlete != null:
		_athlete.position = _video.position
		_athlete.size = _video.size
	if _title_layout == null: return
	_title_layout.position = _video.position
	_title_layout.size = _video.size
	_card_athlete.position = _video.position
	_card_athlete.size = _video.size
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

# ---------------------------------------------------- title impact layer ---
func _build_hud() -> void:
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.clip_contents = true
	_root.add_child(_hud)
	# Speed lines that burst from the center when the title lands.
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

func _draw_streaks() -> void:
	if _streak_power <= 0.0:
		return
	var area := _streaks.size
	var c := area * 0.5
	var reach := area.length() * 0.6
	# Fixed pseudo-random spokes, so every title draws the same burst.
	var r := 7
	for i in 46:
		r = (r * 1103515245 + 12345) & 0x7fffffff
		var dir := Vector2.from_angle(TAU * float(r % 1000) / 1000.0)
		var inner := reach * (0.42 + 0.3 * float((r >> 10) % 100) / 100.0)
		var width := float(_px(3 + (r >> 4) % 6))
		_streaks.draw_line(c + dir * inner, c + dir * reach, Color(1, 1, 1, 0.5 * _streak_power), width, true)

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
	# The beach is rendered without its spiker: the player's own athlete is
	# drawn over it in the spike (tools/cinema/titulo_still.gd atleta).
	_card_athlete = ATHLETE.new()
	_card_athlete.track_path = CARD_TRACK
	_end_card.add_child(_card_athlete)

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

	# The six sports of the film, as chips, in its order.
	_sports = HBoxContainer.new()
	_sports.alignment = BoxContainer.ALIGNMENT_CENTER
	_sports.add_theme_constant_override("separation", 8)
	for stage in SPORTS:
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
	_end_card.modulate.a = 0
	_end_card.show()
	_card_athlete.show_frame(0)
	_athlete.hide()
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
			chip.create_tween().tween_property(chip, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
		tween.tween_interval(0.09)
	tween.tween_property(_play, "modulate:a", 1.0, 0.2)
	tween.tween_callback(_pulse_play)
	for button in _end_card.find_children("*", "Button", true, false):
		button.grab_focus.call_deferred()

func _title_impact() -> void:
	_play_cue(load(TITLE_BOOM), -4.0)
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
	# Silent: the film's voice says "Recanto Sports" on this very beat.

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
	for voice in _cue_voices:
		fade.tween_property(voice, "volume_db", -80.0, 0.25)
	await fade.finished
	_video.stop()
	Engine.set_meta("recanto_entered", true)
	GameConfig.goto_scene(MENU)
