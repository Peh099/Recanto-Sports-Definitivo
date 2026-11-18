extends SceneTree
## Measures, over the whole opening (sports_intro.tscn, with "start" pressed)
## and the volleyball loading screen, how close every athlete's arms come to
## their own head and trunk (volley_touch.arm_clearance): below 0 an arm
## goes through the body. Prints the worst per athlete and when.
##
##   tools/rodar_oculto.sh tools/medir_bracos_cenas.gd

const INTRO := "res://game/ui/recanto/sports_intro.tscn"
const TOUCH := preload("res://game/avatar/volley_touch.gd")
const PRESS_AT := 7.7

var _intro: Node
var _pressed := false
var _worst := {}
var _showcase: Node
var _frames := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	change_scene_to_file(INTRO)

func _note(key: String, motion, when: String) -> void:
	if motion == null or motion.experimental_skeleton == null:
		return
	var detail := TOUCH.arm_clearance_detail(motion)
	var gap := float(detail[0])
	if gap < float(_worst.get(key, [INF])[0]):
		_worst[key] = [gap, "%s, %s" % [when, detail[1]]]

func _process(_delta: float) -> bool:
	if _showcase != null:
		_frames += 1
		if _frames > 20:
			_note("carregamento vôlei", _showcase._motion, "quadro %d" % _frames)
		if _frames > 200:
			var keys := _worst.keys()
			keys.sort()
			for key in keys:
				print("%-26s folga mínima %+.3f m (%s)" % [key, _worst[key][0], _worst[key][1]])
			quit(0)
			return true
		return false
	if _intro == null:
		_intro = current_scene
		return false
	if not is_instance_valid(_intro):
		return true
	var t: float = _intro._clock
	var when := ("vinheta %.2f" % _intro.cue_clock) if _intro.action else ("t %.2f" % t)
	for i in _intro._cast.size():
		var sport: String = _intro.CAST[i].sport
		_note("%d %s" % [i, sport], _intro._motions[i], when)
	if not _pressed and t >= PRESS_AT:
		_pressed = true
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.physical_keycode = KEY_ENTER
		key.pressed = true
		Input.parse_input_event(key)
	if _intro.action and _intro.cue_clock > 4.7:
		_intro.queue_free()
		_intro = null
		_showcase = load("res://game/ui/recanto/sports_showcase.gd").new()
		_showcase.volleyball = true
		root.add_child(_showcase)
	return false
