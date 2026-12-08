extends CanvasLayer

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
## Hand that dribbles, serves and holds the racket, in athlete space: the
## athlete faces +Z, so -X is the right hand.
const MAIN_SIDE := -1.0
const ARM := preload("res://game/avatar/athlete_arm.gd")
const HAND := preload("res://game/avatar/athlete_hand.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const POSES := preload("res://game/ui/recanto/poses_menu.gd")
## The racket at the tennis game's size, its handle thin enough for the closed
## fingers (as on the sport page, atleta_no_fundo.gd).
const RACKET_SCALE := 0.75
const RACKET_HANDLE := 0.045
## The dribbling palm over the very top of the ball: the hand lands this much
## toward the body from the ball's centre line (measured, the palm otherwise
## sits 5 cm outside it), palm down (actor space).
const DRIBBLE_PALM_IN := 0.05
const DRIBBLE_PERIOD := 0.60
const BASKET_RADIUS := 0.23
const GOLF_HAND_WRAP := Vector2(1.35, 1.05)
const GOLF_BALL_START := Vector3(-0.10, 0.045, 0.39)
## The serve, in a loop of SERVE_PERIOD s (times in s): the other hand holds
## the ball at SERVE_HOLD (actor space) and tosses it at SERVE_TOSS; it meets
## the strings at SERVE_HIT where the racket really is (measured each loop,
## poses_menu.strings_hit), flies off their way at SERVE_SPEED m/s, is out
## of sight from SERVE_GONE and back in the hand from SERVE_BACK.
const SERVE_PERIOD := 1.6
const SERVE_BALL_RADIUS := 0.085
const SERVE_HOLD := Vector3(0.24, 0.95, 0.32)
const SERVE_TOSS := 0.12
const SERVE_HIT := 0.74
const SERVE_SNAP := 0.08
const SERVE_GONE := 1.05
const SERVE_BACK := 1.42
const SERVE_SPEED := 10.0
const TOUCH := preload("res://game/avatar/volley_touch.gd")
## Volleyball warm-up: overhead sets in place, one every SET_PERIOD s; the
## hands (actor space) catch at SET_CATCH, give SET_GIVE and push to
## SET_PUSH, the ball rising SET_RISE m over them.
const SET_PERIOD := 0.8
const SET_CATCH := 1.40
const SET_GIVE := 0.08
const SET_PUSH := 1.54
const SET_RISE := 0.6
const SET_APART := 0.1
const MENU := "res://game/ui/menu.tscn"
const LOGO_CUE := preload("res://game/ui/boot/recanto_logo_intro.ogg")
const LOGO_CUE_AT := 1.75
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
## Each sport's arena shot from the game (tools/captura_fundos_esportes.gd).
const FIGURE := preload("res://game/ui/recanto/atleta_no_fundo.gd")
const IMPACT_SOUND := preload("res://game/sfx/hits/impactPlate_heavy_004.ogg")
const CHEER_SOUND := preload("res://game/sfx/Crowd/crowd_cheer.wav")
## Seconds after the logo impact before "press to start" may leave the intro.
const PRESS_READY := 0.45
## Every sport of the game, as the opening and the first loading screen name them.
const ALL_SPORTS := "BASQUETE  /  TÊNIS  /  VÔLEI  /  FUTEBOL  /  SINUCA  /  GOLFE"

@export var intro := false
var tennis := false
var startup_loading := false
var volleyball := false
## Loading into futebol: the athlete juggles a football.
var soccer := false
var billiards := false
var golf := false
var context_text := ""
var _stage_label := ""
var _stick_stage: Node3D
var _stick: Node3D
var _object_ball: MeshInstance3D
var _target_ball: MeshInstance3D
var _surface: Control
var _art: TextureRect
var _viewport: SubViewport
var _sport_label: Label
var _brand: VBoxContainer
var _logo_voice: AudioStreamPlayer
var _progress: ProgressBar
var _status: Label
var _actor: Node3D
var _camera: Camera3D
var _basket: MeshInstance3D
var _tennis_ball: MeshInstance3D
var _racket: Node3D
var _platform: MeshInstance3D
var _look: Dictionary
var _motion: MOTION
var _hands: Array[HAND] = []
var _arms: Array[ARM] = []
var _time := 0.0
## The serve's hit: where the ball meets the strings and the way it is sent
## (actor space, measured at the last hit), and the loop's last time.
var _serve_at := Vector3.INF
var _serve_way := Vector3.BACK
var _serve_last := 0.0
var _leaving := false
var _cast: Array[Node3D] = []
var _cast_motion: Array[MOTION] = []
var _progress_text: Label
var _progress_target := 0.0
var _burst: Burst
var _curtain: FX.Curtain
var _tagline: Label
var _press: Label
var _impacted := false
var _shake := 0.0
var _curtain_reveal: Tween
var _camera_size := 3.65


## Soft gold halo and navy dip around the logo reveal.
class Burst extends Control:
	var rays := 0.0
	var flash := 0.0
	var center := Vector2.ZERO

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if rays > 0.0:
			for ring in range(4, 0, -1):
				draw_circle(center, minf(size.x, size.y) * (0.13 + 0.065 * ring),
					Color(VISUAL.YELLOW, 0.025 * rays), true, -1.0, true)
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(VISUAL.NIGHT, flash))


func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	if startup_loading:
		var sport: String = ["basquete", "tenis", "volei", "futebol", "sinuca", "golfe"].pick_random()
		tennis = sport == "tenis"
		volleyball = sport == "volei"
		soccer = sport == "futebol"
		billiards = sport == "sinuca"
		golf = sport == "golfe"
	_build_ui()
	_build_stage()
	_set_sport(tennis)
	if intro:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_brand.modulate.a = 0.0
		# Fade in from the navy transition.
		_curtain = FX.Curtain.new()
		_surface.add_child(_curtain)
		_curtain.progress = 1.0
		_curtain_reveal = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_curtain_reveal.tween_property(_curtain, "progress", 2.0, 0.35)
		FX.play(self, FX.SFX_WHOOSH, -6.0, 0.9)


