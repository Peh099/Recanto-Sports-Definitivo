extends SceneTree
## Captures the volleyball in the cutscenes and measures the contacts:
##   abertura  the opening (sports_intro.tscn): the setter's overhead sets in
##             the cold open and the trio shot, then "start" and the action's
##             set and spike on the second "dan";
##   carga     the volleyball loading screen (sports_showcase.gd) setting.
## For every frame where a hand should be on the ball it prints the largest
## gap between the ball's surface and each touching palm (m): contact means
## a gap near 0, never a hand passing beside the ball.
##
##   tools/rodar_oculto.sh tools/captura_volei_cenas.gd <pasta-de-saida>

const INTRO := "res://game/ui/recanto/sports_intro.tscn"
const SHOWCASE_PATH := "res://game/ui/recanto/sports_showcase.gd"
const SHOTS := [1.0, 1.12, 1.24, 1.36, 3.05, 3.2, 3.35]
const PRESS_AT := 7.7
const ACTION_SHOTS := [3.3, 3.42, 3.7, 4.05, 4.18, 4.23, 4.3, 4.4]
const RADIUS_INTRO := 0.2
const RADIUS_SHOWCASE := 0.23

var _intro: Node
var _out := ""
var _next := 0
var _next_action := 0
var _pressed := false
var _worst := {"levantamento": 0.0, "cortada": 0.0, "carga": 0.0}
var _spike_seen := false
var _showcase: CanvasLayer
var _show_frames := 0
var _held_saved := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_cenas"
	DirAccess.make_dir_recursive_absolute(_out)
	change_scene_to_file(INTRO)

func _gap(ball: Vector3, radius: float, motion, side: float) -> float:
	return absf(ball.distance_to(motion.palm_surface(side)[0]) - radius)

func _process(_delta: float) -> bool:
	if _showcase != null:
		return _run_showcase()
	if _intro == null:
		_intro = current_scene
		return false
	if not is_instance_valid(_intro):
		return true
	var t: float = _intro._clock
	var setter = _intro._motions[_intro.SETTER]
	var ball: Vector3 = _intro._volleyball.global_position
	if not _intro.action:
		var cycle: Dictionary = _intro.TOUCH.set_cycle(t / _intro.BEAT, 0, 0, 0)
		if cycle.held:
			for side in [-1.0, 1.0]:
				_worst.levantamento = maxf(_worst.levantamento, _gap(ball, RADIUS_INTRO, setter, side))
		if _next < SHOTS.size() and t >= SHOTS[_next]:
			_save("abertura-%02d-t%.2f" % [_next, SHOTS[_next]])
			_next += 1
		if not _pressed and t >= PRESS_AT:
			_pressed = true
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.physical_keycode = KEY_ENTER
			key.pressed = true
			Input.parse_input_event(key)
		return false
	var ct: float = _intro.cue_clock
	if not _spike_seen and _intro._spike_from != Vector3.INF:
		_spike_seen = true
		var hitter = _intro._motions[_intro.HITTER]
		_worst.cortada = _gap(_intro._spike_from, RADIUS_INTRO, hitter, 1.0)
		print("cortada em %.3f s da vinheta (segundo dan %.2f)" % [ct, _intro.DANS[1]])
	if _next_action < ACTION_SHOTS.size() and ct >= ACTION_SHOTS[_next_action]:
		_save("acao-%d-c%.2f" % [_next_action, ACTION_SHOTS[_next_action]])
		_next_action += 1
	if _next_action >= ACTION_SHOTS.size():
		_intro.queue_free()
		_intro = null
		_showcase = load(SHOWCASE_PATH).new()
		_showcase.volleyball = true
		root.add_child(_showcase)
	return false

func _run_showcase() -> bool:
	_show_frames += 1
	if _show_frames < 30:
		return false
	var motion = _showcase._motion
	var cycle: Dictionary = _showcase.TOUCH.set_cycle(_showcase._time / _showcase.SET_PERIOD, 0, 0, 0)
	if cycle.held and motion != null:
		for side in [-1.0, 1.0]:
			_worst.carga = maxf(_worst.carga, _gap(_showcase._basket.global_position, RADIUS_SHOWCASE, motion, side))
	if _show_frames in [40, 52, 64, 76]:
		_save("carga-%d" % _show_frames)
	if cycle.held and not _held_saved and _show_frames > 40:
		_held_saved = true
		_save("carga-bola-nas-maos")
	if _show_frames > 160:
		for key in _worst:
			print("maior folga bola-palma, %s: %.3f m" % [key, _worst[key]])
		quit(0)
		return true
	return false

func _save(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_volei_cenas: ", name)
