extends SceneTree
## Captures the volleyball animations on the new avatar and the base-game
## block (3×3 with bots, Jardim Murado, dynamic camera zoomed in):
##   carga-pulo.png      crouch while Space is held
##   corrida.png         running with the stride (W held)
##   bloqueio.png        the player blocking at the net, lane to the right (D)
##   jogo-NN.png         the bots playing, every 0.75 s (receives, sets,
##                       spikes, dives, blocks)
##   bola-apos-ponto.png the ball still rolling after a point
##
##   tools/rodar_oculto.sh tools/captura_volei_animacoes.gd <pasta-de-saida>

const SCENE := "res://game/volleyball/volleyball.tscn"
const PLAY_SHOTS := 16

var _match: Node
var _out := ""
var _frame := 0
var _step := 0
var _mark := 0
var _shots := 0
var _point_seen := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_animacoes"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 1, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_volei_animacoes: ", name)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func _right_click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	Input.parse_input_event(event)

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_frame += 1
	var view = _match.view
	var me = _match.seat_by_id(_match.local_id)
	if _match.replay.playing:
		_match._end_replay()
	match _step:
		0:
			if _frame == 2:
				view.camera_mode = 1
				view.camera_zoom = 0.75
			if _frame == 60:
				_key(KEY_SPACE, true)
			if _frame == 90:
				_shot("carga-pulo")
				_key(KEY_SPACE, false)
				_mark = _frame
				_step = 1
		1:
			if _frame == _mark + 40:
				me.body.position = Vector3(-2.0, 0.0, _match.side(me.team) * 7.0)
				_key(KEY_W, true)
			if _frame == _mark + 75:
				_shot("corrida")
				_key(KEY_W, false)
				_mark = _frame
				_step = 2
		2:
			if _frame == _mark + 30:
				me.body.position = Vector3(0.0, 0.0, _match.side(me.team) * 0.6)
				me.body.velocity = Vector3(0, 9.5, 0)
				me.body.airborne = true
				_key(KEY_D, true)
			if _frame == _mark + 33:
				_right_click()
			if _frame == _mark + 50:
				_shot("bloqueio")
				print("captura_volei_animacoes: bloqueando=%s faixa=%d" % [me.body.blocking, me.body.block_lane])
				_key(KEY_D, false)
				_mark = _frame
				_step = 3
				view.camera_mode = 0
				view.camera_zoom = 0.8
		3:  # bots playing (the human idles)
			if (_frame - _mark) % 45 == 0:
				_shots += 1
				_shot("jogo-%02d" % _shots)
			if _match.phase == _match.Phase.DEAD and not _point_seen and _match.phase_time > 0.6:
				_point_seen = true
				_shot("bola-apos-ponto")
				print("captura_volei_animacoes: bola após o ponto em %s, velocidade %.2f" % [_match.ball.position, _match.ball.velocity.length()])
			if _shots >= PLAY_SHOTS and _point_seen:
				quit(0)
				return true
			if _frame - _mark > 4000:
				quit(1)
				return true
	return false