func _build_ui() -> void:
	_surface = Control.new()
	add_child(_surface)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface.mouse_filter = Control.MOUSE_FILTER_STOP
	var base := ColorRect.new()
	base.color = VISUAL.NIGHT
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art = TextureRect.new()
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.modulate = Color(0.52, 0.55, 0.69, 0.25)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(_art)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if intro:
		_art.anchor_right = 0.50
		_art.offset_right = 0.0
		var tennis_art := _art.duplicate() as TextureRect
		_surface.add_child(tennis_art)
		tennis_art.anchor_left = 0.50
		tennis_art.anchor_right = 1.0
		tennis_art.offset_left = 0.0
		tennis_art.offset_right = 0.0
		tennis_art.texture = FIGURE.background("tenis")
		_art.modulate = Color(0.90, 0.60, 0.56, 0.65)
		tennis_art.modulate = Color(0.59, 0.80, 0.84, 0.65)

	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(container)
	container.set_anchor(SIDE_LEFT, 0.0 if intro else 0.26)
	container.set_anchor(SIDE_RIGHT, 1.0)
	container.set_anchor(SIDE_TOP, 0.0 if intro else 0.07)
	container.set_anchor(SIDE_BOTTOM, 0.79 if intro else 0.76)
	container.offset_left = 0.0
	container.offset_right = 0.0
	container.offset_top = 0.0
	container.offset_bottom = 0.0
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	_viewport.texture_mipmap_bias = -0.35
	container.add_child(_viewport)

	if intro:
		_burst = Burst.new()
		_surface.add_child(_burst)
		_burst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var titles := VBoxContainer.new()
	_brand = titles
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(titles)
	if intro:
		titles.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		titles.offset_left = -420
		titles.offset_right = 420
		titles.offset_top = -330
		titles.offset_bottom = -110
		titles.alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		titles.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		titles.offset_left = 48
		titles.offset_top = -166
	titles.add_theme_constant_override("separation", 1 if intro else 8)
	var mark := TextureRect.new()
	mark.texture = preload("res://game/logo/recanto_icon.svg")
	mark.custom_minimum_size = Vector2(72, 72) if intro else Vector2(66, 66)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if intro else Control.SIZE_SHRINK_BEGIN
	titles.add_child(mark)
	var title := VISUAL.label("RECANTO SPORTS" if intro else "RECANTO\nSPORTS", 112 if intro else 57, VISUAL.CREAM, VISUAL.DISPLAY)
	if intro:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
		title.add_theme_constant_override("outline_size", 18)
		title.add_theme_color_override("font_shadow_color", Color(VISUAL.CORAL, 0.9))
		title.add_theme_constant_override("shadow_offset_x", 6)
		title.add_theme_constant_override("shadow_offset_y", 7)
	titles.add_child(title)
	_sport_label = VISUAL.label("", 22, VISUAL.CORAL, VISUAL.DISPLAY)
	titles.add_child(_sport_label)
	if not intro and not context_text.is_empty():
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pill.add_theme_stylebox_override("panel", VISUAL.surface(Color(VISUAL.NIGHT, 0.78), 10, 1, Color(VISUAL.YELLOW, 0.55)))
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 12)
		pad.add_theme_constant_override("margin_right", 12)
		pad.add_theme_constant_override("margin_top", 4)
		pad.add_theme_constant_override("margin_bottom", 4)
		pill.add_child(pad)
		pad.add_child(VISUAL.label(context_text, 15, VISUAL.YELLOW, VISUAL.DISPLAY))
		titles.add_child(pill)

	if intro:
		_sport_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_sport_label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
		_sport_label.add_theme_constant_override("outline_size", 5)
		_sport_label.add_theme_font_size_override("font_size", 30)
		_sport_label.modulate.a = 0.0
		_tagline = _sport_label
		_press = VISUAL.label("APERTE QUALQUER BOTÃO PARA COMEÇAR", 30, VISUAL.YELLOW, VISUAL.DISPLAY)
		_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_press.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
		_press.add_theme_constant_override("outline_size", 10)
		_press.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_surface.add_child(_press)
		_press.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_press.offset_left = -400
		_press.offset_right = 400
		_press.offset_top = -86
		_press.offset_bottom = -40
		_press.modulate.a = 0.0
	else:
		_build_loading_progress()


func _build_loading_progress() -> void:
	var panel := VISUAL.hud_panel(VISUAL.YELLOW, 18)
	_surface.add_child(panel)
	panel.set_anchor(SIDE_LEFT, 0.16)
	panel.set_anchor(SIDE_RIGHT, 0.84)
	panel.set_anchor(SIDE_TOP, 1.0)
	panel.set_anchor(SIDE_BOTTOM, 1.0)
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_top = -145
	panel.offset_bottom = -38
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_status = VISUAL.label("CARREGANDO", 29, VISUAL.CREAM, VISUAL.DISPLAY)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_status)
	_progress_text = VISUAL.label("0%", 23, VISUAL.YELLOW, VISUAL.NUMBERS)
	header.add_child(_progress_text)
	_progress = ProgressBar.new()
	VISUAL.meter(_progress, VISUAL.YELLOW, 25)
	_progress.add_theme_stylebox_override("background", VISUAL.surface(VISUAL.NIGHT, 9, 0, VISUAL.LINE))
	column.add_child(_progress)
	var tips := _loading_tips()
	if not tips.is_empty():
		var tip_label := VISUAL.label(tips, 14, Color(VISUAL.CREAM, 0.82))
		tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(tip_label)
		panel.offset_top = -172

func _sport_key() -> String:
	if tennis: return "tenis"
	if volleyball: return "volei"
	if soccer: return "futebol"
	if billiards: return "sinuca"
	if golf: return "golfe"
	return "basquete"

