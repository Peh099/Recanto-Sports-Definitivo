extends Node3D
## Recanto tennis. Distances in metres, physics at a fixed 120 Hz.
## Tuning is original; equivalence with Aces' internal constants is not asserted.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
## Keys of the standard of every sport, changeable in the menu (player 1;
## the second keyboard player keeps the arrows and the numeric keypad).
const KEYS := preload("res://game/core/teclas_esportes.gd")
## Shot kinds in order (index = kind): topspin, slice, flat, lob, drop,
## zone, special or cancel, trick.
const SHOT_COMMANDS := ["topspin", "slice", "flat", "lob", "curta", "zone", "especial", "rolada"]
const ART := preload("res://game/ui/recanto/court_art.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const ATHLETE_ARM := preload("res://game/avatar/athlete_arm.gd")
const AVATAR_LOOK := preload("res://game/avatar/avatar_look.gd")
const FRIEND_CATALOG := preload("res://game/volleyball/catalog.gd")
const FRIEND_BOTS := preload("res://game/core/bots_amigos.gd")
const ATHLETE_PHYSICS := preload("res://game/avatar/athlete_physics.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
const TENNIS_VISUAL := preload("res://game/tennis/athlete_visual.gd")

const W := 4.115
const L := 11.885
const SERVICE := 6.40
const G := 18.0
const R := 0.12
const SHOTS := ["TOPSPIN", "SLICE", "FLAT", "LOB", "CURTA", "ZONE", "ESPECIAL"]
const COLORS := [Color("ff7759"), Color("58ceff"), Color("d49bff"), Color("ffd965"), Color("a2f9df"), Color("ffdf68"), Color("ffffff")]
const POINTS := ["0", "15", "30", "40"]
const TOSS_PEAK := 0.60
const SERVE_CONTACT := 0.105
# Recanto tuning, in metres and seconds.
const SPECIAL_INTRO := 0.72
const SPECIAL_AIM_TIME := 2.6
const SPECIAL_AIM_DRAIN := 28.0
const SPECIAL_BLOCK_WINDOW := 0.045
const SPECIAL_CONTACT_LEAD := 0.62
const ZONE_SPEED_SCALE := 0.28
const ZONE_COST := 33.0
const ZONE_AREA_RADIUS := 0.8
const ZONE_BLOCK_WINDOW := 0.16
const ZONE_BLOCK_REACH := 2.2
const TOSS_HEIGHT := 0.80
# Shoulder plus arm reach of the reference athlete at the release pose.
const TOSS_REFERENCE_REACH := 1.244
## Toss slightly to the right of the server (right-handed racket), the same
## for both teams: positive world X is the right hand for team 0 (facing -Z).
const TOSS_LATERAL := 0.06
const TOSS_SPEED := 2.4
const TOSS_GRAVITY := TOSS_SPEED / TOSS_PEAK
@export_category("Movimentação")
@export_range(1.0, 12.0) var movement_speed: float = 6.3
@export_range(5.0, 80.0) var acceleration: float = 38.0
@export_range(5.0, 80.0) var braking: float = 52.0
@export_range(0.0, 6.0) var charge_movement_speed: float = 2.4
@export_category("Câmera de partida")
@export var match_camera_position := Vector3(0, 12.0, 40.0)
@export var match_camera_focus := Vector3(0, 0.9, 5.7)
@export_range(10.0, 50.0) var match_camera_fov: float = 14.6
var player_count := 2
var lan: Node = null
var lan_bootstrap := false
var camera_side := 1.0
var actor_tags: Array[Label3D] = []
var doubles_lines: Array[Node3D] = []
var athletes: Array[Node3D] = []
var rigs: Array[Node3D] = []
var rackets: Array[Node3D] = []
var energy := [0.0, 0.0]
var durability := [3, 3]
var spare := [2, 2]
var buffer := [-10.0, -10.0]
var pressed_at := [-10.0, -10.0]
var shot_kind := [0, 0]
var charging := [false, false]
var powered := [false, false]
var held := [false, false]
var charge_value := [0.0, 0.0]
var last_button := [-1, -1]
var last_button_time := [-10.0, -10.0]
var swing_time := [0.0, 0.0]
var stun := [0.0, 0.0]
var trick_left := [0.0, 0.0]
var trick_dir := [Vector2.ZERO, Vector2.ZERO]
const TRICK_DURATION := 0.30
const TRICK_DISTANCE := 2.7
var trick_origin := [Vector3.ZERO, Vector3.ZERO]
var trick_target := [Vector3.ZERO, Vector3.ZERO]
var trick_duration := [TRICK_DURATION, TRICK_DURATION]
var trick_assisted := [false, false]
var trick_energy_paid := [0.0, 0.0]
var trick_grace := [0.0, 0.0]
var trick_recovery := [0.0, 0.0]
var stick_trick_latched := [false, false]
var ball: MeshInstance3D
var shadow: MeshInstance3D
var landing: MeshInstance3D
var velocity := Vector3.ZERO
var last_hit := 0
var incoming_kind := 0
var incoming_power := 0.0
var bounces := 0
var crossed := false
var service_flight := false
var net_touched := false
var faults := 0
var server := 0
var first_server := 0
var points := [0, 0]
var last_point_winner := -1
var games := [0, 0]
var sets := [0, 0]
var tiebreak := false
var state := "setup"
var resume_state := "serve"
var pause := false
var time := 0.0
var toss := 0.0
var serve_toss_origin := Vector3.ZERO
var serve_toss_valid := false
var serve_toss_height := TOSS_HEIGHT
var serve_pending := false
var serve_hit_at := 0.0
var serve_input_at := -1.0
var serve_kind := 0
var serve_grade := ""
var serve_speed := 0
var serve_pose := [0.0, 0.0]
var motion := [Vector2.ZERO, Vector2.ZERO]
var recoil := [Vector2.ZERO, Vector2.ZERO]
var trick_pending := [false, false]
var trick_started := [-10.0, -10.0]
var trick_cooldown := [0.0, 0.0]
var slow_active := [false, false]
var slow_spent := [0.0, 0.0]
var slow_used := [false, false]
var chance: MeshInstance3D
var chance_owner := -1
var chance_position := Vector3.ZERO
var palms: Array[Array] = []
var court_arms: Array[Array] = []
var arm_looks: Array[Dictionary] = []
var gait_phase: Array[float] = []
var tennis_visuals: Array[TENNIS_VISUAL] = []
const PAD_CONTROLS = preload("res://game/tennis/pad_controls.gd")
var pads_config = PAD_CONTROLS.new()
const IMPACT_FEEL := preload("res://game/core/impact_feel.gd")
var _feel := IMPACT_FEEL.new()
var controller_panel: PanelContainer
## Keyboard and mouse keys of tennis on the "Controles" panel (teclas_painel.gd).
var key_list: Control
var menu_help: Label
const CONTROLLER_SETTINGS := preload("res://game/tennis/controller_settings.gd")
var controller_settings: CONTROLLER_SETTINGS
var menu_controls: Array[Control] = []
var play_button: Button
var resume_button: Button
var held_actions := [{}, {}]
var active_pad := -1
var use_gamepad := false
var stroke_side := [1.0, 1.0]
var forehand_contact_event := {}
var _seen_forehand_serial := -1
var tournament := false
var camera_focus := Vector3.ZERO
var trail: Array[MeshInstance3D] = []
var trail_positions: Array[Vector3] = []
var trail_clock := 0.0
var speed_label: Label
var wait := 0.0
var aim := Vector2.ZERO
var zone_owner := -1
var zone_time := 0.0
var zone_base := 5
var zone_phase := "none"
var zone_windup := 0.0
var zone_target := Vector3.ZERO
var special_intercept := Vector3.ZERO
var special_start := Vector3.ZERO
var special_styles: Array[int] = []
var aim_camera: Camera3D
var was_cinematic := false
var cinematic_actor := -1
var hidden_aim_actor := -1
var special_aura: MeshInstance3D
var special_sparks: Array[MeshInstance3D] = []
var break_slot := -1
var break_serial := 0
var special_slow_scale := 1.0
var power_target_visible := false
var target_label: Label3D
var match_hud: Control
var special_overlay: Control
var local_two := false
var local_primary_slot := 0
var local_format := 2
var local_bot_looks: Array = []
## Friend bot of each local slot (slot -> name, game/core/bots_amigos.gd): its body and name.
var local_bot_names: Dictionary = {}
var simple := false
var difficulty := 1
var sets_to_win := 1
var ai_clock := [0.0, 0.0]
var ai_block_decision := [0, 0]
var release_expire := [-1.0, -1.0]
var ai_target := [Vector3.ZERO, Vector3.ZERO]
var camera: Camera3D
var score_rows: Array = []
var score_status: Label
var result_panel: VBoxContainer
var result_heading: Label
var result_detail: Label
var result_setup: Array[Control] = []
var winner_team := -1
var finish_reason := ""
const PROGRESS := preload("res://game/core/progresso_atleta.gd")
const END_SCREEN := preload("res://game/ui/recanto/fim_de_partida.gd")
const VERSUS := preload("res://game/ui/recanto/versus_intro.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
## Play styles given to CPU players by slot (people use their profile card).
const BOT_STYLES := ["equilibrado", "velocista", "potencia", "tecnico", "defensor", "saltador"]
## Athlete card in play per slot (game/core/atributos_atleta.gd Live).
var athlete_attrs: Array = []
## Slot of the last stroke (last_hit is only its team).
var last_hitter := -1
## True while the pre-match presentation is on screen (play is on hold).
var presenting := false
## Reward of the finished match ({} until it ends, see PROGRESS.finish_match).
var match_reward := {}
var match_rewarded := false
var notice: Label
var hint: Label
var hint_card: PanelContainer
## Command card of the bottom-left corner and its F1 sheet (painel_comandos.gd).
var painel: PainelComandos
var bars: Array[ProgressBar] = []
var charge_panels: Array[PanelContainer] = []
var charge_bars: Array[ProgressBar] = []
var charge_labels: Array[Label] = []
var charge_fill: StyleBoxFlat
var charge_display := [0.0, 0.0]
var shown_charge := [0.0, 0.0]
var shown_shot := [0, 0]
var scoreboard: PanelContainer
var menu: PanelContainer
var menu_title: Label
var mode_choice: OptionButton
var rules_choice: OptionButton
var cpu_choice: OptionButton
var length_choice: OptionButton
var audio: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor := 0
var previous_physics_ticks := -1
var sound_hit: AudioStream = preload("res://game/audio/sfx/tenis/raquetada.wav")
var sound_point: AudioStream = preload("res://game/audio/sfx/tenis/ponto.wav")
var rng := RandomNumberGenerator.new()
var smoke := false
var pause_menu: PauseMenu
var smoke_hits := 0
var smoke_points := 0
var smoke_kinds := {}

func _ready() -> void:
	if "--recanto-menu" in OS.get_cmdline_user_args() and not Engine.has_meta("tennis_menu_forwarded"):
		Engine.set_meta("tennis_menu_forwarded", true)
		if "--tennis-menu-preview" in OS.get_cmdline_user_args():
			get_tree().root.add_child.call_deferred(MenuPreview.new())
		get_tree().change_scene_to_file.call_deferred("res://game/ui/menu.tscn")
		return
	if "--tennis-verify" in OS.get_cmdline_user_args() and not Engine.has_meta("tennis_verify_running"):
		Engine.set_meta("tennis_verify_running", true)
		get_tree().change_scene_to_file.call_deferred("res://game/tennis/verify.tscn")
		return
	rng.randomize()
	var entry: Dictionary = GameConfig.get_meta("tennis_entry", {})
	if GameConfig.has_meta("tennis_entry"):
		GameConfig.remove_meta("tennis_entry")
	if entry.get("kind") == "local":
		local_primary_slot = int(entry.team)
		local_format = int(entry.count)
		local_bot_looks = entry.get("bots", [])
		local_bot_names = entry.get("bot_names", {})
	previous_physics_ticks = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 120
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	smoke = "--tennis-smoke" in OS.get_cmdline_user_args()
	_build_court()
	_build_players()
	_build_ui()
	_setup_controller_menu()
	lan = preload("res://game/tennis/lan_session.gd").new()
	lan.name = "TennisLAN"
	lan.court = self
	add_child(lan)
	Input.joy_connection_changed.connect(_pad_connection_changed)
	_reset_point()
	state = "setup"
	audio = AudioStreamPlayer.new()
	add_child(audio)
	if smoke:
		_start_match()
	elif entry.get("kind") == "local":
		mode_choice.select(1 if bool(entry.local_two) else 0)
		rules_choice.select(int(entry.simple))
		length_choice.select(int(entry.length))
		cpu_choice.select(int(entry.difficulty))
		_start_match()
	elif not entry.is_empty():
		lan.enter_from_menu.call_deferred(entry)
	if "--tennis-capture" in OS.get_cmdline_user_args():
		_capture_preview.call_deferred()

func _material(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if glow > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func _mesh(mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = pos
	item.material_override = _material(color)
	add_child(item)
	return item

func _box(pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, pos, color)

func _ring(pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.025
	mesh.outer_radius = radius + 0.025
	mesh.rings = 20
	mesh.ring_segments = 8
	return _mesh(mesh, pos, color)

func _build_court() -> void:
	ART.light_court(self, "tennis")
	_box(Vector3(0, -0.25, 0), Vector3(80, 0.4, 80), Color("#374363"))
	var surround := _box(Vector3(0, -0.035, 0), Vector3(16, 0.06, 35), Color("#27546c"))
	_surface(surround, Color("#27546c"))
	var court := _box(Vector3(0, 0, 0), Vector3(W * 2, 0.025, L * 2), Color("#338d80"))
	_surface(court, Color("#338d80"))
	for z in [-SERVICE * 0.5, SERVICE * 0.5]:
		var service_box := _box(Vector3(0, 0.015, z), Vector3(W * 2 - 0.06, 0.01, SERVICE - 0.06), Color("#3b9b88"))
		_surface(service_box, Color("#3b9b88"))
	for x in [-W, W]:
		_box(Vector3(x, 0.022, 0), Vector3(0.065, 0.02, L * 2), ART.CREAM)
	for z in [-L, -SERVICE, SERVICE, L]:
		_box(Vector3(0, 0.024, z), Vector3(W * 2, 0.02, 0.065), ART.CREAM)
	_box(Vector3(0, 0.025, 0), Vector3(0.065, 0.02, SERVICE * 2), ART.CREAM)
	for z in [-L, L]:
		_box(Vector3(0, 0.026, z), Vector3(0.065, 0.02, 0.3), ART.CREAM)
	# Open mesh net, batched into MultiMeshInstance3D (74 nodes -> 2).
	for x in [-5.0, 5.0]:
		_box(Vector3(x, 0.6, 0), Vector3(0.12, 1.2, 0.12), ART.MINT)
	var net_h_xforms: Array[Transform3D] = []
	for j in range(7):
		net_h_xforms.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.13 + j * 0.13, 0)))
	var net_h_box := BoxMesh.new()
	net_h_box.size = Vector3(10, 0.012, 0.012)
	_multimesh_batch(net_h_box, net_h_xforms, [], Color("#cbeadf"))
	var net_v_xforms: Array[Transform3D] = []
	for j in range(67):
		net_v_xforms.append(Transform3D(Basis.IDENTITY, Vector3(-4.95 + j * 0.15, 0.48, 0)))
	var net_v_box := BoxMesh.new()
	net_v_box.size = Vector3(0.009, 0.86, 0.009)
	_multimesh_batch(net_v_box, net_v_xforms, [], Color("#cbeadf"))
	_box(Vector3(0, 0.95, 0), Vector3(10, 0.06, 0.04), ART.CREAM)
	var side_win_xforms: Array[Transform3D] = []
	var side_win_colors: Array[Color] = []
	for side in [-1, 1]:
		for row in range(3):
			_box(Vector3(side * (8.5 + row * 0.7), 0.25 + row * 0.45, 0), Vector3(0.65, 0.5 + row * 0.9, 25), Color("#6b668f"))
		for j in range(9):
			var z := -16.0 + j * 4.0
			ART.tree(self, Vector3(side * (14.2 + float(j % 3)), 0, z), 4.0 + float(j % 3) * 0.65, Color("#484e89"), 2100 + j * 11 + int(side))
		for j in range(5):
			var z := -24.0 + j * 12.0
			var height := 4.6 + float(j % 3) * 2.2
			var x: float = side * (26.0 + float(j % 2) * 2.5)
			_box(Vector3(x, height * 0.5, z), Vector3(6.2, height, 7.3), Color("#55587f").lightened(float(j % 3) * 0.08))
			for window_row in range(3):
				for window_column in range(3):
					var tint := Color("#ffd59c") if (window_row + window_column + j) % 3 == 0 else Color("#798ab1")
					side_win_xforms.append(Transform3D(Basis.IDENTITY, Vector3(x - side * 3.12, 1.25 + window_row * 1.25, z + (window_column - 1) * 1.65)))
					side_win_colors.append(tint)
	var side_win_box := BoxMesh.new()
	side_win_box.size = Vector3(0.08, 0.54, 0.72)
	_multimesh_batch(side_win_box, side_win_xforms, side_win_colors, Color.WHITE)
	_arena_polish()
	if get_viewport().msaa_3d == Viewport.MSAA_DISABLED:
		get_viewport().msaa_3d = Viewport.MSAA_2X
	var sphere := SphereMesh.new()
	sphere.radius = R
	sphere.height = R * 2
	sphere.radial_segments = 48
	sphere.rings = 24
	ball = _mesh(sphere, Vector3(0, 1, 10), Color("eaff5b"))
	ball.material_override = PROPS.tennis_ball_material()
	for j in range(14):
		var ghost := SphereMesh.new()
		ghost.radius = R * (0.8 - j * 0.045)
		ghost.height = ghost.radius * 2
		var part := _mesh(ghost, Vector3.ZERO, COLORS[0])
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.hide()
		trail.append(part)
		trail_positions.append(Vector3.ZERO)
	shadow = _ring(Vector3.ZERO, 0.14, Color("233e48"))
	landing = _ring(Vector3.ZERO, 0.4, VISUAL.YELLOW)
	landing.hide()
	target_label = Label3D.new()
	target_label.position.y = 0.7
	VISUAL.world_label(target_label, VISUAL.YELLOW)
	target_label.font_size = 45
	target_label.pixel_size = 0.004
	target_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	landing.add_child(target_label)
	for axis in range(2):
		var cross := _box(Vector3(0, 0.02, 0), Vector3(1.25, 0.025, 0.035) if axis == 0 else Vector3(0.035, 0.025, 1.25), Color("#ffb96c"))
		cross.reparent(landing, false)
	chance = _ring(Vector3.ZERO, ZONE_AREA_RADIUS, VISUAL.YELLOW)
	chance.hide()
	special_aura = _ring(Vector3.ZERO, 0.92, VISUAL.LAVENDER)
	special_aura.material_override = _material(VISUAL.LAVENDER, 2.0)
	special_aura.hide()
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.07, 0.16, 0.07)
	for i in range(8):
		var spark := _mesh(spark_mesh, Vector3.ZERO, VISUAL.LAVENDER)
		spark.material_override = special_aura.material_override
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spark.hide()
		special_sparks.append(spark)
	aim_camera = Camera3D.new()
	aim_camera.fov = 57.0
	add_child(aim_camera)
	camera = Camera3D.new()
	camera.position = Vector3(0, 12.0, 40.0)
	camera.fov = 14.6
	add_child(camera)
	camera_focus = Vector3(0, 0.9, 5.7)
	camera.look_at(camera_focus)
	camera.current = true

func _surface(mesh: MeshInstance3D, color: Color) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/tennis/court_surface.gdshader")
	material.set_shader_parameter("paint", color)
	mesh.material_override = material

func _multimesh_batch(mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color], base_color: Color) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	var mat := _material(base_color)
	if mm.use_colors:
		mat.vertex_color_use_as_albedo = true
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _arena_polish() -> void:
	# Boundary advertising and stylised crowds batched into MultiMeshInstance3D.
	var body_xforms: Array[Transform3D] = []
	var body_colors: Array[Color] = []
	var head_xforms: Array[Transform3D] = []
	var back_win_xforms: Array[Transform3D] = []
	var back_win_colors: Array[Color] = []
	var palette := [ART.GOLD, ART.MINT, ART.CORAL, ART.LAVENDER]
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 7.9, 0.35, 0), Vector3(0.12, 0.7, 27), ART.NIGHT)
		for row in range(2):
			for seat in range(13):
				var z := -11.5 + seat * 1.9
				var x: float = side * (8.5 + row * 0.7)
				var y := 0.6 + row * 0.55
				body_xforms.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.25, z)))
				body_colors.append(palette[(seat + row) % 4])
				head_xforms.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.65, z)))
		_box(Vector3(0, 0.55, side * 16.0), Vector3(15, 1.1, 0.12), ART.NIGHT)
		for i in range(9):
			var x := (i - 4) * 6.1
			var height := 3.1 + float((i + 2) % 4) * 1.36
			var z: float = side * (30.0 + float(i % 3) * 2.1)
			_box(Vector3(x, height * 0.5, z), Vector3(5.7, height, 5.6), Color("#414b76").lightened(float(i % 4) * 0.045))
			for floor_index in range(2):
				for window in range(3):
					var tint := Color("#d4a988") if (i + floor_index + window) % 3 == 0 else Color("#697cb1")
					back_win_xforms.append(Transform3D(Basis.IDENTITY, Vector3(x + (window - 1) * 1.31, 1.25 + floor_index * 1.2, z - side * 2.82)))
					back_win_colors.append(tint)
		ART.tree(self, Vector3(-11.4, 0, side * 21.4), 5.4, Color("#50548d"), 804 + int(side))
		ART.tree(self, Vector3(12.6, 0, side * 21.8), 5.9, Color("#50548d"), 818 + int(side))
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.18
	body_mesh.height = 0.5
	_multimesh_batch(body_mesh, body_xforms, body_colors, Color.WHITE)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.15
	head_mesh.height = 0.32
	_multimesh_batch(head_mesh, head_xforms, [], Color("#e7c8a0"))
	var back_win_box := BoxMesh.new()
	back_win_box.size = Vector3(0.60, 0.45, 0.065)
	_multimesh_batch(back_win_box, back_win_xforms, back_win_colors, Color.WHITE)
	add_child(preload("res://game/tennis/court_adverts.gd").new())
	for x in [-11.6, 11.6]:
		for z in [-12.0, 0.0, 12.0]:
			_box(Vector3(x, 1.65, z), Vector3(0.11, 3.3, 0.11), ART.NIGHT)
			var cap := CylinderMesh.new()
			cap.top_radius = 0.24
			cap.bottom_radius = 0.36
			cap.height = 0.18
			var lamp := _mesh(cap, Vector3(x, 3.34, z), ART.GOLD)
			lamp.material_override = _material(ART.GOLD, 0.52)
	# Recessed sideline lanes and painted sponsor marks keep the blue court legible.
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 6.0, 0.01, 0), Vector3(0.03, 0.02, 28), Color("#6d9a8a"))

