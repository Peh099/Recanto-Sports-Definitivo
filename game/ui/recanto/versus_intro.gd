extends CanvasLayer
## Pre-match presentation shared by basketball, tennis and volleyball.
##
## Both teams side by side, every athlete rendered in 3D with their own look
## (idle animation), a name plate with a VOCÊ / CPU / LAN / P2 tag and a short
## detail line, the sport and match details on top, a "VS" slam and a
## 3, 2, 1, VALENDO! countdown. Emits [signal finished] when play may start.
##
## The match keeps its simulation on hold until then. On LAN every machine
## shows it for the same fixed time (not skippable), so nobody drifts apart.
##
## Usage:
##   var intro := VERSUS.play(self, {
##       "sport": "basquete",                    # "basquete" | "tenis" | "volei" | "futebol" | "golfe" | "sinuca"
##       "details": ["3x3", "Quadra Urbana", "5 min"],
##       "skippable": true,
##       "teams": [
##           {"label": "CASA", "color": VISUAL.CORAL, "athletes": [
##               {"name": "Pedrao", "look": {...}, "tag": "VOCÊ", "info": "NV 2"}]},
##           {"label": "VISITANTE", "color": VISUAL.MINT, "athletes": [...]},
##       ]})
##   await intro.finished

signal finished

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
const SPORTS := {"basquete": ["BASQUETE", VISUAL.CORAL], "tenis": ["TÊNIS", VISUAL.MINT], "volei": ["VÔLEI", VISUAL.LAVENDER], "futebol": ["FUTEBOL", VISUAL.YELLOW], "golfe": ["GOLFE", VISUAL.GOLF], "sinuca": ["SINUCA", VISUAL.CYAN]}
const TAGS := {"VOCÊ": VISUAL.YELLOW, "P2": VISUAL.YELLOW, "LAN": VISUAL.MINT, "CPU": VISUAL.MUTED}
## Seconds of each beat; the whole presentation lasts DURATION.
const DURATION := 3.5
const VS_AT := 0.35
const COUNT_AT := [1.5, 2.0, 2.5]
const GO_AT := 3.0
## Orthographic height of each team's 3D window, in metres.
const VIEW_HEIGHT := 2.45

var setup: Dictionary = {}
var _clock := 0.0
var _done := false
var _skipping := false
var _waiting_transition := false
var _root: Control
var _panels: Array[Control] = []
var _viewports: Array[SubViewport] = []
var _actors: Array = []          ## per team: Array of Node3D
var _motions: Array = []         ## per team: Array of motion objects
var _plates: Array = []          ## per team: Array of Control
var _vs: Label
var _count: Label
var _flash: ColorRect
var _beats := {}


## The player's athlete name (single profile), or "Você".
static func player_name() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root.has_node("ProfileStore"):
		var profile = tree.root.get_node("ProfileStore").call("active")
		if profile != null and not String(profile.name).is_empty():
			return String(profile.name)
	return "Você"

## A short build description from a look: "Alto · Porte forte".
static func physique(look: Dictionary) -> String:
	var height := float(look.get("height", 0.0))
	var weight := float(look.get("weight", 0.0))
	var tall := "Alto" if height >= 0.2 else ("Baixo" if height <= -0.2 else "Estatura média")
	var build := "Porte forte" if weight >= 0.2 else ("Porte esguio" if weight <= -0.2 else "Porte atlético")
	return "%s · %s" % [tall, build]

## Shows the presentation over [param host] and returns it (await finished).
static func play(host: Node, data: Dictionary) -> CanvasLayer:
	var intro: CanvasLayer = load("res://game/ui/recanto/versus_intro.gd").new()
	intro.setup = data
	host.add_child(intro)
	return intro


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = VISUAL.build()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := Control.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.draw.connect(_draw_backdrop.bind(backdrop))
	_root.add_child(backdrop)
	var teams: Array = setup.get("teams", [])
	for side in teams.size():
		_build_team(side, teams[side])
	_build_header()
	_vs = _big("VS", 150, VISUAL.YELLOW)
	_count = _big("", 170, VISUAL.CREAM)
	if bool(setup.get("skippable", false)):
		var hint := VISUAL.label("Pressione qualquer tecla para pular", 15, Color(VISUAL.CREAM, 0.6))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		hint.offset_left = -300
		hint.offset_right = 300
		hint.offset_top = -40
		hint.offset_bottom = -14
		_root.add_child(hint)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_flash)
	_root.modulate.a = 0.0
	if GameConfig.transitioning:
		_waiting_transition = true
		_root.visible = false
		GameConfig.transition_finished.connect(_begin_presentation, CONNECT_ONE_SHOT)
	else:
		_begin_presentation()