func _loading_tips() -> String:
	if startup_loading:
		return "Dica: pressione F1 durante qualquer partida para consultar todos os comandos."
	var key := _sport_key()
	match key:
		"basquete":
			return KEYS.fill("basquete", "{arremessar} Arremessar  ·  {passar} Passar/Enterrar  ·  {pular} Pular  ·  Solte no topo do salto para maior precisão")
		"tenis":
			return KEYS.fill("tenis", "{topspin} Topspin  ·  {slice} Slice  ·  {zone} Zone  ·  Antecipe a carga ao se aproximar da bola")
		"volei":
			return KEYS.fill("volei", "{tocar} Tocar/Cortar  ·  {pular} Pular  ·  {mergulhar} Mergulhar/Bloquear  ·  Mergulhar cancela carga de pulo")
		"futebol":
			return KEYS.fill("futebol", "{chutar} Chutar  ·  {passar} Passar  ·  {carrinho} Carrinho  ·  Passe ou carrinho cancela a carga do chute")
		"sinuca":
			return KEYS.fill("sinuca", "{tacar} / Espaço: Tacar  ·  Roda do mouse: Força  ·  {giz} Passar giz  ·  Botão direito cancela carga")
		"golfe":
			return KEYS.fill("golfe", "{tacada} 3 toques (força + precisão)  ·  {taco_anterior}/{taco_proximo} Trocar taco  ·  Botão direito cancela · Segure Espaço no voo para 3×")
	return ""


func _build_stage() -> void:
	var stage := Node3D.new()
	_viewport.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = VISUAL.CREAM
	world.environment.ambient_light_energy = 0.56
	stage.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48, -37, 0)
	key.light_color = VISUAL.CREAM
	key.light_energy = 1.25
	key.shadow_enabled = true
	stage.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 150, 0)
	fill.light_color = VISUAL.LAVENDER
	fill.light_energy = 0.65
	stage.add_child(fill)

	var podium := CylinderMesh.new()
	podium.top_radius = 1.32
	podium.bottom_radius = 1.45
	podium.height = 0.17
	_platform = _mesh(stage, podium, Vector3(0, -0.09, 0), VISUAL.CORAL.darkened(0.33))
	_platform.visible = not intro
	if intro:
		_build_opening_cast(stage)
	var line := TorusMesh.new()
	line.inner_radius = 1.14
	line.outer_radius = 1.16
	_mesh(stage, line, Vector3(0, 0.01, 0), VISUAL.CREAM).visible = not intro
	_actor = Node3D.new()
	stage.add_child(_actor)
	_look = LOOK.local_look()
	var avatar := LOOK.attach(_actor, _look, true)
	if avatar != null:
		_motion = avatar.get_meta("motion") as MOTION
		# The real hand turns all the way (palm down on the ball, round the
		# handle), not only the 32° of a bare wrist: the dribble met the ball
		# with the side of the hand.
		_motion.measured_palm = true
		_motion.wrist_limit = 65.0
		# Golf poses the skinned hands directly.
		for side in ([] if golf else [-1.0, 1.0]):
			var hand := HAND.new()
			_actor.add_child(hand)
			var skin := StandardMaterial3D.new()
			skin.albedo_color = _look.skin
			hand.setup(side, 0.068, skin)
			LOOK.add_wristwear(hand, _look)
			_hands.append(hand)
			var arm := ARM.new(_actor, hand, LOOK.shirt_color(_look))
			arm.model_motion = _motion
			arm.wrist_offset = 0.046
			arm.cover_shoulder(_actor)
			_arms.append(arm)

	_basket = _sphere(stage, BASKET_RADIUS, VISUAL.CORAL)
	_basket.material_override = PROPS.volleyball_material() if volleyball else PROPS.basketball_material()
	_tennis_ball = _sphere(stage, 0.085, Color("#eaff5b"))
	_tennis_ball.material_override = PROPS.tennis_ball_material()
	_racket = PROPS.tennis_racket(RACKET_HANDLE)
	_actor.add_child(_racket)
	if billiards or golf:
		_build_stick_stage()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 3.65 if intro else 3.1
	stage.add_child(_camera)
	_camera.position = Vector3(0, 1.08, 7.0) if intro else Vector3(1.45, 2.25, 5.1)
	_camera.look_at(Vector3(0, 1.08, 0) if intro else Vector3(0.06, 1.03, 0))
	if billiards:
		_camera.position = Vector3(0.0, 2.75, 5.1)
		_camera.look_at(Vector3(0.0, 0.97, 0.28))
	_camera.make_current()


func _build_opening_cast(stage: Node3D) -> void:
	for i in 4:
		var player := Node3D.new()
		stage.add_child(player)
		var palette := [VISUAL.CORAL, VISUAL.YELLOW, VISUAL.MINT, VISUAL.LAVENDER]
		var outfit := LOOK.bot_look(i + 1, palette[i])
		outfit.hair_style = [1, 4, 3, 6][i]
		var avatar := LOOK.attach(player, outfit)
		if avatar == null:
			player.queue_free()
			continue
		_cast.append(player)
		_cast_motion.append(avatar.get_meta("motion") as MOTION)
		if i == 3:
			var racket := PROPS.tennis_racket()
			player.add_child(racket)
			racket.position = Vector3(0.43, 0.73, 0.18)
			racket.rotation.z = -0.68


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.76
	instance.material_override = paint
	parent.add_child(instance)
	return instance


func _sphere(parent: Node3D, radius: float, tint: Color) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	return _mesh(parent, sphere, Vector3.ZERO, tint)