func _build_players() -> void:
	for i in range(athletes.size(), player_count):
		var athlete := Node3D.new()
		add_child(athlete)
		athletes.append(athlete)
		var rig := ModelRig.new()
		athlete.add_child(rig)
		var color := VISUAL.CORAL if _team(i) == 0 else VISUAL.MINT
		var appearance := AVATAR_LOOK.local_look() if lan == null and i == local_primary_slot else AVATAR_LOOK.bot_look(i, color)
		if lan == null and i != local_primary_slot and FRIEND_CATALOG.BOTS.has(String(local_bot_names.get(i, ""))):
			appearance = FRIEND_CATALOG.bot_look(String(local_bot_names[i]), color)
		var skin: Color = AVATAR_LOOK.clean(appearance).skin
		special_styles.append(i % 3)
		if i == local_primary_slot and GameConfig.character != null:
			_set_special_style(i, GameConfig.character)
		elif i < local_bot_looks.size():
			_set_special_style(i, CharacterConfig.from_dict(local_bot_looks[i]))
		if AVATAR_LOOK.attach(rig, appearance, true) == null:
			var body := CapsuleMesh.new()
			body.radius = 0.3
			body.height = 1.7
			var mesh := _mesh(body, Vector3.UP * 0.85, VISUAL.CORAL if _team(i) == 0 else VISUAL.MINT)
			mesh.reparent(athlete, false)
		rigs.append(rig)
		var look := AVATAR_LOOK.clean(appearance)
		arm_looks.append(look)
		var arms: Array[ATHLETE_ARM] = []
		var hands: Array = []
		for j in range(2):
			var palm_mesh := SphereMesh.new()
			palm_mesh.radius = 0.068
			palm_mesh.height = 0.148
			var hand := _mesh(palm_mesh, Vector3(-0.4 if j == 0 else 0.4, 0.9, 0), skin)
			hand.reparent(athlete, false)
			AVATAR_LOOK.add_wristwear(hand, appearance)
			hands.append(hand)
			var arm := ATHLETE_ARM.new(athlete, hand, AVATAR_LOOK.shirt_color(look).lightened(0.12))
			arm.model_motion = preload("res://game/avatar/athlete_motion.gd").from_rig(rig)
			arm.wrist_offset = 0.046
			arm.cover_shoulder(athlete)
			arms.append(arm)
		palms.append(hands)
		court_arms.append(arms)
		gait_phase.append(0.0)
		tennis_visuals.append(TENNIS_VISUAL.new())
		var racket := preload("res://game/tennis/racket.gd").build()
		athlete.add_child(racket)
		racket.position = Vector3(0.55, 0.9, 0)
		rackets.append(racket)
		var tag := Label3D.new()
		tag.text = "VOCÊ" if i == 0 else "CPU / P2"
		tag.position.y = 2.2
		VISUAL.world_label(tag, color)
		tag.font_size = 38
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		athlete.add_child(tag)
		actor_tags.append(tag)

func _set_special_style(actor: int, cfg: CharacterConfig) -> void:
	special_styles[actor] = posmod(hash([cfg.display_name, cfg.hair, cfg.hair_color_idx]), 3)

func _label(parent: Node, text: String, size: int = 22) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", VISUAL.CREAM)
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size.y = 44
	VISUAL.button(button)
	parent.add_child(button)
	button.pressed.connect(callback)
	return button

func _choice(parent: Node, title: String, items: Array) -> OptionButton:
	_label(parent, title, 18)
	var choice := OptionButton.new()
	choice.focus_mode = Control.FOCUS_ALL
	for item in items:
		choice.add_item(item)
	choice.custom_minimum_size.y = 36
	parent.add_child(choice)
	return choice

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = VISUAL.build()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_charge_bars(root)
	match_hud = preload("res://game/tennis/match_hud.gd").new()
	root.add_child(match_hud)
	scoreboard = PanelContainer.new()
	root.add_child(scoreboard)
	scoreboard.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	scoreboard.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	scoreboard.offset_left = -234
	scoreboard.offset_right = -12
	scoreboard.offset_top = 10
	var score_style := _menu_style()
	score_style.set_content_margin_all(6)
	scoreboard.add_theme_stylebox_override("panel", score_style)
	var scores := VBoxContainer.new()
	scores.add_theme_constant_override("separation", 3)
	scoreboard.add_child(scores)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	scores.add_child(grid)
	for heading in ["Equipe", "Pontos", "Games", "Sets"]:
		_score_cell(grid, heading, 11, 78 if heading == "Equipe" else 40)
	for team_row in range(2):
		var row: Array[Label] = []
		for column in range(4):
			row.append(_score_cell(grid, "", 18 if column == 1 else 13, 78 if column == 0 else 40))
		score_rows.append(row)
	score_status = _label(scores, "", 11)
	score_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice = VISUAL.label("", 30, VISUAL.CREAM, VISUAL.DISPLAY)
	notice.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	notice.add_theme_constant_override("outline_size", 5)
	root.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notice.offset_left = -280
	notice.offset_right = 280
	notice.offset_top = 114
	notice.offset_bottom = 148
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label = VISUAL.label("", 15, VISUAL.YELLOW, VISUAL.NUMBERS)
	speed_label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	speed_label.add_theme_constant_override("outline_size", 4)
	root.add_child(speed_label)
	speed_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	speed_label.offset_left = -100
	speed_label.offset_right = 100
	speed_label.offset_top = 86
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_card = VISUAL.hud_panel(VISUAL.LINE, 8)
	root.add_child(hint_card)
	hint_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_card.offset_top = -62
	hint_card.offset_bottom = -14
	hint_card.offset_left = 194
	hint_card.offset_right = -194
	hint = VISUAL.label("", 13, VISUAL.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_card.add_child(hint)
	painel = PainelComandos.make(self, "tenis")
	painel.accent = VISUAL.MINT
	# Above the energy box of the bottom-left corner (match_hud.gd).
	painel.lift = 80.0
	painel.blocked = func(): return (menu != null and menu.visible) or (pause_menu != null and pause_menu.is_open()) or pause or presenting
	painel.set_tabs(_command_tabs())
	var pause_layer := CanvasLayer.new()
	pause_layer.layer = 10
	add_child(pause_layer)
	pause_menu = preload("res://game/ui/pause_menu.tscn").instantiate()
	pause_menu.sports_style = true
	pause_menu.sport_label = "TÊNIS"
	pause_menu.sport_color = VISUAL.MINT
	pause_menu.pauses_tree = false
	pause_menu.leave_override = _back
	pause_layer.add_child(pause_menu)
	pause_menu.set_teams_available(false)
	pause_menu.set_controls_text(_menu_help_text())
	pause_menu.set_key_sport("tenis", func():
		if is_instance_valid(pause_menu): pause_menu.set_controls_text(_menu_help_text())
		if is_instance_valid(menu_help): menu_help.text = _menu_help_text())
	pause_menu.opened.connect(func(): pause = true)
	pause_menu.closed.connect(func():
		if lan != null and lan.active and lan.started and pause:
			lan.send_pause(false)
		else:
			pause = false)
	special_overlay = preload("res://game/tennis/special_overlay.gd").new()
	root.add_child(special_overlay)
	var shade := ColorRect.new()
	shade.color = Color("#0b0f14a6")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var menu_center := CenterContainer.new()
	root.add_child(menu_center)
	menu_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu = PanelContainer.new()
	menu_center.add_child(menu)
	menu.custom_minimum_size.x = 532
	menu.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 24, 10, VISUAL.MINT))
	menu.visibility_changed.connect(func(): shade.visible = menu.visible)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 15)
	menu.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)
	box.add_child(VISUAL.label("RECANTO SPORTS  /  TÊNIS", 13, VISUAL.MINT, VISUAL.NUMBERS))
	menu_title = VISUAL.label("TÊNIS", 46, VISUAL.CREAM, VISUAL.DISPLAY)
	box.add_child(menu_title)
	result_panel = VBoxContainer.new()
	result_panel.add_theme_constant_override("separation", 8)
	box.add_child(result_panel)
	result_heading = _label(result_panel, "", 34)
	result_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_heading.add_theme_font_override("font", VISUAL.DISPLAY)
	result_detail = _label(result_panel, "", 16)
	result_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_detail.add_theme_color_override("font_color", VISUAL.CREAM)
	result_panel.hide()
	var setup := GridContainer.new()
	setup.columns = 2
	setup.add_theme_constant_override("h_separation", 8)
	box.add_child(setup)
	mode_choice = _setup_choice(setup, "Partida", ["Você × CPU", "2 jogadores locais"])
	rules_choice = _setup_choice(setup, "Regras", ["Energia e especiais", "Simples"])
	cpu_choice = _setup_choice(setup, "Nível da CPU", ["Iniciante", "Normal", "Difícil"])
	cpu_choice.select(1)
	length_choice = _setup_choice(setup, "Duração", ["1 set", "Melhor de 3", "Torneio curto"])
	var play_row := HBoxContainer.new()
	box.add_child(play_row)
	play_button = _setup_button(play_row, "Jogar / Nova partida", _start_match, "secondary")
	resume_button = _setup_button(play_row, "Continuar", _resume, "primary")
	var links := HBoxContainer.new()
	box.add_child(links)
	_setup_button(links, "Controles", _open_controller_menu, "secondary")
	_setup_button(links, "Sala LAN", func(): lan.open_lobby(), "blue")
	_setup_button(links, "Voltar ao Recanto", _back, "secondary")
	var help := _label(box, _menu_help_text(), 13)
	help.add_theme_color_override("font_color", VISUAL.MUTED)
	menu_help = help
	result_setup.assign([setup, help, resume_button])
	_update_hud()
	play_button.grab_focus.call_deferred()

## Help line of the tennis menu, with the player's keys.
func _menu_help_text() -> String:
	return KEYS.fill("tenis", "{mover} / analógico para mover · {topspin}, {slice} e {flat} para golpear · segure para carregar\n{rolada} / analógico direito para rolada · Esc / Start para pausar · Controles: trocar teclas")

func _setup_choice(parent: Node, title: String, choices: Array) -> OptionButton:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	var choice := _choice(column, title, choices)
	var label := column.get_child(0) as Label
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", VISUAL.CREAM)
	choice.custom_minimum_size.y = 32
	return choice

