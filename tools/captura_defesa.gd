extends SceneTree
## Captures athlete 0 marking a bot that holds the ball (1-on-1), with Q held
## (the defensive stance at the guard's speed) and the real movement keys:
##   parado        Q only: the stance in place
##   deslize-dir   Q + D: the defensive slide to the right
##   deslize-esq   Q + A: and to the left
##   recuo         Q + S: the backpedal
##   correr-tras   S without Q: turn and run back
## Each way is seen from in front of athlete 0 (between him and the bot) and
## saved at a few moments. Run it through tools/rodar_oculto.sh:
##
##   tools/rodar_oculto.sh tools/captura_defesa.gd <pasta-de-saida>

const COURT_SCENE := "res://game/basketball/basketball.tscn"
const BOT := preload("res://tools/bot_parado.gd")
## Ways: name, held keys, physics frames.
const WAYS := [
	["parado", [KEY_Q], 90],
	["deslize-dir", [KEY_Q, KEY_D], 90],
	["deslize-esq", [KEY_Q, KEY_A], 90],
	["recuo", [KEY_Q, KEY_S], 90],
	["correr-tras", [KEY_S], 90],
]
## Frames of each way at which images are saved.
const SHOTS := [50, 60, 70, 80]
const PLAYER_AT := Vector3(0, 0, -3.0)
const BOT_AT := Vector3(0, 0, -6.0)

var _court: Node
var _camera: Camera3D
var _out := ""
var _frames := 0
var _way := -1
var _in_way := 0
var _held: Array = []
var _bot: Node

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_defesa"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("basketball_settings", {"practice": false, "size": 1, "teams": [0, 1], "bots": ["Automático", "Luis"], "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)
	_camera = Camera3D.new()
	_camera.fov = 34.0
	root.add_child(_camera)

func _physics_process(_delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _frames < 20:
		return false
	if not _court.developer_third_person:
		_court._set_developer_third_person(true)
		for layer in _court.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		for tag in _court.find_children("*", "Label3D", true, false):
			tag.visible = false
	if _court.pause_menu != null and _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
	if _bot == null:
		_bot = BOT.new()
		_bot.configure(_court, 1)
		_court.add_child(_bot)
		_court.bot_tactics[1] = _bot
		_court.opening_tip = false
	_bot.hold = BOT_AT
	_bot.look_at = PLAYER_AT
	var bot: Node3D = _court.roster[1]
	bot.position = Vector3(BOT_AT.x, bot.position.y, BOT_AT.z)
	_court.owner_index = 1
	_court.ball_gathered = false
	if _way < 0 or _in_way >= int(WAYS[_way][2]):
		_way += 1
		_in_way = 0
		if _way >= WAYS.size():
			_hold([])
			print("captura_defesa: pronto em %s" % _out)
			quit(0)
			return true
		_court.roster[0].position = PLAYER_AT
		_court.view_yaw = 0.0
		_hold(WAYS[_way][1])
	_in_way += 1
	var player: Node3D = _court.roster[0]
	if _in_way > 1 and SHOTS.has(_in_way - 1):
		root.get_texture().get_image().save_png(_out.path_join("%s-%d.png" % [WAYS[_way][0], _in_way - 1]))
	# From in front of the athlete, a little to the side and above.
	_camera.look_at_from_position(player.global_position + Vector3(0.9, 1.1, -2.6), player.global_position + Vector3.UP * 0.5)
	_camera.current = true
	return false

func _hold(keys: Array) -> void:
	for key in _held:
		if not keys.has(key):
			_key(key, false)
	for key in keys:
		_key(key, true)
	_held = keys.duplicate()

func _key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