func _set_sport(use_tennis: bool) -> void:
	tennis = use_tennis
	var sport := "sinuca" if billiards else ("golfe" if golf else ("futebol" if soccer else ("volei" if volleyball else ("tenis" if tennis else "basquete"))))
	var labels := {"basquete": "BASQUETE", "tenis": "TÊNIS", "volei": "VÔLEI", "futebol": "FUTEBOL", "sinuca": "SINUCA", "golfe": "GOLFE"}
	var accents := {"basquete": VISUAL.CORAL, "tenis": VISUAL.MINT, "volei": VISUAL.LAVENDER,
		"futebol": VISUAL.YELLOW, "sinuca": VISUAL.MINT, "golfe": VISUAL.YELLOW}
	_sport_label.text = ALL_SPORTS if intro else labels[sport]
	var accent: Color = accents[sport]
	_sport_label.add_theme_color_override("font_color", accent)
	_art.texture = FIGURE.background(sport)
	if soccer:
		_basket.material_override = PROPS.soccer_ball_material()
		_basket.scale = Vector3.ONE * 0.55
	(_platform.material_override as StandardMaterial3D).albedo_color = accent.darkened(0.38)
	_basket.visible = not (tennis or golf or billiards)
	_tennis_ball.visible = tennis
	_racket.visible = tennis


func _process(delta: float) -> void:
	_time += minf(delta, 0.05)
	if intro:
		_play_opening(delta)
		return
	_progress.value = move_toward(_progress.value, _progress_target, 135.0 * minf(delta, 0.05))
	_progress_text.text = "%d%%" % roundi(_progress.value)
	_animate_warmup(delta)


func _animate_warmup(delta: float) -> void:
	if billiards or golf:
		_animate_stick(delta)
		return
	var phase := fposmod(_time, SERVE_PERIOD)
	_actor.rotation.y = lerpf(_actor.rotation.y, -0.25 + sin(_time * 1.25) * 0.23, 1.0 - exp(-7.0 * delta))
	if _motion != null:
		if soccer:
			# Keepy-uppy: the kicking foot comes up to the ball (poses_menu.gd).
			POSES.juggle_leg(_actor, _motion, MAIN_SIDE, _time)
		_motion.animate("serve" if tennis else "idle", delta, 1.0, false, phase / SERVE_PERIOD if tennis else -1.0, true)
	if volleyball:
		_volleyball_sets(delta)
		return
	if soccer:
		_soccer_juggle(delta)
		return
	var dribble_phase := fposmod(_time / DRIBBLE_PERIOD, 1.0)
	var bounce := 1.0 - pow(2.0 * dribble_phase - 1.0, 2.0)
	# Dribble at the side of the hip, peaking at the waist of the athlete body.
	# Every x below was written for the +X hand and is mirrored by MAIN_SIDE.
	_basket.position = _actor.to_global(Vector3(0.34 * MAIN_SIDE, lerpf(BASKET_RADIUS, 0.60, bounce), 0.30))
	_basket.rotate_x(delta * 3.1)
	var swing := smoothstep(0.48, 0.78, phase)
	var recovery := smoothstep(0.91, 1.55, phase)
	var serve_hand := Vector3(0.48, 1.03, 0.16).lerp(Vector3(0.43, 1.54, 0.36), swing)
	serve_hand = serve_hand.lerp(Vector3(0.44, 1.00, 0.21), recovery)
	serve_hand.x *= MAIN_SIDE
	var main_index := 1 if MAIN_SIDE > 0.0 else 0
	# The serve's racket turn (mirroring across X flips the y and z turns):
	# the hand turns to hold its handle that way, then the racket goes in it.
	var serve_turn := Basis.from_euler(Vector3(-0.35 + swing * 0.62, 0.14 * MAIN_SIDE, (-0.35 - swing * 0.38 + recovery * 0.32) * MAIN_SIDE))
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		var target := Vector3(side * 0.29, 0.80, 0.23)
		var dribbling := i == main_index and not tennis
		var palm := Vector3.DOWN
		var fingers := Vector3.BACK
		var holds_ball := false
		if tennis and i != main_index:
			# The tossing hand: holds the ball, lifts it and lets go, stays up
			# pointing at it, drops, and comes back with the next ball.
			var holding := SERVE_HOLD - Vector3.UP * (SERVE_BALL_RADIUS + 0.015)
			var up := holding + Vector3(0.02, 0.34, 0.06)
			if phase < SERVE_TOSS:
				target = holding.lerp(up, smoothstep(0.0, SERVE_TOSS, phase))
				palm = Vector3.UP
				holds_ball = true
			elif phase < 0.95:
				target = up.lerp(Vector3(side * 0.29, 0.80, 0.23), smoothstep(0.55, 0.95, phase))
			else:
				target = Vector3(side * 0.29, 0.80, 0.23).lerp(holding, smoothstep(0.95, SERVE_BACK, phase))
				palm = Vector3.DOWN.lerp(Vector3.UP, smoothstep(0.95, SERVE_BACK, phase)).normalized()
				holds_ball = phase > SERVE_BACK - 0.05
		if i == main_index:
			# The dribbling palm rides the very top of the ball, facing down.
			var ball_top := _actor.to_local(_basket.global_position) + Vector3(-DRIBBLE_PALM_IN * MAIN_SIDE, BASKET_RADIUS + 0.02, 0)
			# Release during the low part of the bounce, then meet the top as it rises.
			ball_top.y = maxf(0.69, ball_top.y)
			target = serve_hand if tennis else ball_top
			if tennis:
				var hold := POSES.racket_hand(serve_turn.y, serve_turn.z, MAIN_SIDE)
				fingers = hold[0]
				palm = hold[1]
		var shoulder := ARM.shoulder(_actor, _actor, side, _look.height, _look.weight)
		_arms[i].pose(_hands[i], shoulder, target, Vector3(side * 0.64, -0.76, -0.1),
			1.31, delta, Vector3.ZERO, Vector3.BACK, Vector3.ZERO, fingers, palm, 0.50, dribbling or holds_ball or (tennis and i == main_index))
		if dribbling:
			_keep_ball_off_hand(side)
		elif tennis and i == main_index:
			POSES.grip_racket(_racket, _motion, MAIN_SIDE, RACKET_SCALE)
	if tennis and _motion != null:
		_serve_ball(phase, delta)