func _setup_button(parent: Node, title: String, action: Callable, kind: String) -> Button:
	var button := _button(parent, title, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 35
	VISUAL.button(button, kind)
	return button

func _start_match() -> void:
	# A new match closes the last one's end screen (on LAN, on every computer).
	var last_end := get_node_or_null("FimDePartida")
	if last_end != null:
		last_end.queue_free()
	if lan != null and lan.active and not lan_bootstrap:
		lan.request_restart()
		return
	if lan == null or not lan.active:
		if player_count != local_format: _prepare_players(local_format)
	local_two = mode_choice.selected == 1
	if lan == null or not lan.active:
		for i in range(player_count):
			actor_tags[i].text = "VOCÊ" if i == local_primary_slot else "P2" if local_two and i == 1 - local_primary_slot else "CPU"
	simple = rules_choice.selected == 1
	difficulty = cpu_choice.selected
	sets_to_win = 1 if length_choice.selected == 0 else 2
	tournament = length_choice.selected == 2
	if tournament:
		sets_to_win = 1
	points = [0, 0]
	games = [0, 0]
	sets = [0, 0]
	energy = [0.0, 0.0]
	durability = [3, 3]
	spare = [2, 2]
	_ensure_player_arrays()
	server = 0
	first_server = 0
	faults = 0
	time = 0.0
	winner_team = -1
	finish_reason = ""
	match_reward = {}
	match_rewarded = false
	menu_title.text = "PARTIDA PAUSADA"
	tiebreak = false
	pause = false
	menu.hide()
	get_viewport().gui_release_focus()
	_reset_point()
	_build_athlete_attrs()
	if lan == null or not lan.active:
		_present_match.call_deferred()

# --- Athlete card (game/core/atributos_atleta.gd) ------------------------------

## One card in play per slot: people use their profile card (look.ficha with
## height and build); CPU players their body and a style by slot.
## lan_session.gd calls it again once the LAN looks are in place.
func _build_athlete_attrs() -> void:
	athlete_attrs.clear()
	var on_lan: bool = lan != null and lan.active
	var own: int = int(lan.local_slot) if on_lan else local_primary_slot
	for i in range(player_count):
		var look: Dictionary = arm_looks[i] if i < arm_looks.size() else {}
		var person: bool = i == own or (on_lan and not lan.is_bot(i))
		var height := float(look.get("height", 0.0))
		var build := float(look.get("weight", 0.0))
		var card: Dictionary = look.get("ficha", {})
		if not person:
			var bot_name := ""
			if not on_lan and local_bot_names.has(i):
				bot_name = String(local_bot_names[i])
			elif not on_lan and i < local_bot_looks.size() and local_bot_looks[i] is Dictionary:
				bot_name = String(local_bot_looks[i].get("name", "")).strip_edges()
			if FRIEND_BOTS.is_friend(bot_name):
				card = FRIEND_BOTS.card(bot_name)
				height = float(FRIEND_BOTS.body(bot_name).height)
				build = float(FRIEND_BOTS.body(bot_name).weight)
			else:
				card = {"estilo": BOT_STYLES[(i * 2 + 1) % BOT_STYLES.size()]}
		var live := ATTR.live(ATTR.compute(height, build, card), card)
		live.triggered.connect(_on_attribute_trigger.bind(i))
		athlete_attrs.append(live)

## Multiplier of an attribute of slot [param i] now (1.0 without a card).
func _attr(i: int, stat: String, context := "") -> float:
	return athlete_attrs[i].mult(stat, context) if i >= 0 and i < athlete_attrs.size() else 1.0

## Per physics frame on the simulating machine: timers and the name tag glow
## of EM CHAMAS / VIRADA (tennis has no stamina, so no fatigue).
func _tick_attributes(delta: float) -> void:
	for i in athlete_attrs.size():
		var live = athlete_attrs[i]
		live.tick(delta)
		if i < actor_tags.size():
			var tag := actor_tags[i]
			if not tag.has_meta("base_tint"):
				tag.set_meta("base_tint", tag.modulate)
			tag.modulate = VISUAL.YELLOW if live.on_fire() else (VISUAL.MINT if live.comeback() else tag.get_meta("base_tint"))

## A point: the last striker of the winning team made it; the rest of the
## team won it and the other team lost it. Game point at 5+ games (set
## point) or a tie-break is the decisive moment.
func _attributes_on_point(winner: int) -> void:
	var scorer := last_hitter if last_hit == winner else -1
	for i in athlete_attrs.size():
		if _team(i) != winner:
			athlete_attrs[i].team_lost_point()
		elif i == scorer:
			athlete_attrs[i].scored()
		else:
			athlete_attrs[i].team_won_point()
	var decisive := tiebreak
	for team in 2:
		if int(games[team]) >= 5 and int(points[team]) >= 3 and int(points[team]) > int(points[1 - team]):
			decisive = true
	for live in athlete_attrs:
		live.set_decisive(decisive)

func _on_attribute_trigger(kind: String, i: int) -> void:
	var words := {"chamas": ["EM CHAMAS!", VISUAL.CORAL], "virada": ["VIRADA!", VISUAL.MINT], "decisivo": ["DECISIVO!", VISUAL.YELLOW]}
	var entry: Array = words.get(kind, [kind.to_upper(), VISUAL.CREAM])
	if i < athletes.size() and DisplayServer.get_name() != "headless":
		var pop := Label3D.new()
		pop.text = String(entry[0])
		pop.font = VISUAL.DISPLAY
		pop.font_size = 110
		pop.outline_size = 24
		pop.modulate = entry[1]
		pop.outline_modulate = VISUAL.NIGHT
		pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		pop.no_depth_test = true
		pop.position = Vector3.UP * 2.6
		athletes[i].add_child(pop)
		var rise := pop.create_tween()
		rise.tween_property(pop, "position:y", 3.4, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		rise.parallel().tween_property(pop, "modulate:a", 0.0, 0.5).set_delay(1.1)
		rise.tween_callback(pop.queue_free)
	var own: int = int(lan.local_slot) if lan != null and lan.active else local_primary_slot
	if i == own:
		var specialty: String = {"chamas": "mao_quente", "virada": "resiliente", "decisivo": "decisivo"}.get(kind, kind)
		_message("%s • %s" % [String(entry[0]).trim_suffix("!"), ATTR.specialty_name(specialty).to_upper()])

## Pre-match presentation (game/ui/recanto/versus_intro.gd): both teams with
## their looks and names, then a countdown. The host (or the local game)
## keeps the point on hold until it ends; LAN guests only show it.
## lan_session.gd calls it once the LAN names and looks are in place.
func _present_match() -> void:
	if smoke or DisplayServer.get_name() == "headless" or presenting:
		return
	presenting = true
	var on_lan: bool = lan != null and lan.active
	var own := int(lan.local_slot) if on_lan else local_primary_slot
	var teams := [{"label": "TIME A", "color": VISUAL.CORAL, "athletes": []},
		{"label": "TIME B", "color": VISUAL.MINT, "athletes": []}]
	for i in range(player_count):
		var look: Dictionary = arm_looks[i] if i < arm_looks.size() else {}
		var live = athlete_attrs[i] if i < athlete_attrs.size() else null
		var athlete := {"look": look, "tag": "CPU", "info": "",
			"stats": live.base if live != null else {},
			"style": ATTR.style_name(String(live.ficha.get("estilo", ""))) if live != null else ""}
		if i == own:
			athlete.tag = "VOCÊ"
			athlete.name = VERSUS.player_name()
			athlete.info = "NV %d" % int(PROGRESS.snapshot().level)
		elif on_lan and not lan.is_bot(i):
			athlete.tag = "LAN"
			athlete.name = String(lan._actor_name(i)).trim_suffix(" • VOCÊ")
		elif not on_lan and local_two and i == 1 - local_primary_slot:
			athlete.tag = "P2"
			athlete.name = "Jogador 2"
		else:
			var bot: Dictionary = local_bot_looks[i] if not on_lan and i < local_bot_looks.size() and local_bot_looks[i] is Dictionary else {}
			# Bot configs carry an empty "name"; fall back to "CPU n" then.
			var bot_name := String(bot.get("name", "")).strip_edges()
			if not on_lan and local_bot_names.has(i):
				bot_name = String(local_bot_names[i])
			athlete.name = bot_name if not bot_name.is_empty() else "CPU %d" % (i + 1)
		teams[_team(i)].athletes.append(athlete)
	var length := "Torneio" if tournament else ("1 set" if sets_to_win == 1 else "Melhor de 3 sets")
	var details := ["Simples" if player_count <= 2 else "Duplas", length]
	if on_lan:
		details.append("LAN")
	var intro := VERSUS.play(self, {"sport": "tenis", "details": details, "teams": teams, "skippable": not on_lan})
	await intro.finished
	presenting = false

func _set_pause_open(open: bool) -> void:
	pause = open
	if pause_menu != null:
		if open:
			menu.hide()
		if pause_menu.is_open() != open:
			pause_menu.set_open(open)
	else:
		menu.visible = open
		if open:
			resume_button.grab_focus.call_deferred()

func _resume() -> void:
	if lan != null and lan.active and lan.started:
		lan.send_pause(false)
		return
	if state == "setup" or state == "finished":
		return
	_set_pause_open(false)
	menu.hide()

func _back() -> void:
	if lan != null: lan.close_session()
	Engine.physics_ticks_per_second = 60
	GameConfig.set_meta("tennis_return", true)
	GameConfig.goto_scene("res://game/ui/menu.tscn")

func _side(i: int) -> float:
	return 1.0 if _team(i) == 0 else -1.0

func _deuce_side() -> float:
	return 1.0 if (points[0] + points[1]) % 2 == 0 else -1.0

func _reset_point() -> void:
	forehand_contact_event.clear()
	break_slot = -1
	state = "serve"
	velocity = Vector3.ZERO
	bounces = 0
	last_hit = _team(server)
	incoming_kind = 0
	crossed = false
	service_flight = false
	incoming_power = 0.0
	zone_owner = -1
	zone_phase = "none"
	power_target_visible = false
	chance_owner = -1
	chance.hide()
	toss = 0
	serve_toss_valid = false
	serve_toss_height = TOSS_HEIGHT
	serve_pending = false
	serve_input_at = -1.0
	serve_grade = ""
	serve_speed = 0
	for part in trail:
		part.hide()
	_set_tennis_ball_shot(0, false)
	ai_clock.fill(0.7)
	ai_block_decision.fill(0)
	release_expire.fill(-1.0)
	_feel.reset()
	for i in range(player_count):
		athletes[i].position = _spawn_position(i)
		athletes[i].rotation.y = PI if _team(i) == 0 else 0.0
		rackets[i].show()
		charging[i] = false
		held_actions[i].clear()
		held[i] = false
		charge_value[i] = 0.0
		powered[i] = false
		pressed_at[i] = -10.0
		buffer[i] = -10.0
		stun[i] = 0.0
		trick_left[i] = 0.0
		trick_recovery[i] = 0.0
		trick_grace[i] = 0.0
		trick_assisted[i] = false
		trick_energy_paid[i] = 0.0
		charge_display[i] = 0.0
		stick_trick_latched[i] = false
		motion[i] = Vector2.ZERO
		serve_pose[i] = 0.0
		recoil[i] = Vector2.ZERO
		trick_pending[i] = false
		trick_cooldown[i] = 0.0
		slow_active[i] = false
		slow_spent[i] = 0.0
		slow_used[i] = false
		swing_time[i] = 0.0
		_update_racket(i)
	_ball_to_server()
	landing.hide()
	_message(("SEGUNDO SAQUE" if faults else "SAQUE") + " • " + _team_name(_team(server)))
	_update_hud()

func _ball_to_server() -> void:
	var animator := MOTION.from_rig(rigs[server]) as MOTION
	if animator != null and animator.experimental_skeleton != null:
		# The ball waits in the free (left) hand: the racket is in the right.
		var palm := animator.palm_surface(TENNIS_VISUAL.FREE_SIDE)
		ball.position = (palm[0] as Vector3) + (palm[1] as Vector3) * R
	else:
		ball.position = palms[server][1].global_position + Vector3.UP * R

func _toss_position(at: float) -> Vector3:
	var side := _side(server)
	var height := serve_toss_height if serve_toss_valid else TOSS_HEIGHT
	var canonical := athletes[server].position + Vector3(TOSS_LATERAL * side, height + TOSS_SPEED * at - 0.5 * TOSS_GRAVITY * at * at, -side * 0.3)
	if serve_toss_valid and at < TOSS_PEAK:
		# Release from the actual hand, preserving the established apex/time
		# and the descending trajectory instead of teleporting at toss start.
		var t := clampf(at / TOSS_PEAK, 0.0, 1.0)
		var peak := athletes[server].position.y + height + 0.5 * TOSS_SPEED * TOSS_PEAK
		canonical.x = lerpf(serve_toss_origin.x, canonical.x, smoothstep(0.0, 1.0, t))
		canonical.z = lerpf(serve_toss_origin.z, canonical.z, smoothstep(0.0, 1.0, t))
		canonical.y = peak - (peak - serve_toss_origin.y) * (1.0 - t) * (1.0 - t)
	return canonical

func _calibrated_serve_toss_height() -> float:
	var animator := MOTION.from_rig(rigs[server]) as MOTION
	if animator == null or animator.experimental_skeleton == null:
		return TOSS_HEIGHT
	var skeleton := animator.experimental_skeleton
	var shoulder := skeleton.find_bone("UpperArm.R")
	if shoulder < 0:
		return TOSS_HEIGHT
	# The toss arc depends on the avatar's build, independent of the previous pose.
	var rig: Node3D = rigs[server]
	var rest := rig.to_local(skeleton.to_global(skeleton.get_bone_global_rest(shoulder).origin))
	rest += rig.get_meta("tennis_rest_position", Vector3.ZERO) as Vector3
	var ready_drop: float = tennis_visuals[server].body.tuning.ready_hip_drop
	var reach := (rest.y - ready_drop) * rig.global_basis.get_scale().y
	reach += animator.experimental_arm_length(1.0)
	return TOSS_HEIGHT + clampf(reach - TOSS_REFERENCE_REACH, -0.15, 0.15)

func _serve_hold_position(actor: int) -> Vector3:
	var look := arm_looks[actor]
	var shoulder := ATHLETE_ARM.shoulder(athletes[actor], rigs[actor], 1.0, look.height, look.weight)
	var animator := MOTION.from_rig(rigs[actor]) as MOTION
	if animator != null and animator.experimental_skeleton != null:
		var side: float = court_arms[actor][1]._rig_side(athletes[actor], shoulder)
		shoulder = athletes[actor].to_local(animator.experimental_shoulder(side))
	return athletes[actor].to_global(shoulder + Vector3(0.06, -0.08, 0.22))


func _message(text: String) -> void:
	if is_instance_valid(notice):
		notice.text = text

func _move(i: int) -> Vector2:
	if lan != null and lan.started: return lan.move_for(i)
	return _local_move(0 if i == local_primary_slot else 1) * _side(local_primary_slot)

func _local_actor(device_slot: int) -> int:
	return local_primary_slot if device_slot == 0 else 1 - local_primary_slot

func _local_move(i: int) -> Vector2:
	var v := Vector2.ZERO
	if i == 0:
		v = KEYS.move("tenis")
	else:
		v = Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)), float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	var pads := Input.get_connected_joypads()
	if i < pads.size():
		var joy: Vector2 = pads_config.move(pads[i])
		if joy.length() > 0.01:
			v = joy
	return v.limit_length()

func _slow(i: int) -> bool:
	if simple or energy[i] <= 0 or (energy[i] >= 100.0 and incoming_kind != 6) or _team(i) == last_hit or state != "rally" or _is_cpu(i):
		return false
	if lan != null and lan.started: return lan.slow_for(i)
	return _local_slow(0 if i == local_primary_slot else 1)

