extends SceneTree
## Captures the standing poses of a 1-on-1 basketball match, over a few
## seconds each (to see the weight shifts and breathing, not one frozen pose):
##   com-bola   athlete 0 dribbling in place, the bot guarding him
##   sem-bola   the ball loose far away: both athletes waiting
## For each: athlete 0 from the side and the front, the bot from the front,
## at FRAMES moments. Run it through tools/rodar_oculto.sh:
##
##   tools/rodar_oculto.sh tools/captura_postura.gd <pasta-de-saida>

const COURT_SCENE := "res://game/basketball/basketball.tscn"
const BOT := preload("res://tools/bot_parado.gd")
const SCENES := ["com-bola", "sem-bola"]
## Frames per scene, and the frames at which images are saved.
const SCENE_FRAMES := 300
const SHOTS := [90, 150, 210, 270]
## Where the athletes stand (court space).
const PLAYER_AT := Vector3(0, 0, -2.0)

var _court: Node
var _camera: Camera3D
var _out := ""
var _frames := 0
var _scene := -1
var _in_scene := 0
var _bot: Node

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_postura"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("basketball_settings", {"practice": false, "size": 1, "teams": [0, 1], "bots": ["Automático", "Luis"], "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)
	_camera = Camera3D.new()
	_camera.fov = 34.0
	root.add_child(_camera)

func _process(_delta: float) -> bool:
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
	# The guard stands in front of the athlete (where he faces), 1.7 m away.
	var facing: Vector3 = -(_court.roster[0] as Node3D).global_basis.z
	facing.y = 0.0
	_bot.hold = PLAYER_AT + facing.normalized() * 1.7
	_bot.look_at = PLAYER_AT
	# Put him there (he cannot walk around the athlete through the collision).
	var guard: Node3D = _court.roster[1]
	guard.position = Vector3(_bot.hold.x, guard.position.y, _bot.hold.z)
	if _scene < 0 or _in_scene >= SCENE_FRAMES:
		_scene += 1
		_in_scene = 0
		if _scene >= SCENES.size():
			print("captura_postura: pronto em %s" % _out)
			return true
	_in_scene += 1
	var player: Node3D = _court.roster[0]
	player.position = Vector3(PLAYER_AT.x, player.position.y, PLAYER_AT.z)
	_court.stamina[0] = 1.0
	if SCENES[_scene] == "com-bola":
		_court.owner_index = 0
		_court.ball_gathered = false
		_court.shot_charge = -1.0
		_court.pass_charge = -1.0
	else:
		_court.owner_index = -1
		_court.ball.position = Vector3(5.5, 0.23, 8.0)
		_court.ball_velocity = Vector3.ZERO
	# The image read now was drawn with the camera set on the previous frame.
	for shot in SHOTS:
		var d: int = _in_scene - shot
		if d == 1 or d == 3 or d == 5:
			var shown: String = ["lado", "frente", "bot"][(d - 1) / 2]
			root.get_texture().get_image().save_png(_out.path_join("%s-%s-%d.png" % [SCENES[_scene], shown, shot]))
	# Three views, one per frame around each shot, so each image is drawn with its camera.
	var bot: Node3D = _court.roster[1]
	var view := _view_name()
	if view == "bot":
		# From the side of the pair, a little toward the dribbler: both in view.
		var toward := (player.global_position - bot.global_position)
		toward.y = 0.0
		toward = toward.normalized()
		var eye := bot.global_position + toward.cross(Vector3.UP) * 3.2 + toward * 0.85 + Vector3.UP * 1.0
		_camera.look_at_from_position(eye, bot.global_position.lerp(player.global_position, 0.5) + Vector3.UP * 0.6)
	else:
		var basis := player.global_basis.orthonormalized()
		var offset := Vector3(2.3, 0.9, -0.4) if view == "lado" else Vector3(0.6, 1.0, -3.0)
		_camera.look_at_from_position(player.global_position + basis * offset, player.global_position + Vector3.UP * 0.6)
	_camera.current = true
	return false

## Which view the frames around each shot use: two frames before a shot the
## side view, then the front, then the bot.
func _view_name() -> String:
	for shot in SHOTS:
		var d: int = _in_scene - shot
		if d >= 0 and d < 2:
			return "lado"
		if d >= 2 and d < 4:
			return "frente"
		if d >= 4 and d < 6:
			return "bot"
	return "lado"
