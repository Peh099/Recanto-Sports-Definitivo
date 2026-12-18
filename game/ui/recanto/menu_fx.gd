extends RefCounted
## Game-feel helpers for the Recanto menus: button juice (hover pop + sounds),
## the fade used between screens, sport-style skewed buttons and
## small one-shot effects (confetti, floating "+N" numbers, count-up labels).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const SFX_HOVER := preload("res://game/sfx/Ui/cozy/Actions/Highlight_14.ogg")
const SFX_PRESS := preload("res://game/sfx/Ui/cozy/Actions/Button_Pressed_10.ogg")
const SFX_BACK := preload("res://game/sfx/Ui/cozy/Actions/Cancel_08.ogg")
const SFX_WHOOSH := preload("res://game/sfx/Ui/cozy/Menus/Transition_03.ogg")
const SFX_REWARD := preload("res://game/sfx/Ui/cozy/Currency/Purchase_04.ogg")
const SFX_LEVEL := preload("res://game/sfx/Ui/cozy/Positive/Level_Up_03.ogg")
const SFX_SUCCESS := preload("res://game/sfx/Ui/cozy/Positive/Success_06.ogg")
const CONFETTI := [VISUAL.CORAL, VISUAL.MINT, VISUAL.LAVENDER, VISUAL.YELLOW, VISUAL.CYAN, VISUAL.GOLF]

## Plays a UI sound on the "sfx" bus; the player frees itself.
static func play(owner: Node, stream: AudioStream, volume_db := -4.0, pitch := 1.0) -> void:
	if owner == null or not owner.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = "sfx" if AudioServer.get_bus_index("sfx") >= 0 else "Master"
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	owner.get_tree().root.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

## Hover/focus pop, press squash and sounds for any button.
static func juice(button: BaseButton, grow := 1.05) -> void:
	if button.has_meta("juiced"):
		return
	button.set_meta("juiced", true)
	grow = minf(grow, 1.018)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var center := func(): button.pivot_offset = button.size * 0.5
	button.resized.connect(center)
	center.call()
	var to := func(target: float, time: float):
		if not button.is_inside_tree():
			return
		var tween := button.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "scale", Vector2.ONE * target, time)
	var enter := func():
		if button.disabled:
			return
		to.call(grow, 0.16)
		play(button, SFX_HOVER, -14.0, randf_range(0.96, 1.06))
	button.mouse_entered.connect(enter)
	button.focus_entered.connect(func():
		if not button.is_hovered():
			enter.call())
	button.mouse_exited.connect(func():
		if not button.has_focus():
			to.call(1.0, 0.14))
	button.focus_exited.connect(func():
		if not button.is_hovered():
			to.call(1.0, 0.14))
	button.button_down.connect(func(): to.call(0.98, 0.06))
	button.button_up.connect(func(): to.call(grow if button.is_hovered() or button.has_focus() else 1.0, 0.18))
	button.pressed.connect(func(): play(button, SFX_PRESS, -8.0))

## Sleek Vidro & Pista athletic button: translucent smoked glass or luminous solid fill.
static func sport_button(button: Button, accent: Color, pixels: int, solid := true) -> void:
	var fill := accent if solid else Color(VISUAL.PANEL, 0.78)
	var ink := VISUAL.ACTION_INK if solid else VISUAL.CREAM
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.skew = Vector2(-0.025, 0)
		style.set_corner_radius_all(8)
		style.content_margin_left = 24
		style.content_margin_right = 24
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		match state:
			"normal", "disabled":
				style.bg_color = fill if state == "normal" else Color(VISUAL.PANEL, 0.55)
				style.set_border_width_all(1)
				style.border_color = Color(accent.lightened(0.2), 0.75) if solid else Color(accent, 0.55)
				if not solid:
					style.border_width_left = 3
				else:
					style.shadow_color = Color(Color.BLACK, 0.25)
					style.shadow_size = 5
			"hover", "hover_pressed":
				style.bg_color = fill.lightened(0.12) if solid else Color(VISUAL.HOVER_BG, 0.92)
				style.set_border_width_all(1)
				style.border_color = VISUAL.CREAM if solid else accent
				if not solid:
					style.border_width_left = 3
				style.shadow_color = Color(Color.BLACK, 0.30)
				style.shadow_size = 6
			"pressed":
				style.bg_color = fill.darkened(0.12) if solid else VISUAL.PRESSED_BG
				style.set_border_width_all(1)
				style.border_color = accent
			"focus":
				style.bg_color = Color.TRANSPARENT
				style.set_border_width_all(2)
				style.border_color = VISUAL.FOCUS
				style.shadow_size = 0
				style.draw_center = false
		button.add_theme_stylebox_override(state, style)
	button.add_theme_font_override("font", VISUAL.DISPLAY)
	button.add_theme_font_size_override("font_size", VISUAL.fit_size(pixels, VISUAL.DISPLAY))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", VISUAL.MUTED)
	if not solid:
		button.add_theme_color_override("font_outline_color", Color(VISUAL.NIGHT, 0.65))
		button.add_theme_constant_override("outline_size", 2)