## The serve's ball over the loop at [param phase] (s): in the hand, tossed,
## met by the strings where they really are, sent off their way, back.
func _serve_ball(phase: float, delta: float) -> void:
	var live: Array = POSES.strings_hit(_racket, _actor, SERVE_BALL_RADIUS)
	if _serve_last < SERVE_HIT and phase >= SERVE_HIT or _serve_at == Vector3.INF:
		_serve_at = live[0]
		_serve_way = live[1]
	_serve_last = phase
	var at := SERVE_HOLD.lerp(SERVE_HOLD + Vector3(0.02, 0.34, 0.06), smoothstep(0.0, SERVE_TOSS, phase))
	_tennis_ball.visible = phase < SERVE_GONE or phase >= SERVE_BACK
	if phase >= SERVE_BACK:
		at = SERVE_HOLD
	elif phase >= SERVE_HIT:
		at = _serve_at + _serve_way * SERVE_SPEED * (phase - SERVE_HIT)
	elif phase >= SERVE_TOSS:
		at = POSES.arc(SERVE_HOLD + Vector3(0.02, 0.34, 0.06), _serve_at, SERVE_TOSS, SERVE_HIT, phase)
		# Onto the strings where they are now, so racket and ball meet.
		at = at.lerp(live[0], smoothstep(SERVE_HIT - SERVE_SNAP, SERVE_HIT, phase))
	_tennis_ball.global_position = _actor.to_global(at)
	_tennis_ball.rotate_x(delta * 9.0)

## The dribbling hand follows the bounce a little late (the arm eases to its
## target), so on the way down the fingers would sink into the ball: the
## ball gives way, kept a palm's clearance below the hand drawn on
## [param side] (athlete space, -X the right hand).
const DRIBBLE_PALM_CLEARANCE := 0.035
const DRIBBLE_FINGER_REACH := 0.07
func _keep_ball_off_hand(side: float) -> void:
	if _motion == null or _motion.experimental_skeleton == null:
		return
	# palm_surface takes the same side as this athlete space (measured: the
	# dribbling hand at -X is palm_surface(-1)).
	var surface: Array = _motion.palm_surface(side)
	var palm: Vector3 = surface[0]
	var fingers: Vector3 = palm + (surface[2] as Vector3).normalized() * DRIBBLE_FINGER_REACH if surface.size() > 2 else palm
	var radius := BASKET_RADIUS + DRIBBLE_PALM_CLEARANCE
	for point in [palm, fingers]:
		var gap: Vector3 = _basket.global_position - point
		if gap.length() < radius:
			# Push the ball straight down (the way the dribble goes) until clear.
			var level := Vector2(gap.x, gap.z).length()
			var below := sqrt(maxf(radius * radius - level * level, 0.0))
			var floor_y := _actor.to_global(Vector3.UP * BASKET_RADIUS).y
			_basket.global_position.y = maxf(floor_y, minf(_basket.global_position.y, point.y - below))

## Keepy-uppy: the ball pops off the right foot and drops back onto it, the
## arms out for balance.
func _soccer_juggle(delta: float) -> void:
	# The kicking foot was lifted before the pose (poses_menu.juggle_leg); the
	# ball flies over it and lands on its instep.
	if _motion != null:
		POSES.juggle_ball(_actor, _motion, MAIN_SIDE, _basket, 0.23 * _basket.scale.x, _time)
	_basket.rotate_x(delta * 5.0)
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		var shoulder := ARM.shoulder(_actor, _actor, side, _look.height, _look.weight)
		_arms[i].pose(_hands[i], shoulder, Vector3(side * 0.42, 0.86, 0.12), Vector3(side * 0.64, -0.76, -0.1),
			1.31, delta, Vector3.ZERO, Vector3.BACK, Vector3.ZERO, Vector3.BACK, Vector3.DOWN, 0.50, false)

## Overhead sets in place: both hands catch the ball up and ahead of the
## forehead, just outside the big head (the arms stretch to get there), give
## and push it up; while held it rests on the real palms (volley_touch.gd).
func _volleyball_sets(delta: float) -> void:
	var cycle := TOUCH.set_cycle(_time / SET_PERIOD, SET_CATCH, SET_GIVE, SET_PUSH)
	_basket.rotate_x(delta * 2.0)
	if _motion == null or _motion.experimental_skeleton == null:
		_basket.position = _actor.to_global(Vector3(0.0, SET_CATCH + 0.3, 0.14))
		return
	var basis := _actor.global_basis.orthonormalized()
	var out := (basis * Vector3(0.0, 1.0, 1.1)).normalized()
	_motion.stretch_limit = TOUCH.OVERHEAD_STRETCH
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		var shoulder := ARM.shoulder(_actor, _actor, side, _look.height, _look.weight)
		var wrist := TOUCH.overhead_wrist(_motion, basis, side, SET_APART, float(cycle.hand) - SET_CATCH)
		_arms[i].pose(_hands[i], shoulder, _actor.to_local(wrist), Vector3(side, -0.1, 0.5),
			1.31, delta, Vector3.ZERO, Vector3.BACK, Vector3.ZERO, Vector3(0.0, 1.0, 0.3), Vector3(0.0, 1.0, 1.1), 0.50, true)
	TOUCH.keep_arms_out(_motion, basis)
	var held := TOUCH.ball_on_palms(_motion, [-1.0, 1.0], out, 0.23)
	var v := float(cycle.flight)
	_basket.global_position = held + Vector3.UP * SET_RISE * 4.0 * v * (1.0 - v)


