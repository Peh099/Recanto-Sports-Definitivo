extends SceneTree
## Captures the third-person basketball dribble over one bounce: side view
## and a close-up of the dribbling hand, and logs, per frame, the ball height,
## the gap between the middle of the palm and the ball, and how squarely the
## palm faces the ball's center.
##
##   godot --path . --windowed --resolution 960x720 -s res://tools/captura_drible.gd -- <pasta-de-saida>

const COURT_SCENE := "res://game/basketball/basketball.tscn"
const SETTLE_FRAMES := 90
## Frames captured (one bounce is about 28 frames at 60 fps).
const FRAMES := 30

var _court: Node
var _camera: Camera3D
var _out := ""
var _frames := 0
var _shot := 0
var _view := "lado"

func _initialize() -> void:
	# Render off screen, without taking the keyboard focus.
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_drible"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("basketball_settings", {"practice": true, "size": 1, "teams": [0, 1], "bots": [], "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)
	_camera = Camera3D.new()
	_camera.fov = 34.0
	root.add_child(_camera)

func _process(_delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _frames == 20:
		_court._set_developer_third_person(true)
		for layer in _court.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		for tag in _court.find_children("*", "Label3D", true, false):
			tag.visible = false
	# Dribbling in place, ball in hand, nothing charging.
	_court.owner_index = 0
	_court.ball_gathered = false
	_court.shot_charge = -1.0
	_court.pass_charge = -1.0
	_court.roster[0].position = Vector3(0, 0, -4.8)
	var actor: Node3D = _court.roster[0]
	var basis: Basis = actor.global_basis.orthonormalized()
	var ball: Vector3 = _court.ball.global_position
	if _frames < SETTLE_FRAMES:
		return false
	var index := _frames - SETTLE_FRAMES
	if index >= FRAMES * 2:
		print("captura_drible: pronto em %s" % _out)
		return true
	# First the side view, then the close-up, one bounce each.
	_view = "lado" if index < FRAMES else "mao"
	if _view == "lado":
		_camera.look_at_from_position(actor.global_position + basis * Vector3(2.2, 0.9, -0.3), actor.global_position + Vector3.UP * 0.6 + basis * Vector3(0, 0, -0.3))
	else:
		_camera.look_at_from_position(actor.global_position + basis * Vector3(0.95, 1.0, -1.1), actor.global_position + basis * Vector3(0.25, 0.62, -0.35))
	_camera.current = true
	var motion = _court.MOTION.from_rig(_court.rigs[0])
	var line := "quadro %02d bola y %.2f" % [index % FRAMES, actor.to_local(ball).y]
	for side in [1.0, -1.0]:
		var surface: Array = motion.palm_surface(side)
		var at: Vector3 = surface[0]
		var gap: float = at.distance_to(ball) - _court.BALL_RADIUS
		if gap < 0.25:
			line += "  palma %s: folga %+.3f m, voltada para a bola %.0f°" % [
				"D" if side > 0.0 else "E", gap, rad_to_deg((surface[1] as Vector3).angle_to(ball - at))]
	if _view == "lado":
		print(line)
	if index % 3 == 2:
		root.get_texture().get_image().save_png(_out.path_join("%s-%02d.png" % [_view, index % FRAMES]))
	return false