## Burst of confetti at a point of [param parent] (a Control or CanvasLayer).
static func confetti(parent: Node, at: Vector2, amount := 90, speed := 620.0) -> void:
	var burst := CPUParticles2D.new()
	burst.position = at
	burst.amount = amount
	burst.one_shot = true
	burst.explosiveness = 0.96
	burst.lifetime = 1.8
	burst.direction = Vector2.UP
	burst.spread = 75.0
	burst.initial_velocity_min = speed * 0.45
	burst.initial_velocity_max = speed
	burst.gravity = Vector2(0, 980)
	burst.damping_min = 40.0
	burst.damping_max = 120.0
	burst.angular_velocity_min = -540.0
	burst.angular_velocity_max = 540.0
	burst.angle_min = 0.0
	burst.angle_max = 360.0
	burst.scale_amount_min = 7.0
	burst.scale_amount_max = 14.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	ramp.colors = PackedColorArray(CONFETTI)
	burst.color_initial_ramp = ramp
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.75, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	burst.color_ramp = fade
	parent.add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)

## A "+N" label that rises from [param from] toward [param to] and fades.
static func float_text(parent: Control, text: String, from: Vector2, to: Vector2, tint := VISUAL.YELLOW) -> void:
	var label := VISUAL.label(text, 34, tint, VISUAL.DISPLAY)
	label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.top_level = true
	parent.add_child(label)
	label.position = from
	label.scale = Vector2.ONE * 0.4
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE * 1.15, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position", to, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(label, "scale", Vector2.ONE * 0.6, 0.65)
	tween.tween_property(label, "modulate:a", 0.0, 0.12)
	tween.tween_callback(label.queue_free)

## Counts a label from one integer to another with a format like "%d".
static func count_up(label: Label, from: int, to: int, time: float, format := "%d") -> void:
	var tween := label.create_tween()
	tween.tween_method(func(v: float): label.text = format % roundi(v), float(from), float(to), time)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## True when the player asked for still menus (Sistema → Vídeo → "menos
## movimento nos menus", GameConfig.reduce_motion): no backdrop drift, no
## specks of light, no entrances, no card motion, no celebrations.
static func calm() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var config: Node = tree.root.get_node_or_null("GameConfig") if tree != null else null
	return config != null and bool(config.get("reduce_motion"))

## A tilt (degrees) for [param button] on hover/focus, on top of juice()'s
## pop: big cards lean a little toward the player.
static func tilt(button: BaseButton, degrees := 1.6) -> void:
	degrees = minf(degrees, 0.5)
	var lean := func(on: bool):
		if not button.is_inside_tree() or calm():
			return
		var tween := button.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "rotation_degrees", -degrees if on else 0.0, 0.2)
	button.mouse_entered.connect(func(): lean.call(true))
	button.focus_entered.connect(func(): lean.call(true))
	button.mouse_exited.connect(func():
		if not button.has_focus():
			lean.call(false))
	button.focus_exited.connect(func():
		if not button.is_hovered():
			lean.call(false))

## The art of a card breathes while idle (a slow zoom, each card on its own
## beat) and zooms in while [param button] is hovered or focused.
## [param art] must not be laid out by a container while it moves.
static func living_art(button: BaseButton, art: Control, hover_zoom := 1.1) -> void:
	hover_zoom = minf(hover_zoom, 1.035)
	var center := func(): art.pivot_offset = art.size * 0.5
	art.resized.connect(center)
	center.call()
	var beat := randf_range(2.6, 3.6)
	var idle := func():
		if not art.is_inside_tree() or calm():
			return
		var old: Variant = art.get_meta("idle_tween") if art.has_meta("idle_tween") else null
		if old is Tween:
			(old as Tween).kill()
		var tween := art.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(art, "scale", Vector2.ONE * 1.01, beat)
		tween.tween_property(art, "scale", Vector2.ONE, beat)
		art.set_meta("idle_tween", tween)
	var zoom := func(on: bool):
		if not art.is_inside_tree() or calm():
			return
		var old: Variant = art.get_meta("idle_tween") if art.has_meta("idle_tween") else null
		if old is Tween:
			(old as Tween).kill()
		var tween := art.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(art, "scale", Vector2.ONE * (hover_zoom if on else 1.0), 0.28)
		if not on:
			tween.tween_callback(idle)
	art.ready.connect(func(): (func(): idle.call()).call_deferred(), CONNECT_ONE_SHOT)
	if art.is_inside_tree():
		idle.call_deferred()
	button.mouse_entered.connect(func(): zoom.call(true))
	button.focus_entered.connect(func(): zoom.call(true))
	button.mouse_exited.connect(func():
		if not button.has_focus():
			zoom.call(false))
	button.focus_exited.connect(func():
		if not button.is_hovered():
			zoom.call(false))

