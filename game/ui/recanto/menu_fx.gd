extends RefCounted
## Game-feel helpers for the Recanto menus: button juice (hover pop + sounds),
## the diagonal curtain used between screens, sport-style skewed buttons and
## small one-shot effects (confetti, floating "+N" numbers, count-up labels).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const SFX_HOVER := preload("res://game/sfx/Ui/cozy/Actions/Highlight_14.ogg")
const SFX_PRESS := preload("res://game/sfx/Ui/cozy/Actions/Button_Pressed_10.ogg")
const SFX_BACK := preload("res://game/sfx/Ui/cozy/Actions/Cancel_08.ogg")
const SFX_WHOOSH := preload("res://game/sfx/Ui/cozy/Menus/Transition_03.ogg")
const SFX_REWARD := preload("res://game/sfx/Ui/cozy/Currency/Purchase_04.ogg")
const SFX_LEVEL := preload("res://game/sfx/Ui/cozy/Positive/Level_Up_03.ogg")
const SFX_SUCCESS := preload("res://game/sfx/Ui/cozy/Positive/Success_06.ogg")
const CONFETTI := [VISUAL.CORAL, VISUAL.YELLOW, VISUAL.MINT, VISUAL.LAVENDER, VISUAL.CREAM]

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
	var center := func(): button.pivot_offset = button.size * 0.5
	button.resized.connect(center)
	center.call()
	var to := func(target: float, time: float):
		if not button.is_inside_tree():
			return
		var tween := button.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	button.button_down.connect(func(): to.call(0.95, 0.06))
	button.button_up.connect(func(): to.call(grow if button.is_hovered() or button.has_focus() else 1.0, 0.18))
	button.pressed.connect(func(): play(button, SFX_PRESS, -8.0))

## Sporty slanted style: solid accent fill, dark ink, chunky display font.
static func sport_button(button: Button, accent: Color, pixels: int, solid := true) -> void:
	var fill := accent if solid else Color(VISUAL.PANEL, 0.92)
	var ink := VISUAL.NIGHT if solid else VISUAL.CREAM
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.skew = Vector2(-0.16, 0)
		style.set_corner_radius_all(6)
		style.content_margin_left = 26
		style.content_margin_right = 26
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		match state:
			"normal", "disabled":
				style.bg_color = fill if state == "normal" else VISUAL.PANEL
				style.border_width_bottom = 5
				style.border_color = accent.darkened(0.45) if solid else accent
				if not solid:
					style.border_width_left = 2
			"hover", "hover_pressed":
				style.bg_color = fill.lightened(0.16)
				style.border_width_bottom = 5
				style.border_color = VISUAL.CREAM
				style.shadow_color = Color(accent, 0.45)
				style.shadow_size = 14
			"pressed":
				style.bg_color = fill.darkened(0.12)
				style.border_width_top = 4
				style.border_color = accent.darkened(0.45)
			"focus":
				style.bg_color = Color.TRANSPARENT
				style.set_border_width_all(3)
				style.border_color = VISUAL.CREAM
				style.draw_center = false
		button.add_theme_stylebox_override(state, style)
	button.add_theme_font_override("font", VISUAL.DISPLAY)
	button.add_theme_font_size_override("font_size", pixels)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", VISUAL.MUTED)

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

## Entrance for a page: children of [param box] pop in one after another.
static func stagger_in(box: Control, delay := 0.05) -> void:
	var i := 0
	for child in box.get_children():
		if not child is CanvasItem or not (child as CanvasItem).visible:
			continue
		var item := child as CanvasItem
		item.modulate.a = 0.0
		var tween := item.create_tween()
		tween.tween_interval(0.06 + i * delay)
		tween.tween_property(item, "modulate:a", 1.0, 0.18)
		if item is Control:
			var control := item as Control
			var base_x := control.position.x
			control.position.x = base_x - 26.0
			tween.parallel().tween_property(control, "position:x", base_x, 0.28)\
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


## Diagonal curtain drawn over the whole screen. progress 0 → 1 covers the
## screen with slanted colored bands from the left, 1 → 2 uncovers to the right.
class Curtain extends Control:
	var progress := 0.0:
		set(value):
			progress = value
			queue_redraw()
	var bands: Array[Color] = [VISUAL.CORAL, VISUAL.YELLOW, VISUAL.MINT, VISUAL.NIGHT]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if progress <= 0.0 or progress >= 2.0:
			return
		var w := size.x
		var h := size.y
		var slant := h * 0.42
		var span := w + slant * 2.0
		var n := bands.size()
		# Bands are drawn in order, so the night band (last) sits on top: while
		# covering, the colored bands run ahead of it; while uncovering, it leaves
		# first and the colored bands trail behind.
		for i in n:
			var lead := w + slant
			var tail := -slant * 2.0
			if progress <= 1.0:
				var start := 0.09 * i
				var t := clampf((progress - start) / (1.0 - start), 0.0, 1.0)
				lead = -slant + span * (1.0 - pow(1.0 - t, 3.0))
			else:
				var start := 0.09 * (n - 1 - i)
				var t := clampf((progress - 1.0 - start) / (1.0 - start), 0.0, 1.0)
				tail = -slant * 2.0 + (span + slant) * t * t * (3.0 - 2.0 * t)
			if lead <= tail:
				continue
			draw_colored_polygon(PackedVector2Array([
				Vector2(tail + slant, 0), Vector2(lead + slant, 0),
				Vector2(lead, h), Vector2(tail, h)]), bands[i])