func _begin_presentation() -> void:
	if _done or not is_inside_tree():
		return
	_waiting_transition = false
	_root.visible = true
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.14 if GameConfig.reduce_motion else 0.18)
	FX.play(self, FX.SFX_WHOOSH, -8.0)


# ---------------------------------------------------------------- building ---
func _draw_backdrop(canvas: Control) -> void:
	var size := canvas.size
	canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(VISUAL.NIGHT, 0.94))
	var teams: Array = setup.get("teams", [])
	var slant := size.y * 0.12
	for side in teams.size():
		var tint: Color = teams[side].get("color", VISUAL.CREAM)
		var points := PackedVector2Array([Vector2(0, 0), Vector2(size.x * 0.5 + slant, 0),
			Vector2(size.x * 0.5 - slant, size.y), Vector2(0, size.y)]) if side == 0 else \
			PackedVector2Array([Vector2(size.x * 0.5 + slant, 0), Vector2(size.x, 0),
			Vector2(size.x, size.y), Vector2(size.x * 0.5 - slant, size.y)])
		var colors := PackedColorArray()
		for p in points:
			var toward := absf(p.x - size.x * 0.5) / (size.x * 0.5)
			colors.append(Color(tint, lerpf(0.34, 0.08, toward)))
		canvas.draw_polygon(points, colors)
	canvas.draw_line(Vector2(size.x * 0.5 + slant, 0), Vector2(size.x * 0.5 - slant, size.y), Color(VISUAL.CREAM, 0.85), 6.0, true)

func _build_header() -> void:
	var sport: Array = SPORTS.get(String(setup.get("sport", "")), ["PARTIDA", VISUAL.YELLOW])
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 16)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -600
	bar.offset_right = 600
	bar.offset_top = 22
	bar.offset_bottom = 78
	_root.add_child(bar)
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.skew = Vector2(-0.2, 0)
	style.bg_color = sport[1]
	style.border_width_bottom = 5
	style.border_color = (sport[1] as Color).darkened(0.45)
	style.set_corner_radius_all(6)
	style.content_margin_left = 26
	style.content_margin_right = 26
	chip.add_theme_stylebox_override("panel", style)
	chip.add_child(VISUAL.label(String(sport[0]), 34, VISUAL.NIGHT, VISUAL.DISPLAY))
	bar.add_child(chip)
	var details: Array = setup.get("details", [])
	if not details.is_empty():
		var line := VISUAL.label("  ·  ".join(PackedStringArray(details.map(func(d): return String(d).to_upper()))), 24, VISUAL.CREAM, VISUAL.DISPLAY)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_child(line)
	bar.position.y = -90
	create_tween().tween_property(bar, "position:y", 22.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _build_team(side: int, team: Dictionary) -> void:
	var tint: Color = team.get("color", VISUAL.CREAM)
	var athletes: Array = team.get("athletes", [])
	var panel := VBoxContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_constant_override("separation", 6)
	panel.anchor_left = 0.03 if side == 0 else 0.53
	panel.anchor_right = 0.47 if side == 0 else 0.97
	panel.anchor_top = 0.13
	panel.anchor_bottom = 0.93
	_root.add_child(panel)
	var label := VISUAL.label(String(team.get("label", "")).to_upper(), 40, tint, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	label.add_theme_constant_override("outline_size", 10)
	panel.add_child(label)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(frame)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	viewport.texture_mipmap_bias = -0.35
	frame.add_child(viewport)
	var actors: Array = []
	var motions: Array = []
	_build_stage(viewport, side, athletes, actors, motions)
	var plates := HBoxContainer.new()
	plates.add_theme_constant_override("separation", 8)
	plates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(plates)
	var plate_list: Array = []
	for athlete in athletes:
		var plate := _plate(athlete, tint, athletes.size())
		plates.add_child(plate)
		plate_list.append(plate)
		plate.modulate.a = 0.0
	_panels.append(panel)
	_viewports.append(viewport)
	_actors.append(actors)
	_motions.append(motions)
	_plates.append(plate_list)
	# The team slides in from its own side.
	panel.modulate.a = 0.0
	var away := -1.0 if side == 0 else 1.0
	panel.set_meta("slide", away)

func _build_stage(viewport: SubViewport, side: int, athletes: Array, actors: Array, motions: Array) -> void:
	var stage := Node3D.new()
	viewport.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = VISUAL.CREAM
	world.environment.ambient_light_energy = 0.7
	stage.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, -30 if side == 0 else 30, 0)
	key.light_color = VISUAL.CREAM
	key.light_energy = 1.3
	stage.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 160 if side == 0 else -160, 0)
	var teams: Array = setup.get("teams", [])
	rim.light_color = teams[side].get("color", VISUAL.LAVENDER)
	rim.light_energy = 1.1
	stage.add_child(rim)
	for i in athletes.size():
		var holder := Node3D.new()
		stage.add_child(holder)
		var look: Dictionary = athletes[i].get("look", {})
		var avatar := LOOK.attach(holder, LOOK.clean(look))
		holder.rotation.y = 0.38 if side == 0 else -0.38
		actors.append(holder)
		motions.append(avatar.get_meta("motion") if avatar != null and avatar.has_meta("motion") else null)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_HEIGHT
	stage.add_child(camera)
	camera.position = Vector3(0, 1.02, 6.0)
	camera.look_at(Vector3(0, 1.02, 0))
	camera.make_current()

