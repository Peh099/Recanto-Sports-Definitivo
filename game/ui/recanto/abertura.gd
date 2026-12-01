extends CanvasLayer
## Opening of Recanto Sports (sports_intro.tscn), timed to its audio.
##
## The opening uses a 120 BPM clock for cuts and flashes.
## The menu music starts after startup loading.
##
##   bar 0  cold open: one close-up per beat: basketball, tennis, volleyball
##   bar 1  split screen: the basketball trio, the tennis trio, then the
##          volleyball trio between them at the back, then all three sports
##   bar 2  wide shot of all nine; the two balls fly in and collide on bar 3
##   bar 3  logo slam (LOGO_AT) with the voice cue "Recanto Sports, to the
##          game", cut before its "dan dan dan"; the cast grooves on the beat;
##          a beat later the prompt shows and only then a press is taken
##   press  the cue jumps to just before its "dan dan dan" and the action runs
##          on the cue's own clock: the shot drops through the hoop on the
##          first "dan", the tennis smash lands on the second, everyone
##          celebrates on the third, then the curtain opens the menu
##
## The cast mixes nine athletes (skin, hair, uniform and gear differ), three
## per sport, from avatar_look.gd's catalog; the volleyball trio stands at the
## back between the other two, its lead player keeping a volleyball up on the
## beat with overhead sets.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const TOUCH := preload("res://game/avatar/volley_touch.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const MENU := "res://game/ui/menu.tscn"
const LOGO_CUE := preload("res://game/ui/boot/recanto_logo_intro.ogg")
const IMPACT_SOUND := preload("res://game/sfx/hits/impactPlate_heavy_004.ogg")
const CHEER_SOUND := preload("res://game/sfx/Crowd/crowd_cheer.wav")
const SWING_SOUND := preload("res://game/sfx/whoosh/swing_2.mp3")

## Tempo of the opening animation.
const BEAT := 0.5
const BAR := BEAT * 4.0
## Time of the logo slam: the downbeat of bar 3.
const LOGO_AT := BAR * 3.0
## The voice cue recanto_logo_intro.ogg, measured: "Recanto Sports" hits at
## LOGO_CUE_HIT (it starts that much before LOGO_AT so the hit lands on it),
## "to the game" ends before CUE_STOP, then silence, then "dan dan dan" at DANS.
const LOGO_CUE_HIT := 0.66
const CUE_STOP := 2.85
const DANS := [4.11, 4.23, 4.44]
## Where the cue restarts on "press start" (inside the silence): the shot has
## DANS[0] - DAN_FROM seconds to rise and drop through the hoop.
const DAN_FROM := 3.2
## Cue time when the shooter lets the ball go, and the top of its arc above
## the straight line to the rim (meters).
const SHOT_RELEASE := 3.55
const SHOT_ARC := 1.1
const SHOT_BALL_RADIUS := 0.23
## After the last "dan": a pause, then the curtain closes.
const DAN_HOLD := 0.30
const CURTAIN_TIME := 0.35
## Color and caption of each "dan".
const DAN_TINTS := [VISUAL.CORAL, VISUAL.MINT, Color.WHITE]
const DAN_WORDS := ["CESTA!", "SMASH!", ""]
## The hoop on the basketball side, clear of the logo: rim center and the
## rim radius of the court game.
const HOOP := Vector3(-3.35, 2.15, -0.35)
const RIM_RADIUS := 0.36
## Who acts on "press start" (cast index): the shooter and the tennis smasher.
const SHOOTER := 0
const SMASHER := 3
## Tennis before "press start": the lead player (SMASHER) serves on this beat
## of every bar until the logo; after it she rallies with RALLY_PARTNER, one
## hit per beat, the ball rising RALLY_ARC meters between the rackets.
const SERVE_HIT := 2
const RALLY_PARTNER := 5
const RALLY_ARC := 0.6
## Racket grip: the fingers close around the handle (radians over knuckles
## and middle joints, then the thumb), the handle runs diagonally across the
## palm toward the thumb side, and sits GRIP_DEPTH off the palm surface.
const GRIP_WRAP := Vector2(1.55, 0.85)
const GRIP_ACROSS := 0.82
const GRIP_ALONG := 0.42
const GRIP_DEPTH := 0.022
## Handle diameter (racket units, before RACKET_SCALE) and how far past the
## middle of the palm, toward the fingers, it sits (meters): at the knuckles,
## where the fingers close.
const GRIP_HANDLE := 0.05
const GRIP_SHIFT := 0.017
const RACKET_SCALE := 0.72
## Angle between the fingers and the racket about the palm normal: the handle
## leaves the hand GRIP_ALONG : GRIP_ACROSS toward the thumb (see grip()).
const GRIP_TURN := PI * 0.5 - atan(GRIP_ALONG / GRIP_ACROSS)
## "Press start" is only taken from when its prompt starts to show (a beat
## after the logo): the opening cannot be skipped before that.
const PRESS_READY_AT := LOGO_AT + BEAT

## Cold-open close-ups (one per beat of bar 0): cast index and caption.
const COLD_OPEN := [[0, "BASQUETE"], [3, "TÊNIS"], [6, "VÔLEI"], [4, "RECANTO"]]
## Caption color of each cold-open close-up.
const COLD_TINTS := [VISUAL.CORAL, VISUAL.MINT, VISUAL.LAVENDER, VISUAL.CREAM]
## The volleyball setter (cast index) and how high the ball rises over the
## hands on each beat (m).
const SETTER := 6
const SET_RISE := 0.55
## Overhead set: hands (athlete space, m) catch at this height, give down by
## this much and push up to the release; half-width between the hands.
const SET_CATCH := 1.30
const SET_GIVE := 0.08
const SET_PUSH := 1.42
const SET_HANDS_APART := 0.09
const VOLLEYBALL_RADIUS := 0.2
## Action: the setter sets the volleyball to HITTER, who spikes it on the
## second "dan" (with the tennis smash). The set leaves the hands at SET_AT
## (cue seconds); the hitter's jump rises for SPIKE_RISE s to SPIKE_LIFT m.
const HITTER := 8
const SET_AT := 3.42
const SET_ARC := 0.75
const SPIKE_RISE := 0.36
const SPIKE_LIFT := 0.42
## Hitting arm (athlete space directions from the head's centre, + x = the
## ".R" arm): cocked back over the shoulder, up and ahead at the contact, then
## down past the hitting side; the hand travels on a shell outside the head.
const SPIKE_COCK := Vector3(0.9, 0.45, -0.45)
const SPIKE_CONTACT := Vector3(0.75, 1.0, 0.55)
const SPIKE_THROUGH := Vector3(1.0, -0.7, 0.25)
## Between the contact and the follow-through the hand goes out to the
## hitting side (not across the face).
const SPIKE_OUT := Vector3(1.0, 0.45, 0.35)
const SPIKE_SHELL := 0.1
## On top of athlete_motion.arm_length_scale(): total 1.74 on the 1.45 arm
## (1.75 on the 1.25 arm before).
const SPIKE_STRETCH := 1.2
## The spiked ball: speed (m/s) and direction (athlete space), floor bounce.
const SPIKE_SPEED := 13.0
const SPIKE_DIRECTION := Vector3(-0.15, -0.55, 1.0)
const BOUNCE_KEEP := 0.5