## Compact props keep both shots legible inside the loading stage.
func _build_stick_stage() -> void:
	_stick_stage = Node3D.new()
	if billiards:
		_actor.get_parent().add_child(_stick_stage)
		# Keep the cue, table and balls on one axis facing the viewer.
		_stick_stage.rotation.y = -PI * 0.5
		_stick_stage.position = Vector3(0.44, 0.0, 0.57)
	else:
		_actor.add_child(_stick_stage)
	_stick = Node3D.new()
	_stick_stage.add_child(_stick)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.017
	shaft.bottom_radius = 0.010
	shaft.height = 0.90 if billiards else 0.66
	_mesh(_stick, shaft, Vector3.DOWN * (0.11 if billiards else 0.33), Color("#bd9060") if billiards else Color("#b8c9df"))
	_object_ball = _sphere(_stick_stage, 0.058 if billiards else 0.045, VISUAL.CREAM)
	_object_ball.material_override = PROPS.billiards_ball_material(0, Color("#f6f1df"), true) if billiards else PROPS.golf_ball_material()
	if billiards:
		var table := BoxMesh.new()
		table.size = Vector3(1.24, 0.10, 1.66)
		_mesh(_stick_stage, table, Vector3(0.40, 0.62, 0.44), VISUAL.MINT.darkened(0.53))
		var leg := BoxMesh.new()
		leg.size = Vector3(0.11, 0.58, 0.11)
		for x in [-0.15, 0.94]:
			for z in [-0.32, 1.20]:
				_mesh(_stick_stage, leg, Vector3(x, 0.29, z), VISUAL.CORAL.darkened(0.62))
		_target_ball = _sphere(_stick_stage, 0.058, VISUAL.CORAL)
		_target_ball.material_override = PROPS.billiards_ball_material(3, Color("#cc2424"), true)
		_target_ball.rotation_degrees = Vector3(-35.0, 90.0, 0.0)
		var rail := BoxMesh.new()
		rail.size = Vector3(1.24, 0.04, 0.055)
		_mesh(_stick_stage, rail, Vector3(0.40, 0.68, 1.25), VISUAL.CORAL.darkened(0.62))
		_mesh(_stick_stage, rail, Vector3(0.40, 0.68, -0.37), VISUAL.CORAL.darkened(0.62))
		var end_rail := BoxMesh.new()
		end_rail.size = Vector3(0.055, 0.04, 1.66)
		_mesh(_stick_stage, end_rail, Vector3(1.02, 0.68, 0.44), VISUAL.CORAL.darkened(0.62))
	else:
		var handle := CylinderMesh.new()
		handle.top_radius = 0.022
		handle.bottom_radius = 0.020
		handle.height = 0.24
		_mesh(_stick, handle, Vector3.DOWN * 0.10, VISUAL.NIGHT)
		var head := BoxMesh.new()
		head.size = Vector3(0.085, 0.055, 0.15)
		_mesh(_stick, head, Vector3.DOWN * 0.66, VISUAL.NIGHT.lightened(0.32))


func _animate_stick(delta: float) -> void:
	var phase := fposmod(_time / 2.25, 1.0)
	var load_stroke := smoothstep(0.08, 0.35, phase) - smoothstep(0.35, 0.50, phase)
	var follow := smoothstep(0.50, 0.62, phase) - smoothstep(0.64, 0.95, phase)
	if golf:
		_animate_golf_swing(delta, phase)
		return
	# The bridge stays in table space while the athlete steps in and leans over it.
	var approach := smoothstep(0.0, 0.18, phase)
	var brace := approach * (1.0 - smoothstep(0.79, 0.99, phase))
	_actor.position.z = lerpf(-0.23, -0.04, brace)
	var step := sin(PI * approach)
	if _motion != null:
		_motion.right_ankle_offset = Vector3(0.0, 0.055 * step, 0.085 * step)
		_motion.animate("idle", delta, 1.0, false, -1.0, true)
		var rig := _motion.experimental_skeleton
		if rig != null:
			var spine := rig.find_bone("Spine")
			if spine >= 0:
				var rotation := rig.get_bone_pose_rotation(spine)
				rig.set_bone_pose_rotation(spine, rotation * Quaternion(Vector3.RIGHT, 0.23 * brace))
	load_stroke = smoothstep(0.18, 0.35, phase) - smoothstep(0.35, 0.50, phase)
	var grip := Vector3(-0.30 - 0.085 * load_stroke + 0.075 * follow, 0.728, 0.64)
	var bridge := Vector3(-0.10, 0.70, 0.64)
	_stick.basis = Basis(Vector3.BACK, PI * 0.5)
	_stick.position = grip
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		var holding := side == MAIN_SIDE
		var shoulder := ARM.shoulder(_actor, _actor, side, _look.height, _look.weight)
		var target := _actor.to_local(_stick_stage.to_global(grip if holding else bridge))
		if not holding:
			target = Vector3(0.28, 0.76, 0.10).lerp(target, brace)
		var fingers := Vector3.DOWN if holding else Vector3.BACK
		var palm := Vector3.RIGHT if holding else Vector3.DOWN
		var elbow := Vector3(side * 0.48, -0.88, 0.22 if holding else 0.28)
		_arms[i].pose(_hands[i], shoulder, target, elbow,
			1.31, delta, Vector3.ZERO, Vector3.BACK, Vector3.ZERO, fingers, palm, 0.50, true)
		if holding and _motion != null and _motion.experimental_skeleton != null:
			var basis := _actor.global_basis
			var surface := _actor.to_global(target - palm * 0.022)
			var hand_fingers := basis * fingers
			var hand_normal := basis * palm
			var wrist := surface - _motion.palm_offset(side, hand_fingers, hand_normal)
			for attempt in 3:
				_motion.reach_experimental_arm(side, wrist, basis * elbow, hand_fingers, hand_normal)
				var actual: Vector3 = _motion.palm_surface(side)[0]
				wrist += (surface - actual).limit_length(0.025)
			_motion.set_hand_wrap(side, Vector2(1.15, 0.85))
	var cue_roll := smoothstep(0.50, 0.66, phase)
	var target_roll := smoothstep(0.66, 0.9, phase)
	_object_ball.position = Vector3(0.32 + 0.26 * cue_roll, 0.728, 0.64)
	_target_ball.position = Vector3(0.696 + 0.26 * target_roll, 0.728, 0.64)
	_object_ball.visible = phase < 0.91 or phase >= 0.98
	_target_ball.visible = _object_ball.visible