## [param crowd] is how many plates share the team's width: with more than
## two, the five attributes wrap into rows so every plate stays on screen.
func _plate(athlete: Dictionary, tint: Color, crowd := 1) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.skew = Vector2(-0.12, 0)
	style.bg_color = Color(VISUAL.NIGHT, 0.92)
	style.border_width_top = 4
	style.border_width_bottom = 2
	style.border_color = tint
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	plate.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_child(stack)
	var tag := String(athlete.get("tag", "CPU"))
	var badge := PanelContainer.new()
	var badge_style := VISUAL.surface(TAGS.get(tag, VISUAL.MUTED), 6, 2, Color.TRANSPARENT)
	badge_style.content_margin_left = 7
	badge_style.content_margin_right = 7
	badge.add_theme_stylebox_override("panel", badge_style)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_child(VISUAL.label(tag, 13, VISUAL.NIGHT, VISUAL.DISPLAY))
	stack.add_child(badge)
	# The name takes the plate's full width and trims only when it must.
	var name := VISUAL.label(String(athlete.get("name", "")).to_upper(), 28, VISUAL.CREAM, VISUAL.DISPLAY)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(name)
	var info := String(athlete.get("info", ""))
	if not String(athlete.get("style", "")).is_empty():
		info = String(athlete.style) + ("  ·  " + info if not info.is_empty() else "")
	var stats: Dictionary = athlete.get("stats", {})
	if not stats.is_empty():
		# Athlete card: the five attributes as short colored numbers.
		var card := GridContainer.new()
		card.columns = 5 if crowd <= 2 else (3 if crowd == 3 else 2)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.add_theme_constant_override("h_separation", 8)
		card.add_theme_constant_override("v_separation", 0)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var colors := {"velocidade": VISUAL.MINT, "forca": VISUAL.CORAL, "tecnica": VISUAL.LAVENDER, "alcance": VISUAL.YELLOW, "folego": Color("#6fc3ff")}
		for stat in ATTR.STATS:
			card.add_child(VISUAL.label("%s %d" % [ATTR.SHORT[stat], roundi(float(stats.get(stat, 5.0)))], 13, colors[stat], VISUAL.NUMBERS))
		stack.add_child(card)
	if not info.is_empty():
		var line := VISUAL.label(info, 13, VISUAL.MUTED)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		stack.add_child(line)
	return plate