func _local_slow(i: int) -> bool:
	var held := KEYS.held("tenis", "lento") if i == 0 else Input.is_physical_key_pressed(KEY_CTRL)
	var pads := Input.get_connected_joypads()
	if i < pads.size():
		var slow_button: int = pads_config.slow_button_for_guid(pads_config.key(pads[i]))
		held = held or Input.get_joy_axis(pads[i], JOY_AXIS_TRIGGER_RIGHT) > 0.3 or (slow_button >= 0 and Input.is_joy_button_pressed(pads[i], slow_button))
		var zone_button: int = pads_config.binding(pads[i], 5)
		if incoming_kind == 6 and zone_button >= 0 and zone_button != pads_config.binding(pads[i], 6):
			held = held or Input.is_joy_button_pressed(pads[i], zone_button)
	return held

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if lan != null and lan.lobby_visible():
		if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>0.5):
			InputPrompts._on_window_input(event)
			if get_viewport().gui_get_focus_owner() == null: lan.focus_default()
		_lan_selector_input(event)
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		use_gamepad = true
		active_pad = event.device
		# Recanto's global input policy intentionally clears focus in mouse mode.
		# Forward pad modality before asking its GUI to focus a tennis menu.
		InputPrompts._on_window_input(event)
		if get_viewport().gui_get_focus_owner() == null:
			if is_instance_valid(controller_panel) and controller_panel.visible:
				controller_settings.focus_first()
			elif menu.visible:
				(resume_button if state not in ["setup", "finished"] else play_button).grab_focus.call_deferred()
	elif event is InputEventKey or event is InputEventMouseButton:
		use_gamepad = false
	if is_instance_valid(controller_panel) and controller_panel.visible:
		var busy: bool = controller_settings.awaiting_binding >= 0 or (key_list != null and not String(key_list.get("waiting")).is_empty())
		if not busy and ((event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
				or (event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_START, JOY_BUTTON_B])):
			_close_controller_menu()
			get_viewport().set_input_as_handled()
		return
	if pause_menu != null and pause_menu.is_open():
		return
	if (event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed):
		if presenting or state == "finished":
			return
		if lan != null and lan.started:
			lan.send_pause(not pause)
			return
		if state == "setup" and event is InputEventJoypadButton:
			_start_match()
		elif state != "setup":
			_set_pause_open(not pause)
			get_viewport().set_input_as_handled()
		return
	if pause or state in ["setup", "finished"]:
		return
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		if state == "point": return
		var devices := Input.get_connected_joypads()
		var player := devices.find(event.device)
		if player >= 0 and player < 2 and (player == 0 or local_two):
			var direction := Vector2(Input.get_joy_axis(event.device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(event.device, JOY_AXIS_RIGHT_Y))
			if event.axis == JOY_AXIS_RIGHT_X: direction.x = event.axis_value
			else: direction.y = event.axis_value
			if lan != null and lan.started: lan.send_stick(direction)
			else: _stick_trick(_local_actor(player), direction * _side(local_primary_slot))
		return
	var who := 0
	var kind := -1
	var down := false
	var force_power := false
	var hold_token := ""
	if event is InputEventKey or event is InputEventMouseButton:
		hold_token = "key:%d" % event.physical_keycode if event is InputEventKey else "mouse:%d" % event.button_index
		for command in SHOT_COMMANDS.size():
			if KEYS.is_command("tenis", SHOT_COMMANDS[command], event):
				kind = command
				break
		if kind < 0 and local_two and event is InputEventKey:
			var keys2 := [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_5, KEY_KP_6, KEY_KP_9, KEY_KP_7, KEY_KP_0]
			kind = keys2.find(event.physical_keycode)
			who = 1
		down = event.pressed
	elif event is InputEventJoypadButton:
		hold_token = "pad:%d:%d" % [event.device, event.button_index]
		var pads := Input.get_connected_joypads()
		who = pads.find(event.device)
		if who < 0 or who > 1 or (who == 1 and not local_two):
			return
		kind = pads_config.action_for(event.device, event.button_index)
		# Y + down selects a drop shot; Y + up selects lob.
		var input_actor := int(lan.local_slot) if lan != null and lan.started else _local_actor(who)
		if kind == 3 and _move(input_actor).y * _side(input_actor) > 0.3:
			kind = 4
		if kind in [3, 4]:
			for shot in range(3):
				if Input.is_joy_button_pressed(event.device, pads_config.binding(event.device, shot)):
					kind = shot
					force_power = true
		elif kind in [0, 1, 2] and Input.is_joy_button_pressed(event.device, pads_config.binding(event.device, 3)):
			force_power = true
		down = event.pressed
	if kind < 0 or (state == "point" and kind != 6):
		return
	if lan != null and lan.started:
		lan.send_action(kind, down, force_power)
		return
	who = _local_actor(who)
	if not down:
		var was_held: bool = held[who]
		held_actions[who].erase(hold_token)
		held[who] = not held_actions[who].is_empty()
		if was_held and not held[who] and charging[who]:
			release_expire[who] = time + 0.22
		return
	if kind < 5:
		held_actions[who][hold_token] = true
	_press(who, kind, force_power)

func _lan_selector_input(event: InputEvent) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("ui_accept") and focus is UiSelect and not focus.disabled and not focus.is_open():
		focus.open_and_focus()
	elif UiSelect.active != null and event.is_action_pressed("ui_cancel"):
		UiSelect.active.close()
	elif UiSelect.active != null and event.is_action_pressed("ui_down"):
		UiSelect.active.step_focus("down")
	elif UiSelect.active != null and event.is_action_pressed("ui_up"):
		UiSelect.active.step_focus("up")
	else:
		return
	get_viewport().set_input_as_handled()

func _press(who: int, kind: int, force_power: bool = false) -> void:
	if _special_aim_locked() and zone_owner != who:
		return
	if kind < 5:
		pressed_at[who] = time
	var full_special: bool = kind == 6 and not simple and energy[who] >= 100.0
	if zone_owner == who:
		if zone_phase == "aim":
			if full_special and zone_base == 5:
				if _can_special_return(who):
					zone_owner = -1
					_begin_zone(who, 6)
			elif kind < 5:
				_fire_zone()
		return
	if kind == 7:
		_trick(who)
		return
	if full_special:
		if zone_owner < 0 and _can_special_return(who):
			_begin_zone(who, 6)
		elif zone_owner < 0:
			_message("ESPECIAL • AGUARDE UMA DEVOLUÇÃO")
		return
	if kind >= 5:
		if kind == 6 and energy[who] < 100 and charging[who]:
			held_actions[who].clear()
			charging[who] = false
			held[who] = false
			charge_value[who] = 0.0
			_message("CARGA CANCELADA")
			return
		var required_energy := 100.0 if kind == 6 else ZONE_COST
		if simple or energy[who] < required_energy:
			if not simple:
				_message("ENERGIA INSUFICIENTE")
			return
		if _can_zone_shot(who):
			_begin_zone(who, 5)
		elif kind == 5 and state == "rally" and zone_owner < 0:
			var passed := (ball.position.z - athletes[who].position.z) * _side(who) > R
			_message("ZONE • A BOLA JÁ PASSOU" if passed else "ZONE • ENTRE NO CÍRCULO DOURADO")
		return
	if state == "serve" and who == server:
		_ball_to_server()
		serve_toss_origin = ball.position
		serve_toss_height = _calibrated_serve_toss_height()
		serve_toss_valid = true
		state = "toss"
		toss = 0
		serve_pending = false
		serve_input_at = -1.0
		serve_grade = ""
		shot_kind[who] = kind
		return
	if state == "toss" and who == server:
		if not serve_pending:
			serve_pending = true
			serve_input_at = toss
			serve_hit_at = toss + SERVE_CONTACT
			serve_kind = mini(kind, 2)
			serve_pose[who] = 0.32
		return
	if state != "rally" or _team(who) == last_hit:
		return
	powered[who] = force_power or (last_button[who] == kind and time - last_button_time[who] < 0.28)
	if time - last_button_time[who] < 0.22:
		if last_button[who] == 0 and kind == 1:
			kind = 3
		elif last_button[who] == 1 and kind == 0:
			kind = 4
	last_button[who] = kind
	last_button_time[who] = time
	held[who] = true
	shot_kind[who] = kind
	if not charging[who]:
		buffer[who] = time
		charge_value[who] = 0.0
	charging[who] = true
	release_expire[who] = -1.0

func _trick(who: int, direction: Vector2 = Vector2.ZERO) -> void:
	if simple or _team(who) == last_hit or state != "rally" or trick_cooldown[who] > 0:
		return
	var dir := direction if direction.length() > 0.2 else _move(who)
	if dir.length() < 0.2:
		dir = Vector2(ball.position.x - athletes[who].position.x, ball.position.z - athletes[who].position.z).normalized()
	dir = dir.limit_length()
	trick_dir[who] = dir
	trick_origin[who] = athletes[who].position
	var intercept := _predict_trick(who, dir)
	trick_assisted[who] = not intercept.is_empty()
	trick_duration[who] = TRICK_DURATION
	trick_energy_paid[who] = 0.0
	trick_grace[who] = 0.0
	if trick_assisted[who]:
		var cost := 20.0 if float(intercept.time) > 0.40 else 0.0
		if cost > energy[who]:
			trick_assisted[who] = false
		else:
			trick_target[who] = intercept.position
			trick_duration[who] = intercept.time
			_pay_trick(who, cost)
	if not trick_assisted[who]:
		trick_target[who] = _bounded_position(who, trick_origin[who] + Vector3(dir.x, 0, dir.y) * TRICK_DISTANCE, 1.0, 1.6)
		_pay_trick(who, 20.0)
	trick_left[who] = trick_duration[who]
	if lan != null and lan.started and lan.hosting:
		lan.notify_trick(who, dir.x >= 0.0, trick_duration[who])
	motion[who] = Vector2.ZERO
	recoil[who] = Vector2.ZERO
	trick_cooldown[who] = 0.9
	trick_pending[who] = true
	trick_started[who] = time
	held[who] = false
	charge_value[who] = 0.0
	shot_kind[who] = 2
	buffer[who] = time
	charging[who] = true

func _serve(kind: int) -> void:
	var contact_input := serve_input_at if serve_pending else toss
	var timing := absf(contact_input - TOSS_PEAK)
	if contact_input < 0.19 or contact_input > 1.16:
		_fault("SAQUE FORA DO TEMPO")
		return
	var target := _service_target(_move(server))
	var tec_window := ATTR.precision_window(_attr(server, "tecnica"))
	var quality := clampf(1.0 - timing / (0.53 * tec_window), 0.12, 1.0)
	serve_grade = "NICE!" if timing <= 0.065 * tec_window else "GOOD!" if timing <= 0.17 * tec_window else "SAQUE"
	serve_pose[server] = 0.38
	ball.position = _toss_position(toss)
	_launch(server, mini(kind, 2), target, quality, true)
	serve_speed = roundi(Vector2(velocity.x, velocity.z).length() * 3.6)
	_message(serve_grade)

func _service_target(direction: Vector2) -> Vector3:
	# Aim is screen-relative: left is always the left of the service box.
	# Técnica tightens serve placement; low técnica adds real scatter inside the box.
	var center := -_deuce_side() * _side(server) * W * 0.5
	var tec := _attr(server, "tecnica")
	var margin := clampf(0.24 * ATTR.spread_scale(tec), 0.12, 0.55)
	var jitter := 0.06 * ATTR.spread_scale(tec) + 0.42 * ATTR.skill_deficit(tec)
	var x := center + direction.x * (W * 0.5 - margin) + rng.randf_range(-jitter, jitter)
	var z := SERVICE - 0.45 + rng.randf_range(-jitter * 0.8, jitter * 0.5)
	x = clampf(x, center - W * 0.5 + 0.12, center + W * 0.5 - 0.12)
	z = clampf(z, 2.2, SERVICE - 0.15)
	return Vector3(x, R, -_side(server) * z)

func _special_contact_position(who: int) -> Vector3:
	return _bounded_position(who, Vector3(ball.position.x, 0.0, ball.position.z + _side(who) * 0.7))

func _can_special_return(who: int) -> bool:
	if state != "rally" or _team(who) == last_hit:
		return false
	# The full special retrieves any live incoming ball on the team's side;
	# distance, height and the player's location do not restrict activation.
	return ball.position.z * _side(who) > 0.0

func _change_energy(actor: int, amount: float) -> void:
	energy[actor] = clampf(energy[actor] + amount, 0.0, 100.0)
	if player_count == 4:
		energy[(actor + 2) % 4] = energy[actor]

func _begin_zone(who: int, kind: int) -> void:
	if zone_owner >= 0:
		return
	# Transitioning directly from Zone Speed does not add its minimum-use penalty.
	slow_active[who] = false
	zone_owner = who
	zone_base = kind
	for actor in range(player_count):
		motion[actor] = Vector2.ZERO
		recoil[actor] = Vector2.ZERO
	chance_owner = -1
	chance.hide()
	zone_time = 0.0
	aim = Vector2(0, -_side(who) * 9)
	if kind == 6:
		special_start = athletes[who].position
		special_intercept = _special_contact_position(who)
		powered[who] = false
		zone_phase = "intro"
		landing.hide()
		power_target_visible = false
		_message("GOLPE ESPECIAL")
	else:
		_open_zone_aim()

func _open_zone_aim() -> void:
	zone_phase = "aim"
	zone_time = 0.0
	landing.position = Vector3(aim.x, 0.07, aim.y)
	landing.show()
	power_target_visible = true
	target_label.text = "MIRA • ESPECIAL" if zone_base == 6 else "MIRA • ZONE"
	_message("MIRE E TOQUE NO GOLPE • " + SHOTS[zone_base])

func _special_aim_locked() -> bool:
	return zone_owner >= 0 and zone_phase in ["intro", "aim"]

func _tick_special_intro(delta: float) -> void:
	zone_time += delta
	var progress := minf(1.0, zone_time / SPECIAL_INTRO)
	var arc: float = [1.65, 1.15, 1.9][special_styles[zone_owner]]
	athletes[zone_owner].position = special_start.lerp(special_intercept, smoothstep(0.0, 0.85, progress))
	athletes[zone_owner].position.y = sin(PI * progress) * arc
	rigs[zone_owner].drive(0, false, cos(PI * progress) * 5.0, _athlete_animation(zone_owner))
	_update_racket(zone_owner, delta)
	if progress >= 1.0:
		athletes[zone_owner].position = special_intercept
		ball.position = special_intercept + Vector3(0.22, 2.0, -_side(zone_owner) * 0.7)
		_open_zone_aim()

func _fire_zone() -> void:
	var who := zone_owner
	if who < 0 or zone_phase != "aim":
		return
	_change_energy(who, -energy[who] if zone_base == 6 else -ZONE_COST - zone_time * 7.0)
	zone_target = Vector3(aim.x, R, aim.y)
	zone_phase = "windup"
	zone_windup = 0.55 if zone_base == 6 else 0.40
	landing.position = Vector3(aim.x, 0.06, aim.y)
	target_label.text = "ESPECIAL • PREPARE O BLOQUEIO" if zone_base == 6 else "ZONE • PREPARE O BLOQUEIO"
	_message("ESPECIAL! • MIRA CONFIRMADA" if zone_base == 6 else "ZONE! • MIRA CONFIRMADA")

func _release_zone() -> void:
	var who := zone_owner
	if who < 0:
		return
	if zone_base != 6:
		ball.position = athletes[who].position + Vector3(0, 2.0, -_side(who) * 0.4)
	_launch(who, zone_base, zone_target, 1.0)
	zone_owner = -1
	zone_phase = "none"
	power_target_visible = true
	target_label.text = "ESPECIAL" if zone_base == 6 else "ZONE"

func _target(i: int, kind: int, direction: Vector2, receiving := false) -> Vector3:
	var depth := 9.0
	if kind == 3:
		depth = 10.6
	elif kind == 4:
		depth = 2.2
	# Força drives non-drop shots deeper toward the baseline.
	if kind != 4:
		depth *= clampf(ATTR.power_scale(_attr(i, "forca"), 0.55), 0.90, 1.12)
	depth = clampf(depth - direction.y * _side(i) * 1.6, 1.4, L - 0.3)
	# Técnica (Defensor nato on serve return and special blocks) takes the aim
	# closer to the sidelines and keeps placement tight; low técnica scatters.
	var tec := _attr(i, "tecnica", "recepcao" if receiving else "")
	var margin := clampf(0.45 * ATTR.spread_scale(tec), 0.16, 0.95)
	var scatter := 0.10 * ATTR.spread_scale(tec) + 0.62 * ATTR.skill_deficit(tec)
	var x := athletes[i].position.x * 0.15 + direction.x * (_court_width() - margin) + rng.randf_range(-scatter, scatter)
	x = clampf(x, -_court_width() + 0.18, _court_width() - 0.18)
	depth = clampf(depth + rng.randf_range(-scatter * 0.85, scatter * 0.85), 1.4, L - 0.25)
	return Vector3(x, R, -_side(i) * depth)

func _launch(i: int, kind: int, target: Vector3, charge: float, serving: bool = false, restore_energy: bool = true, floor_contact: bool = false, rally_forehand := false, smash := false) -> void:
	_end_slow(i)
	stroke_side[i] = 1.0 if (ball.position.x - athletes[i].position.x) * cos(athletes[i].rotation.y) >= 0 else -1.0
	last_hit = _team(i)
	last_hitter = i
	incoming_kind = kind
	ai_block_decision.fill(0)
	incoming_power = charge
	bounces = 0
	crossed = false
	service_flight = serving
	net_touched = false
	state = "rally"
	if kind < 5:
		power_target_visible = false
		landing.hide()
	var start := ball.position
	start.y = maxf(start.y, R if floor_contact else 0.5)
	ball.position = start
	var speed: float = [19.0, 16.5, 22.5, 11.0, 12.0, 34.0, 42.0][kind]
	if serving:
		speed = [25.0, 23.0, 29.0][mini(kind, 2)] * lerpf(0.68, 1.0, charge)
	speed *= 0.88 + charge * 0.22
	if powered[i]:
		speed *= 1.12
	# Força (Canhão on the serve) puts unmistakable pace on the ball.
	speed *= ATTR.power_scale(_attr(i, "forca", "saque" if serving else ""), 1.30)
	var duration := Vector2(target.x - start.x, target.z - start.z).length() / speed
	if kind == 3:
		duration = maxf(duration, 1.8)
	duration = maxf(duration, 0.12 if kind == 6 else 0.35)
	# Choose a legal ballistic arc over the net, rather than teleporting at impact.
	var fraction := absf(start.z) / maxf(absf(target.z - start.z), 0.01)
	fraction = clampf(fraction, 0.03, 0.97)
	var clearance := 1.10 if kind < 5 else 1.03
	var required := sqrt(maxf(0.0, 2.0 * (clearance - start.y * (1 - fraction) - R * fraction) / (G * fraction * (1 - fraction))))
	if kind != 6: duration = maxf(duration, required)
	velocity = Vector3((target.x - start.x) / duration, (R - start.y) / duration + 0.5 * G * duration, (target.z - start.z) / duration)
	# Slice curve integrates to zero offset at landing, preserving the selected target.
	if kind == 1:
		velocity.x -= _side(i) * 1.8 * duration * 0.5
	charging[i] = false
	buffer[i] = -10.0
	swing_time[i] = 0.21
	forehand_contact_event.clear()
	if rally_forehand or smash:
		forehand_contact_event = {"actor": i, "at": ball.global_position, "side": stroke_side[i], "serial": smoke_hits + 1, "time": time, "overhead": smash}
		if not smash:
			_fit_forehand_contact(i)
	shown_charge[i] = charge
	shown_shot[i] = kind
	charge_display[i] = 0.35
	if not simple and kind < 5 and not serving and not slow_used[i] and restore_energy:
		# Fôlego + Pulmão de aço: tennis has no stamina, so they fill special energy faster.
		var gain: float = athlete_attrs[i].endurance_gain() if i >= 0 and i < athlete_attrs.size() else 1.0
		_change_energy(i, (3.0 + charge * 7.0) * gain)
	chance_owner = -1
	chance.hide()
	if not serving and (kind == 3 or (charge < 0.2 and velocity.y > 8.0)):
		var discriminant := velocity.y * velocity.y + 2 * G * (start.y - 1.9)
		if discriminant >= 0:
			var flight := (velocity.y + sqrt(discriminant)) / G
			chance_position = start + velocity * flight + Vector3.DOWN * 0.5 * G * flight * flight
			chance_position.y = 0.05
			if chance_position.z * _side(i) < 0 and absf(chance_position.z) < L + 1.5:
				chance_owner = 1 - _team(i)
				chance.position = chance_position
				chance.show()
	for other in range(player_count):
		if _team(other) != _team(i): slow_used[other] = false
	_set_tennis_ball_shot(kind, true)
	for j in range(trail.size()):
		trail_positions[j] = ball.position
		trail[j].material_override = _material(COLORS[kind].darkened(j * 0.035), 0.25)
	_play(sound_hit)
	var online: bool = lan != null and lan.started
	var pad_dev := -1
	if not _is_cpu(i):
		var devices := Input.get_connected_joypads()
		var local_idx := 0 if i == _local_actor(0) else (1 if local_two and i == _local_actor(1) else -1)
		if local_idx >= 0 and local_idx < devices.size():
			pad_dev = devices[local_idx]
			pads_config.rumble(pad_dev, 0.55 if kind >= 5 else (0.42 if smash else 0.15 + charge * 0.15))
		elif local_idx >= 0:
			Haptics.pulse(Haptics.Kind.HEAVY if kind >= 5 else (Haptics.Kind.PERFECT if smash else Haptics.Kind.LIGHT), -1, 0.5 + charge * 0.5)
	if kind >= 5 or smash:
		_feel.trigger(0.24 if kind >= 5 else 0.18, 0.22 if kind >= 5 else 0.14, 0.05 if kind >= 5 else 0.038, -1, 1.0, online, pad_dev)
	smoke_hits += 1
	smoke_kinds[kind] = true

func _physics_process(delta: float) -> void:
	if lan != null and lan.started and not lan.hosting:
		lan.render_client(delta)
		_update_camera(delta)
		_update_hud()
		return
	_update_camera(delta)
	for i in range(player_count): charge_display[i] = maxf(0, charge_display[i] - delta)
	if pause or presenting:
		return
	if zone_owner < 0 and _feel.step_hitstop(delta, lan != null and lan.started) <= 0.0:
		return
	if state in ["setup", "finished"]:
		for i in range(player_count): _update_racket(i, delta)
		return
	_tick_attributes(delta)
	time += delta
	if state == "point":
		for i in range(player_count):
			swing_time[i] = maxf(0.0, swing_time[i] - delta)
			serve_pose[i] = maxf(0.0, serve_pose[i] - delta)
			_update_racket(i, delta)
		wait -= delta
		if wait <= 0:
			_reset_point()
		return
	if power_target_visible:
		landing.scale = Vector3.ONE * (1.0 + 0.08 * sin(time * 10))
	if zone_owner >= 0:
		if zone_phase == "windup": _move_zone_receiver(delta)
		if zone_phase == "intro":
			_tick_special_intro(delta)
		elif zone_phase == "windup":
			zone_windup -= delta
			if zone_windup <= 0:
				_release_zone()
		else:
			zone_time += delta
			var dir := _move(zone_owner)
			if _is_cpu(zone_owner):
				dir = Vector2.ZERO
			aim += dir * delta * 6
			var aim_width := _court_width() + (2.0 if zone_base == 6 else -0.1)
			aim.x = clampf(aim.x, -aim_width, aim_width)
			var receiving_depth := clampf(-aim.y * _side(zone_owner), 0.25 if zone_base == 6 else 0.8, L + (2.0 if zone_base == 6 else -0.15))
			aim.y = -receiving_depth * _side(zone_owner)
			landing.position = Vector3(aim.x, 0.07, aim.y)
			if zone_base == 6:
				_change_energy(zone_owner, -SPECIAL_AIM_DRAIN * delta)
			var aim_limit := 0.5 if _is_cpu(zone_owner) else SPECIAL_AIM_TIME if zone_base == 6 else 3.0
			if zone_time >= aim_limit:
				_fire_zone()
		_update_hud()
		return
	var slow := false
	for actor in range(player_count): slow = slow or _slow(actor)
	special_slow_scale = ZONE_SPEED_SCALE if slow else 1.0
	var dt := delta * special_slow_scale
	# Advance the tossed ball before posing the athlete. The contact frame
	# must see the same ball position that the serve physics will release.
	if state == "toss":
		toss += dt
		ball.position = _toss_position(toss)
	for i in range(player_count):
		if trick_left[i] <= 0 and trick_grace[i] > 0:
			trick_grace[i] = maxf(0, trick_grace[i] - delta)
			if trick_grace[i] <= 0 and trick_pending[i]: _fail_trick(i)
		_tick_slow(i, _slow(i), delta)
		trick_cooldown[i] = maxf(0.0, trick_cooldown[i] - delta)
		stun[i] = maxf(0, stun[i] - delta)
		var dir := Vector2.ZERO
		if _is_cpu(i):
			dir = _cpu(i, delta)
			if zone_owner >= 0:
				_update_hud()
				return
		else:
			dir = _move(i)
		# Velocidade (Arranque) scales both the run and the charging walk.
		var pace := _attr(i, "velocidade")
		var speed := movement_speed * pace
		if held[i] and charging[i]:
			speed = charge_movement_speed * pace
			charge_value[i] = minf(1.0, charge_value[i] + delta / 0.9)
		elif not held[i] and charging[i] and release_expire[i] > 0.0 and time >= release_expire[i]:
			charging[i] = false
			charge_value[i] = 0.0
			release_expire[i] = -1.0
		if stun[i] > 0:
			speed = 1.2
		var moving_trick := _advance_trick(i, delta)
		if moving_trick:
			dir = Vector2.ZERO
			speed = 0
		elif trick_recovery[i] > 0:
			trick_recovery[i] = maxf(0, trick_recovery[i] - delta)
			dir = Vector2.ZERO
			speed = 0
			motion[i] = Vector2.ZERO
		if state in ["serve", "toss"]:
			if i != server:
				dir = Vector2.ZERO
			else:
				dir.y = 0
		if state == "toss" and i == server:
			dir = Vector2.ZERO
		var old := athletes[i].position
		motion[i] = motion[i].move_toward(dir * speed, delta * (acceleration if dir.length() > 0.1 else braking))
		if not moving_trick:
			athletes[i].position += Vector3(motion[i].x + recoil[i].x, 0, motion[i].y + recoil[i].y) * delta
		recoil[i] = recoil[i].move_toward(Vector2.ZERO, delta * 26.0)
		athletes[i].position = _bounded_position(i, athletes[i].position)
		if state in ["serve", "toss"] and i == server:
			athletes[i].position.z = _side(i) * (L + 0.7)
			athletes[i].position.x = clampf(athletes[i].position.x, 0.25, W) if _deuce_side() * _side(i) > 0 else clampf(athletes[i].position.x, -W, -0.25)
		rigs[i].drive(old.distance_to(athletes[i].position) / delta, true, 0.0, _athlete_animation(i))
		swing_time[i] = maxf(0, swing_time[i] - delta)
		serve_pose[i] = maxf(0, serve_pose[i] - delta)
		_update_racket(i, delta)
	_enforce_tennis_body_physics()
	if state == "serve":
		_ball_to_server()
	elif state == "toss":
		if serve_pending and toss >= serve_hit_at:
			_serve(serve_kind)
		elif toss > 1.35:
			_fault("SAQUE PERDIDO")
	elif state == "rally":
		_step_ball(dt)
		if state == "rally":
			var flight_kind := incoming_kind
			for receiver in _receiving_players():
				_try_hit(receiver)
				if state != "rally" or incoming_kind != flight_kind or _team(receiver) == last_hit: break
	shadow.position = Vector3(ball.position.x, 0.045, ball.position.z)
	var shadow_scale := lerpf(1.0, 0.38, clampf((ball.position.y - R) / 6.5, 0.0, 1.0))
	shadow.scale = Vector3(shadow_scale, 1.0, shadow_scale)
	_update_trail(dt)
	_update_hud()
	if smoke and time > 80:
		print("TENNIS_SMOKE ", JSON.stringify({"hits":smoke_hits,"points":smoke_points,"kinds":smoke_kinds.keys(),"state":state,"games":games,"finite":ball.position.is_finite()}))
		get_tree().quit(0 if smoke_hits > 10 and smoke_points > 1 and ball.position.is_finite() else 1)

func _athlete_animation(i: int) -> String:
	if state == "point" and last_point_winner >= 0:
		return "nice1" if _team(i) == last_point_winner else ""
	if zone_owner == i and zone_phase == "intro":
		return "spike"
	if trick_left[i] > 0:
		return "dive_r" if trick_dir[i].x >= 0 else "dive_l"
	if state == "toss" and i == server:
		return "serve" if not serve_pending else "spike"
	if serve_pose[i] > 0:
		return "spike"
	if swing_time[i] > 0:
		return "recieve_r" if stroke_side[i] >= 0 else "recieve_l"
	if motion[i].length() > 0.8:
		if absf(motion[i].x) > absf(motion[i].y):
			return "strafe_right" if motion[i].x * _side(i) > 0 else "strafe_left"
		if motion[i].y * _side(i) > 0:
			return "run_back"
	return ""

func _step_ball(dt: float) -> void:
	var old := ball.position
	if incoming_kind == 1:
		velocity.x += _side(last_hit) * 1.8 * dt
	ball.position += velocity * dt + Vector3.DOWN * G * dt * dt * 0.5
	velocity.y -= G * dt
	var flat_vel := Vector3(velocity.x, 0.0, velocity.z)
	if flat_vel.length_squared() > 0.01:
		var roll_axis := flat_vel.normalized().cross(Vector3.DOWN).normalized()
		var spin_dir := -1.0 if incoming_kind in [1, 4] else 1.0
		var spin_rate := 1.45 if incoming_kind == 0 else (1.15 if incoming_kind in [1, 4] else 0.75)
		ball.rotate(roll_axis, spin_dir * flat_vel.length() * spin_rate * dt / maxf(R, 0.05))
	if old.z * ball.position.z <= 0 and not crossed:
		crossed = true
		var fraction := absf(old.z) / maxf(absf(ball.position.z - old.z), 0.00001)
		var y := lerpf(old.y, ball.position.y, fraction)
		if y < 1.02:
			_play(sound_hit, -9.0, 0.62)
			if service_flight and y > 0.88:
				net_touched = true
				velocity *= 0.82
			else:
				if service_flight:
					_fault("REDE")
				else:
					_award_point(1 - last_hit, "REDE")
				return
	if incoming_kind == 5 and not simple:
		# Give an intentional block priority over the one-bar safety return.
		var attacking_team := last_hit
		for receiver in _receiving_players():
			_try_hit(receiver)
			if state != "rally" or last_hit != attacking_team:
				return
		var receivers := _receiving_players()
		var side := _side(receivers[0])
		var deepest := -INF
		for receiver in receivers:
			deepest = maxf(deepest, athletes[receiver].position.z * side)
		if old.z * side <= deepest + R and ball.position.z * side > deepest + R:
			_return_missed_zone()
			return
	if ball.position.y <= R and velocity.y < 0:
		ball.position.y = R
		_play(sound_hit, -12.0, 0.74)
		if bounces == 0:
			var inside := absf(ball.position.x) <= _court_width() + R and absf(ball.position.z) <= L + R and ball.position.z * _side(last_hit) < 0
			if service_flight:
				inside = inside and absf(ball.position.x) <= W+R and absf(ball.position.z) <= SERVICE + R and ball.position.x * _deuce_side() * _side(server) < R
			if not inside:
				if service_flight:
					_fault("FORA")
				else:
					_award_point(1 - last_hit, "FORA")
				return
			if service_flight and net_touched:
				state = "point"
				wait = 1.2
				_message("LET • REPETIR SAQUE")
				return
		bounces += 1
		if power_target_visible:
			power_target_visible = false
			landing.hide()
		if bounces >= 2:
			if incoming_kind == 5 and not simple:
				_return_missed_zone()
				return
			_award_point(last_hit, "DOIS QUIQUES")
			return
		velocity.y = absf(velocity.y) * (0.60 if incoming_kind == 0 else 0.44 if incoming_kind in [1, 4] else 0.53)
		velocity.x *= 0.88
		velocity.z *= 0.82
		if incoming_kind == 4:
			velocity.z *= 0.52
	if absf(ball.position.z) > 22 or absf(ball.position.x) > 15:
		_award_point(last_hit if bounces > 0 else 1 - last_hit, "PONTO")

func _try_hit(i: int) -> void:
	if _team(i) == last_hit: return
	if player_count == 4 and service_flight and i != _serve_receiver(): return
	if not crossed or ball.position.z * _side(i) < 0.15:
		return
	if service_flight and bounces == 0:
		return
	# Alcance (Muralha on net volleys and Zone/Especial blocks) widens reach.
	var blocking := (incoming_kind >= 5 and not simple) or (bounces == 0 and absf(athletes[i].position.z) < SERVICE)
	var long_arm := _attr(i, "alcance", "bloqueio" if blocking else "")
	var reach := (2.3 if trick_pending[i] else 1.65) * long_arm
	var zone_flight := incoming_kind == 5 and not simple
	if zone_flight:
		reach = maxf(reach, ZONE_BLOCK_REACH * long_arm)
	var flat := Vector2(ball.position.x - athletes[i].position.x, ball.position.z - athletes[i].position.z)
	if flat.length() > reach or ball.position.y > 2.75 * long_arm or ball.position.y < 0.23:
		return
	var special_flight := incoming_kind == 6 and not simple
	var swing_ready: bool = charging[i] or (time - pressed_at[i] <= 0.18 and time - buffer[i] <= 0.35)
	var travel := Vector2(velocity.x, velocity.z)
	var along := flat.dot(travel.normalized())
	if special_flight:
		if not swing_ready:
			if flat.length_squared() < 0.18 and ball.position.y < 1.8:
				_award_point(last_hit, "BODY SHOT")
			return
		if travel.length_squared() > 1.0 and along < -SPECIAL_CONTACT_LEAD:
			return
	if not charging[i] and time - pressed_at[i] > 0.18:
		return
	if not charging[i] and time - buffer[i] > 0.35:
		return
	if trick_pending[i] and trick_assisted[i] and time - trick_started[i] < trick_duration[i] - 0.08:
		return
	var kind: int = shot_kind[i]
	var charge: float = charge_value[i]
	var perfect_block := false
	var returned_trick: bool = trick_pending[i]
	var smashing := kind == 2 and _on_chance(i) and ball.position.y > 1.65
	if smashing:
		charge = 1.0
		powered[i] = true
	if trick_pending[i]:
		trick_pending[i] = false
		var trick_timing: float = time - trick_started[i]
		var good_timing: bool = absf(trick_timing - trick_duration[i]) <= 0.11 if trick_assisted[i] else trick_timing >= 0.06 and trick_timing <= 0.36
		if good_timing and trick_energy_paid[i] == 0 and not slow_used[i]:
			_change_energy(i, 18.0)
			_message("TRICK NO TEMPO!")
		else:
			_pay_trick(i, 20.0)
			_message("TRICK • ENERGIA CONSUMIDA")
		trick_left[i] = 0.0
		trick_recovery[i] = 0.13
		trick_grace[i] = 0.0
		motion[i] = Vector2.ZERO
		recoil[i] = Vector2.ZERO
	if incoming_kind >= 5 and not simple:
		var contact_time := time
		if special_flight and travel.length_squared() > 1.0:
			contact_time -= (along + SPECIAL_CONTACT_LEAD) / (travel.length() * special_slow_scale)
		# Técnica (Defensor nato) widens the perfect block window.
		var perfect := absf(contact_time - pressed_at[i]) <= (SPECIAL_BLOCK_WINDOW if special_flight else ZONE_BLOCK_WINDOW) * ATTR.precision_window(_attr(i, "tecnica", "recepcao"))
		if not perfect:
			if not _damage_racket(i, 3 if incoming_kind == 6 else 1):
				return
		else:
			perfect_block = true
			_message("BLOQUEIO PERFEITO!")
	if incoming_power > 0.8 and not perfect_block and not returned_trick and not zone_flight:
		var counter := (incoming_kind in [0, 3] and kind == 1) or (incoming_kind == 1 and kind == 0) or (incoming_kind == 2 and kind == 2)
		if not counter:
			recoil[i] = Vector2(0, _side(i) * 7.5)
			stun[i] = 0.35
	if smashing:
		# Start the overhead gesture at its contact key, once the return
		# has cleared the checks that can cancel the hit.
		serve_pose[i] = 0.38
	var direction := _move(i)
	if _is_cpu(i):
		direction = Vector2(-signf(athletes[_opponent(i)].position.x) if absf(athletes[_opponent(i)].position.x) > 1 else rng.randf_range(-0.95, 0.95), rng.randf_range(-0.5, 0.5))
	var target := _target(i, kind, direction, service_flight or (incoming_kind >= 5 and not simple))
	_launch(i, kind, target, charge, false, not returned_trick, false,
		not smashing and not returned_trick and incoming_kind < 5 and kind < 5, smashing)
	if notice.text not in ["BLOQUEIO PERFEITO!", "RAQUETE DANIFICADA", "TRICK NO TEMPO!", "TRICK • ENERGIA CONSUMIDA"]:
		_message("SMASH!" if smashing else SHOTS[kind] + (" • CARGA MÁXIMA" if charge > 0.95 else " • FORTE" if powered[i] else ""))

func _damage_racket(i: int, amount: int) -> bool:
	durability[i] -= amount
	_message("RAQUETE DANIFICADA")
	_feel.trigger(0.26, 0.24, 0.05, Haptics.Kind.HEAVY if not _is_cpu(i) else -1, 1.0, lan != null and lan.started)
	if durability[i] > 0:
		return true
	spare[i] -= 1
	durability[i] = 3
	break_slot = i
	break_serial += 1
	_show_racket_break(i)
	if spare[i] <= 0:
		sets[1 - _team(i)] = sets_to_win
		_finish(1 - _team(i), "KO • SEM RAQUETES")
	else:
		_award_point(1 - _team(i), "RAQUETE QUEBROU")
	return false

func _return_missed_zone() -> void:
	var receiver := -1
	var nearest := INF
	for candidate in _receiving_players():
		var offset := athletes[candidate].position - ball.position
		var distance := Vector2(offset.x, offset.z).length_squared()
		if distance < nearest:
			nearest = distance
			receiver = candidate
	if receiver < 0 or not _damage_racket(receiver, 1):
		return
	trick_pending[receiver] = false
	trick_left[receiver] = 0.0
	trick_grace[receiver] = 0.0
	recoil[receiver] = Vector2.ZERO
	stun[receiver] = 0.0
	powered[receiver] = false
	# This safety return costs durability instead of awarding hit energy.
	# Keep the actual ball position, even when rescuing a second bounce.
	_launch(receiver, 0, _target(receiver, 0, Vector2.ZERO), 0.0, false, false, true)
	_message("DEFESA ASSISTIDA • RAQUETE -1")

func _show_racket_break(actor: int) -> void:
	rackets[actor].hide()
	if DisplayServer.get_name() == "headless": return
	var contact: Vector3 = athletes[actor].position + Vector3.UP * 1.05
	for shard in range(8):
		var angle := TAU * float(shard) / 8.0
		var offset := Vector3(cos(angle), 0.6 + 0.4 * sin(angle * 2.0), sin(angle))
		var piece := _box(contact, Vector3(0.14, 0.06, 0.08), Color("#ffd976"))
		piece.material_override = _material(Color("#ffd976"), 2.0)
		var scatter := create_tween().set_parallel()
		scatter.tween_property(piece, "position", contact + offset * 1.6, 0.42)
		scatter.tween_property(piece, "rotation", offset * 5.0, 0.42)
		scatter.tween_property(piece, "scale", Vector3.ZERO, 0.42)
		scatter.chain().tween_callback(piece.queue_free)

func _cpu(i: int, delta: float) -> Vector2:
	ai_clock[i] -= delta
	if state == "serve" and server == i and ai_clock[i] <= 0:
		_press(i, rng.randi_range(0, 2))
		ai_clock[i] = 0.6
	elif state == "toss" and server == i and toss > TOSS_PEAK and not serve_pending:
		_press(i, shot_kind[i])
	if state != "rally" or _team(i) == last_hit:
		var home := Vector3((-2.6 if i < 2 else 2.6) if player_count == 4 else 0, 0, _side(i) * (9.8 if i < 2 else 5.0))
		return Vector2(home.x - athletes[i].position.x, home.z - athletes[i].position.z).limit_length()
	# Predict the entire current flight, including a first bounce.
	if ai_clock[i] <= 0:
		ai_clock[i] = [0.24, 0.13, 0.065][difficulty]
		var pos := ball.position
		var vel := velocity
		var bounce := bounces
		ai_target[i] = Vector3(clampf(pos.x, -5.5, 5.5), 0, _side(i) * 10)
		for j in range(160):
			pos += vel * 0.025 + Vector3.DOWN * G * 0.0003125
			vel.y -= G * 0.025
			if incoming_kind == 1:
				vel.x += _side(last_hit) * 1.8 * 0.025
			if pos.y <= R and vel.y < 0:
				bounce += 1
				if bounce > 1:
					break
				pos.y = R
				vel.y = absf(vel.y) * (0.60 if incoming_kind == 0 else 0.44 if incoming_kind in [1, 4] else 0.53)
				vel.x *= 0.88
				vel.z *= 0.82 * (0.52 if incoming_kind == 4 else 1.0)
			if pos.z * _side(i) > 0.7 and pos.y > 0.5 and pos.y < 2.0 and (not service_flight or bounce > 0):
				ai_target[i] = Vector3(pos.x, 0, pos.z)
				break
		if not charging[i]:
			# Tactical CPU shot selection: lob when opponent rushes net, drop shot when deep,
			# otherwise mix topspin/slice/flat naturally.
			var opp := athletes[_opponent(i)].position
			var opp_depth := absf(opp.z)
			if difficulty > 0 and opp_depth < 4.8 and rng.randf() < 0.55:
				shot_kind[i] = 3 # Lob over net player
			elif difficulty > 0 and opp_depth > 10.2 and rng.randf() < 0.32:
				shot_kind[i] = 4 # Drop shot against deep baseline player
			else:
				shot_kind[i] = [0, 0, 1, 2][rng.randi() % 4]
			buffer[i] = time
			charging[i] = true
			charge_value[i] = 0.0
	charge_value[i] = clampf((time - buffer[i]) / 0.9, 0, 1)
	var offset := Vector2(ai_target[i].x - athletes[i].position.x, ai_target[i].z - athletes[i].position.z)
	# CPU moves before charging; charge only on approach.
	if offset.length() > 2.0:
		charging[i] = false
	var distance := Vector2(ball.position.x - athletes[i].position.x, ball.position.z - athletes[i].position.z).length()
	if incoming_kind >= 5 and distance < 1.8 and ball.position.y < 2.75:
		if ai_block_decision[i] == 0:
			var block_chance: float = [0.25, 0.58, 0.85][difficulty]
			ai_block_decision[i] = 1 if rng.randf() < block_chance else -1
		if ai_block_decision[i] > 0:
			pressed_at[i] = time
	if not simple and energy[i] >= 100 and _can_special_return(i):
		_begin_zone(i, 6)
	elif difficulty > 0 and _can_zone_shot(i) and rng.randf() < delta * 0.3:
		_begin_zone(i, 5)
	return offset.limit_length() * ([0.72, 0.90, 1.00][difficulty])

var _court_obs_cache: Array = []

func _enforce_tennis_body_physics() -> void:
	if athletes.is_empty():
		return
	if athletes.size() >= 2:
		var entries: Array = []
		for i in athletes.size():
			entries.append({"pos": athletes[i].position, "radius": 0.42, "height": 1.65, "weight": 1.0})
		if ATHLETE_PHYSICS.separate_3d(entries, 2):
			for i in athletes.size():
				athletes[i].position = _bounded_position(i, entries[i].pos)
	if _court_obs_cache.is_empty():
		_court_obs_cache = [
			COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.49, 0.0)), Vector3(5.05, 0.49, 0.055), "rede"),
			COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(-5.0, 0.60, 0.0)), Vector3(0.08, 0.60, 0.08), "poste_rede"),
			COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(5.0, 0.60, 0.0)), Vector3(0.08, 0.60, 0.08), "poste_rede"),
			COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(-7.9, 0.45, 0.0)), Vector3(0.10, 0.45, 13.5), "muro"),
			COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(7.9, 0.45, 0.0)), Vector3(0.10, 0.45, 13.5), "muro"),
		]
	for i in athletes.size():
		var g := BODY_GUARD.of(athletes[i])
		if g != null and not g.has_meta("court_set"):
			g.set_obstacles("quadra", _court_obs_cache)
			g.set_meta("court_set", true)
	ATHLETE_PHYSICS.sync_peer_guards(athletes, 2.4)