## Items of a page come in one after the other: each fades in and slides up a
## little. [param content] is the page's content box; rows and grids of
## several items (cards, tiles) bring their items in one by one.
static func stagger_in(content: Control, delay := 0.0) -> void:
	if calm():
		return
	var items: Array[Control] = []
	_entry_items(content, items, 0)
	if not content.is_inside_tree() or items.is_empty():
		return
	# Dense screens (controls tables, olympiad setup) fade in together quickly
	# instead of leaving half the page invisible for over a second.
	if items.size() > 10:
		if content.has_meta("_stagger_tw"):
			var prev: Tween = content.get_meta("_stagger_tw")
			if prev != null and prev.is_valid():
				prev.kill()
		content.modulate.a = 0.0
		var tw := content.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(content, "modulate:a", 1.0, 0.18).set_delay(delay)
		content.set_meta("_stagger_tw", tw)
		return
	for item in items:
		if item.has_meta("_stagger_tw"):
			var old: Tween = item.get_meta("_stagger_tw")
			if old != null and old.is_valid():
				old.kill()
		item.modulate.a = 0.0
	# One frame for the containers to lay the page out first.
	await content.get_tree().process_frame
	for i in items.size():
		var item := items[i]
		if not is_instance_valid(item) or not item.is_inside_tree():
			continue
		var end := item.position
		item.position = end + Vector2(0, 14)
		var tween := item.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var at := delay + minf(i * 0.032, 0.24)
		tween.tween_property(item, "position", end, 0.24).set_delay(at)
		tween.tween_property(item, "modulate:a", 1.0, 0.20).set_delay(at)
		item.set_meta("_stagger_tw", tween)

static func _entry_items(node: Control, out: Array[Control], depth: int) -> void:
	for child in node.get_children():
		if not child is Control or not (child as Control).visible or out.size() >= 24:
			continue
		var control := child as Control
		var row := control is BoxContainer or control is GridContainer
		var visible_children := control.get_children().filter(func(c): return c is Control and c.visible).size()
		if row and depth < 2 and visible_children >= 2:
			_entry_items(control, out, depth + 1)
		else:
			out.append(control)