func _animate_golf_swing(delta: float, phase: float) -> void:
	_actor.rotation.y = -1.02
	var downswing := clampf((phase - 0.35) / 0.15, 0.0, 1.0)
	var backswing := smoothstep(0.06, 0.34, phase) * (1.0 - downswing * downswing)
	var release := clampf((phase - 0.50) / 0.22, 0.0, 1.0)
	var follow := (1.0 - pow(1.0 - release, 2.0)) * (1.0 - smoothstep(0.80, 0.99, phase))
	var address := Vector3(-0.19, 0.69, GOLF_BALL_START.z)
	_stick.position = address + Vector3(0.03, 0.55, 0.02) * backswing + Vector3(0.51, 0.69, -0.08) * follow
	_stick.basis = Basis.from_euler(Vector3(-0.45 * backswing + 0.32 * follow, 0.0, 2.30 * follow - 2.20 * backswing))
	if _motion != null and _motion.experimental_skeleton != null:
		if phase < 0.80:
			var clip_phase := lerpf(0.0, 0.38, smoothstep(0.06, 0.35, phase))
			clip_phase += 0.17 * smoothstep(0.35, 0.50, phase)
			clip_phase += 0.45 * smoothstep(0.50, 0.75, phase)
			_motion.animate("golfe_swing", delta, 1.0, false, clip_phase, true)
		else:
			var recovery := smoothstep(0.80, 0.99, phase)
			_motion.animate("golfe_swing_recupera", delta, 1.0, false, recovery, true)
		var skeleton := _motion.experimental_skeleton
		var spine := skeleton.find_bone("Spine")
		if spine >= 0:
			var spine_basis := (skeleton.global_basis * skeleton.get_bone_global_pose(spine).basis).orthonormalized()
			var athlete_basis := _actor.global_basis.orthonormalized()
			var hinge := spine_basis.inverse() * athlete_basis.x
			var twist := spine_basis.inverse() * athlete_basis.y
			var rotation := skeleton.get_bone_pose_rotation(spine)
			skeleton.set_bone_pose_rotation(spine, rotation * Quaternion(hinge, 0.16) * Quaternion(twist, 0.36 * follow - 0.28 * backswing))
		# The lead hand is higher on the same handle. The opposite palms
		# close around it and follow the club rather than two independent paths.
		var along := _stick.global_basis.y.normalized()
		var across := _stick.global_basis.x.normalized()
		var fingers := _stick.global_basis.z.normalized()
		for side: float in [-1.0, 1.0]:
			var target := _stick.global_position - along * (0.025 if side > 0.0 else 0.105) + across * side * 0.023
			var normal := -across * side
			var pole := _actor.global_basis * Vector3(side * 0.65, -0.35, 0.25)
			var wrist := target - _motion.palm_offset(side, fingers, normal)
			for attempt in 4:
				_motion.reach_experimental_arm(side, wrist, pole, fingers, normal)
				var palm: Vector3 = _motion.palm_surface(side)[0]
				wrist += (target - palm).limit_length(0.035)
			_motion.set_hand_wrap(side, GOLF_HAND_WRAP)
	var travel := clampf((phase - 0.50) / 0.38, 0.0, 1.0)
	var distance := 1.12 * travel
	var height := 0.42 * 4.0 * travel * (1.0 - travel)
	_object_ball.position = GOLF_BALL_START + Vector3(distance, height, 0.0)
	_object_ball.rotation.z = -distance / GOLF_BALL_START.y
	_object_ball.visible = phase < 0.91 or phase >= 0.98


func _play_opening(delta: float) -> void:
	if not _impacted and _time >= LOGO_CUE_AT:
		_impact()
	var aspect := float(_viewport.size.x) / maxf(1.0, float(_viewport.size.y))
	_camera_size = maxf(2.8, 7.6 / maxf(0.25, aspect))
	# Camera: starts tight on the lead athlete and pulls back for the impact,
	# then keeps a slow breathing sway.
	var pull := smoothstep(0.0, LOGO_CUE_AT, _time)
	pull = 1.0 - pow(1.0 - pull, 3.0)
	_camera.size = lerpf(_camera_size * 0.52, _camera_size, pull) * (1.0 + 0.012 * sin(_time * 0.9))
	_camera.position = Vector3(sin(_time * 0.45) * 0.06, lerpf(1.32, 1.08, pull), 7.0)
	_shake = maxf(_shake - delta * 2.6, 0.0)
	_surface.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 22.0 * _shake * _shake
	if _burst != null:
		_burst.center = _brand.global_position + _brand.size * Vector2(0.5, 0.45)
		_burst.queue_redraw()
	if _impacted:
		var since := _time - LOGO_CUE_AT
		_press.modulate.a = smoothstep(PRESS_READY, PRESS_READY + 0.3, since) * (0.55 + 0.45 * sin(_time * 4.2))
	var offsets := [-2.65, -1.38, 1.38, 2.65]
	for i in _cast.size():
		var athlete := _cast[i]
		var entry := smoothstep(0.12 + i * 0.16, 0.70 + i * 0.16, _time)
		var x: float = offsets[i]
		var outward := signf(x)
		athlete.position = Vector3(x + outward * (1.0 - entry) * 2.3,
			-0.50 * (1.0 - entry) + sin(_time * 2.6 + i) * 0.055, -0.44 if i in [0, 3] else -0.14)
		athlete.rotation.y = -outward * 0.32 + sin(_time * 1.65 + i) * 0.09
		athlete.scale = Vector3.ONE * (0.79 if i in [0, 3] else 0.91)
		_cast_motion[i].animate("idle_alt" if i % 2 == 0 else "idle", delta, 0.75, true, -1.0, true)
	var lead := smoothstep(0.44, 1.24, _time)
	_actor.position.y = lerpf(-1.6, 0.03, lead)
	_actor.scale = Vector3.ONE * lerpf(0.86, 1.13, lead)
	_animate_warmup(delta)
	_basket.visible = true
	_tennis_ball.visible = true
	_tennis_ball.position = Vector3(2.05 + sin(_time * 1.84) * 0.24, 1.60 + sin(_time * 3.65) * 0.25, 0.58)
	if not _impacted:
		_fly_balls()