func _fault(reason: String) -> void:
	faults += 1
	if faults >= 2:
		_award_point(1 - _team(server), "DUPLA FALTA")
	else:
		state = "point"
		wait = 1.3
		_message(reason + " • FALTA")

func _award_point(winner: int, reason: String) -> void:
	if state in ["point", "finished"]:
		return
	for i in range(player_count):
		_end_slow(i)
	chance_owner = -1
	chance.hide()
	smoke_points += 1
	faults = 0
	points[winner] += 1
	last_point_winner = winner
	_attributes_on_point(winner)
	state = "point"
	wait = 2.0
	zone_owner = -1
	zone_phase = "none"
	power_target_visible = false
	landing.hide()
	_message(reason + " • PONTO " + _team_name(winner))
	_play(sound_point)
	if tiebreak:
		if points[winner] >= 7 and points[winner] - points[1-winner] >= 2:
			games[winner] += 1
			_win_set(winner)
		else:
			var total: int = points[0] + points[1]
			server = _tiebreak_server(total)
	elif points[winner] >= 4 and points[winner] - points[1-winner] >= 2:
		games[winner] += 1
		points = [0, 0]
		server = _next_server(server)
		_message("GAME • " + _team_name(winner))
		if tournament and games[winner] >= 2:
			_win_set(winner)
		elif tournament and games[0] == 1 and games[1] == 1:
			tiebreak = true
			first_server = server
			_message("TIE-BREAK • PRIMEIRO A 7, DIFERENÇA DE 2")
		elif games[winner] >= 6 and games[winner] - games[1-winner] >= 2:
			_win_set(winner)
		elif games[0] == 6 and games[1] == 6:
			tiebreak = true
			first_server = server
			_message("TIE-BREAK • PRIMEIRO A 7, DIFERENÇA DE 2")
	_update_hud()

func _win_set(winner: int) -> void:
	sets[winner] += 1
	points = [0, 0]
	if tiebreak:
		server = _next_server(first_server)
	tiebreak = false
	if sets[winner] >= sets_to_win:
		_finish(winner, "FIM DE PARTIDA")
	else:
		games = [0, 0]
		_message("SET • " + _team_name(winner))

func _finish(winner: int, reason: String) -> void:
	state = "finished"
	zone_owner = -1
	zone_phase = "none"
	power_target_visible = false
	landing.hide()
	winner_team = winner
	finish_reason = reason
	menu_title.text = "PARTIDA ENCERRADA"
	# The end screen (fim_de_partida.gd, from _update_hud) takes over; the
	# in-match menu stays for the pause.
	_message(reason)
	_update_hud()

func _point_text(i: int) -> String:
	if tiebreak:
		return str(points[i])
	if points[0] >= 3 and points[1] >= 3:
		return "AD" if points[i] > points[1-i] else "40"
	return POINTS[mini(points[i], 3)]