## The six athletes: sport, look, place on the stage (x, z) and idle clip.
const CAST := [
	{"sport": "basquete", "x": -1.15, "z": 0.35, "clip": "idle", "dribble": true,
		"look": {"skin": Color("#5c3a2a"), "hair_style": 4, "hair": Color("#1b1b24"), "height": 0.2,
			"equipped": {"roupa": "uniform_basket_street", "cabeça": "cap_back", "braços": "sleeve_arm"}}},
	{"sport": "basquete", "x": -2.25, "z": -0.15, "clip": "idle",
		"look": {"skin": Color("#a86846"), "hair_style": 19, "hair": Color("#2b1d18"), "height": 0.5, "weight": 0.2,
			"equipped": {"roupa": "uniform_basket_sunset", "cabeça": "bandana", "pulsos": "wristbands_coral"}}},
	{"sport": "basquete", "x": -3.2, "z": -0.6, "clip": "idle",
		"look": {"skin": Color("#e9ac83"), "hair_style": 2, "hair": Color("#3a2a20"), "height": 0.9, "weight": 0.4,
			"equipped": {"roupa": "uniform", "pescoço": "chain", "joelhos": "pads"}}},
	{"sport": "tênis", "x": 1.15, "z": 0.35, "clip": "idle", "racket": true,
		"look": {"skin": Color("#d08a60"), "hair_style": 10, "hair": Color("#6b3b1f"), "height": -0.2,
			"equipped": {"roupa": "uniform_tennis_club", "cabeça": "visor", "pulsos": "wristbands"}}},
	{"sport": "tênis", "x": 2.25, "z": -0.15, "clip": "idle", "racket": true,
		"look": {"skin": Color("#85563e"), "hair_style": 11, "hair": Color("#1d1f2b"), "height": 0.1,
			"equipped": {"roupa": "uniform_tennis_court", "cabeça": "headband", "orelhas": "earrings_hoop"}}},
	{"sport": "tênis", "x": 3.2, "z": -0.6, "clip": "idle", "racket": true,
		"look": {"skin": Color("#f1c7a5"), "hair_style": 6, "hair": Color("#d6a34a"), "height": 0.3,
			"equipped": {"camisa": "top_polo", "calça": "bottom_short_short", "cabeça": "cap", "pulsos": "watch", "meias": "socks_low"}}},
	{"sport": "vôlei", "x": 0.0, "z": -1.7, "clip": "idle", "setter": true,
		"look": {"skin": Color("#7a4a33"), "hair_style": 14, "hair": Color("#1b1b24"), "height": 0.4,
			"equipped": {"roupa": "uniform_volley_beach", "cabeça": "headband", "joelhos": "pads"}}},
	{"sport": "vôlei", "x": -0.95, "z": -2.15, "clip": "idle",
		"look": {"skin": Color("#c58a62"), "hair_style": 9, "hair": Color("#3a2416"), "height": 0.1,
			"equipped": {"roupa": "uniform_volley_night", "rosto": "glasses_sport", "joelhos": "pads_white"}}},
	{"sport": "vôlei", "x": 0.95, "z": -2.15, "clip": "idle",
		"look": {"skin": Color("#e2b08b"), "hair_style": 7, "hair": Color("#d9a441"), "height": 0.6,
			"equipped": {"roupa": "uniform_volley_night", "cabeça": "cap", "pulsos": "wristbands"}}},
]

var _surface: Control
var _backdrop: Backdrop
var _overlay: Overlay
var _viewport: SubViewport
var _camera: Camera3D
var _cast: Array[Node3D] = []
var _motions: Array[MOTION] = []
var _rackets: Array[Node3D] = []
var _basketball: MeshInstance3D
var _tennis_ball: MeshInstance3D
var _net: MeshInstance3D
## The lead basketball player's own ball (dribble, then the shot) and the lead
## tennis player's ball (serve, rally, then the smash). _basketball and
## _tennis_ball only fly in to collide into the logo.
var _dribble_ball: MeshInstance3D
var _racket_ball: MeshInstance3D
var _last_hit := -1
var _brand: VBoxContainer
var _tagline: Label
var _press: Label
var _caption: Label
var _left_word: Label
var _right_word: Label
var _center_word: Label
var _volleyball: MeshInstance3D
var _curtain: FX.Curtain
var _logo_voice: AudioStreamPlayer
var _clock := 0.0
var _last_beat := -1
var _logo_shown := false
var _leaving := false
var _shake := 0.0
var _punch := 0.0
## "Press start": the action on the "dan dan dan", on its own cue player and clock.
var action := false
var _dan_voice: AudioStreamPlayer
var cue_clock := 0.0
var dans_done := 0
var _shot_from := Vector3.ZERO
## Volleyball in the action: where it was at "press start", where the set
## left the setter's hands, and where the spike struck it.
var _volley_from := Vector3.ZERO
var _set_from := Vector3.INF
var _spike_from := Vector3.INF
var _volley_velocity := Vector3.ZERO
var _volley_last := -1.0
var _toss_from := Vector3.ZERO
var _swish := 0.0


## Backdrop: night gradient, the two sports' color fields split by a slanted
## divider, and light beams that pulse on the beat.
class Backdrop extends Control:
	## Divider position (0 = left edge, 1 = right edge) and how far it leans.
	var split := 0.5
	var lean := 0.12
	## 0..1: how strongly the coral and mint fields show.
	var fields := 0.0
	var pulse := 0.0
	var logo_glow := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), VISUAL.NIGHT)
		var top := w * (split + lean * 0.5)
		var bottom := w * (split - lean * 0.5)
		var glow := fields * (0.19 + 0.06 * pulse)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(top, 0), Vector2(bottom, h), Vector2(0, h)]),
			Color(VISUAL.CORAL.darkened(0.35), glow))
		draw_colored_polygon(PackedVector2Array([Vector2(top, 0), Vector2(w, 0), Vector2(w, h), Vector2(bottom, h)]),
			Color(VISUAL.MINT.darkened(0.45), glow))
		if fields > 0.0:
			draw_line(Vector2(top, 0), Vector2(bottom, h), Color(VISUAL.CREAM, 0.20 * fields), 2.0)
		if logo_glow > 0.0:
			var center := Vector2(w * 0.5, h * 0.42)
			for ring in range(4, 0, -1):
				draw_circle(center, h * (0.17 + 0.075 * ring), Color(VISUAL.YELLOW, 0.025 * logo_glow), true, -1.0, true)
		# Vignette: darker edges keep the eye on the middle.
		for k in 6:
			var inset := k * 26.0
			draw_rect(Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0), Color(0, 0, 0, 0.07), false, 52.0)


## Foreground: soft dip at cuts and cinema bars that open at the logo.
class Overlay extends Control:
	var dip := 0.0
	## Height of the top and bottom bars, as a share of the screen.
	var bars := 0.12

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if bars > 0.0:
			draw_rect(Rect2(0, 0, w, h * bars), Color.BLACK)
			draw_rect(Rect2(0, h * (1.0 - bars), w, h * bars), Color.BLACK)
		if dip > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(VISUAL.NIGHT, dip))


func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_process(false)
	_build_ui()
	_build_stage()
	_pose_cast(0.0, -1.0, 0.0, 1.0)
	_place_camera(0.0, 0, 0.0, -1.0)
	_fly_balls(0.0)
	_tennis_balls(0.0, 0)

	# Keep the first SubViewport draw behind the same black as the boot splash.
	var cover := ColorRect.new()
	cover.color = Color.BLACK
	_surface.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	cover.hide()
	cover.queue_free()
	set_process(true)


# --- Building -----------------------------------------------------------------