## Before the impact both balls arc in from the sides and meet low in the
## middle of the frame, right above the logo.
func _fly_balls() -> void:
	var meet := Vector3(0, _camera.position.y - _camera.size * 0.42, 1.2)
	var u := clampf((_time - (LOGO_CUE_AT - 0.75)) / 0.75, 0.0, 1.0)
	var arc := sin(u * PI) * 1.1
	_basket.position = Vector3(-4.6, -0.6, 1.2).lerp(meet + Vector3(-0.12, 0, 0), u) + Vector3(0, arc, 0)
	_tennis_ball.position = Vector3(4.6, 2.6, 1.2).lerp(meet + Vector3(0.12, 0, 0), u) + Vector3(0, arc * 0.6, 0)
	_basket.visible = u > 0.0
	_tennis_ball.visible = u > 0.0


## The balls collide: flash, shake, logo slam, confetti, crowd and music.
func _impact() -> void:
	_impacted = true
	if _curtain_reveal != null and _curtain_reveal.is_valid():
		_curtain_reveal.kill()
	_curtain.progress = 2.0
	_time = maxf(_time, LOGO_CUE_AT)
	_shake = 0.23
	_logo_voice = AudioStreamPlayer.new()
	_logo_voice.stream = LOGO_CUE
	_logo_voice.bus = "sfx"
	add_child(_logo_voice)
	_logo_voice.play()
	FX.play(self, IMPACT_SOUND, -6.0, 0.8)
	FX.play(self, CHEER_SOUND, -10.0)
	if has_node("/root/MusicManager"):
		MusicManager.play("recanto_menu", 0.15)
	_brand.pivot_offset = _brand.size * 0.5
	_brand.scale = Vector2.ONE * 1.12
	var slam := create_tween().set_parallel(true)
	slam.tween_property(_brand, "modulate:a", 1.0, 0.08)
	slam.tween_property(_brand, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slam.tween_property(_burst, "flash", 0.0, 0.5).from(0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	slam.tween_property(_burst, "rays", 1.0, 0.6).set_delay(0.1)
	slam.tween_property(_tagline, "modulate:a", 1.0, 0.3).set_delay(0.35)
	var center := _brand.global_position + _brand.size * 0.5
	FX.confetti(_surface, center + Vector2(-300, 20), 32, 520.0)
	FX.confetti(_surface, center + Vector2(300, 20), 32, 520.0)


func _input(event: InputEvent) -> void:
	if not intro or _leaving:
		return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not press:
		return
	get_viewport().set_input_as_handled()
	if not _impacted:
		# First press skips straight to the logo impact.
		_time = LOGO_CUE_AT
		_impact()
	elif _time - LOGO_CUE_AT >= PRESS_READY:
		_end_intro()


func _end_intro() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	# "Press start" goes straight to the main menu (the title page is skipped).
	Engine.set_meta("recanto_entered", true)
	FX.play(self, FX.SFX_PRESS, -4.0)
	_press.modulate.a = 1.0
	var go := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.tween_property(_press, "scale", Vector2.ONE * 1.12, 0.08)
	go.tween_property(_press, "scale", Vector2.ONE, 0.12)
	_curtain.progress = 0.0
	_surface.move_child(_curtain, _surface.get_child_count() - 1)
	FX.play(self, FX.SFX_WHOOSH, -16.0)
	go.tween_property(_curtain, "progress", 1.0, 0.32)
	await go.finished
	GameConfig.goto_scene(MENU)


func _reveal(duration: float) -> void:
	var d := minf(duration, 0.10) if GameConfig.reduce_motion else duration
	_surface.modulate.a = 0.0
	create_tween().set_ignore_time_scale(true).tween_property(_surface, "modulate:a", 1.0, d).set_trans(Tween.TRANS_SINE)


func fade_out() -> void:
	if not intro and _progress_target >= 100.0:
		_progress.value = 100.0
		if _progress_text != null:
			_progress_text.text = "100%"
	var dur := 0.10 if GameConfig.reduce_motion else 0.18
	var fade := create_tween().set_ignore_time_scale(true)
	fade.tween_property(_surface, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_SINE)
	if _logo_voice != null and _logo_voice.playing:
		fade.parallel().tween_property(_logo_voice, "volume_db", -45.0, dur)
	await fade.finished


func show_stage(stage: String, amount: float) -> void:
	_stage_label = stage
	show_progress(amount)


func show_progress(amount: float) -> void:
	_progress_target = maxf(_progress_target, clampf(amount, 0.0, 1.0) * 100.0)
	if _progress_target >= 100.0:
		_status.text = "PRONTO"
	elif not _stage_label.is_empty():
		_status.text = _stage_label
	else:
		_status.text = "PREPARANDO O JOGO" if startup_loading else "CARREGANDO QUADRA..."


func load_destination(path: String) -> PackedScene:
	show_stage("PREPARANDO O JOGO..." if startup_loading else "CARREGANDO QUADRA...", 0.05)
	var requested := ResourceLoader.load_threaded_request(path, "PackedScene")
	_reveal(0.16)
	var min_floor := 0.12 if GameConfig.reduce_motion else 0.30
	var warmup := get_tree().create_timer(min_floor, true, false, true)
	if requested != OK:
		await warmup.timeout
		return null
	var samples: Array = []
	var status := ResourceLoader.load_threaded_get_status(path, samples)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not samples.is_empty():
			show_progress(minf(float(samples[0]) * 0.72, 0.72))
		await get_tree().process_frame
		status = ResourceLoader.load_threaded_get_status(path, samples)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		show_progress(0.74)
	if warmup.time_left > 0.0:
		await warmup.timeout
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	return ResourceLoader.load_threaded_get(path) as PackedScene
