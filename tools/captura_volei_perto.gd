extends SceneTree
## Close-ups of the opening's volleyball arms: the setter's sets (cast 6)
## before "start" and the hitter's spike (cast 8) around the second "dan".
##
##   tools/rodar_oculto.sh tools/captura_volei_perto.gd <pasta-de-saida>

const INTRO := "res://game/ui/recanto/sports_intro.tscn"
const SET_SHOTS := [1.62, 1.66, 1.7, 1.76, 1.84, 1.95]
const SPIKE_SHOTS := [4.0, 4.12, 4.2, 4.23, 4.27, 4.35]
var _intro: Node
var _cam: Node
var _out := ""
var _next := 0
var _next_spike := 0
var _pressed := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_perto"
	DirAccess.make_dir_recursive_absolute(_out)
	change_scene_to_file(INTRO)

func _process(_delta: float) -> bool:
	if _intro == null:
		_intro = current_scene
		if _intro != null:
			_cam = load("res://tools/_camera_perto.gd").new()
			_cam.intro = _intro
			_cam.index = 6
			_cam.offset = Vector3(0.9, 0.35, 1.6)
			_cam.process_priority = 1000
			_intro.add_child(_cam)
		return false
	var t: float = _intro._clock
	if not _intro.action:
		if _next < SET_SHOTS.size() and t >= SET_SHOTS[_next]:
			_save("levantador-t%.2f" % SET_SHOTS[_next])
			_next += 1
		if not _pressed and t >= 7.7:
			_pressed = true
			_cam.index = 8
			_cam.offset = Vector3(1.4, 0.3, 1.7)
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.physical_keycode = KEY_ENTER
			key.pressed = true
			Input.parse_input_event(key)
		return false
	var ct: float = _intro.cue_clock
	if _next_spike < SPIKE_SHOTS.size() and ct >= SPIKE_SHOTS[_next_spike]:
		_save("cortada-c%.2f" % SPIKE_SHOTS[_next_spike])
		_next_spike += 1
	if _next_spike >= SPIKE_SHOTS.size():
		quit(0)
		return true
	return false

func _save(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