func _build_ui() -> void:
	_surface = Control.new()
	add_child(_surface)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop = Backdrop.new()
	_surface.add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_viewport)

	_caption = _big_label("", 150, VISUAL.CREAM)
	_surface.add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.offset_left = -700
	_caption.offset_right = 700
	_caption.offset_top = -330
	_caption.offset_bottom = -150
	_left_word = _big_label("BASQUETE", 110, VISUAL.CORAL)
	_surface.add_child(_left_word)
	_left_word.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_left_word.offset_left = 60
	_left_word.offset_right = 760
	_left_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_right_word = _big_label("TÊNIS", 110, VISUAL.MINT)
	_surface.add_child(_right_word)
	_right_word.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_right_word.offset_left = -760
	_right_word.offset_right = -60
	_right_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_center_word = _big_label("VÔLEI", 110, VISUAL.LAVENDER)
	_surface.add_child(_center_word)
	_center_word.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_center_word.offset_left = -400
	_center_word.offset_right = 400
	_center_word.offset_top = 90
	_center_word.offset_bottom = 230
	for word in [_caption, _left_word, _right_word, _center_word]:
		word.modulate.a = 0.0

	_brand = VBoxContainer.new()
	_brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(_brand)
	_brand.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_brand.offset_left = -520
	_brand.offset_right = 520
	_brand.offset_top = 70
	_brand.offset_bottom = 330
	_brand.alignment = BoxContainer.ALIGNMENT_CENTER
	_brand.add_theme_constant_override("separation", 0)
	var mark := TextureRect.new()
	mark.texture = preload("res://game/logo/recanto_icon.svg")
	mark.custom_minimum_size = Vector2(84, 84)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_brand.add_child(mark)
	var title := _big_label("RECANTO SPORTS", 124, VISUAL.CREAM)
	title.add_theme_color_override("font_shadow_color", Color(VISUAL.CORAL, 0.95))
	title.add_theme_constant_override("shadow_offset_x", 7)
	title.add_theme_constant_override("shadow_offset_y", 8)
	_brand.add_child(title)
	_tagline = _big_label("BASQUETE  ·  VÔLEI  ·  TÊNIS", 32, VISUAL.YELLOW)
	_tagline.add_theme_constant_override("outline_size", 8)
	_brand.add_child(_tagline)
	_brand.modulate.a = 0.0

	_press = _big_label("APERTE QUALQUER BOTÃO PARA COMEÇAR", 34, VISUAL.YELLOW)
	_surface.add_child(_press)
	_press.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_press.offset_left = -500
	_press.offset_right = 500
	_press.offset_top = -92
	_press.offset_bottom = -40
	_press.modulate.a = 0.0

	_overlay = Overlay.new()
	_surface.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain = FX.Curtain.new()
	_surface.add_child(_curtain)


func _big_label(text: String, pixels: int, tint: Color) -> Label:
	var label := VISUAL.label(text, pixels, tint, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	label.add_theme_constant_override("outline_size", 18)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_stage() -> void:
	var stage := Node3D.new()
	_viewport.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = VISUAL.CREAM
	world.environment.ambient_light_energy = 0.55
	stage.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -18, 0)
	key.light_color = VISUAL.CREAM
	key.light_energy = 1.25
	key.shadow_enabled = true
	stage.add_child(key)
	# Rim lights in the three sports' colors, from behind each group.
	for side in [-1.0, 0.0, 1.0]:
		var rim := OmniLight3D.new()
		rim.position = Vector3(side * 3.0, 2.6, -2.4 if side != 0.0 else -3.4)
		rim.omni_range = 7.0 if side != 0.0 else 4.5
		rim.light_energy = 2.4 if side != 0.0 else 2.0
		rim.light_color = VISUAL.CORAL if side < 0.0 else (VISUAL.MINT if side > 0.0 else VISUAL.LAVENDER)
		stage.add_child(rim)
	# A dark floor for the shadows, tinted per half.
	for side in [-1.0, 1.0]:
		var floor_mesh := PlaneMesh.new()
		floor_mesh.size = Vector2(8.0, 6.0)
		var floor_node := MeshInstance3D.new()
		floor_node.mesh = floor_mesh
		floor_node.position = Vector3(side * 4.0, 0.0, -0.5)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = (VISUAL.CORAL if side < 0.0 else VISUAL.MINT).darkened(0.78)
		paint.roughness = 0.35
		paint.metallic_specular = 0.6
		floor_node.material_override = paint
		stage.add_child(floor_node)

	for i in CAST.size():
		var entry: Dictionary = CAST[i]
		var athlete := Node3D.new()
		stage.add_child(athlete)
		athlete.position = Vector3(entry.x, 0.0, entry.z)
		# Each faces the camera, turned a little toward the middle.
		athlete.rotation.y = -signf(entry.x) * 0.22 if entry.x != 0.0 else 0.0
		var look := LOOK.clean(entry.look)
		var avatar := LOOK.attach(athlete, look)
		var motion: MOTION = avatar.get_meta("motion") if avatar != null else null
		_cast.append(athlete)
		_motions.append(motion)
		if entry.get("racket", false):
			# The racket hand is posed by its real frame, with a free wrist.
			if motion != null:
				motion.measured_palm = true
				motion.wrist_limit = 90.0
			var racket := PROPS.tennis_racket(GRIP_HANDLE)
			racket.scale = Vector3.ONE * RACKET_SCALE
			stage.add_child(racket)
			_rackets.append(racket)
		else:
			_rackets.append(null)

	_build_hoop(stage)
	_basketball = _ball(stage, 0.23, PROPS.basketball_material())
	var felt := StandardMaterial3D.new()
	felt.albedo_color = Color("#eaff5b")
	felt.roughness = 0.9
	_tennis_ball = _ball(stage, 0.085, felt)
	_dribble_ball = _ball(stage, 0.23, _basketball.material_override)
	_racket_ball = _ball(stage, 0.085, felt)
	_volleyball = _ball(stage, 0.2, PROPS.volleyball_material())
	_camera = Camera3D.new()
	_camera.fov = 34.0
	stage.add_child(_camera)
	_camera.make_current()


func _ball(parent: Node3D, radius: float, material: Material) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	var ball := MeshInstance3D.new()
	ball.mesh = sphere
	ball.material_override = material
	parent.add_child(ball)
	return ball


## The hoop on the basketball side: pole, backboard, rim and net, facing the
## middle of the stage (the shot comes from +x).
func _build_hoop(stage: Node3D) -> void:
	var paint := func(tint: Color, alpha := 1.0) -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(tint, alpha)
		material.roughness = 0.5
		if alpha < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.07
	pole.height = HOOP.y + 0.5
	_part(stage, pole, Vector3(HOOP.x - 0.95, pole.height * 0.5, HOOP.z - 0.25), paint.call(VISUAL.PANEL))
	var arm := BoxMesh.new()
	arm.size = Vector3(0.62, 0.08, 0.08)
	_part(stage, arm, Vector3(HOOP.x - 0.66, HOOP.y + 0.35, HOOP.z - 0.1), paint.call(VISUAL.PANEL))
	var board := BoxMesh.new()
	board.size = Vector3(0.06, 0.95, 1.45)
	_part(stage, board, Vector3(HOOP.x - RIM_RADIUS - 0.12, HOOP.y + 0.42, HOOP.z), paint.call(VISUAL.CREAM, 0.92))
	var square := BoxMesh.new()
	square.size = Vector3(0.065, 0.42, 0.56)
	_part(stage, square, Vector3(HOOP.x - RIM_RADIUS - 0.115, HOOP.y + 0.3, HOOP.z), paint.call(VISUAL.CORAL))
	var rim := TorusMesh.new()
	rim.inner_radius = RIM_RADIUS - 0.02
	rim.outer_radius = RIM_RADIUS + 0.015
	rim.rings = 32
	_part(stage, rim, HOOP, paint.call(Color("#ff7a2e")))
	var net := CylinderMesh.new()
	net.top_radius = RIM_RADIUS - 0.01
	net.bottom_radius = RIM_RADIUS * 0.62
	net.height = 0.46
	net.cap_top = false
	net.cap_bottom = false
	_net = _part(stage, net, HOOP + Vector3.DOWN * 0.23, paint.call(VISUAL.CREAM, 0.55))


