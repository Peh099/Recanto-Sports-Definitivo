extends SceneTree
## Close-ups of the opening's racket grip (abertura.gd grip()) on a lone
## tennis player, from four sides of the hand: standing (racket hanging) and
## at a groundstroke's contact (arm out in front).
##
##   godot --path . --windowed --resolution 640x480 -s res://tools/captura_pegada.gd -- <pasta-de-saida>
##
## Writes parada-<n>.png and golpe-<n>.png. abertura.gd is loaded at run time
## (it uses autoloads, which a preload here would compile before they exist).

const VIEWS := 4
const FRAMES_PER_VIEW := 8

var _opening: GDScript
var _athlete: Node3D
var _motion
var _racket: Node3D
var _camera: Camera3D
var _out := ""
var _pose := 0
var _view := -1
var _ticks := 0

func _initialize() -> void:
	# Render off screen, without taking the keyboard focus.
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_pegada"
	DirAccess.make_dir_recursive_absolute(_out)
	_opening = load("res://game/ui/recanto/abertura.gd")
	var look_script: GDScript = load("res://game/avatar/avatar_look.gd")
	_athlete = Node3D.new()
	root.add_child(_athlete)
	var avatar: Node3D = look_script.attach(_athlete, look_script.clean(_opening.CAST[_opening.SMASHER].look))
	_motion = avatar.get_meta("motion")
	_racket = load("res://game/ui/recanto/sports_props.gd").tennis_racket(_opening.GRIP_HANDLE)
	root.add_child(_racket)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.82, 0.88, 0.95)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.7
	root.add_child(world)
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.look_at_from_position(Vector3(1, 2, 2), Vector3.ZERO)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	root.add_child(_camera)
	_camera.current = true

func _process(delta: float) -> bool:
	_motion.animate("idle", delta, 0.9, true, -1.0, true)
	_motion.set_hand_wrap(1.0, _opening.GRIP_WRAP)
	_motion.measured_palm = true
	_motion.wrist_limit = 90.0
	if _pose == 1:
		# The groundstroke contact of the opening's rally (STROKE at the hit), posed
		# as the opening does it; the hit time is "now".
		_opening._swing(_athlete, _motion, 0.0, 0.0, _opening.STROKE)
	_opening.grip(_racket, _motion)
	_ticks += 1
	if _ticks % FRAMES_PER_VIEW != 0:
		return false
	if _view >= 0:
		root.get_texture().get_image().save_png(_out.path_join("%s-%d.png" % ["parada" if _pose == 0 else "golpe", _view]))
	_view += 1
	if _view >= VIEWS:
		_view = 0
		_pose += 1
		if _pose > 1:
			return true
	var hand: Vector3 = _motion.palm_surface(1.0)[0]
	var angle := TAU * _view / VIEWS + 0.4
	_camera.look_at_from_position(hand + Vector3(sin(angle) * 0.55, 0.15, cos(angle) * 0.55), hand)
	return false