func _team_name(team: int) -> String:
	if lan != null and lan.started:
		return "CASA" if team == 0 else "VISITANTE"
	return "VOCÊ" if team == local_primary_slot else "P2" if local_two else "CPU"

func _update_hud() -> void:
	if not is_instance_valid(score_status):
		return
	var show_game: bool = state != "setup" and (lan == null or not lan.lobby_visible())
	var local_intro: bool = special_overlay.phase == "intro"
	var local_aim: bool = special_overlay.phase == "aim"
	for widget in [scoreboard, match_hud, speed_label]:
		widget.visible = show_game and not local_intro
	notice.visible = show_game and not local_intro and not (zone_owner >= 0 and zone_base == 6 and zone_phase == "aim")
	hint_card.visible = GameConfig.show_control_hints and show_game and not local_intro and not local_aim and not menu.visible
	speed_label.text = "%d km/h" % serve_speed if serve_speed > 0 and service_flight else ""
	var own := _hud_actor(0)
	var other := _hud_actor(1)
	var own_name := _team_name(_team(own))
	var other_name := _team_name(_team(other))
	_update_scoreboard(_team(own), own_name, other_name)
	var special_hint := _action_label(6, KEYS.key("tenis", "especial")) if show_game and not simple and energy[own] >= 100 and zone_owner < 0 and not pause and not menu.visible else ""
	# On the keyboard the command card shows Zone and the special itself.
	var card_prompts: bool = painel != null and not (use_gamepad and active_pad in Input.get_connected_joypads())
	if card_prompts:
		special_hint = ""
	match_hud.update_values([energy[own], energy[other]], [spare[own], spare[other]], [durability[own], durability[other]], other_name, simple, _team(own), special_hint, _action_label(5, KEYS.key("tenis", "zone")) if show_game and not menu.visible and _can_zone_shot(own) and not card_prompts else "")
	_update_charge_bars()
	hint.text = KEYS.fill("tenis", "{mover} mover / mirar • {topspin} topspin • {slice} slice • {flat} flat • {lob} lob • {curta} curta • segure: carga • toque duplo: forte\n{especial} especial (100) • {zone} Zone (33) • {lento} Zone Speed • {rolada} rolamento • Esc pausa / controles" if not simple else "{mover} mover / mirar • {topspin} topspin • {slice} slice • {flat} flat • {lob} lob • {curta} curta • segure: carga • Esc pausa")
	if state in ["serve", "toss"]:
		hint.text = KEYS.fill("tenis", "SAQUE: toque {topspin}, {slice} ou {flat} para lançar a bola; toque novamente próximo do ponto mais alto.\n{mover}: posicionar / direcionar • dois saques por ponto • Esc: opções")
	if use_gamepad and active_pad in Input.get_connected_joypads():
		var top: String = pads_config.label(active_pad, pads_config.binding(active_pad, 0))
		var slice: String = pads_config.label(active_pad, pads_config.binding(active_pad, 1))
		var flat: String = pads_config.label(active_pad, pads_config.binding(active_pad, 2))
		hint.text = "Analógico esquerdo: mover / mirar • %s: topspin • %s: slice • %s: flat\nSegure: carga • analógico direito: rolamento • Start / Options / +: pausa • botões podem ser remapeados nas opções" % [top, slice, flat]
		if state in ["serve", "toss"]:
			hint.text = "SAQUE: toque %s / %s / %s para lançar; toque de novo no ponto mais alto.\nAnalógico: posicionar / direcionar • Start / Options / +: pausa" % [top, slice, flat]
	# Keyboard: the command card (painel_comandos.gd); the gamepad keeps its
	# own line of buttons (pad_controls.gd).
	var on_pad: bool = use_gamepad and active_pad in Input.get_connected_joypads()
	hint_card.visible = hint_card.visible and on_pad
	if painel != null:
		painel.hidden = on_pad or not show_game or local_intro or local_aim
		painel.set_rows(_command_rows(own))


## Commands of the moment on the card (painel_comandos.gd): the serve, or
## the strokes in a rally with Zone and the special when they are ready.
func _command_rows(own: int) -> Array:
	if state in ["serve", "toss"]:
		return [["topspin", "Lançar e sacar (topspin)"], ["slice", "Sacar com slice"], ["flat", "Sacar flat"],
			["mover", "Posicionar / direcionar"]]
	var rows: Array = [["topspin", "(Segure) Topspin"], ["slice", "(Segure) Slice"], ["flat", "(Segure) Flat"],
		["lob", "Lob"], ["curta", "Curta"], ["rolada", "Rolada"]]
	if not simple:
		if _can_zone_shot(own):
			rows.push_front(["zone", "Zone"])
		if energy[own] >= 100 and zone_owner < 0:
			rows.push_front(["especial", "Especial pronto!"])
	return rows

## Tabs of the F1 sheet: strokes, the serve and (full rules) Zone/special.
func _command_tabs() -> Array:
	var tabs: Array = [
		{"title": "Golpes", "color": VISUAL.MINT, "items": [["mover", "Mover e mirar"], ["topspin", "Topspin (segure: carga)"],
			["slice", "Slice"], ["flat", "Flat"], ["lob", "Lob"], ["curta", "Curta"], ["rolada", "Rolada"], ["esc", "Pausa e controles"]]},
		{"title": "Saque", "color": VISUAL.YELLOW, "items": [["topspin", "Toque: lança · de novo: saca"], ["slice", "Saque com slice"],
			["flat", "Saque flat"], ["mover", "Posicionar / direcionar"]]},
	]
	if not simple:
		tabs.append({"title": "Zone e especial", "color": VISUAL.LAVENDER, "items": [["zone", "Zone (33)"],
			["especial", "Especial (100) / cancelar"], ["lento", "Zone Speed"]]})
	return tabs
func _score_cell(parent: Node, value: String, font_size: int, width: float) -> Label:
	var cell := _label(parent, value, font_size)
	cell.add_theme_font_override("font", VISUAL.NUMBERS)
	cell.custom_minimum_size.x = width
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return cell

func _update_scoreboard(own_team: int, own_name: String, other_name: String) -> void:
	var finished := state == "finished" and winner_team >= 0
	for row_index in range(2):
		var team := own_team if row_index == 0 else 1 - own_team
		var row: Array = score_rows[row_index]
		row[0].text = own_name if row_index == 0 else other_name
		row[0].add_theme_color_override("font_color", VISUAL.CORAL if team == 0 else VISUAL.MINT)
		row[1].text = "—" if finished else "Vant." if _point_text(team) == "AD" else _point_text(team)
		row[2].text = str(games[team])
		row[3].text = str(sets[team])

	if finished:
		score_status.text = "PLACAR FINAL"
	elif tiebreak:
		score_status.text = "Desempate · 7 pontos, vantagem de 2"
	elif points[0] >= 3 and points[0] == points[1]:
		score_status.text = "Iguais · é preciso abrir 2 pontos"
	else:
		score_status.text = "Saque: %s · 0, 15, 30, 40" % _team_name(_team(server))

	if finished and not match_rewarded and not smoke:
		match_rewarded = true
		match_reward = PROGRESS.finish_match(winner_team == own_team,
			{"sport": "tenis", "mine": sets[own_team], "theirs": sets[1 - own_team], "unit": "sets"})
		_show_end_screen(own_team, own_name, other_name)
	result_panel.visible = finished
	for widget in result_setup:
		widget.visible = not finished
	if finished:
		result_heading.text = "Você venceu!" if _team_name(winner_team) == "VOCÊ" else "%s venceu!" % _team_name(winner_team).capitalize()
		var team_color := VISUAL.CORAL if winner_team == 0 else VISUAL.MINT
		result_heading.add_theme_color_override("font_color", team_color)
		var final_score := "%s %d × %d %s em sets" % [own_name, sets[own_team], sets[1 - own_team], other_name]
		if finish_reason.begins_with("KO"):
			result_detail.text = "Vitória por nocaute · sem raquetes"
		else:
			result_detail.text = final_score + "\nÚltimo set: %d × %d em games" % [games[own_team], games[1 - own_team]]
		if not match_reward.is_empty():
			result_detail.text += "\n" + PROGRESS.reward_text(match_reward)

## The end screen every sport shares (game/ui/recanto/fim_de_partida.gd): the
## sets, the last set's games (or the knockout) and the reward. "Jogar de
## novo" restarts here (locally) or for everyone (LAN host).
func _show_end_screen(own_team: int, own_name: String, other_name: String) -> void:
	var on_lan: bool = lan != null and lan.active
	var again := Callable()
	if not on_lan:
		again = _start_match
	elif lan.hosting:
		again = lan.request_restart
	var detail := "Vitória por nocaute · sem raquetes" if finish_reason.begins_with("KO") \
		else "Último set: %d × %d em games" % [games[own_team], games[1 - own_team]]
	END_SCREEN.show_end(self, {"sport": "tenis", "outcome": "win" if winner_team == own_team else "loss",
		"score": "%s  %d × %d  %s" % [own_name, sets[own_team], sets[1 - own_team], other_name],
		"lines": ["sets  ·  " + detail], "reward": match_reward, "again": again,
		"waiting": on_lan and not lan.hosting, "back": _back})

func _action_label(action: int, keyboard_label: String) -> String:
	if not use_gamepad or active_pad not in Input.get_connected_joypads():
		return keyboard_label
	var binding: int = pads_config.binding(active_pad, action)
	return pads_config.label(active_pad, binding) if binding >= 0 else keyboard_label

func _play(stream: AudioStream, volume_db := 0.0, pitch := 1.0) -> void:
	if smoke or DisplayServer.get_name() == "headless":
		return
	if _sfx_pool.is_empty():
		var bus_name := "sfx" if AudioServer.get_bus_index("sfx") >= 0 else "Master"
		for _i in 5:
			var p := AudioStreamPlayer.new()
			p.bus = bus_name
			add_child(p)
			_sfx_pool.append(p)
	var player: AudioStreamPlayer = _sfx_pool[_sfx_cursor % _sfx_pool.size()]
	_sfx_cursor += 1
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.94, 1.08)
	player.play()

func _exit_tree() -> void:
	if previous_physics_ticks > 0:
		Engine.physics_ticks_per_second = previous_physics_ticks

func _update_camera(delta: float) -> void:
	if camera == null or athletes.is_empty():
		return
	var viewer := _hud_actor(0)
	var side := _side(viewer)
	var view_x := clampf(athletes[viewer].position.x * 0.13 + ball.position.x * 0.07, -1.0, 1.0)
	var position_goal := Vector3(match_camera_position.x+view_x,match_camera_position.y,match_camera_position.z*side)
	var focus_goal := Vector3(match_camera_focus.x+view_x*0.35,match_camera_focus.y,match_camera_focus.z*side)
	var lens := match_camera_fov
	var special_active := zone_owner >= 0 and zone_base == 6
	var close_up := special_active and zone_phase == "intro" and not pause
	var online: bool = lan != null and lan.started
	var second_local := not online and local_two and zone_owner == _local_actor(1)
	var aim_view := special_active and zone_phase == "aim" and not pause and (zone_owner == viewer or second_local)
	if state in ["serve", "toss"] and _team(server) == _team(viewer):
		position_goal = Vector3(athletes[server].position.x * 0.5, 10.5, 36.5*side)
		focus_goal = Vector3(athletes[server].position.x * 0.15, 0.9, 5.4*side)
		lens = 15.5
	elif zone_owner >= 0:
		# Shared local view stays behind P1 throughout aiming, windup and reception.
		lens = match_camera_fov + 0.8
	elif state == "rally":
		# Frame the player and the returning ball without snapping on each hit.
		position_goal.x += clampf(ball.position.x * 0.06, -0.3, 0.3)
		focus_goal.y += clampf(ball.position.y - 3.0, 0.0, 3.0) * 0.12
		lens += clampf(athletes[viewer].position.z*side - L - 0.5, 0, 3) * 0.8 + clampf(absf(athletes[viewer].position.x) - W, 0, 2.5) * 0.6
	# Keep the viewed player below the midpoint even while they play at the net.
	focus_goal.z = minf(focus_goal.z * side, athletes[viewer].position.z * side - 5.0) * side
	if close_up:
		var actor_position := athletes[zone_owner].position
		var attacker_side := _side(zone_owner)
		var progress := clampf(zone_time / SPECIAL_INTRO, 0.0, 1.0)
		var style := special_styles[zone_owner]
		var arc := lerpf(-3.6, 3.2, progress) if style != 1 else lerpf(4.4, 2.5, progress)
		position_goal = actor_position + Vector3(arc * attacker_side, 2.65 + progress, -6.5 * attacker_side)
		focus_goal = actor_position + Vector3.UP * 1.25
		lens = 34.0 + progress * 8.0
		var turn: float = [sin(progress * PI) * 0.55, progress * TAU, -sin(progress * PI) * 1.4][style]
		athletes[zone_owner].rotation.y = (PI if attacker_side > 0 else 0.0) + turn
		cinematic_actor = zone_owner
	elif cinematic_actor >= 0:
		athletes[cinematic_actor].rotation.y = PI if _side(cinematic_actor) > 0 else 0.0
		cinematic_actor = -1
	var changed_end := camera_side != side
	var cut := changed_end or was_cinematic != close_up
	was_cinematic = close_up
	camera_side = side
	var follow_speed := 12.0 if close_up else 5.0 if zone_owner >= 0 else 3.5
	var weight := 1.0 if cut else 1.0 - exp(-delta * follow_speed)
	camera.position = camera.position.lerp(position_goal, weight)
	camera_focus = camera_focus.lerp(focus_goal, weight)
	camera.fov = lerpf(camera.fov, lens, weight)
	camera.look_at(camera_focus)
	_feel.apply_shake(camera, delta)
	if aim_view:
		var attacker_side := _side(zone_owner)
		aim_camera.position = athletes[zone_owner].position + Vector3(0, 2.55, -attacker_side * 0.35)
		aim_camera.look_at(Vector3(aim.x * 0.65, 0.35, -attacker_side * maxf(2.0, absf(aim.y) * 0.85)))
		if not aim_camera.current: aim_camera.make_current()
	elif not camera.current:
		camera.make_current()
	var hidden := zone_owner if aim_view else -1
	if hidden != hidden_aim_actor:
		if hidden_aim_actor >= 0 and hidden_aim_actor < athletes.size():
			athletes[hidden_aim_actor].show()
		if hidden >= 0: athletes[hidden].hide()
		hidden_aim_actor = hidden
	if close_up:
		special_aura.position = athletes[zone_owner].position + Vector3.UP * 0.25
		special_aura.scale = Vector3.ONE * (1.0 + 0.5 * sin(zone_time * 14.0))
		special_aura.show()
	elif not pause and state == "rally" and not special_active and incoming_kind == 6 and _team(viewer) != last_hit and athletes[viewer].position.distance_to(ball.position) < 2.3:
		special_aura.position = ball.position
		special_aura.scale = Vector3.ONE * 0.38
		special_aura.show()
	else:
		special_aura.hide()
	for i in range(special_sparks.size()):
		var spark := special_sparks[i]
		spark.visible = close_up
		if close_up:
			var angle := float(i) * TAU / special_sparks.size() + zone_time * 10.0
			var height := 0.2 + fmod(float(i) * 0.17 + zone_time * 2.2, 1.6)
			spark.position = athletes[zone_owner].position + Vector3(cos(angle), height, sin(angle))
			spark.rotation.z = angle
	if special_overlay != null:
		var overlay_phase := "aim" if aim_view else "intro" if close_up else ""
		var target_pixel := aim_camera.unproject_position(Vector3(aim.x, 0.07, aim.y)) if aim_view else Vector2.ZERO
		var confirm := "Num1" if second_local else _action_label(0, "J")
		var target_valid := absf(aim.x) <= _court_width() + R and absf(aim.y) <= L + R
		var time_left := 1.0 - zone_time / SPECIAL_AIM_TIME if aim_view else 0.0
		special_overlay.update_view(overlay_phase, target_pixel, confirm, target_valid, time_left)

