extends SceneTree
## Captures the third-person basketball jump shot, phase by phase, from fixed
## cameras around the athlete, so the pose can be compared with references.
##
##   godot --path . --windowed --resolution 960x720 -s res://tools/captura_arremesso.gd -- <pasta-de-saida>
##
## Add --fixed-fps 60 before -s and --sequencia after the output directory
## to capture consecutive frames, optionally with --primeira-pessoa.
## Add --passe to stage a chest pass, or --passe --recepcao for the receiver.
## By default, each phase is frozen (charge or release progress forced every frame), then
## one PNG per camera is written as <fase>-<camera>.png.

const COURT_SCENE := "res://game/basketball/basketball.tscn"
## Shot phases: name, charge (-1 = release) and release progress.
const PHASES := [
	["1-preparacao", 0.0, -1.0],
	["2-subida", 0.20, -1.0],
	["2b-subida", 0.30, -1.0],
	["2c-subida", 0.40, -1.0],
	["3-ponto-de-arremesso", 0.60, -1.0],
	["4-soltura", -1.0, 0.35],
	["5-acompanhamento", -1.0, 0.75],
]
## Head center above the Head bone (neck base), along the head's own up axis,
## and the head-with-hair radius used for the ball clearance report, both at
## HEAD_SIZES_AT head scale (scaled with the current one).
const HEAD_CENTER_RISE := 0.22
const HEAD_RADIUS := 0.25
const HEAD_SIZES_AT := 0.75
## Torso as a capsule from the hips to the neck base (athlete space).
const TORSO_RADIUS := 0.14
## Camera offsets in athlete space (x right, y up, -z forward) and look height.
const CAMERAS := {
	"lado": Vector3(2.4, 1.0, 0.0),
	"tras": Vector3(0.9, 1.3, 2.3),
	"frente": Vector3(-1.4, 1.0, -2.0),
	# Almost straight down: ball and head apart here means no overlap at all.
	"cima": Vector3(0.0, 2.6, 0.15),
	# Close-ups of each hand on the ball: offsets from the ball, aimed at the
	# shooting hand (under / behind the ball) and at the guide hand (inner side).
	"mao-arremesso": Vector3(0.55, -0.25, -0.55),
	"mao-apoio": Vector3(-0.55, 0.05, -0.45),
}
const SETTLE_FRAMES := 40

var _court: Node
var _camera: Camera3D
var _out := ""
var _phase := -1
var _frames := 0
var _released := false
var _view := -1
var _ticks := 0
var _continuous := false
var _pass := false
var _receiver := false
## Drawn frames per camera before its image is read.
const VIEW_TICKS := 4

