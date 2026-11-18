extends SceneTree
## Captures the volleyball adjustments of 2026-11-17 on the real match screen
## (3×3 with bots, HUD on):
##   camera-<modo>.png   the four camera modes (C) at normal zoom
##   zoom-perto.png      broadcast camera zoomed in (wheel / V)
##   barra-pulo.png      the jump meter while Space is held
##   rede.png            the player walking into the net (stops on own side)
##   replay.png          the instant replay of a spike point
## Prints the player's z at the net and when a replay started.
##
##   tools/rodar_oculto.sh tools/captura_volei_ajustes.gd <pasta-de-saida>

const SCENE := "res://game/volleyball/volleyball.tscn"
const MAX_WAIT_REPLAY := 7200

var _match: Node
var _out := ""
var _frame := 0
var _step := 0
var _mark := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_ajustes"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 2, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_volei_ajustes: ", name)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_frame += 1
	var view = _match.view
	var me = _match.seat_by_id(_match.local_id)
	match _step:
		0, 1, 2, 3:  # camera modes, 70 frames each
			if _frame == 1 + _step * 70:
				view.camera_mode = _step
				view.camera_zoom = 1.0
			if _frame == 1 + _step * 70 + 65:
				_shot("camera-" + ["transmissao", "dinamica", "lateral", "alta"][_step])
				_step += 1
		4:
			if _frame == 290:
				view.camera_mode = 0
				for i in 5:
					view.zoom(-1.0)
			if _frame == 350:
				_shot("zoom-perto")
				view.camera_zoom = 1.0
				_key(KEY_SPACE, true)
				_mark = _frame
				_step = 5
		5:  # half a second into the charge
			if _frame == _mark + 38:
				_shot("barra-pulo")
				_key(KEY_SPACE, false)
				_key(KEY_W, true)
				_mark = _frame
				_step = 6
		6:  # walk into the net for 3 s, with no replay running
			if _match.replay.playing:
				_match._end_replay()
			if _frame == _mark + 2:
				me.body.position = Vector3(0.5, 0.0, _match.side(me.team) * 3.0)
			if _frame == _mark + 180:
				_shot("rede")
				print("captura_volei_ajustes: z do jogador na rede = %.2f (lado %+.0f)" % [me.body.position.z, _match.side(me.team)])
				_key(KEY_W, false)
				_mark = _frame
				_step = 7
				Engine.time_scale = 3.0
		7:  # let the bots play until a spike point is replayed
			if _match.replay.playing:
				Engine.time_scale = 1.0
				if _match.replay.progress() >= 0.4:
					print("captura_volei_ajustes: replay depois de %d quadros" % (_frame - _mark))
					_shot("replay")
					quit(0)
					return true
			elif _frame - _mark > MAX_WAIT_REPLAY:
				print("captura_volei_ajustes: nenhum ponto de ataque no tempo")
				quit(1)
				return true
	return false
