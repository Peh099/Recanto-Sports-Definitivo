extends SceneTree
## Pictures of the Basquete Caos (design/gdd/basquete-caos.md, fase 1,
## critério 10) on one court: the player's HUD with a full meter, each of the
## five cards from a broadcast camera, and the four specials played by bots
## (Meteoro, Teleguiado, Toco Ímã against a Meteoro, Roubo Relâmpago), a few
## frames each.
##
##   tools/rodar_oculto.sh tools/captura_basquete_caos.gd <pasta-de-saida> [basketball|jungle|space]
##
## It runs at a fixed 60 fps (Engine.time_scale-free: --fixed-fps 60 via
## xvfb-run directly), as xvfb renders slower than real time:
##
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot4 --path . --windowed --resolution 1280x720 --fixed-fps 60 -s res://tools/captura_basquete_caos.gd -- <pasta> [quadra]

const CHAOS := preload("res://game/basketball/caos_basquete.gd")

var _court: Node
var _out := ""
var _frame := 0
var _step := 0
var _mark := 0
var _camera: Camera3D
var _cards: Array = []

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_basquete_caos"
	var arena := String(args[1]) if args.size() > 1 else "basketball"
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("GameConfig").set_meta("basketball_settings", {"practice": false, "size": 2,
		"bots": ["Automático", "Automático", "Automático", "Automático"], "duration": 0, "network": "", "chaos": true})
	_court = load("res://game/basketball/%s.tscn" % arena).instantiate()
	root.add_child(_court)
	_cards = CHAOS.card_list().duplicate()

func _save(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_basquete_caos: ", name)

## A broadcast camera high on the side of the half of [param team]'s rim.
func _broadcast(team: int) -> void:
	if _camera == null:
		_camera = Camera3D.new()
		_camera.fov = 52.0
		root.add_child(_camera)
	var rim: Vector3 = _court._hoop(team)
	_camera.global_position = Vector3(13.0, 7.5, rim.z * 0.45)
	_camera.look_at(Vector3(0.0, 1.6, rim.z * 0.72))
	_camera.make_current()

## Bot [param index] holds the ball [param distance] m in front of its rim,
## with a full meter; everyone else stands back.
func _stage(index: int, distance: float) -> void:
	var team: int = _court._team(index)
	var rim: Vector3 = _court._hoop(team)
	_court.basket_display_left = 0.0
	_court.score = [0, 0]
	_court.chaos.active = {}
	_court._take(index, true)
	_court.possession_guard = 2.0
	for i in _court.roster.size():
		_court.roster[i].position = Vector3(5.5 if i != index else 0.6, 0.0, rim.z - signf(rim.z) * (distance + (2.5 if i != index else 0.0)))
	_court.chaos.energy.fill(0.0)
	_court.chaos.energy[index] = 1.0

func _process(_delta: float) -> bool:
	if _court == null or not _court.is_node_ready() or _court.chaos == null:
		return false
	if _court.presenting:
		return false
	_frame += 1
	if _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
	for i in _court.stamina.size():
		_court.stamina[i] = 1.0
	var since := _frame - _mark
	match _step:
		0:
			if since == 90:
				_court.chaos.energy[0] = 1.0
				_court.message = ""
			if since == 100:
				_save("hud-jogador")
				_next()
		1:
			# The five cards, from the broadcast camera.
			if since == 1:
				_court.chaos._set_card(String(_cards[0]), 1)
				_court.chaos._shout_left = 0.0
				_broadcast(1)
			if since == 40:
				_save("carta-%s" % _cards[0])
				_cards.pop_front()
				_mark = _frame
				if _cards.is_empty():
					_court.chaos._set_card("aro_gigante", 1)
					_next()
		2:
			_special(1, "meteoro", 2, 7.0, [6, 16, 30, 46, 62, 80])
		3:
			_special(2, "teleguiado", 2, 11.0, [4, 18, 34, 50, 66, 84])
		4:
			# Toco Ímã against a Meteoro: a defender waits under the rim.
			if since == 1:
				_stage(2, 7.0)
				var rim: Vector3 = _court._hoop(1)
				_court.roster[0].position = Vector3(1.0, 0.0, rim.z - signf(rim.z) * 2.5)
				_court.chaos.energy[1] = 1.0
				_court.roster[1].position = Vector3(-0.8, 0.0, rim.z - signf(rim.z) * 3.0)
				_broadcast(1)
			if since == 3:
				_court.chaos.request(2, 1)
			if since in [20, 30, 40, 52]:
				_save("toco-ima-%d" % since)
			if since == 70:
				_next()
		5:
			if since == 1:
				_stage(2, 8.0)
				var rim: Vector3 = _court._hoop(1)
				_court.chaos.energy[1] = 1.0
				_court.roster[1].position = Vector3(-4.0, 0.0, rim.z - signf(rim.z) * 3.5)
				_broadcast(1)
			if since == 3:
				_court.chaos.request(1, 2)
			if since in [6, 12, 18, 28]:
				_save("relampago-%d" % since)
			if since == 50:
				_next()
		6:
			print("captura_basquete_caos: pronto em %s" % _out)
			quit(0)
			return true
	return false

## Bot [param index] uses the special on [param key] [param distance] m from
## its rim; pictures at the frames in [param shots].
func _special(key: int, name: String, index: int, distance: float, shots: Array) -> void:
	var since := _frame - _mark
	if since == 1:
		_stage(index, distance)
		_broadcast(_court._team(index))
	if since == 3:
		_court.chaos.request(index, key)
	if since in shots:
		_save("%s-%02d" % [name, since])
	if since == int(shots[-1]) + 30:
		_next()

func _next() -> void:
	_step += 1
	_mark = _frame