func _update_racket(i: int, delta := 0.0, smash_contact := false, preview_ball := Vector3.INF) -> void:
	var anticipation := _forehand_anticipation(i)
	var smash_preview_ball := preview_ball if preview_ball.is_finite() else ball.position
	var visual_state := {
		"active": state not in ["setup", "finished"],
		"serving": state == "toss" and server == i,
		"holding_ball": state == "serve" and server == i,
		"toss": toss, "serve_pending": serve_pending, "hit_at": serve_hit_at,
		"serve_contact": _toss_position(serve_hit_at) if state == "toss" and server == i and serve_pending else Vector3.ZERO,
		"serve_radius": R,
		"overhead": 0.38 if smash_contact else serve_pose[i], "swing": swing_time[i], "side": stroke_side[i],
		"smash_contact": smash_contact,
		"service_follow_through": service_flight and server == i,
		"charging": charging[i] and held[i], "trick": trick_left[i] > 0.0,
		"forehand_preview": anticipation,
		"smash_impact": forehand_contact_event.get("at", Vector3.INF) if forehand_contact_event.get("actor", -1) == i
			and bool(forehand_contact_event.get("overhead", false)) else Vector3.INF,
		"smash_preview": state == "rally" and crossed and last_hit != _team(i)
			and (not charging[i] or shot_kind[i] == 2) and _on_chance(i, smash_preview_ball),
		"trick_phase": 1.0 - trick_left[i] / maxf(trick_duration[i], 0.001), "trick_side": trick_dir[i].x,
		"trick_direction": Vector3(trick_dir[i].x, 0, trick_dir[i].y), "trick_duration": trick_duration[i],
		"special": zone_owner == i and zone_phase in ["intro", "aim", "windup"],
	}
	var pose_ball: Vector3 = smash_preview_ball if visual_state.smash_preview else ball.position
	if tennis_visuals[i].update(athletes[i], rigs[i], rackets[i], pose_ball, visual_state, delta):
		if bool(forehand_contact_event.get("overhead", false)) or (lan != null and lan.started and not lan.hosting):
			_fit_forehand_contact(i, smash_contact)
		if state == "serve" and server == i:
			_ball_to_server()
		# These are legacy pose anchors; the imported body supplies its real
		# arms, fingers and palms. Do not draw a second set over the model.
		for j in range(2):
			var arm: ATHLETE_ARM = court_arms[i][j]
			for part in [palms[i][j], arm.upper, arm.forearm, arm.sleeve, arm.elbow_joint, arm.wrist_joint, arm.shoulder_cover]:
				if part != null: part.hide()
		return
	var racket: Node3D = rackets[i]
	var racket_pose := Vector3(0.12, 0.0, -0.23)
	var right := Vector3(0.36, 0.82, -0.31)
	var stride := sin(time * 10.0) * minf(motion[i].length() * 0.04, 0.20)
	var left := Vector3(-0.26, 0.58, -0.15 + stride)
	var twist := 0.0
	if state == "toss" and server == i:
		var load := clampf(toss / TOSS_PEAK, 0, 1)
		right = Vector3(0.42, lerpf(1.1, 1.85, load), 0.28)
		left = Vector3(-0.24, lerpf(1.15, 2.25, load), -0.16)
		twist = 0.22 * load
		racket_pose = Vector3(0.55 * load, 0.0, -0.55 * load)
	elif serve_pose[i] > 0:
		var follow: float = 1.0 - serve_pose[i] / 0.38
		# Racket arm: up to contact above the hitting shoulder, then down and
		# across to the opposite hip, in front of the body.
		right = _stroke_arc(Vector3(0.34, 1.62, 0.12), Vector3(0.24, 1.76, -0.38),
			Vector3(-0.22, 0.86, -0.42), follow, 0.31)
		left = Vector3(-0.31, lerpf(1.37, 0.68, smoothstep(0.0, 0.68, follow)), -0.10)
		twist = lerpf(0.1, -0.3, follow)
		racket_pose = Vector3(follow * 2.4, 0.0, -0.3)
	elif swing_time[i] > 0:
		var phase: float = 1.0 - swing_time[i] / 0.3
		var side: float = stroke_side[i]
		right = _stroke_arc(Vector3(side * 0.47, 0.91, 0.18), Vector3(side * 0.36, 1.04, -0.47),
			Vector3(-side * 0.23, 1.30, -0.22), phase, 0.43)
		left = Vector3(-0.32, 0.72 + sin(phase * PI) * 0.13, lerpf(-0.26, 0.12, phase))
		twist = lerpf(-side * 0.3, side * 0.3, phase)
		racket_pose = Vector3(0.26 * sin(phase * PI), -side * 0.4, lerpf(-side * 0.95, side * 1.2, phase))
	elif charging[i] and held[i]:
		right = Vector3(stroke_side[i] * 0.46, 0.90, 0.08)
		left = Vector3(-0.25, 1.0, -0.15)
		twist = -stroke_side[i] * 0.25
		racket_pose = Vector3(-0.24, 0.25 * stroke_side[i], -0.82 * stroke_side[i])
	rigs[i].rotation.y = lerp_angle(rigs[i].rotation.y, twist, 0.2)
	rigs[i].rotation.z = clampf(-motion[i].x * 0.012, -0.10, 0.10)
	var animator := MOTION.from_rig(rigs[i]) as MOTION
	if animator != null:
		var clip := _athlete_animation(i)
		var phase := -1.0
		if zone_owner == i and zone_phase == "intro":
			# Keep the special's launch animation moving through its frames instead
			# of freezing at the clip's folded final pose while the player aims.
			phase = clampf(zone_time / SPECIAL_INTRO, 0.0, 0.999)
		elif swing_time[i] > 0.0:
			clip = "recieve_r" if stroke_side[i] >= 0 else "recieve_l"
			phase = 1.0 - swing_time[i] / 0.3
		elif serve_pose[i] > 0.0:
			phase = 1.0 - serve_pose[i] / 0.38
		elif state == "toss" and server == i:
			phase = clampf(toss / TOSS_PEAK, 0.0, 1.0)
		elif clip.is_empty():
			clip = "jog" if motion[i].length() > 0.55 else "idle"
		var speed: float = motion[i].length()
		gait_phase[i] = fposmod(gait_phase[i] + speed * delta / 1.42, 1.0)
		var grounded := athletes[i].position.y < 0.04
		var forward_gait := grounded and clip == "jog"
		var cycle := Vector2(gait_phase[i], smoothstep(1.4, 4.0, speed))
		animator.animate(clip, delta, 1.0, false, phase, grounded, cycle if forward_gait else Vector2(-1.0, 0.0), forward_gait)
		if grounded and not forward_gait and clip == "idle":
			if charging[i] and held[i]:
				# Loading a groundstroke: low, front foot opposite the racket side.
				animator.apply_basketball_stance(0.85, -stroke_side[i], 1.3)
			elif swing_time[i] <= 0.0 and serve_pose[i] <= 0.0 and not (state == "toss" and server == i):
				# Ready position: feet level and wide, knees bent, weight forward.
				animator.apply_basketball_stance(0.9, 0.0, 1.6)
	var look := arm_looks[i]
	var blend := 1.0 - exp(-30.0 * delta) if delta > 0.0 else 1.0
	# Groundstroke arcs follow the ball's side (stroke_side); every other goal
	# was written for a racket in the +X hand and is mirrored to the right hand.
	var ball_side_stroke: bool = not (state == "toss" and server == i) and serve_pose[i] <= 0.0 \
		and (swing_time[i] > 0.0 or (charging[i] and held[i]))
	for j in range(2):
		var side := -1.0 if j == 0 else 1.0
		var racket_arm := j == RACKET_HAND
		var shoulder := ATHLETE_ARM.shoulder(athletes[i], rigs[i], side, look.height, look.weight)
		var goal := right if racket_arm else left
		if not (racket_arm and ball_side_stroke):
			goal.x *= -1.0
		goal.z *= -1.0
		if animator != null and trick_left[i] > 0.0:
			var gesture := animator.arm_target(side).rotated(Vector3.UP, rigs[i].rotation.y)
			goal = goal.lerp(shoulder + gesture, 0.42)
		var arm: ATHLETE_ARM = court_arms[i][j]
		# The elbow stays on the outside of the torso throughout the stroke.
		# Clip-derived elbow hints can reverse sides between frames and make a
		# sharp, unnatural L, especially during serves and the special.
		var bend := Vector3(side * 0.38, -0.88, 0.12)
		var wrist := Vector3.ZERO
		if state == "toss" and server == i:
			var load := clampf(toss / TOSS_PEAK, 0.0, 1.0)
			if racket_arm:
				goal = Vector3(side * 0.32, lerpf(1.38, 1.60, load), -0.08)
				bend = Vector3(side * 0.34, -0.78, 0.10)
				wrist = Vector3.UP * load * 0.08
			else:
				goal = Vector3(side * -0.04, lerpf(0.82, 1.02, load), 0.22)
				bend = Vector3(side * 0.38, -0.88, 0.12)
		elif serve_pose[i] > 0.0 and racket_arm:
			var follow := clampf(1.0 - serve_pose[i] / 0.38, 0.0, 1.0)
			bend = Vector3(side * lerpf(0.38, 0.28, follow), -0.84, lerpf(-0.12, 0.20, follow))
			wrist = Vector3(0, -0.10, 0.10) * follow
		elif swing_time[i] > 0.0 and racket_arm:
			var follow := clampf(1.0 - swing_time[i] / 0.3, 0.0, 1.0)
			bend = Vector3(side * lerpf(0.40, 0.28, follow), -0.78, lerpf(-0.18, 0.20, follow))
			wrist = Vector3(-0.07 * side, 0.04, 0.08) * sin(follow * PI)
		var hand: MeshInstance3D = palms[i][j]
		var striking: bool = state == "toss" and server == i or serve_pose[i] > 0.0 or swing_time[i] > 0.0 or trick_left[i] > 0.0
		if animator != null and animator.stride.x >= 0.0 and not charging[i] and not striking and not (state == "serve" and server == i):
			arm.walk(hand, shoulder, side, animator.stride, Vector3.BACK, look.height)
			continue
		var holding_serve := server == i and not racket_arm and (state == "serve" or (state == "toss" and toss < 0.10))
		if holding_serve:
			goal = athletes[i].to_local(_toss_position(toss) if state == "toss" else _serve_hold_position(i)) - Vector3.UP * (R + 0.005)
			bend = Vector3(side * 0.35, -0.8, -0.12)
		var target := arm.track(goal, delta, 30.0)
		arm.pose(hand, shoulder, target, bend, 1.14 + float(look.height) * 0.13, delta, wrist, Vector3.BACK,
			ATHLETE_ARM.sport_glide(shoulder, target, side, Vector3.BACK), Vector3.BACK if holding_serve else Vector3.ZERO,
			Vector3.UP if holding_serve else Vector3.ZERO, 0.5, holding_serve)
	_hold_racket(i, animator, blend)

## Racket length is scaled to the athlete's short chibi arm (the prop is
## 0.8 m long, close to three arms); hitting does not use the prop.
const RACKET_SCALE := 0.7
## Index in palms/court_arms of the racket hand: 0 is the arm at local -X,
## the athlete's right hand (athletes face +Z). The other hand is free.
const RACKET_HAND := 0

## Puts the racket in the real hand and aims it from the forearm, phase by
## phase (athlete space: +Z faces the net, -X is the right, racket side). In the
## ready position the free hand supports the racket's throat.
func _hold_racket(i: int, animator: MOTION, blend: float) -> void:
	var racket: Node3D = rackets[i]
	var palm: MeshInstance3D = palms[i][RACKET_HAND]
	var fore := palm.basis.y.normalized()
	var forward := Vector3.BACK
	var racket_side := Vector3.LEFT
	var handle := Vector3.UP
	var face := racket_side
	var ready := false
	var walking: bool = animator != null and animator.stride.x >= 0.0 and not charging[i]
	if state == "serve" and server == i:
		# Keep the racket on its own side, below the ball hand during setup.
		handle = (Vector3.DOWN * 0.75 + racket_side * 0.55 + forward * 0.15).normalized()
		face = forward
	elif state == "toss" and server == i:
		# Trophy position: racket up behind the head.
		var load := clampf(toss / TOSS_PEAK, 0.0, 1.0)
		handle = (Vector3.UP * 0.8 - forward * lerpf(0.2, 0.6, load) + racket_side * 0.25).normalized()
		face = racket_side
	elif serve_pose[i] > 0.0:
		# Serve: the racket extends the arm up to contact, then whips down.
		var follow := clampf(1.0 - serve_pose[i] / 0.38, 0.0, 1.0)
		handle = (fore * 0.8 + Vector3.UP * 0.4 * (1.0 - follow) + forward * 0.25).normalized()
		face = forward
	elif swing_time[i] > 0.0:
		# Groundstroke: racket in line with the forearm, wrist laid back
		# before contact; the face closes over the ball after it.
		var phase := clampf(1.0 - swing_time[i] / 0.3, 0.0, 1.0)
		var side: float = stroke_side[i]
		handle = (fore + Vector3.UP * lerpf(0.05, 0.45, phase)).normalized()
		face = forward.rotated(Vector3.UP, -side * (phase - 0.43) * 1.6)
	elif charging[i] and held[i]:
		# Take-back: racket head up and back on the hitting side.
		var side: float = stroke_side[i]
		# stroke_side is the ball's side (+1 = local +X), so the take-back goes there.
		handle = (Vector3.UP * 0.65 - forward * 0.55 + Vector3.RIGHT * side * 0.4).normalized()
		face = Vector3.RIGHT * side
	elif walking:
		handle = (fore * 0.4 + Vector3.UP * 0.75 + forward * 0.35).normalized()
		face = racket_side
	else:
		# Ready: head forward and up toward the middle, strings facing sideways.
		handle = (forward * 0.8 + Vector3.UP * 0.55 - racket_side * 0.3).normalized()
		face = racket_side
		ready = true
	face = face - handle * face.dot(handle)
	if face.length_squared() < 0.0001:
		face = forward - handle * forward.dot(handle)
	face = face.normalized()
	var aim := Basis(handle.cross(face), handle, face).get_rotation_quaternion()
	var turned := racket.quaternion.slerp(aim, blend) if racket.scale.x > RACKET_SCALE * 0.99 else aim
	racket.basis = Basis(turned).scaled_local(Vector3.ONE * RACKET_SCALE)
	racket.position = palm.position - Basis(turned).y * 0.03
	if ready and court_arms[i].size() > 0 and not (state == "serve" and server == i):
		# Free hand on the throat of the racket.
		var throat := racket.position + Basis(turned).y * 0.25 * RACKET_SCALE
		var look := arm_looks[i]
		var free := 1 - RACKET_HAND
		var free_side := -1.0 if free == 0 else 1.0
		var shoulder := ATHLETE_ARM.shoulder(athletes[i], rigs[i], free_side, look.height, look.weight)
		var arm: ATHLETE_ARM = court_arms[i][free]
		arm.pose(palms[i][free], shoulder, throat, Vector3(free_side * 0.38, -0.88, 0.12), 1.14 + float(look.height) * 0.13, 0.0,
			Vector3.ZERO, Vector3.BACK, Vector3.ZERO, Vector3.ZERO, -racket_side, 0.50, true)

func _stroke_arc(preparation: Vector3, contact: Vector3, finish: Vector3, phase: float, contact_phase: float) -> Vector3:
	var progress := clampf(phase, 0.0, 1.0)
	var arc := Vector3.UP * 0.08
	if progress < contact_phase:
		var approach := progress / contact_phase
		return preparation.bezier_interpolate(preparation.lerp(contact, 0.28) + arc,
			preparation.lerp(contact, 0.74), contact, approach * approach)
	var follow := (progress - contact_phase) / (1.0 - contact_phase)
	return contact.bezier_interpolate(contact.lerp(finish, 0.24),
		contact.lerp(finish, 0.79) + arc, finish, 1.0 - pow(1.0 - follow, 2.0))

func _set_arm_look(slot: int, appearance: Dictionary) -> void:
	var look := AVATAR_LOOK.clean(appearance)
	arm_looks[slot] = look
	var skin := _material(look.skin)
	for j in range(2):
		var hand: MeshInstance3D = palms[slot][j]
		hand.material_override = skin
		court_arms[slot][j].recolor(skin, AVATAR_LOOK.shirt_color(look).lightened(0.12))
		AVATAR_LOOK.add_wristwear(hand, appearance)


func _on_chance(i: int, sample := Vector3.INF) -> bool:
	var point: Vector3 = sample if sample.is_finite() else ball.position
	return chance_owner == _team(i) and athletes[i].position.distance_to(chance_position) < 1.5 and point.y > 1.6 and point.z * _side(i) > 0

func _can_zone_shot(i: int) -> bool:
	if simple or pause or state != "rally" or zone_owner >= 0 or energy[i] < ZONE_COST:
		return false
	if chance_owner != _team(i) or last_hit == _team(i):
		return false
	var offset := athletes[i].position - chance_position
	var radius_squared := ZONE_AREA_RADIUS * ZONE_AREA_RADIUS + 0.000001
	if Vector2(offset.x, offset.z).length_squared() > radius_squared:
		return false
	# The opportunity cannot retrieve a ball that has already passed behind
	# the player, even if the gold marker from that flight is still visible.
	var ahead := (athletes[i].position.z - ball.position.z) * _side(i)
	return ahead >= -R

func _tick_slow(i: int, active: bool, delta: float) -> void:
	if active:
		if not slow_active[i]:
			slow_active[i] = true
			slow_spent[i] = 0.0
			slow_used[i] = true
		var spent := minf(energy[i], delta * 18.0)
		_change_energy(i, -spent)
		slow_spent[i] += spent
	elif slow_active[i]:
		_end_slow(i)

func _end_slow(i: int) -> void:
	if slow_active[i] and (energy[i] < 100.0 or incoming_kind == 6):
		_change_energy(i, -maxf(0.0, 20.0 - slow_spent[i]))
		slow_active[i] = false

func _update_trail(delta: float) -> void:
	if state != "rally":
		for part in trail:
			part.hide()
		return
	trail_clock += delta
	if trail_clock < 0.012:
		return
	trail_clock = 0.0
	for j in range(trail.size()-1, 0, -1):
		trail_positions[j] = trail_positions[j-1]
	trail_positions[0] = ball.position
	for j in range(trail.size()):
		trail[j].position = trail_positions[j]
		trail[j].show()

func _capture_preview() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--capture-lobby" in args:
		_start_match()
	if "--capture-live" in args:
		smoke = true
		await get_tree().create_timer(1.35).timeout
		await RenderingServer.frame_post_draw
		var output_index := args.find("--capture-output")
		if output_index >= 0 and output_index+1 < args.size():
			get_viewport().get_texture().get_image().save_png(args[output_index+1])
		get_tree().quit()
		return
	set_physics_process(false)
	if "--capture-lobby" in args:
		lan.open_lobby()
		lan.format_choice.selected = 1
		lan._format_changed(1)
		await get_tree().create_timer(1.5).timeout
	elif "--capture-doubles" in args:
		_prepare_players(4)
		_reset_point()
		state = "rally"
		for i in range(4): actor_tags[i].text = ["A1", "B1", "A2", "B2"][i]
		_message("TÊNIS • DUPLAS 2v2")
	elif "--capture-controls" in args:
		_open_controller_menu()
		var wake := InputEventJoypadMotion.new()
		wake.axis = JOY_AXIS_LEFT_X
		wake.axis_value = 0.8
		wake.device = Input.get_connected_joypads()[0] if not Input.get_connected_joypads().is_empty() else 0
		_input(wake)
	elif "--capture-power" in args:
		state = "rally"
		local_two = true
		energy = [72.0, 100.0]
		_begin_zone(1, 6)
		_tick_special_intro(SPECIAL_INTRO)
		aim = Vector2(-1.8, 8)
		_fire_zone()
	elif "--capture-special-intro" in args or "--capture-special-aim" in args:
		state = "rally"
		energy[0] = 100
		_begin_zone(0, 6)
		_tick_special_intro(SPECIAL_INTRO if "--capture-special-aim" in args else SPECIAL_INTRO * 0.45)
		for tick in range(40): _update_camera(1.0 / 60.0)
	elif "--capture-charge" in args:
		state = "rally"
		last_hit = 1
		energy = [55.0, 80.0]
		charging[0] = true
		held[0] = true
		charge_value[0] = 0.72
		_message("TOPSPIN • CARREGANDO")
	elif "--capture-hud" in args:
		state = "rally"
		energy = [72.0, 100.0]
		durability = [2, 3]
		points = [3, 3]
		games = [1, 1]
		_message("DEUCE")
	elif "--capture-result" in args:
		sets = [1, 0]
		games = [6, 3]
		_finish(0, "FIM DE PARTIDA")
	elif "--capture-rally" in args:
		state = "rally"
		ball.position = Vector3(1.2, 1.8, -3.0)
		_message("TOPSPIN")
	else:
		state = "toss"
		toss = 0.55
		ball.position = athletes[server].position + Vector3(0.25, 3.1, -0.3)
		rigs[0].drive(0, true, 0, "serve")
		rigs[0].seek_normalized(0.45)
		_update_racket(0)
	for j in range(160):
		_update_camera(1.0/60)
	_update_hud()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var index := args.find("--capture-output")
	if index >= 0 and index+1 < args.size():
		get_viewport().get_texture().get_image().save_png(args[index+1])
	get_tree().quit()

class MenuPreview extends Node:
	func _ready() -> void:
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		var args := OS.get_cmdline_user_args()
		var index := args.find("--capture-output")
		if index >= 0 and index+1 < args.size():
			get_viewport().get_texture().get_image().save_png(args[index+1])
		print("TENNIS_MENU_SCENE ", get_tree().current_scene.scene_file_path)
		get_tree().quit()

