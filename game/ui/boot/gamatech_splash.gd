extends Control
## The company's opening, before the game's own intro: the Gamatech logo on
## its charcoal background with its sound logo (docs/identidade-visual,
## "Marca Gamatech"; the brand manual is docs/identidade-visual/gamatech/).
##
## The logo comes in by parts, each layer the original drawing (the same
## paths and viewBox as gamatech-transparente.svg, never stretched, turned
## or recolored): the G symbol fades in, the green separator grows from its
## middle, GAMA then TECH slide in, a faint green diagonal crosses behind
## (the symbol's cut), then all fades out into the game's intro
## (sports_intro.tscn). About 4 s with the sound (gamatech/vinheta.ogg,
## tools/gerar_vinheta_gamatech.gd); any key, click or button skips it.
## With "reduzir movimento" on, the parts only fade.

const NEXT := "res://game/ui/recanto/sports_intro.tscn"
const PARTS := "res://game/ui/boot/gamatech/"
const SOUND := preload("res://game/ui/boot/gamatech/vinheta.ogg")
## The brand's colors (GAMATECH manual, section 3).
const CHARCOAL := Color("#09090b")
const GREEN := Color("#16ed00")
## The logo's share of the screen width, never under the manual's 200 px.
const LOGO_SHARE := 0.62
const LOGO_MIN_WIDTH := 200.0
## Seconds: when each part arrives, and when everything leaves.
const SYMBOL_AT := 0.30
const SEPARATOR_AT := 0.85
const GAMA_AT := 1.10
const TECH_AT := 1.35
const SWEEP_AT := 1.55
const LEAVE_AT := 3.45
const FADE := 0.25
## Input waits this long before it may skip (a key held from launch).
const SKIP_AFTER := 0.35

var _logo: Control
var _layers := {}
var _sweep: ColorRect
var _sound: AudioStreamPlayer
var _time := 0.0
var _leaving := false
var _still := false

func _ready() -> void:
	preload("res://game/avatar/avatar_look.gd").preload_body_async()
	if "--dev" in LaunchGate.dev_args():
		set_process(false)
		set_process_input(false)
		get_tree().change_scene_to_file.call_deferred("res://game/ui/menu.tscn")
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var root := get_tree().root
	_still = root.has_node("GameConfig") and bool(root.get_node("GameConfig").get("reduce_motion"))
	var back := ColorRect.new()
	back.color = CHARCOAL
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_sweep = ColorRect.new()
	_sweep.color = Color(GREEN, 0.0)
	_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sweep)
	_logo = Control.new()
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	for part in ["simbolo", "separador", "gama", "tech"]:
		var layer := TextureRect.new()
		layer.texture = load(PARTS + part + ".svg") as Texture2D
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.modulate.a = 0.0
		_logo.add_child(layer)
		_layers[part] = layer
	_sound = AudioStreamPlayer.new()
	_sound.stream = SOUND
	_sound.bus = "music" if AudioServer.get_bus_index("music") >= 0 else "Master"
	add_child(_sound)
	resized.connect(_fit)
	_fit()
	_play()

## The logo centered, LOGO_SHARE of the width (the drawing's own 3:1 frame).
func _fit() -> void:
	var screen := size if size != Vector2.ZERO else get_viewport_rect().size
	var width := maxf(screen.x * LOGO_SHARE, LOGO_MIN_WIDTH)
	var frame := Vector2(width, width * 704.0 / 2112.0)
	_logo.position = (screen - frame) * 0.5
	_logo.size = frame
	for part in _layers:
		var layer: TextureRect = _layers[part]
		layer.size = frame
		layer.pivot_offset = frame * 0.5
	_sweep.size = Vector2(screen.x * 0.08, screen.y * 1.6)
	_sweep.pivot_offset = _sweep.size * 0.5
	_sweep.rotation = deg_to_rad(28.0)

func _play() -> void:
	if DisplayServer.get_name() != "headless":
		_sound.play()
	var symbol: TextureRect = _layers.simbolo
	var separator: TextureRect = _layers.separador
	var gama: TextureRect = _layers.gama
	var tech: TextureRect = _layers.tech
	var shift := 0.0 if _still else _logo.size.x * 0.03
	symbol.scale = Vector2.ONE * (1.0 if _still else 0.94)
	separator.scale = Vector2(1.0, 1.0 if _still else 0.0)
	gama.position.x = -shift
	tech.position.x = -shift
	var show := create_tween().set_parallel()
	show.tween_property(symbol, "modulate:a", 1.0, 0.45).set_delay(SYMBOL_AT)
	show.tween_property(symbol, "scale", Vector2.ONE, 0.6).set_delay(SYMBOL_AT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	show.tween_property(separator, "modulate:a", 1.0, 0.15).set_delay(SEPARATOR_AT)
	show.tween_property(separator, "scale:y", 1.0, 0.25).set_delay(SEPARATOR_AT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for part in [[gama, GAMA_AT], [tech, TECH_AT]]:
		var layer: TextureRect = part[0]
		show.tween_property(layer, "modulate:a", 1.0, 0.25).set_delay(part[1])
		show.tween_property(layer, "position:x", 0.0, 0.25).set_delay(part[1]).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not _still:
		# A faint green cut crossing behind the logo, once.
		var screen := size if size != Vector2.ZERO else get_viewport_rect().size
		_sweep.position = Vector2(-_sweep.size.x * 2.0, (screen.y - _sweep.size.y) * 0.5)
		show.tween_property(_sweep, "color:a", 0.10, 0.15).set_delay(SWEEP_AT)
		show.tween_property(_sweep, "position:x", screen.x + _sweep.size.x, 0.9).set_delay(SWEEP_AT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		show.tween_property(_sweep, "color:a", 0.0, 0.2).set_delay(SWEEP_AT + 0.7)
	get_tree().create_timer(LEAVE_AT).timeout.connect(_leave)

func _process(delta: float) -> void:
	_time += delta

func _input(event: InputEvent) -> void:
	if _time < SKIP_AFTER or _leaving:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		_leave()

## Everything fades to the charcoal, the sound eases out, then the intro.
func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var out := create_tween().set_parallel()
	out.tween_property(_logo, "modulate:a", 0.0, FADE * 2.0)
	for part in _layers:
		out.tween_property(_layers[part], "position:x", 0.0, FADE)
	out.tween_property(_sound, "volume_db", -40.0, FADE * 2.0)
	out.chain().tween_callback(func(): get_tree().change_scene_to_file(NEXT))