## The menu's background art, alive: a slow zoom and drift that never shows the
## edges (Ken Burns), and a crossfade when [member texture] changes. The art is
## graded as it is drawn (GRADE): a little more colour and contrast, and a
## warm late-sun glow from the top, so a dimmed page still looks lit.
class LiveBackdrop extends Control:
	const GRADE := """shader_type canvas_item;
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float glow = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.78, 0.52);
uniform vec2 glow_at = vec2(0.6, 0.0);
void fragment() {
	vec4 c = COLOR;
	vec3 col = c.rgb;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, saturation);
	col = (col - 0.5) * contrast + 0.5;
	float sun = glow * (1.0 - smoothstep(0.0, 0.95, distance(UV * vec2(1.6, 1.0), glow_at * vec2(1.6, 1.0))));
	col = 1.0 - (1.0 - clamp(col, 0.0, 1.0)) * (1.0 - glow_color * sun);
	COLOR = vec4(col, c.a);
}"""
	## The grade: GRADE's colour, contrast and sun glow.
	const SATURATION := 1.16
	const CONTRAST := 1.06
	const GLOW := 0.3
	var texture: Texture2D:
		set(value):
			_swap(value)
		get:
			return _now.texture
	## Drawn over the art in step with it (the same zoom and drift): the
	## player's avatar in a sport's arena (atleta_no_fundo.gd), or null.
	var figure: Texture2D:
		set(value):
			_set_figure(value)
		get:
			return _figure.texture
	var _now := TextureRect.new()
	var _old := TextureRect.new()
	var _figure := TextureRect.new()
	var _time := randf() * 100.0
	var _fade: Tween
	var _figure_fade: Tween

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		clip_contents = true
		for layer in [_now, _old, _figure]:
			layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			layer.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(layer)
		var shader := Shader.new()
		shader.code = GRADE
		var grade := ShaderMaterial.new()
		grade.shader = shader
		grade.set_shader_parameter("saturation", SATURATION)
		grade.set_shader_parameter("contrast", CONTRAST)
		grade.set_shader_parameter("glow", GLOW)
		_now.material = grade
		_old.material = grade
		_old.modulate.a = 0.0
		_figure.modulate.a = 0.0

	func _set_figure(value: Texture2D) -> void:
		if value == _figure.texture and (value == null or _figure.modulate.a > 0.0):
			return
		if _figure_fade != null:
			_figure_fade.kill()
		if value != null:
			_figure.texture = value
		if not is_inside_tree():
			_figure.modulate.a = 1.0 if value != null else 0.0
			return
		_figure_fade = create_tween()
		_figure_fade.tween_property(_figure, "modulate:a", 1.0 if value != null else 0.0, 0.5).set_trans(Tween.TRANS_SINE)

	func _swap(value: Texture2D) -> void:
		if value == _now.texture:
			return
		_old.texture = _now.texture
		_old.modulate.a = 1.0 if _old.texture != null else 0.0
		_now.texture = value
		if _fade != null:
			_fade.kill()
		if is_inside_tree():
			_fade = create_tween()
			_fade.tween_property(_old, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE)

	func _process(delta: float) -> void:
		var still: bool = (Engine.get_main_loop() as SceneTree).root.get_node("GameConfig").get("reduce_motion")
		if not still:
			_time += delta
		var zoom := 1.0 if still else 1.07 + 0.035 * sin(_time * 0.11)
		var drift := Vector2.ZERO if still else Vector2(sin(_time * 0.07), cos(_time * 0.053)) * size * 0.012
		for layer in [_now, _old, _figure]:
			layer.size = size * zoom
			layer.position = (size - layer.size) * 0.5 + drift


## Specks of light drifting up in front of the background, like dust in the
## late sun over the court. Behind the pages; never takes the mouse.
class Motes extends Control:
	const COUNT := 46
	var _motes: Array = []

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _ready() -> void:
		for i in COUNT:
			_motes.append(_spawn(true))

	func _spawn(anywhere: bool) -> Dictionary:
		var box := size if size != Vector2.ZERO else Vector2(1280, 720)
		return {"x": randf() * box.x, "y": randf() * box.y if anywhere else box.y + 10.0,
			"speed": randf_range(7.0, 22.0), "radius": randf_range(1.0, 2.8), "phase": randf() * TAU,
			"sway": randf_range(6.0, 18.0), "alpha": randf_range(0.10, 0.32),
			"warm": randf() < 0.55}

	func _process(delta: float) -> void:
		# Hidden while the player asked for still menus.
		visible = not bool((Engine.get_main_loop() as SceneTree).root.get_node("GameConfig").get("reduce_motion"))
		if not visible:
			return
		for i in _motes.size():
			var mote: Dictionary = _motes[i]
			mote.y -= mote.speed * delta
			mote.phase += delta * 0.6
			if mote.y < -10.0:
				_motes[i] = _spawn(false)
		queue_redraw()

	func _draw() -> void:
		for mote in _motes:
			var at := Vector2(mote.x + sin(mote.phase) * mote.sway, mote.y)
			var tint: Color = VISUAL.YELLOW if mote.warm else VISUAL.CREAM
			# Fades in near the bottom and out near the top.
			var height := clampf(mote.y / maxf(size.y, 1.0), 0.0, 1.0)
			var alpha: float = mote.alpha * smoothstep(0.0, 0.25, height) * smoothstep(1.0, 0.8, height)
			draw_circle(at, mote.radius * 2.6, Color(tint, alpha * 0.25))
			draw_circle(at, mote.radius, Color(tint, alpha))


## Progress 0 → 1 fades to navy, then 1 → 2 reveals the next screen.
class Curtain extends Control:
	var progress := 0.0:
		set(value):
			progress = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var opacity := clampf(1.0 - absf(progress - 1.0), 0.0, 1.0)
		if opacity <= 0.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(VISUAL.NIGHT, opacity))
		var court_ink := Color(VISUAL.YELLOW, 0.11 * pow(opacity, 5.0))
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.055
		draw_arc(center, radius, 0.0, TAU, 64, court_ink, 1.3, true)
		draw_line(center - Vector2(radius * 1.65, 0.0), center + Vector2(radius * 1.65, 0.0), court_ink, 1.3, true)