func _part(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	parent.add_child(part)
	return part


# --- Timeline -------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_clock += delta
	var t := _clock
	var beat := int(floor(t / BEAT))
	var in_beat := fposmod(t, BEAT) / BEAT
	# Beat envelope: 1 on the beat, fading over it.
	var pulse := pow(1.0 - in_beat, 3.0)
	if beat != _last_beat:
		_last_beat = beat
		if not action:
			_on_beat(beat, t)
	if not _logo_shown and t >= LOGO_AT:
		_show_logo(true)
	_cut_logo_cue()
	var ct := -1.0
	if action:
		ct = cue_time(delta)
		while dans_done < DANS.size() and ct >= DANS[dans_done]:
			_dan(dans_done)
		if dans_done == DANS.size() and ct >= DANS[DANS.size() - 1] + DAN_HOLD:
			_close()
	_pose_cast(t, ct, delta, pulse)
	_place_camera(t, beat, in_beat, ct)
	if action:
		_action_balls(ct)
	else:
		_fly_balls(t)
		_tennis_balls(t, beat)
	_swish = maxf(_swish - delta * 2.5, 0.0)
	if _net != null:
		_net.scale = Vector3(1.0 - 0.12 * _swish, 1.0 + 0.45 * _swish, 1.0 - 0.12 * _swish)
	_backdrop.pulse = pulse if t >= BAR else 0.0
	_backdrop.queue_redraw()
	_overlay.dip = move_toward(_overlay.dip, 0.0, delta * 1.8)
	_overlay.queue_redraw()
	_shake = maxf(_shake - delta * 3.0, 0.0)
	_punch = maxf(_punch - delta * 4.0, 0.0)
	_surface.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 20.0 * _shake * _shake
	if _logo_shown and not action:
		_press.modulate.a = 0.45 + 0.55 * pulse
		_brand.scale = Vector2.ONE * (1.0 + 0.025 * pulse)


## Seconds into the voice cue as heard, once "press start" restarted it.
func cue_time(delta: float) -> float:
	if _dan_voice != null and _dan_voice.playing:
		var heard := _dan_voice.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		cue_clock = maxf(cue_clock, heard)
	else:
		cue_clock += delta
	return cue_clock


## Everything that starts exactly on a beat before "press start": cuts,
## captions, flashes.
func _on_beat(beat: int, t: float) -> void:
	if beat < 4:
		# Cold open: a caption and a soft dip per close-up.
		_pop_caption(COLD_OPEN[beat][1], COLD_TINTS[beat])
		_dip(0.22)
		FX.play(self, SWING_SOUND, -12.0, 1.0 + beat * 0.05)
	elif beat < 8:
		# Split screen: the sports' fields slam in and the divider rocks on each beat.
		_caption.modulate.a = 0.0
		_backdrop.fields = 1.0
		_backdrop.lean = 0.12 * (1.0 if beat % 2 == 0 else -1.0)
		# One sport per beat (basketball, tennis, volleyball), then all three.
		var words: Array = [[_left_word], [_right_word], [_center_word], [_left_word, _right_word, _center_word]][beat - 4]
		for word in words:
			word.modulate.a = 1.0
			word.pivot_offset = word.size * 0.5
			word.scale = Vector2.ONE * 1.18
			create_tween().tween_property(word, "scale", Vector2.ONE, BEAT * 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_dip(0.12)
	elif beat < 12:
		# Wide shot: the words leave, the balls are on their way.
		for word in [_left_word, _right_word, _center_word]:
			create_tween().tween_property(word, "modulate:a", 0.0, BEAT * 0.5)
		if beat == 8:
			_dip(0.26)
			FX.play(self, FX.SFX_WHOOSH, -8.0)
	if beat == int(floor((LOGO_AT - LOGO_CUE_HIT) / BEAT)) and _logo_voice == null:
		# Start the cue so its own hit lands on LOGO_AT.
		get_tree().create_timer(maxf(LOGO_AT - LOGO_CUE_HIT - t, 0.0), true, false, true).timeout.connect(_play_logo_cue)


func _pop_caption(text: String, tint: Color) -> void:
	_caption.text = text
	_caption.add_theme_color_override("font_color", tint)
	_caption.modulate.a = 1.0
	_caption.pivot_offset = _caption.size * 0.5
	_caption.scale = Vector2.ONE * 1.25
	create_tween().tween_property(_caption, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func _play_logo_cue() -> void:
	if _logo_voice != null or action:
		return
	_logo_voice = AudioStreamPlayer.new()
	_logo_voice.stream = LOGO_CUE
	_logo_voice.bus = "sfx"
	add_child(_logo_voice)
	_logo_voice.play()


## The logo plays "Recanto Sports, to the game" only: the cue fades out before
## its "dan dan dan", which is kept for "press start".
func _cut_logo_cue() -> void:
	if _logo_voice == null or not _logo_voice.playing or _logo_voice.has_meta("cut"):
		return
	if action or _logo_voice.get_playback_position() >= CUE_STOP - 0.12:
		_logo_voice.set_meta("cut", true)
		var fade := create_tween()
		fade.tween_property(_logo_voice, "volume_db", -40.0, 0.12)
		fade.tween_callback(_logo_voice.stop)


func _dip(strength: float) -> void:
	_overlay.dip = maxf(_overlay.dip, strength)


## The two balls collide: logo reveal, subtle camera reaction, confetti and crowd.
func _show_logo(with_cue: bool) -> void:
	_logo_shown = true
	if with_cue:
		_play_logo_cue()
	_shake = 0.25
	_dip(0.24)
	FX.play(self, IMPACT_SOUND, -5.0, 0.85)
	FX.play(self, CHEER_SOUND, -11.0)
	_caption.modulate.a = 0.0
	_backdrop.fields = 0.85
	_backdrop.lean = 0.0
	create_tween().tween_property(_backdrop, "logo_glow", 1.0, BEAT)
	create_tween().tween_property(_overlay, "bars", 0.0, BEAT).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_brand.pivot_offset = _brand.size * 0.5
	_brand.scale = Vector2.ONE * 1.12
	var slam := create_tween().set_parallel(true)
	slam.tween_property(_brand, "modulate:a", 1.0, 0.06)
	slam.tween_property(_brand, "scale", Vector2.ONE, BEAT * 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not action:
		slam.tween_property(_press, "modulate:a", 1.0, BEAT).set_delay(BEAT)
	var center := _brand.global_position + _brand.size * 0.5
	FX.confetti(_surface, center + Vector2(-320, 40), 32, 520.0)
	FX.confetti(_surface, center + Vector2(320, 40), 32, 520.0)


## One "dan" of the cue (0..2): the basket, the smash, the celebration.
func _dan(index: int) -> void:
	dans_done = index + 1
	_shake = 0.16 + 0.05 * index
	_punch = 0.32
	_dip(0.12)
	if DAN_WORDS[index] != "":
		_pop_caption(DAN_WORDS[index], DAN_TINTS[index])
	else:
		create_tween().tween_property(_caption, "modulate:a", 0.0, 0.15)
	if index == DANS.size() - 1:
		# The logo slams back to its place.
		_brand.position = _brand.get_meta("home", _brand.position)
		_brand.pivot_offset = _brand.size * 0.5
		_brand.scale = Vector2.ONE * 1.10
		create_tween().tween_property(_brand, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if index == 0:
		_swish = 1.0
		var at := _camera.unproject_position(HOOP)
		FX.confetti(_surface, at, 28, 460.0)
	if index == DANS.size() - 1:
		FX.play(self, CHEER_SOUND, -7.0)
		var center := _brand.global_position + _brand.size * 0.5
		FX.confetti(_surface, center + Vector2(-300, 60), 40, 580.0)
		FX.confetti(_surface, center + Vector2(300, 60), 40, 580.0)


## After the last "dan": the curtain closes, then the menu opens.
func _close() -> void:
	if _leaving or _curtain.has_meta("closing"):
		return
	_curtain.set_meta("closing", true)
	_curtain.progress = 0.0
	_surface.move_child(_curtain, _surface.get_child_count() - 1)
	FX.play(self, FX.SFX_WHOOSH, -16.0)
	var close := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	close.tween_property(_curtain, "progress", 1.0, CURTAIN_TIME)
	close.tween_callback(_leave)


# --- Cast -------------------------------------------------------------------------

## Pose of the cast: idle clips, the dribble and the rackets, the groove on
## the beat after the logo, and the action on "press start" ([param ct] is
## the cue time then, -1 before).
func _pose_cast(t: float, ct: float, delta: float, pulse: float) -> void:
	for i in _cast.size():
		var athlete := _cast[i]
		var motion := _motions[i]
		var entry: Dictionary = CAST[i]
		var clip: String = entry.clip
		var phase := -1.0
		var lift := 0.0
		if action:
			if i == SHOOTER:
				# Gather, then jump on the release; the jump peaks as the ball flies.
				var jump := clampf((ct - (SHOT_RELEASE - 0.12)) / 0.6, 0.0, 1.0)
				lift = 0.34 * sin(jump * PI)
				clip = "jump_rise" if jump > 0.0 else "idle"
				phase = jump if jump > 0.0 else -1.0
				var to_hoop := HOOP - athlete.global_position
				athlete.rotation.y = lerp_angle(athlete.rotation.y, atan2(to_hoop.x, to_hoop.z), 1.0 - exp(-14.0 * delta))
			elif i == SMASHER:
				# A little jump into the smash on the second "dan".
				lift = 0.22 * sin(clampf((ct - (DANS[1] - 0.25)) / 0.5, 0.0, 1.0) * PI)
			elif i == HITTER:
				# Up into the spike: the top of the jump is the second "dan".
				var jump := clampf((ct - (DANS[1] - SPIKE_RISE)) / (2.0 * SPIKE_RISE), 0.0, 1.0)
				lift = SPIKE_LIFT * sin(jump * PI)
				if jump > 0.0:
					clip = "spike"
					phase = clampf((ct - (DANS[1] - SPIKE_RISE - 0.15)) / 0.98, 0.0, 1.0)
			if i == SMASHER or i == RALLY_PARTNER:
				_turn(athlete, -signf(athlete.position.x) * 0.22, delta)
			if ct >= DANS[2]:
				# Everyone celebrates on the third "dan".
				var cheer := clampf((ct - DANS[2]) / 0.55, 0.0, 1.0)
				clip = "nice1"
				phase = cheer
				lift = maxf(lift, 0.30 * sin(cheer * PI))
		var rallying := _logo_shown and not action and (i == SMASHER or i == RALLY_PARTNER)
		if rallying:
			# Face the partner across the rally.
			var partner := _cast[RALLY_PARTNER if i == SMASHER else SMASHER]
			var across := partner.global_position - athlete.global_position
			_turn(athlete, atan2(across.x, across.z), delta)
		var groove := 0.035 * pulse if _logo_shown and not action else 0.0
		athlete.position.y = lift
		athlete.scale = Vector3(1.0 + groove * 0.5, 1.0 - groove, 1.0 + groove * 0.5)
		if motion == null:
			continue
		motion.animate(clip, delta, 0.9, phase < 0.0, phase, lift <= 0.0)
		if _rackets[i] != null:
			# The racket hand stays closed around the handle in every pose.
			motion.set_hand_wrap(1.0, GRIP_WRAP)
		if entry.get("setter", false) and not action:
			_set_volleyball(athlete, motion, t)
		if action and entry.get("setter", false) and ct < DANS[2]:
			_action_set(athlete, motion, ct)
		if action and i == HITTER and ct < DANS[2]:
			_spike(athlete, motion, ct)
		if entry.get("dribble", false):
			if action:
				_shoot_arms(athlete, motion, ct)
			else:
				_dribble(athlete, motion, t)
		if i == SMASHER and not _logo_shown and not action:
			# The serve: overhead onto the toss on beat SERVE_HIT of every bar.
			var bar_start := floorf(t / BAR) * BAR
			_swing(athlete, motion, t, bar_start + SERVE_HIT * BEAT, SERVE)
		if rallying:
			# This player's hits are every other beat (the lead player's on even beats).
			var parity := 0 if i == SMASHER else 1
			var hit_beat := roundi((t / BEAT - parity) / 2.0) * 2 + parity
			_swing(athlete, motion, t, hit_beat * BEAT)
		if action and _rackets[i] != null:
			if ct >= DANS[2]:
				_swing(athlete, motion, ct, DANS[2], CHEER)
			elif i == SMASHER:
				# The smash is a serve onto the toss, hit on the second "dan".
				_swing(athlete, motion, ct, DANS[1], SERVE)
		# No arm through the body: an arm inside the head or the trunk is
		# taken out (volley_touch.keep_arms_out), before the racket is gripped.
		TOUCH.keep_arms_out(motion, athlete.global_basis.orthonormalized())
		if _rackets[i] != null:
			grip(_rackets[i], motion)


## The volleyball setter keeps the ball up on the beat: overhead sets, the
## ball leaving the hands on each beat and coming back on the next. The hands
## catch it over the forehead, give a little and push it up; while held the
## ball rests on the real palms (volley_touch.gd), so they always touch it.
func _set_volleyball(athlete: Node3D, motion: MOTION, t: float) -> void:
	var cycle := TOUCH.set_cycle(t / BEAT, SET_CATCH, SET_GIVE, SET_PUSH)
	_volleyball.visible = true
	_volleyball.rotate_x(0.08)
	if motion == null:
		_volleyball.global_position = athlete.to_global(Vector3(0.0, SET_CATCH + 0.2, 0.12))
		return
	_set_hands(athlete, motion, float(cycle.hand))
	var held := TOUCH.ball_on_palms(motion, [-1.0, 1.0], _set_out(athlete), VOLLEYBALL_RADIUS)
	_volleyball.global_position = held + Vector3.UP * SET_RISE * 4.0 * float(cycle.flight) * (1.0 - float(cycle.flight))

## Both hands up and ahead of the forehead, just outside the big head (the
## arms stretch to get there), [param height] − SET_CATCH further out; palms
## facing the ball.
func _set_hands(athlete: Node3D, motion: MOTION, height: float) -> void:
	var basis := athlete.global_basis.orthonormalized()
	motion.stretch_limit = TOUCH.OVERHEAD_STRETCH
	for side in [-1.0, 1.0]:
		var wrist := TOUCH.overhead_wrist(motion, basis, side, SET_HANDS_APART, height - SET_CATCH)
		motion.reach_experimental_arm(side, wrist, basis * Vector3(side, -0.1, 0.5), basis * Vector3(0.0, 1.0, 0.3), _set_out(athlete))
	TOUCH.keep_arms_out(motion, basis)

## Way the set pushes the ball: up and a little ahead (away from the head).
static func _set_out(athlete: Node3D) -> Vector3:
	return (athlete.global_basis.orthonormalized() * Vector3(0.0, 1.0, 1.1)).normalized()

## Action, setter: catches the volleyball from wherever it was at "press
## start" and sets it to the hitter at SET_AT; after that the clip carries
## the arms (they drop into the celebration).
func _action_set(athlete: Node3D, motion: MOTION, ct: float) -> void:
	if motion == null:
		return
	if ct > SET_AT + 0.2:
		TOUCH.release_stretch(motion)
		return
	# Hands come to the catch, give, and push the set away.
	var into := clampf((ct - DAN_FROM) / (SET_AT - DAN_FROM), 0.0, 1.0)
	var height := lerpf(SET_CATCH, SET_CATCH - SET_GIVE, smoothstep(0.0, 0.6, into))
	if into >= 0.6:
		height = lerpf(SET_CATCH - SET_GIVE, SET_PUSH, smoothstep(0.6, 1.0, into))
	if ct > SET_AT:
		height = lerpf(SET_PUSH, SET_CATCH, smoothstep(SET_AT, SET_AT + 0.2, ct))
	_set_hands(athlete, motion, height)
	if ct <= SET_AT:
		var held := TOUCH.ball_on_palms(motion, [-1.0, 1.0], _set_out(athlete), VOLLEYBALL_RADIUS)
		# The ball comes down onto the hands from where it was.
		_volleyball.visible = true
		_volleyball.global_position = _volley_from.lerp(held, smoothstep(0.0, 0.5, into)) if into < 0.5 else held
		_set_from = held

## Action, hitter: the arm cocks back over the shoulder, swings up into the
## ball at the top of the jump (DANS[1]) and follows through; the other arm
## points at the set and pulls down. The set flies from the setter's hands
## to the hitting palm, landing exactly on it at the contact; the spike then
## sends the ball down onto the floor in front, where it bounces.
func _spike(athlete: Node3D, motion: MOTION, ct: float) -> void:
	if motion == null:
		return
	if ct > DANS[1] + 0.3:
		TOUCH.release_stretch(motion)
		if _spike_from != Vector3.INF:
			_fly_spiked(ct)
		return
	var basis := athlete.global_basis.orthonormalized()
	var s := ct - DANS[1]
	var way: Vector3
	if s < 0.0:
		way = (basis * SPIKE_COCK).normalized().slerp((basis * SPIKE_CONTACT).normalized(), smoothstep(-0.14, 0.0, s))
	else:
		var follow := smoothstep(0.0, 0.22, s)
		var out := (basis * SPIKE_OUT).normalized()
		way = (basis * SPIKE_CONTACT).normalized().slerp(out, minf(follow * 2.0, 1.0)) if follow < 0.5 \
			else out.slerp((basis * SPIKE_THROUGH).normalized(), follow * 2.0 - 1.0)
	motion.stretch_limit = SPIKE_STRETCH
	var palm_way := (basis * Vector3(0.0, 0.2, 1.0)).normalized()
	motion.reach_experimental_arm(1.0, TOUCH.around_head(motion, way, SPIKE_SHELL),
		basis * Vector3(1.0, -0.2, -0.3), way, palm_way)
	# The other arm points up at the set, then pulls down beside the body.
	var aim_way := (basis * Vector3(-0.55, 1.0, 0.6)).normalized() if s < 0.0 else (basis * Vector3(-1.0, -0.5, 0.35)).normalized()
	motion.reach_experimental_arm(-1.0, TOUCH.around_head(motion, aim_way, SPIKE_SHELL),
		basis * Vector3(-1.0, -0.3, -0.2), aim_way, palm_way)
	TOUCH.keep_arms_out(motion, basis)
	var contact := TOUCH.ball_on_palms(motion, [1.0], palm_way, VOLLEYBALL_RADIUS)
	if ct > SET_AT and s < 0.0 and _set_from != Vector3.INF:
		# The set: an arc from the setter's hands that lands on the palm.
		var v := clampf((ct - SET_AT) / (DANS[1] - SET_AT), 0.0, 1.0)
		_volleyball.visible = true
		_volleyball.global_position = _set_from.lerp(contact, v) + Vector3.UP * SET_ARC * 4.0 * v * (1.0 - v)
		_volleyball.rotate_x(0.1)
	elif s >= 0.0:
		if _spike_from == Vector3.INF:
			_spike_from = contact
			_volleyball.global_position = contact
			_volley_velocity = (basis * SPIKE_DIRECTION).normalized() * SPIKE_SPEED
			_volley_last = ct
		_fly_spiked(ct)

## The spiked volleyball under gravity, bouncing on the floor.
func _fly_spiked(ct: float) -> void:
	var dt := maxf(ct - _volley_last, 0.0)
	_volley_last = ct
	_volley_velocity.y -= 9.8 * dt
	var at := _volleyball.global_position + _volley_velocity * dt
	if at.y < VOLLEYBALL_RADIUS and _volley_velocity.y < 0.0:
		at.y = VOLLEYBALL_RADIUS
		_volley_velocity.y = -_volley_velocity.y * BOUNCE_KEEP
		_volley_velocity.x *= 0.8
		_volley_velocity.z *= 0.8
	_volleyball.global_position = at
	_volleyball.rotate_x(-0.3)

## The lead basketball player dribbles on the beat: the ball hits the floor on
## each beat and the hand rides its top. The ball is his own (_dribble_ball):
## he never dribbles an empty hand.
func _dribble(athlete: Node3D, motion: MOTION, t: float) -> void:
	var bounce := 1.0 - pow(absf(fposmod(t / BEAT + 0.5, 1.0) * 2.0 - 1.0), 2.0)
	var ball := athlete.to_global(Vector3(0.36, lerpf(0.23, 0.66, bounce), 0.26))
	_dribble_ball.global_position = ball
	_dribble_ball.rotate_x(0.12)
	var top := ball + Vector3.UP * 0.25
	motion.reach_experimental_arm(1.0, top, athlete.global_basis * Vector3(0.6, -0.5, -0.4),
		athlete.global_basis * Vector3(0, 0, 1), Vector3.DOWN)


## Racket strokes as keyframes in the athlete's space (+z = facing, the
## racket hand on +x): beat offset from the hit, the middle of the palm, the
## racket's direction (grip to head) and the way its strings face. The racket
## is about half the chibi's height and the head is big, so every key keeps
## the racket head clear of the head and torso: the backswing and the toss
## loop stay outside the shoulder, contacts are beside or above-beside the
## head, and the finishes cross low in front of the body, not over the
## shoulder. Every palm point is within the arm's reach (about 0.3 m from the
## shoulder): a key the arm cannot reach turns the racket somewhere else.
##
## The racket goes from one key to the next the short way round, so a move
## between far-apart directions has a key in between that keeps it outside
## the body (e.g. pointing out to the side before swinging back).
##
## Groundstroke (forehand): ready in front, out to the side, unit turn with
## the racket up and back, the head drops below the hand, low-to-high into contact beside and in
## front of the hip with the racket pointing out, finish across the chest.
const STROKE := [
	[-0.80, Vector3(0.14, 0.64, 0.22), Vector3(-0.20, 0.25, 0.95), Vector3(0, 1, 0)],
	[-0.62, Vector3(0.34, 0.70, 0.10), Vector3(0.85, 0.35, 0.10), Vector3(0, 0, 1)],
	[-0.45, Vector3(0.40, 0.86, -0.20), Vector3(0.40, 0.65, -0.65), Vector3(1, 0, 0)],
	[-0.15, Vector3(0.42, 0.64, -0.10), Vector3(0.45, -0.45, -0.77), Vector3(0, 0, 1)],
	[0.00, Vector3(0.36, 0.70, 0.16), Vector3(0.95, 0.10, 0.30), Vector3(0, 0, 1)],
	[0.25, Vector3(0.10, 0.68, 0.20), Vector3(-0.65, -0.45, 0.62), Vector3(0, 1, 0)],
	[0.60, Vector3(0.14, 0.64, 0.22), Vector3(-0.20, 0.25, 0.95), Vector3(0, 1, 0)],
]
## Serve: racket forward, trophy position (racket up behind the shoulder), the
## head drops behind the back, it swings up past the outside of the shoulder
## to contact above and beside the head, then down across in front of the legs.
const SERVE := [
	[-1.00, Vector3(0.18, 0.66, 0.20), Vector3(0.0, 0.30, 0.95), Vector3(-1, 0, 0)],
	[-0.78, Vector3(0.30, 0.78, 0.10), Vector3(0.75, 0.55, 0.35), Vector3(0, 0, 1)],
	[-0.55, Vector3(0.40, 0.94, -0.14), Vector3(0.25, 0.78, -0.58), Vector3(1, 0, 0)],
	[-0.22, Vector3(0.40, 0.98, -0.08), Vector3(0.18, -0.62, -0.76), Vector3(0, 0, 1)],
	[0.00, Vector3(0.34, 0.98, 0.00), Vector3(0.55, 0.80, 0.24), Vector3(0, 0, 1)],
	[0.18, Vector3(0.18, 0.84, 0.30), Vector3(0.0, 0.1, 1.0), Vector3(0, -1, 0)],
	[0.40, Vector3(0.08, 0.60, 0.22), Vector3(-0.55, -0.45, 0.70), Vector3(0, 1, 0)],
	[0.85, Vector3(0.18, 0.66, 0.20), Vector3(0.0, 0.30, 0.95), Vector3(-1, 0, 0)],
]
## Celebration: the racket held up and out to the side.
const CHEER := [[0.0, Vector3(0.34, 0.98, 0.10), Vector3(0.45, 0.85, 0.20), Vector3(0, 0, 1)]]
## Grip to the middle of the strings (racket units 0.48, scaled).
const RACKET_REACH := 0.48 * RACKET_SCALE

## Racket arm along [param keys] (STROKE, SERVE, CHEER) around a hit at
## [param hit_t]: the hand is posed by its measured frame so the racket points
## where the key says, and the palm lands on the key's point.
static func _swing(athlete: Node3D, motion: MOTION, t: float, hit_t: float, keys: Array = STROKE) -> void:
	var s := (t - hit_t) / BEAT
	var key := _stroke_key(keys, s)
	var basis := athlete.global_basis.orthonormalized()
	var direction: Vector3 = (basis * (key[1] as Vector3)).normalized()
	var strings: Vector3 = basis * (key[2] as Vector3)
	strings = (strings - direction * strings.dot(direction)).normalized()
	# The grip puts the head GRIP_TURN from the fingers toward the thumb, about the palm normal.
	var fingers := direction.rotated(strings, -GRIP_TURN)
	var palm_point := athlete.to_global(key[0])
	var wrist := palm_point - motion.palm_offset(1.0, fingers, strings)
	motion.reach_experimental_arm(1.0, wrist, basis * Vector3(0.6, -0.6, -0.2), fingers, strings)


## Pose along the keys at [param s] beats from the hit: [palm, direction, strings].
static func _stroke_key(keys: Array, s: float) -> Array:
	var first: Array = keys[0]
	if keys.size() == 1 or s <= first[0]:
		return [first[1], first[2], first[3]]
	for k in range(1, keys.size()):
		var b: Array = keys[k]
		if s <= b[0]:
			var a: Array = keys[k - 1]
			var u := smoothstep(a[0], b[0], s)
			return [(a[1] as Vector3).lerp(b[1], u),
				(a[2] as Vector3).normalized().slerp((b[2] as Vector3).normalized(), u),
				(a[3] as Vector3).normalized().slerp((b[3] as Vector3).normalized(), u)]
	var last: Array = keys[keys.size() - 1]
	return [last[1], last[2], last[3]]


## Where the middle of the strings is at a key's moment (athlete space).
static func _key_head(keys: Array, s: float) -> Vector3:
	var key := _stroke_key(keys, s)
	return (key[0] as Vector3) + (key[1] as Vector3).normalized() * RACKET_REACH


## Middle of the strings of cast member [param i]'s racket.
func _racket_head(i: int) -> Vector3:
	return _rackets[i].global_transform * Vector3(0, 0.48, 0)


## Tennis before "press start" (silent: no hit sounds). Before the logo the
## lead tennis player serves once per bar: the toss peaks and the racket meets
## it on the bar's third beat, then the ball shoots away. After it, she and
## RALLY_PARTNER face each other and rally, one hit per beat; the ball goes
## from one racket head to the other.
func _tennis_balls(t: float, beat: int) -> void:
	var server := _cast[SMASHER]
	if not _logo_shown:
		var into := fposmod(t, BAR)
		var hit_t := SERVE_HIT * BEAT
		var toss_from := server.to_global(Vector3(-0.12, 0.95, 0.32))
		# The toss rises to where the racket head will be at the hit.
		var apex: Vector3 = _racket_head(SMASHER) if absf(into - hit_t) < 0.03 else _racket_ball.get_meta("apex", server.to_global(Vector3(0.3, 2.1, 0.4)))
		if absf(into - hit_t) < 0.03:
			_racket_ball.set_meta("apex", apex)
		_racket_ball.visible = true
		if into < hit_t:
			var toss := into / hit_t
			_racket_ball.global_position = toss_from.lerp(apex, 1.0 - pow(1.0 - toss, 2.0))
			_racket_ball.set_meta("hit_at", _racket_ball.global_position)
		else:
			var from: Vector3 = _racket_ball.get_meta("hit_at", apex)
			_racket_ball.global_position = from + Vector3(0.55, -0.25, 1.0).normalized() * (into - hit_t) * 13.0
			_racket_ball.visible = into - hit_t < 0.5
		return
	# Rally: hitter on even beats is the lead player, on odd beats her partner.
	var hitter: int = SMASHER if beat % 2 == 0 else RALLY_PARTNER
	var receiver: int = RALLY_PARTNER if hitter == SMASHER else SMASHER
	if _last_hit != beat:
		_last_hit = beat
		_racket_ball.set_meta("hit_at", _racket_head(hitter))
	var from: Vector3 = _racket_ball.get_meta("hit_at", _racket_head(hitter))
	var u := fposmod(t, BEAT) / BEAT
	_racket_ball.visible = true
	_racket_ball.global_position = from.lerp(_racket_head(receiver), u) + Vector3.UP * RALLY_ARC * 4.0 * u * (1.0 - u)


## Puts the racket in the closed right hand: the handle crosses the palm
## diagonally toward the thumb, just off the palm, so the curled fingers wrap
## it; the head points past the thumb side.
static func grip(racket: Node3D, motion: MOTION) -> void:
	var surface: Array = motion.palm_surface(1.0)
	var palm_at: Vector3 = surface[0]
	var facing: Vector3 = surface[1]
	var fingers: Vector3 = surface[2]
	# The right hand's thumb side: fingers × back of the hand.
	var thumb_side := fingers.cross(-facing).normalized()
	var handle := (thumb_side * GRIP_ACROSS + fingers * GRIP_ALONG).normalized()
	var face := handle.cross(facing).normalized()
	var at := palm_at + facing * GRIP_DEPTH + fingers * GRIP_SHIFT
	racket.global_transform = Transform3D(Basis(face, handle, face.cross(handle)).scaled(Vector3.ONE * RACKET_SCALE), at)


func _turn(athlete: Node3D, yaw: float, delta: float) -> void:
	athlete.rotation.y = lerp_angle(athlete.rotation.y, yaw, 1.0 - exp(-8.0 * delta))


## The shooter's hands: on the ball until the release, then the shooting arm
## reaches up toward the hoop and the guide hand stays up beside it.
func _shoot_arms(athlete: Node3D, motion: MOTION, ct: float) -> void:
	var toward := (HOOP - athlete.global_position)
	toward.y = 0.0
	toward = toward.normalized()
	var basis := athlete.global_basis.orthonormalized()
	if ct < SHOT_RELEASE:
		# Gather: both hands bring the ball up from the dribble, in front of
		# the chest, to the set point up and ahead of the head (outside it);
		# each hand on its own side of the ball, palms on it.
		var gather := smoothstep(DAN_FROM, SHOT_RELEASE, ct)
		var chest := athlete.to_global(Vector3(0.0, 0.9, 0.0)) + basis * Vector3(0.0, 0.0, TOUCH.TORSO_RADIUS + SHOT_BALL_RADIUS + 0.08)
		var set_point := TOUCH.around_head(motion, basis * Vector3(0.25, 0.85, 0.6), SHOT_BALL_RADIUS + 0.05)
		var a := _shot_from.lerp(chest, gather)
		var b := chest.lerp(set_point, gather)
		var center := a.lerp(b, gather)
		for side in [1.0, -1.0]:
			var across: Vector3 = basis.x * side
			motion.reach_experimental_arm(side, center + across * (SHOT_BALL_RADIUS + 0.03) + Vector3.DOWN * 0.04,
				basis * Vector3(side, -0.5, -0.1), Vector3.UP, -across)
		TOUCH.keep_arms_out(motion, basis)
		# The ball between the palms.
		_dribble_ball.global_position = TOUCH.palms(motion, [-1.0, 1.0])
		return
	var up_reach := athlete.global_position + Vector3.UP * (athlete.position.y + 1.55) + toward * 0.35
	for side in [1.0, -1.0]:
		var across: Vector3 = basis.x * side
		motion.reach_experimental_arm(side, up_reach + across * (0.10 if side > 0.0 else 0.22),
			basis * Vector3(side * 0.5, -0.6, -0.3), Vector3.UP, -across)


## The balls in the action: the shot is gathered, released and drops through
## the hoop on the first "dan"; the tennis ball is tossed up and smashed away
## on the second.
func _action_balls(ct: float) -> void:
	_dribble_ball.visible = false
	# The volleyball is the setter's and the hitter's (_action_set, _spike);
	# after the spike it keeps bouncing through the celebration.
	if _spike_from != Vector3.INF and ct >= DANS[2]:
		_fly_spiked(ct)
	_racket_ball.visible = false
	_dribble_ball.visible = true
	_racket_ball.visible = true
	var shooter := _cast[SHOOTER]
	var hold := shooter.to_global(Vector3(0.0, 1.45 - shooter.position.y * 0.0, 0.24))
	if ct < SHOT_RELEASE:
		# The hands carry it (_shoot_arms); the shot leaves from there.
		_dribble_ball.set_meta("release", _dribble_ball.global_position)
	elif ct < DANS[0]:
		var from: Vector3 = _dribble_ball.get_meta("release", hold)
		var u := (ct - SHOT_RELEASE) / (DANS[0] - SHOT_RELEASE)
		_dribble_ball.global_position = from.lerp(HOOP + Vector3.UP * 0.02, u) + Vector3.UP * SHOT_ARC * 4.0 * u * (1.0 - u)
		_dribble_ball.rotate_x(-0.25)
	else:
		# Through the net, then down to the floor with a small bounce.
		var fall := ct - DANS[0]
		var y := HOOP.y - 1.6 * fall - 4.9 * fall * fall
		if y < 0.23:
			y = 0.23 + absf(sin(fall * 6.0)) * 0.25 * exp(-fall * 2.0)
		_dribble_ball.global_position = Vector3(HOOP.x + fall * 0.4, y, HOOP.z + fall * 0.2)
	var smasher := _cast[SMASHER]
	var apex := smasher.to_global(_key_head(SERVE, 0.0))
	if ct < DANS[1]:
		var toss := clampf((ct - DAN_FROM) / (DANS[1] - DAN_FROM), 0.0, 1.0)
		_racket_ball.global_position = _toss_from.lerp(apex, 1.0 - pow(1.0 - toss, 2.0))
	else:
		var flight := ct - DANS[1]
		_racket_ball.global_position = apex + Vector3(0.9, -0.55, 1.6).normalized() * flight * 16.0


## Before the logo the two balls fly in from the sides and meet in the middle
## on LOGO_AT, where the logo takes their place.
func _fly_balls(t: float) -> void:
	var start := LOGO_AT - BAR * 0.75
	# They fly in from off screen and melt into the logo.
	_basketball.visible = t >= start and t < LOGO_AT
	_tennis_ball.visible = _basketball.visible
	if not _basketball.visible:
		return
	var meet := Vector3(0, 1.55, 1.2)
	var u := clampf((t - start) / (LOGO_AT - start), 0.0, 1.0)
	var arc := sin(u * PI) * 1.0
	if t < LOGO_AT:
		_basketball.global_position = Vector3(-3.6, 0.6, 0.8).lerp(meet + Vector3(-0.2, 0, 0), u * u) + Vector3(0, arc, 0)
		_tennis_ball.global_position = Vector3(3.6, 2.4, 0.8).lerp(meet + Vector3(0.1, 0, 0), u * u) + Vector3(0, arc * 0.5, 0)
	_basketball.rotate_y(0.05)


## Camera per section: one close-up per beat in bar 0, each trio in bar 1, a
## pull back to the wide shot in bar 2, then a slow drift; the action keeps
## the wide shot and every "dan" punches in.
func _place_camera(t: float, beat: int, in_beat: float, ct: float) -> void:
	var eye := Vector3(0, 1.45, 8.2)
	var look := Vector3(0, 1.05, 0)
	var fov := 34.0
	if action:
		# Wide and a little higher: the hoop (left) and the smash (right) both
		# stay in frame; the "dan"s punch in.
		var rise := smoothstep(DAN_FROM, DAN_FROM + 0.3, ct)
		eye = eye.lerp(Vector3(-0.3, 1.6, 8.0), rise)
		look = look.lerp(Vector3(-0.3, 1.3, 0), rise)
	elif t < BAR:
		var subject := _cast[COLD_OPEN[clampi(beat, 0, 3)][0]]
		var chest := subject.global_position + Vector3(0, 0.88, 0)
		var push := in_beat * 0.22
		# Alternate sides of the face on each cut, just under eye level.
		var across := 0.45 if beat % 2 == 0 else -0.45
		eye = chest + subject.global_basis * Vector3(across, 0.05, 2.7 - push)
		look = chest + Vector3(0, 0.05, 0)
		fov = 32.0
	elif t < BAR * 2.0:
		# Basketball, tennis, volleyball at the back, then all three.
		var group: Vector3 = [Vector3(-2.2, 1.0, -0.1), Vector3(2.2, 1.0, -0.1), Vector3(0.0, 1.0, -1.9), Vector3(0.0, 1.0, -0.6)][clampi(beat - 4, 0, 3)]
		var back := 5.2 if beat < 7 else 7.0
		eye = Vector3(group.x * 0.7, 1.3, group.z + back - in_beat * 0.3)
		look = group
		fov = 36.0
	elif t < LOGO_AT:
		var u := smoothstep(BAR * 2.0, LOGO_AT, t)
		eye = Vector3(0, 1.2, 4.6).lerp(Vector3(0, 1.45, 8.2), u)
		look = Vector3(0, 1.0, 0).lerp(Vector3(0, 1.05, 0), u)
	else:
		var since := t - LOGO_AT
		eye += Vector3(sin(since * 0.35) * 0.5, sin(since * 0.5) * 0.08, 0)
	_camera.fov = fov - 5.0 * _punch
	_camera.look_at_from_position(eye, look)


# --- Start ------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _leaving or action:
		return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not press:
		return
	get_viewport().set_input_as_handled()
	if press_ready():
		start_action()


## True once the "press any button" prompt has started to show.
func press_ready() -> bool:
	return _logo_shown and _clock >= PRESS_READY_AT


## "Press start": the cue jumps to just before its "dan dan dan" and the action
## follows its clock. Ignored until the prompt shows (press_ready()).
func start_action() -> void:
	if action or not press_ready():
		return
	action = true
	_cut_logo_cue()
	_shot_from = _dribble_ball.global_position
	_volley_from = _volleyball.global_position
	_toss_from = _racket_ball.global_position if _racket_ball.visible else _cast[SMASHER].to_global(Vector3(0.2, 1.0, 0.3))
	_dan_voice = AudioStreamPlayer.new()
	_dan_voice.stream = LOGO_CUE
	_dan_voice.bus = "sfx"
	add_child(_dan_voice)
	_dan_voice.play(DAN_FROM)
	cue_clock = DAN_FROM
	create_tween().tween_property(_press, "modulate:a", 0.0, 0.2)
	FX.play(self, FX.SFX_PRESS, -8.0)
	# The logo lifts out of the way so the shot and the hoop are in view; it
	# slams back on the last "dan". The captions take its place at the top.
	_brand.set_meta("home", _brand.position)
	create_tween().tween_property(_brand, "position:y", _brand.position.y - 420.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_caption.offset_left = -700
	_caption.offset_right = 700
	_caption.offset_top = 70
	_caption.offset_bottom = 250


func _leave() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	# "Press start" goes straight to the main menu (the title page is skipped).
	Engine.set_meta("recanto_entered", true)
	_curtain.progress = 1.0
	GameConfig.goto_scene(MENU)