func _initialize() -> void:
	# Render off screen, without taking the keyboard focus.
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_continuous = "--sequencia" in args
	_pass = _continuous and "--passe" in args
	_receiver = _pass and "--recepcao" in args
	_out = args[0] if args.size() > 0 else "user://captura_arremesso"
	# Optional head scale to render with (recanto/avatar/escala_cabeca).
	if args.size() > 1 and args[1].is_valid_float():
		ProjectSettings.set_setting("recanto/avatar/escala_cabeca", float(args[1]))
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("basketball_settings", {"practice": not _pass, "size": 2 if _pass else 1, "teams": [0, 0, 1, 1] if _pass else [0, 1], "bots": [], "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	root.add_child(_camera)
	if _continuous:
		_capture_release.call_deferred("--primeira-pessoa" in args)

func _physics_process(_dt: float) -> bool:
	if _continuous or _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _phase < 0:
		if _frames == 30:
			_court._set_developer_third_person(true)
			for layer in _court.find_children("*", "CanvasLayer", true, false):
				layer.visible = false
			# Name tags float over the head and hide the ball-hair contact from above.
			for tag in _court.find_children("*", "Label3D", true, false):
				tag.visible = false
		if _frames > 60:
			_next_phase()
		return false
	_hold_phase()
	return false

func _process(_dt: float) -> bool:
	if _continuous or _phase < 0 or _court == null:
		return false
	_ticks += 1
	if _view < 0 and _frames >= SETTLE_FRAMES:
		_measure()
		_view = 0
		_ticks = 0
	elif _view >= 0 and _ticks >= VIEW_TICKS:
		# Several drawn frames per camera, so the image read now was drawn with it.
		var image := root.get_texture().get_image()
		image.save_png(_out.path_join("%s-%s.png" % [PHASES[_phase][0], CAMERAS.keys()[_view]]))
		_view += 1
		_ticks = 0
		if _view >= CAMERAS.size():
			_view = -1
			_next_phase()
	_hold_phase()
	return _phase >= PHASES.size()

## Run with --fixed-fps 60 to render consecutive frames at the physics rate.
func _capture_release(first_person: bool) -> void:
	for frame in range(60):
		await physics_frame
	while _court.presenting:
		await physics_frame
	_court._set_developer_third_person(not first_person)
	for layer in _court.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	_court.roster[0].position = Vector3(0, 0, -4.8)
	_court.opening_tip = false
	_court.owner_index = 0
	_court.ball_gathered = true
	_court.stamina[0] = 1.0
	if _pass:
		_court.pass_charge = 0.35
	else:
		_court.shot_charge = 0.42
	if not first_person:
		_aim_camera("lado")
		_camera.current = true
	for frame in range(12):
		await physics_frame
	var previous_palm := Vector3.ZERO
	var max_step := 0.0
	var launch_frame := -1
	var catch_frame := -1
	var peak_reach := 0.0
	var previous_ball := Vector3.ZERO
	var previous_physics_ball := Vector3.ZERO
	var visual_catch_step := 0.0
	var physics_catch_step := 0.0
	for frame in range(48 if _receiver else 24):
		await physics_frame
		if frame == 4:
			if _pass:
				_court.roster[1].position = _court.roster[0].position + Vector3.FORWARD * 4.0
				if _receiver:
					for opponent in [2, 3]:
						_court.roster[opponent].position = _court.roster[0].position + Vector3.RIGHT * (opponent * 2.0)
					_aim_camera("lado", 1)
				_court._manual_pass(0, _court.pass_charge, Vector3.FORWARD)
			else:
				_court.shot_held = true
		await RenderingServer.frame_post_draw
		if _court.flight_kind == ("pass" if _pass else "shot") and launch_frame < 0:
			launch_frame = frame
		if _receiver:
			peak_reach = maxf(peak_reach, _court._receive_weight(1))
			if catch_frame < 0 and _court.owner_index == 1:
				catch_frame = frame
			if catch_frame >= 0 and frame <= catch_frame + 5:
				visual_catch_step = maxf(visual_catch_step, previous_ball.distance_to(_court.ball_visual.global_position))
				physics_catch_step = maxf(physics_catch_step, previous_physics_ball.distance_to(_court.ball.global_position))
			previous_ball = _court.ball_visual.global_position
			previous_physics_ball = _court.ball.global_position
		var palm: Vector3
		if first_person:
			palm = _court.view_hands[1].position
		else:
			var index := 1 if _receiver else 0
			var motion = _court.MOTION.from_rig(_court.rigs[index])
			palm = _court.roster[index].to_local(motion.palm_surface(-1.0)[0])
		if frame > 0:
			max_step = maxf(max_step, palm.distance_to(previous_palm))
		previous_palm = palm
		var error := root.get_texture().get_image().save_png(_out.path_join("%02d.png" % frame))
		if error != OK:
			push_error("Falha ao salvar quadro %d: %s" % [frame, error_string(error)])
			quit(1)
			return
	print("Soltura no quadro %d; maior deslocamento por quadro da palma: %.3f m" % [launch_frame, max_step])
	if _receiver:
		print("Recepção no quadro %d; alcance %.3f; deslocamento da bola visual %.3f m / físico %.3f m" %
			[catch_frame, peak_reach, visual_catch_step, physics_catch_step])
	quit(0 if launch_frame == 4 and (not _receiver or (catch_frame > launch_frame and peak_reach > 0.0)) else 1)

func _next_phase() -> void:
	_phase += 1
	_frames = 0
	if _phase >= PHASES.size():
		print("captura_arremesso: %d fases em %s" % [PHASES.size(), _out])
		quit(0)

func _hold_phase() -> void:
	if _phase >= PHASES.size():
		return
	var phase: Array = PHASES[_phase]
	_court.stamina[0] = 1.0
	_court.roster[0].position = Vector3(0, 0, -4.8)
	if float(phase[1]) >= 0.0:
		_court.owner_index = 0
		_court.ball_gathered = true
		_court.shot_held = false
		_court.shot_charge = float(phase[1])
	else:
		if not _released:
			_released = true
			_court._shoot(0, 0.52, -_court.camera.basis.z)
		_court.release_actor = 0
		_court.court_release_kind = "shot"
		_court.court_release_left = _court.SHOT_RELEASE_TIME * (1.0 - float(phase[2]))
	_camera.current = true
	_aim_camera(CAMERAS.keys()[maxi(_view, 0)])

func _aim_camera(view: String, index := 0) -> void:
	var basis: Basis = _court.roster[index].global_basis.orthonormalized()
	var base: Vector3 = _court.roster[index].global_position
	_camera.global_position = base + basis * CAMERAS[view]
	var focus := base + Vector3.UP * (1.2 if view == "cima" else 0.95)
	if view.begins_with("mao-"):
		var ball: Vector3 = _court.ball.global_position
		var held := _phase < PHASES.size() and float(PHASES[_phase][1]) >= 0.0
		if not held:
			ball = base + basis * Vector3(0.12, 1.30, -0.38)
		_camera.global_position = ball + basis * CAMERAS[view]
		var hand_side := -0.12 if view == "mao-apoio" else 0.0
		focus = ball + basis * Vector3(hand_side, -0.16 if view == "mao-arremesso" else -0.08, 0.0)
	_camera.look_at(focus, Vector3.UP)

## Prints the hands, the ball, and the ball's clearance from the head (with
## hair) and the torso, in athlete space (x right, y up, -z forward). A
## negative clearance means the ball goes through the body.
func _measure() -> void:
	var actor: Node3D = _court.roster[0]
	var motion = _court.MOTION.from_rig(_court.rigs[0])
	if motion == null or motion.experimental_skeleton == null:
		return
	var skeleton: Skeleton3D = motion.experimental_skeleton
	var ball: Vector3 = actor.to_local(_court.ball.global_position)
	var radius: float = _court.BALL_RADIUS
	var head_pose := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var neck: Vector3 = actor.to_local(head_pose.origin)
	var head_up: Vector3 = (actor.global_basis.inverse() * head_pose.basis.y).normalized()
	var size: float = motion.head_scale() / HEAD_SIZES_AT
	var head := neck + head_up * HEAD_CENTER_RISE * size
	var hips: Vector3 = actor.to_local(skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin))
	var on_spine := Geometry3D.get_closest_point_to_segment(ball, hips, neck)
	# Positive = the top of the head leans back (+z), negative = forward.
	var lean := rad_to_deg(atan2(head_up.z, head_up.y))
	print("[%s] cabeça %+.0f° (+ = para trás)" % [PHASES[_phase][0], lean])
	var palms := ""
	for side in [1.0, -1.0]:
		var surface: Array = motion.palm_surface(side)
		var at: Vector3 = actor.to_local(surface[0])
		var facing: Vector3 = actor.global_basis.inverse() * surface[1]
		# Gap from the palm's middle to the ball's surface, and how squarely the palm faces the ball's center.
		var fingers: Vector3 = (actor.global_basis.inverse() * surface[2]).normalized()
		palms += "\n  palma %s %s: folga %.3f m, voltada para a bola %.0f°, dedos %s" % [
			"D" if side > 0.0 else "E", at, at.distance_to(ball) - radius, rad_to_deg(facing.angle_to(ball - at)), fingers.snapped(Vector3.ONE * 0.01)]
	print(palms + "  giro antebraço %s" % [motion.last_roll.values().map(func(v): return snappedf(v, 1.0))])
	print("  folga bola-cabeça %.3f m  bola-tronco %.3f m" % [
		ball.distance_to(head) - radius - HEAD_RADIUS * size, ball.distance_to(on_spine) - radius - TORSO_RADIUS])