func _big(text: String, pixels: int, tint: Color) -> Label:
	var label := VISUAL.label(text, pixels, tint, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	label.add_theme_constant_override("outline_size", 22)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.offset_left = -300
	label.offset_right = 300
	label.offset_top = -130
	label.offset_bottom = 130
	label.pivot_offset = Vector2(300, 130)
	label.modulate.a = 0.0
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(label)
	return label


# ---------------------------------------------------------------- timeline ---
func _process(delta: float) -> void:
	if _done or _waiting_transition:
		return
	_clock += delta
	_place_athletes(delta)
	_beat("teams", 0.06, _teams_in)
	_beat("vs", VS_AT, _vs_slam)
	for side in _plates.size():
		for i in (_plates[side] as Array).size():
			_beat("plate_%d_%d" % [side, i], 0.55 + 0.14 * i + 0.07 * side, _plate_in.bind(_plates[side][i]))
	for i in COUNT_AT.size():
		_beat("count_%d" % i, COUNT_AT[i], _count_pop.bind(str(COUNT_AT.size() - i), VISUAL.CREAM, 0.85))
	_beat("go", GO_AT, _count_pop.bind("VALENDO!", VISUAL.YELLOW, 1.0))
	_beat("end", DURATION, _finish)

func _beat(id: String, at: float, action: Callable) -> void:
	if _clock >= at and not _beats.has(id):
		_beats[id] = true
		action.call()

## Lines up each team's athletes over their name plates and keeps them idle.
func _place_athletes(delta: float) -> void:
	for side in _viewports.size():
		var viewport := _viewports[side]
		var actors: Array = _actors[side]
		var aspect := float(viewport.size.x) / maxf(1.0, float(viewport.size.y))
		var width := VIEW_HEIGHT * aspect
		for i in actors.size():
			(actors[i] as Node3D).position = Vector3(((i + 0.5) / actors.size() - 0.5) * width, 0.0, 0.0)
			var motion = _motions[side][i]
			if motion != null:
				motion.animate("idle", delta, 1.0, true, -1.0, true)

func _teams_in() -> void:
	for panel in _panels:
		if GameConfig.reduce_motion:
			panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
			continue
		var away: float = panel.get_meta("slide")
		var rest := panel.position.x
		panel.position.x = rest + away * 420.0
		var tween := panel.create_tween().set_parallel(true)
		tween.tween_property(panel, "position:x", rest, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(panel, "modulate:a", 1.0, 0.18)

func _vs_slam() -> void:
	_vs.modulate.a = 1.0
	if not GameConfig.reduce_motion:
		_vs.scale = Vector2.ONE * 3.0
		_vs.create_tween().tween_property(_vs, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_flash.color = Color(1, 1, 1, 0.45)
		create_tween().tween_property(_flash, "color:a", 0.0, 0.3)
		_shake(14.0)
	FX.play(self, FX.SFX_LEVEL, -8.0)

func _plate_in(plate: Control) -> void:
	if GameConfig.reduce_motion:
		plate.create_tween().tween_property(plate, "modulate:a", 1.0, 0.12)
	else:
		plate.pivot_offset = plate.size * 0.5
		plate.scale = Vector2(1.25, 1.25)
		var tween := plate.create_tween().set_parallel(true)
		tween.tween_property(plate, "modulate:a", 1.0, 0.12)
		tween.tween_property(plate, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FX.play(self, FX.SFX_HOVER, -12.0, randf_range(0.95, 1.15))

func _count_pop(text: String, tint: Color, pitch: float) -> void:
	if not _skipping:
		_vs.create_tween().tween_property(_vs, "modulate:a", 0.0, 0.15)
	_count.text = text
	_count.add_theme_color_override("font_color", tint)
	_count.modulate.a = 1.0
	if not GameConfig.reduce_motion:
		_count.scale = Vector2.ONE * 1.8
		var tween := _count.create_tween()
		tween.tween_property(_count, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FX.play(self, FX.SFX_PRESS, -4.0, pitch)
	if text == "VALENDO!":
		if not GameConfig.reduce_motion:
			FX.confetti(_root, _root.size * 0.5, 90, 820.0)
		FX.play(self, FX.SFX_SUCCESS, -6.0)

func _shake(power: float) -> void:
	if GameConfig.reduce_motion:
		return
	var tween := create_tween()
	for i in 6:
		var strength := power * (6 - i) / 6.0
		tween.tween_property(_root, "position", Vector2(randf_range(-strength, strength), randf_range(-strength, strength)), 0.03)
	tween.tween_property(_root, "position", Vector2.ZERO, 0.03)

func _finish() -> void:
	if _done:
		return
	_done = true
	var fade := create_tween()
	fade.tween_property(_root, "modulate:a", 0.0, 0.14 if GameConfig.reduce_motion else 0.22)
	fade.tween_callback(func():
		finished.emit()
		queue_free())

func _input(event: InputEvent) -> void:
	if _done or _skipping or _waiting_transition or not bool(setup.get("skippable", false)) or _clock < 0.20:
		return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if press:
		get_viewport().set_input_as_handled()
		_skipping = true
		_finish()