func _setup_controller_menu() -> void:
	# Keep menu navigation independent from custom on-court shot bindings.
	for item in [["ui_up", JOY_BUTTON_DPAD_UP], ["ui_down", JOY_BUTTON_DPAD_DOWN], ["ui_left", JOY_BUTTON_DPAD_LEFT], ["ui_right", JOY_BUTTON_DPAD_RIGHT], ["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		if not InputMap.has_action(item[0]):
			InputMap.add_action(item[0])
		var button_event := InputEventJoypadButton.new()
		button_event.button_index = item[1]
		button_event.device = -1
		if not InputMap.action_has_event(item[0], button_event):
			InputMap.action_add_event(item[0], button_event)
	for item in [["ui_left", 0, -1.0], ["ui_right", 0, 1.0], ["ui_up", 1, -1.0], ["ui_down", 1, 1.0]]:
		var axis_event := InputEventJoypadMotion.new()
		axis_event.axis = item[1]
		axis_event.axis_value = item[2]
		axis_event.device = -1
		if not InputMap.action_has_event(item[0], axis_event):
			InputMap.action_add_event(item[0], axis_event)
	controller_panel = PanelContainer.new()
	controller_panel.add_theme_stylebox_override("panel", _menu_style())
	menu.get_parent().add_child(controller_panel)
	controller_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	controller_panel.offset_left = -450
	controller_panel.offset_right = 450
	controller_panel.offset_top = -340
	controller_panel.offset_bottom = 340
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	controller_panel.add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Fits comfortably inside the 1371x771 logical viewport (and 1280x720).
	scroll.custom_minimum_size = Vector2(860, 540)
	outer.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.add_child(VISUAL.label("TECLADO E MOUSE", 27, VISUAL.CREAM, VISUAL.DISPLAY))
	key_list = preload("res://game/ui/recanto/teclas_painel.gd").new("tenis", VISUAL.MINT)
	key_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(key_list)
	controller_settings = CONTROLLER_SETTINGS.new()
	controller_settings.pads_config = pads_config
	box.add_child(controller_settings)
	_button(outer, "VOLTAR", _close_controller_menu)
	controller_panel.hide()
	_wire_focus(menu)
	_wire_focus(controller_panel)

func _focus_controls(node: Node, result: Array[Control]) -> void:
	if node is BaseButton or node is Range or node is LineEdit:
		if node is Control and node.focus_mode == Control.FOCUS_ALL:
			result.append(node)
	for child in node.get_children():
		_focus_controls(child, result)

func _wire_focus(node: Node) -> void:
	var items: Array[Control] = []
	_focus_controls(node, items)
	for i in range(items.size()):
		items[i].focus_neighbor_top = items[i].get_path_to(items[posmod(i-1, items.size())])
		items[i].focus_neighbor_bottom = items[i].get_path_to(items[(i+1) % items.size()])

func _open_controller_menu() -> void:
	menu.hide()
	controller_settings.preferred_device = active_pad
	key_list.call("refresh")
	controller_panel.show()
	controller_settings.focus_first()

func _close_controller_menu() -> void:
	controller_panel.hide()
	menu_help.text = _menu_help_text()
	menu.show()
	(resume_button if state not in ["setup", "finished"] else play_button).grab_focus.call_deferred()

func _pad_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == active_pad and state in ["rally", "serve", "toss"]:
		_set_pause_open(true)
		_message("CONTROLE DESCONECTADO • RECONECTE E CONTINUE")

func _menu_style() -> StyleBoxFlat:
	return VISUAL.surface(Color(VISUAL.PANEL, 0.97), 16, 8, VISUAL.MINT)

func _bounded_position(i: int, position_value: Vector3, wide: float = 1.3, deep: float = 2.2) -> Vector3:
	position_value.x = clampf(position_value.x, -_court_width() - wide, _court_width() + wide)
	position_value.z = clampf(position_value.z, 0.65, L + deep) if _team(i) == 0 else clampf(position_value.z, -L - deep, -0.65)
	position_value.y = 0
	return position_value

func _stick_trick(i: int, direction: Vector2) -> void:
	if zone_owner >= 0: return
	if direction.length() < 0.4:
		stick_trick_latched[i] = false
	elif direction.length() > 0.72 and not stick_trick_latched[i]:
		stick_trick_latched[i] = true
		_trick(i, direction.limit_length())

func _finish_trick(i: int) -> void:
	trick_left[i] = 0.0
	trick_recovery[i] = 0.13
	motion[i] = Vector2.ZERO
	recoil[i] = Vector2.ZERO
	if trick_pending[i]:
		trick_grace[i] = 0.10

func _advance_trick(i: int, delta: float) -> bool:
	if trick_left[i] <= 0:
		return false
	trick_left[i] = maxf(0, trick_left[i] - delta)
	var progress: float = 1.0 - trick_left[i] / trick_duration[i]
	athletes[i].position = trick_origin[i].lerp(trick_target[i], smoothstep(0, 1, progress))
	motion[i] = Vector2.ZERO
	recoil[i] = Vector2.ZERO
	if trick_left[i] <= 0:
		_finish_trick(i)
	return true

func _move_zone_receiver(delta: float) -> void:
	if zone_owner < 0 or zone_phase != "windup":
		return
	for receiver in range(player_count):
		if _team(receiver) == _team(zone_owner): continue
		var direction := _move(receiver)
		if _is_cpu(receiver):
			var target := Vector2(aim.x, aim.y + _side(receiver) * 1.5)
			direction = (target - Vector2(athletes[receiver].position.x, athletes[receiver].position.z)).limit_length()
		motion[receiver] = motion[receiver].move_toward(direction * movement_speed, acceleration * delta)
		athletes[receiver].position = _bounded_position(receiver, athletes[receiver].position + Vector3(motion[receiver].x, 0, motion[receiver].y) * delta)
		if rigs[receiver].has_method("drive"): rigs[receiver].drive(motion[receiver].length(),true,0)
		_update_racket(receiver, delta)

func _pay_trick(i: int, total_cost: float) -> void:
	var debit := minf(energy[i], maxf(0.0, total_cost - trick_energy_paid[i]))
	_change_energy(i, -debit)
	trick_energy_paid[i] += debit

func _fail_trick(i: int) -> void:
	trick_pending[i] = false
	charging[i] = false
	_pay_trick(i, 25.0 if trick_assisted[i] else 20.0)
	_message("TRICK FORA DO TEMPO • ENERGIA CONSUMIDA")

func _predict_trick(i: int, direction: Vector2) -> Dictionary:
	var pos := ball.position
	var speed := velocity
	var bounce := bounces
	var origin := athletes[i].position
	var step := 1.0 / 120.0
	for tick in range(1, 88):
		if incoming_kind == 1: speed.x += _side(last_hit) * 1.8 * step
		pos += speed * step + Vector3.DOWN * G * step * step * 0.5
		speed.y -= G * step
		if pos.y <= R and speed.y < 0:
			bounce += 1
			if bounce >= 2: break
			pos.y = R
			speed.y = absf(speed.y) * (0.60 if incoming_kind == 0 else 0.44 if incoming_kind in [1, 4] else 0.53)
			speed.x *= 0.88
			speed.z *= 0.82 * (0.52 if incoming_kind == 4 else 1.0)
		var lead := tick * step
		if lead < 0.12 or pos.y < 0.35 or pos.y > 2.65 or pos.z * _side(i) < 0.7:
			continue
		if service_flight and bounce == 0: continue
		var target := _bounded_position(i, Vector3(pos.x, 0, pos.z), 1.0, 1.6)
		if Vector2(target.x-pos.x, target.z-pos.z).length() > 0.8: continue
		var offset := Vector2(target.x-origin.x, target.z-origin.z)
		var distance := offset.length()
		if distance > 8.0 or distance > 18.0 * lead: continue
		if distance > 0.25 and direction.dot(offset.normalized()) < 0.55: continue
		return {"position":target, "time":lead}
	return {}

func _build_charge_bars(root: Control) -> void:
	var panel := VISUAL.hud_panel(VISUAL.MINT, 8)
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -128
	panel.offset_right = 128
	panel.offset_top = -66
	panel.offset_bottom = -16
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var caption := VISUAL.label("FORÇA", 12, VISUAL.CREAM, VISUAL.NUMBERS)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)
	charge_labels.append(caption)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.001
	charge_fill = VISUAL.meter(bar, VISUAL.YELLOW, 8)
	box.add_child(bar)
	charge_bars.append(bar)
	charge_panels.append(panel)
	panel.hide()

func _update_charge_bars() -> void:
	var i := _hud_actor(0)
	var serve_bar := state in ["serve", "toss"] and server == i
	var visible_bar: bool = serve_bar or (charging[i] and not trick_pending[i]) or charge_display[i] > 0
	charge_panels[0].visible = visible_bar and not menu.visible and not pause and state not in ["setup", "finished", "point"] and zone_owner < 0 and (lan == null or not lan.lobby_visible())
	if serve_bar:
		var quality := clampf(1.0 - absf(toss - TOSS_PEAK) / 0.53, 0, 1) if state == "toss" else 0.0
		charge_bars[0].value = quality
		charge_fill.bg_color = VISUAL.MINT if quality >= 0.88 else VISUAL.YELLOW
		charge_fill.border_color = charge_fill.bg_color
		charge_labels[0].text = "SAQUE · " + ("REBATA AGORA" if quality >= 0.88 else "TOQUE NO ÁPICE" if state == "toss" else "LANCE A BOLA")
	else:
		var value: float = charge_value[i] if charging[i] else shown_charge[i]
		charge_bars[0].value = value
		charge_fill.bg_color = VISUAL.YELLOW
		charge_fill.border_color = VISUAL.YELLOW
		charge_labels[0].text = (SHOTS[shot_kind[i]] if charging[i] else SHOTS[shown_shot[i]]) + " · " + ("MÁXIMA" if value >= 0.99 else "%d%%" % roundi(value * 100))

func _team(actor: int) -> int:
	return posmod(actor,2)

func _court_width() -> float:
	return 5.485 if player_count == 4 else W

func _next_server(actor: int) -> int:
	return (actor+1) % player_count

func _tiebreak_server(total: int) -> int:
	return (first_server + (total+1)/2) % player_count

func _opponent(actor: int) -> int:
	var result := 1-_team(actor)
	for candidate in range(player_count):
		if _team(candidate) != _team(actor) and athletes[candidate].position.distance_to(ball.position) < athletes[result].position.distance_to(ball.position): result = candidate
	return result

func _receiving_players() -> Array[int]:
	var result: Array[int] = []
	for i in range(player_count):
		if _team(i) != last_hit: result.append(i)
	result.sort_custom(func(a,b): return athletes[a].position.distance_to(ball.position) < athletes[b].position.distance_to(ball.position))
	return result

func _is_cpu(actor: int) -> bool:
	if smoke: return true
	if lan != null and lan.started: return lan.is_bot(actor)
	return actor != local_primary_slot and (not local_two or actor != 1 - local_primary_slot)

func _hud_actor(side_index: int) -> int:
	var own := int(lan.local_slot) if lan != null and lan.started else local_primary_slot
	return own if side_index == 0 else _opponent(own)

func _spawn_position(actor: int) -> Vector3:
	if player_count == 2:
		return Vector3(_deuce_side()*_side(server)*(1 if actor == server else -2.4),0,_side(actor)*(L+0.7 if actor == server else L-1.2))
	if actor == server:
		return Vector3(_deuce_side()*_side(server),0,_side(actor)*(L+0.7))
	if _team(actor) == _team(server):
		return Vector3(-_deuce_side()*_side(server)*2.8,0,_side(actor)*4.5)
	return Vector3(-2.8 if actor < 2 else 2.8,0,_side(actor)*(L-0.7))

func _serve_receiver() -> int:
	var team := 1-_team(server)
	return team if -_deuce_side()*_side(server) < 0 else team+2

func _ensure_player_arrays() -> void:
	var defaults := {"energy":0.0,"durability":3,"spare":2,"buffer":-10.0,"pressed_at":-10.0,"shot_kind":0,"charging":false,"powered":false,"held":false,"charge_value":0.0,"last_button":-1,"last_button_time":-10.0,"swing_time":0.0,"stun":0.0,"trick_left":0.0,"trick_dir":Vector2.ZERO,"trick_origin":Vector3.ZERO,"trick_target":Vector3.ZERO,"trick_duration":TRICK_DURATION,"trick_assisted":false,"trick_energy_paid":0.0,"trick_grace":0.0,"trick_recovery":0.0,"stick_trick_latched":false,"serve_pose":0.0,"motion":Vector2.ZERO,"recoil":Vector2.ZERO,"trick_pending":false,"trick_started":-10.0,"trick_cooldown":0.0,"slow_active":false,"slow_spent":0.0,"slow_used":false,"held_actions":{},"stroke_side":1.0,"ai_clock":0.7,"ai_block_decision":0,"release_expire":-1.0,"ai_target":Vector3.ZERO,"charge_display":0.0,"shown_charge":0.0,"shown_shot":0}
	for key in defaults:
		var array: Array = get(key)
		while array.size() < player_count:
			array.append(defaults[key].duplicate() if defaults[key] is Dictionary else defaults[key])
		array.resize(player_count)

func _prepare_players(count: int) -> void:
	player_count = 4 if count == 4 else 2
	while athletes.size() > player_count:
		athletes.pop_back().queue_free()
		special_styles.pop_back()
		rigs.pop_back()
		rackets.pop_back()
		palms.pop_back()
		court_arms.pop_back()
		gait_phase.pop_back()
		tennis_visuals.pop_back()
		arm_looks.pop_back()
		actor_tags.pop_back()
	_ensure_player_arrays()
	_build_players()
	if player_count == 4 and doubles_lines.is_empty():
		for side in [-1.0,1.0]:
			doubles_lines.append(_box(Vector3(side*4.8,0,0),Vector3(1.37,0.025,L*2),Color("#338d80")))
			doubles_lines.append(_box(Vector3(side*5.485,0.025,0),Vector3(0.065,0.02,L*2),ART.CREAM))
		for z in [-L,L]: doubles_lines.append(_box(Vector3(0,0.026,z),Vector3(10.97,0.02,0.065),ART.CREAM))
	for piece in doubles_lines: piece.visible = player_count == 4
	for piece in get_children():
		if piece is MeshInstance3D and piece.mesh is BoxMesh and absf(piece.position.z) < 0.01 and piece.position.y > 0.08 and piece.position.y < 1.21 and piece.mesh.size.z < 0.2:
			if not piece.has_meta("net_original_x"):
				piece.set_meta("net_original_x",piece.position.x)
				piece.set_meta("net_original_scale",piece.scale.x)
			var width_factor := 1.22 if player_count == 4 else 1.0
			piece.position.x = float(piece.get_meta("net_original_x"))*width_factor
			if piece.mesh.size.x > 5: piece.scale.x = float(piece.get_meta("net_original_scale"))*width_factor

const LAN_VISUAL_FIELDS := ["state","winner_team","finish_reason","time","pause","server","first_server","points","games","sets","tiebreak","faults","velocity","last_hit","incoming_kind","incoming_power","bounces","crossed","service_flight","energy","durability","spare","charging","held","charge_value","shot_kind","shown_charge","shown_shot","charge_display","motion","stroke_side","swing_time","serve_pose","trick_left","trick_dir","trick_duration","trick_origin","trick_target","trick_recovery","recoil","stun","special_slow_scale","zone_owner","zone_phase","zone_base","zone_time","break_slot","break_serial","aim","zone_target","power_target_visible","serve_speed","toss","serve_pending","serve_hit_at","chance_owner","chance_position"]

## Predict the entry into the existing return window for visual preparation.
## The actual return is still decided by _try_hit on the physics tick.
func _forehand_anticipation(actor: int) -> Dictionary:
	if state != "rally" or pause or zone_owner >= 0 or incoming_kind >= 5 or shot_kind[actor] >= 5:
		return {}
	if _team(actor) == last_hit or not crossed or (service_flight and bounces == 0):
		return {}
	if trick_pending[actor] or serve_pose[actor] > 0.0 or swing_time[actor] > 0.0:
		return {}
	if not charging[actor] and (time - pressed_at[actor] > 0.18 or time - buffer[actor] > 0.35):
		return {}
	var athlete := athletes[actor]
	var offset := ball.position - athlete.position
	var relative := Vector2(offset.x, offset.z)
	var travel: Vector2 = Vector2(velocity.x, velocity.z) - motion[actor]
	var speed_sq := travel.length_squared()
	var approach := relative.dot(travel)
	if speed_sq < 0.01 or approach >= 0.0:
		return {}
	var reach := 1.65 * _attr(actor, "alcance")
	var outside := relative.length_squared() - reach * reach
	var discriminant := approach * approach - speed_sq * outside
	if discriminant < 0.0:
		return {}
	var arrival := maxf(0.0, (-approach - sqrt(discriminant)) / speed_sq)
	if arrival > 0.18:
		return {}
	var point := ball.position + velocity * arrival + Vector3.DOWN * (0.5 * G * arrival * arrival)
	var world_point := to_global(point)
	# Keep the compact charge pose when the ball crowds the hitting elbow.
	if point.y < 0.23 or athlete.to_local(world_point).x < 0.46:
		return {}
	return {"point": world_point, "weight": 1.0 - smoothstep(0.0, 0.16, arrival)}

func _fit_forehand_contact(actor: int, repeat_smash := false) -> void:
	if forehand_contact_event.get("actor", -1) != actor or float(swing_time[actor]) <= 0.0:
		return
	var serial := int(forehand_contact_event.get("serial", -1))
	if serial <= _seen_forehand_serial and not (
		repeat_smash and serial == _seen_forehand_serial and bool(forehand_contact_event.get("overhead", false))
	):
		return
	var at: Vector3 = forehand_contact_event.get("at", Vector3.INF)
	if not at.is_finite():
		return
	_seen_forehand_serial = serial
	tennis_visuals[actor].forehand_impact(rigs[actor], rackets[actor], at, R,
		float(forehand_contact_event.get("side", 1.0)), bool(forehand_contact_event.get("overhead", false)))

func _lan_snapshot() -> Dictionary:
	var data := {}
	for key in LAN_VISUAL_FIELDS: data[key] = get(key)
	data["serve_toss_origin"] = serve_toss_origin
	data["serve_toss_valid"] = serve_toss_valid
	data["serve_toss_height"] = serve_toss_height
	data["positions"] = athletes.map(func(actor): return actor.position)
	data["ball"] = ball.position
	data["landing_position"] = landing.position
	data["landing_visible"] = landing.visible
	data["target_label"] = target_label.text
	data["message"] = notice.text
	data["menu_title"] = menu_title.text
	data["hit_serial"] = smoke_hits
	data["forehand_contact"] = forehand_contact_event.duplicate()
	data["point_serial"] = smoke_points
	return data

func _apply_lan_snapshot(data: Dictionary) -> void:
	var old_kind := incoming_kind
	var previous_break := break_serial
	for key in LAN_VISUAL_FIELDS:
		if data.has(key): set(key,data[key])
	var contact: Variant = data.get("forehand_contact", {})
	forehand_contact_event = contact if contact is Dictionary and contact.get("at") is Vector3 else {}
	serve_toss_origin = data.get("serve_toss_origin", Vector3.ZERO)
	serve_toss_valid = bool(data.get("serve_toss_valid", false))
	serve_toss_height = float(data.get("serve_toss_height", TOSS_HEIGHT))
	landing.position = data.landing_position
	landing.visible = data.landing_visible
	target_label.text = data.target_label
	notice.text = data.message
	menu_title.text = data.menu_title
	chance.position = chance_position
	chance.visible = chance_owner >= 0
	menu.visible = pause
	for i in range(player_count):
		rackets[i].visible = i != break_slot
	if break_serial > previous_break and break_slot >= 0:
		_show_racket_break(break_slot)
	if old_kind != incoming_kind:
		_set_tennis_ball_shot(incoming_kind, state == "rally")
		for part in trail: part.material_override = _material(COLORS[incoming_kind],0.25)

func _set_tennis_ball_shot(kind: int, active: bool) -> void:
	var mat := ball.material_override as ShaderMaterial
	if mat == null:
		return
	if not active:
		mat.set_shader_parameter("shot_tint_strength", 0.0)
		mat.set_shader_parameter("shot_glow", 0.0)
		return
	var color: Color = COLORS[clampi(kind, 0, COLORS.size() - 1)]
	mat.set_shader_parameter("shot_tint", color)
	mat.set_shader_parameter("shot_tint_strength", 0.26 if kind < 5 else 0.52)
	mat.set_shader_parameter("shot_glow", 0.30 if kind < 5 else 1.40)
