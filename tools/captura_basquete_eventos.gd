extends SceneTree
## Pictures of the Basquete Caos court events (design/gdd/basquete-caos.md,
## fase 2, critério 4): each of the court's four events is started by hand
## and pictured during its warning and while it acts, from a broadcast
## camera (the Apagão also from the player's eyes).
##
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot4 --path . --windowed --resolution 1280x720 --fixed-fps 60 -s res://tools/captura_basquete_eventos.gd -- <pasta> [basketball|jungle|space]

const EVENTS := preload("res://game/basketball/eventos_basquete.gd")
## Frames (after the event starts) to picture, by event. The warning lasts
## 60 frames.
const SHOTS := {
	"apagao": [20, 150], "vira_lata": [30, 110, 170], "pipa": [30, 100], "moto": [40, 90, 110],
	"cipo": [30, 100], "macaco": [30, 100, 150], "chuva": [40, 150], "raiz": [40, 100],
	"gravidade_zero": [40, 150], "portais": [40, 79, 84], "meteoros": [30, 55, 90], "aro_orbita": [40, 120, 165]}

var _court: Node
var _out := ""
var _frame := 0
var _mark := 0
var _step := -1
var _deck: Array = []
var _camera: Camera3D

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_basquete_eventos"
	var arena := String(args[1]) if args.size() > 1 else "basketball"
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("GameConfig").set_meta("basketball_settings", {"practice": false, "size": 2,
		"bots": ["Automático", "Automático", "Automático", "Automático"], "duration": 0, "network": "", "chaos": true})
	_court = load("res://game/basketball/%s.tscn" % arena).instantiate()
	root.add_child(_court)

func _save(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_basquete_eventos: ", name)

func _look(from: Vector3, at: Vector3, fov := 58.0) -> void:
	if _camera == null:
		_camera = Camera3D.new()
		root.add_child(_camera)
	_camera.fov = fov
	_camera.global_position = from
	_camera.look_at(at)
	_camera.make_current()

func _process(_delta: float) -> bool:
	if _court == null or not _court.is_node_ready() or _court.chaos == null or _court.presenting:
		return false
	var events = _court.chaos.events
	if events == null:
		print("captura_basquete_eventos: esta quadra não tem eventos")
		quit(1)
		return true
	_frame += 1
	if _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
	_court.chaos.energy.fill(0.0)
	events._wait = 999.0
	for i in _court.stamina.size():
		_court.stamina[i] = 1.0
	if _step < 0:
		if _frame < 90:
			return false
		_deck = EVENTS.deck(String(_court.arena_kind))
		_next(events)
		return false
	var kind := String(_deck[_step])
	var since := _frame - _mark
	_stage(events, kind, since)
	if since in SHOTS[kind]:
		_save("%s-%03d" % [kind, since])
	if since == int(SHOTS[kind][-1]) + 5:
		events.force("")
		if _step + 1 >= _deck.size():
			print("captura_basquete_eventos: eventos %s · fora de jogo no máximo %.2f s" % [events.stats.eventos, events.stats.volta_max])
			print("captura_basquete_eventos: pronto em %s" % _out)
			quit(0)
			return true
		_next(events)
	return false

func _next(events) -> void:
	_step += 1
	_mark = _frame
	_court.score = [0, 0]
	_court.basket_display_left = 0.0
	_court._reset_play(0)
	events.force(String(_deck[_step]))
	# Under the Selva's canopy (8,4 m up).
	_look(Vector3(15.5, 6.2 if String(_court.arena_kind) == "jungle" else 10.5, 0.0), Vector3(0.0, 0.6, 0.0), 64.0)

## Sets up what each event needs to show: a loose ball for the dog and the
## monkey, a ball through the portals, a ball floating in zero gravity.
func _stage(events, kind: String, since: int) -> void:
	if kind in ["vira_lata", "macaco"] and since < 120:
		# The bots wait in a corner so the animal reaches the ball first.
		for i in range(1, _court.roster.size()):
			_court.roster[i].position = Vector3(-6.0, 0.0, 9.0 + i * 0.8)
	if kind == "meteoros" and since == 2 and not events._craters.is_empty():
		_court.roster[0].position = events._craters[0] + Vector3(0.3, 0.0, 0.0)
	match kind:
		"apagao":
			if since == 100:
				_court.camera.make_current()
		"vira_lata":
			if since == 2:
				_drop_ball(Vector3(events._dog.position.x * 0.45, 0.3, events._dog.position.z))
			_look(events._dog.global_position + Vector3(4.5, 3.2, 4.5), events._dog.global_position + Vector3.UP * 0.4, 50.0)
		"pipa":
			_look(Vector3(5.0, 3.2, events._line_z + 5.0), Vector3(0.0, 1.3, events._line_z), 66.0)
		"moto":
			_look(Vector3(0.0, 5.0, events._lane * 0.35), Vector3(0.0, 0.6, events._lane), 70.0)
			if since == 2:
				# The player (who stands still in this tool) and a bot wait in the lane.
				_court.roster[0].position = Vector3(-1.0, 0.0, events._lane)
				_court.roster[3].position = Vector3(2.0, 0.0, events._lane)
		"cipo":
			var anchor: Vector3 = _court.vine_anchors[events._lucky_vine]
			_look(Vector3(9.0, 5.5, anchor.z), Vector3(0.0, 4.0, anchor.z), 60.0)
		"macaco":
			if since == 70:
				_drop_ball(events._monkey_home * Vector3(0.85, 0.0, 1.0) + Vector3.UP * 0.3)
			_look(events._monkey_home + Vector3(-signf(events._monkey_home.x) * 7.0, 1.5, 5.0), events._monkey_home + Vector3.UP * 0.5, 58.0)
		"raiz":
			if not events._root_spots.is_empty():
				var spot: Vector3 = events._root_spots[0]
				_look(spot + Vector3(4.5, 3.0, 4.5), spot + Vector3.UP * 0.4, 58.0)
			if since == 2 and not events._root_spots.is_empty():
				_court.roster[0].position = events._root_spots[0] + Vector3(0.2, 0.0, 0.1)
		"gravidade_zero":
			if since == 70:
				_court.owner_index = -1
				_court._launch_ball(Vector3(0.0, 1.5, 0.0), Vector3(0.6, 4.0, 0.0), "loose")
		"portais":
			var a: Vector3 = events._portal_at[0]
			var b: Vector3 = events._portal_at[1]
			_look(Vector3(14.0, 6.0, 0.0), Vector3(0.0, 1.8, 0.0), 75.0)
			if since == 75:
				_court.owner_index = -1
				_court._launch_ball(a + Vector3(0.2, 0.25, -1.0), Vector3(0.0, 1.0, 6.0), "loose")
		"aro_orbita":
			var rim: Vector3 = _court._hoop(events._orbit_team)
			_look(Vector3(5.5, 5.0, rim.z * 0.62), Vector3(0.0, 3.0, signf(rim.z) * 10.6), 50.0)

func _drop_ball(at: Vector3) -> void:
	_court.owner_index = -1
	_court._launch_ball(at, Vector3.ZERO, "loose")
