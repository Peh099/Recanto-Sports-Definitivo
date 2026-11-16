extends SceneTree
## Plays the opening (sports_intro.tscn) with its audio as the current scene,
## captures it at set music times, presses "start" once, captures the action
## around each "dan" of the voice cue, and logs when the logo and each "dan"
## happen against the audio, then waits for the menu.
##
##   godot --path . --windowed --resolution 1280x720 -s res://tools/captura_abertura.gd -- <pasta-de-saida>

const INTRO := "res://game/ui/recanto/sports_intro.tscn"
## Music times to capture (seconds) and when to press "start".
const SHOTS := [0.25, 0.75, 1.25, 1.75, 2.25, 2.75, 3.25, 4.4, 4.55, 4.8, 5.02, 5.15, 5.3, 6.12, 6.6, 6.75, 6.88, 7.0, 7.12, 7.3, 7.6]
const PRESS_AT := 7.7
## Presses before the prompt shows: they must be ignored.
const EARLY_PRESSES := [1.0, 4.0, 6.2]
## Cue times to capture during the action (seconds into recanto_logo_intro.ogg).
const ACTION_SHOTS := [3.40, 3.70, 3.95, 4.13, 4.25, 4.50, 4.70]

var _intro: Node
var _out := ""
var _next := 0
var _next_action := 0
var _pressed := false
var _early := 0
var _logo_logged := false
var _dans_logged := 0
## Racket clearance from the tennis players' own head and torso (meters; a
## negative value means the racket goes into the body).
const HEAD_RISE := 0.22
const HEAD_RADIUS := 0.25
const TORSO_RADIUS := 0.14
var _worst := {}
var _done_at := -1.0
var _waited := 0.0

func _initialize() -> void:
	# Render off screen, without taking the keyboard focus.
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_abertura"
	DirAccess.make_dir_recursive_absolute(_out)
	# Run it as the current scene, as the game does, so leaving reaches the menu.
	change_scene_to_file(INTRO)

func _process(delta: float) -> bool:
	if _done_at >= 0.0:
		_waited += delta
		var scene := current_scene
		if scene != null and scene.scene_file_path == "res://game/ui/menu.tscn":
			print("menu aberto %.2f s depois do último dan" % _waited)
			for phase in _worst:
				print("folga mínima raquete-corpo, %s: %.3f m (%s)" % [phase, _worst[phase][0], _worst[phase][1]])
			return true
		return _waited > 6.0
	if _intro == null:
		_intro = current_scene
		return false
	if not is_instance_valid(_intro):
		return true
	var t: float = _intro._clock
	_check_rackets(t)
	if not _logo_logged and _intro._logo_shown:
		_logo_logged = true
		print("logo em %.3f s da música (esperado %.3f)" % [t, _intro.LOGO_AT])
	if _next < SHOTS.size() and t >= SHOTS[_next] and not _intro.action:
		_save("%02d-t%.2f" % [_next, SHOTS[_next]])
		_next += 1
	if _early < EARLY_PRESSES.size() and t >= EARLY_PRESSES[_early]:
		_early += 1
		_press_key()
		print("aperto antecipado em %.2f s: %s" % [t, "IGNORADO" if not _intro.action else "PULOU A ABERTURA"])
	if not _pressed and t >= PRESS_AT:
		_pressed = true
		print("botão apertado em %.3f s da música" % t)
		_press_key()
		print("aperto depois do aviso: %s" % ("começou a jogada" if _intro.action else "NÃO RESPONDEU"))
	if _intro.action:
		var ct: float = _intro.cue_clock
		if _intro.dans_done > _dans_logged:
			_dans_logged = _intro.dans_done
			var expected: float = _intro.DANS[_dans_logged - 1]
			print("dan %d em %.3f s da vinheta (áudio %.3f, desvio %+.0f ms)" % [_dans_logged, ct, expected, (ct - expected) * 1000.0])
		if _next_action < ACTION_SHOTS.size() and ct >= ACTION_SHOTS[_next_action]:
			_save("acao-%d-c%.2f" % [_next_action, ACTION_SHOTS[_next_action]])
			_next_action += 1
		if _next_action >= ACTION_SHOTS.size() and _dans_logged >= _intro.DANS.size():
			print("captura_abertura: capturas em %s" % _out)
			_done_at = ct
	return false

## Smallest distance from any racket point (handle, head, rim) to its holder's
## head sphere or torso capsule, kept over the whole run.
func _check_rackets(t: float) -> void:
	for i in _intro._cast.size():
		var racket: Node3D = _intro._rackets[i]
		var motion = _intro._motions[i]
		if racket == null or motion == null:
			continue
		var skeleton: Skeleton3D = motion.experimental_skeleton
		var head_pose := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
		var neck := head_pose.origin
		var head := neck + head_pose.basis.y.normalized() * HEAD_RISE
		var hips := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin)
		var points: Array[Vector3] = []
		for y in [-0.1, 0.05, 0.2, 0.48]:
			points.append(racket.global_transform * Vector3(0, y, 0))
		for k in 12:
			var a := TAU * k / 12.0
			points.append(racket.global_transform * Vector3(cos(a) * 0.3, 0.48 + sin(a) * 0.3, 0))
		for point in points:
			var to_head := point.distance_to(head) - HEAD_RADIUS
			var to_torso := point.distance_to(Geometry3D.get_closest_point_to_segment(point, hips, neck)) - TORSO_RADIUS
			var gap := minf(to_head, to_torso)
			var phase := "jogada" if _intro.action else ("troca de bolas" if _intro._logo_shown else "saque")
			if gap < float(_worst.get(phase, [INF])[0]):
				_worst[phase] = [gap, "atleta %d, %s, t %.2f%s" % [i, "cabeça" if to_head < to_torso else "tronco", t,
					", vinheta %.2f" % _intro.cue_clock if _intro.action else ""]]


## A real key press through the input system, as a player would do it.
func _press_key() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.physical_keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)


func _save(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
