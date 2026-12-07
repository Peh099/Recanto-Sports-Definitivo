extends SceneTree
## Captures every Modo Caos event over its whole life (3×3 with bots,
## map 0), from the broadcast camera and from a close camera on the event:
##   <evento>-tv-TTT.png     broadcast camera, TTT hundredths of a second
##                           after the start
##   <evento>-perto-TTT.png  close camera
## Events: wave, rain, spikes, hole, ice, wind, tornado, plane (only those
## given after the folder, if any).
##
##   tools/rodar_oculto.sh tools/captura_volei_eventos.gd <pasta-de-saida> [evento...]

const SCENE := "res://game/volleyball/volleyball.tscn"
const EVENTS := ["wave", "rain", "spikes", "hole", "ice", "wind", "tornado", "plane"]
## Seconds after the start of each event; each event gets PER_EVENT s.
const SHOTS := [0.2, 0.6, 1.2, 2.0, 3.0, 4.2, 5.5]
const PER_EVENT := 6.6

var _match: Node
var _out := ""
var _events: Array = EVENTS
var _frame := 0
var _index := -1
var _since := 0.0
var _shot := 0
var _close_next := -1.0
var _close: Camera3D
var _focus := Vector3.ZERO

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_eventos"
	if args.size() > 1:
		_events = args.slice(1)
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 0, "chaos": true, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _save(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _start(event: String) -> void:
	var chaos = _match.chaos
	var me = _match.seat_by_id(_match.local_id)
	var at: Vector3 = me.body.position
	at.y = 0.0
	var side: float = -_match.side(me.team)
	_focus = at
	match event:
		"plane":
			chaos.hazards.flyby(1.0)
			_focus = Vector3(0, 2.6, 0)
		"hole": chaos.hazards.open_hole(at)
		"ice": chaos.hazards.start_ice(at)
		"wave":
			chaos.hazards.start_wave(side, _match.half_width, _match.half_length)
			_focus = Vector3(0, 1.0, 0)
		"spikes":
			chaos.hazards.weather.start(event, side, _match.half_width, _match.half_length)
			_focus = Vector3(_match.half_width + 0.6, 0.3, 0)
		_:
			chaos.hazards.weather.start(event, side, _match.half_width, _match.half_length)
			_focus = Vector3(0, 1.0, 0)
	chaos._hit_this_event.clear()

func _process(delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_frame += 1
	var view = _match.view
	if _frame == 2:
		view.camera_mode = 0
		view.camera_zoom = 0.8
		_close = Camera3D.new()
		_close.fov = 55.0
		_match.add_child(_close)
	if _match.replay.playing:
		_match._end_replay()
	_match.chaos._wait = 99.0
	if _frame < 90:
		return false
	_since += delta
	if _index < 0 or _since >= PER_EVENT:
		_index += 1
		_since = 0.0
		_shot = 0
		if _index >= _events.size():
			print("captura_volei_eventos: pronto em ", _out)
			quit(0)
			return true
		_start(_events[_index])
		print("captura_volei_eventos: ", _events[_index])
	var event: String = _events[_index]
	if event == "tornado":
		_focus = _match.chaos.hazards.weather.tornado_position + Vector3.UP * 2.5
	elif event == "plane":
		_focus = _match.chaos.hazards._plane.global_position
	if _close_next >= 0.0:
		# The frame after a broadcast shot: the close camera's.
		_save("%s-perto-%03d" % [event, roundi(_close_next * 100.0)])
		_close_next = -1.0
		_close.current = false
	elif _shot < SHOTS.size() and _since >= float(SHOTS[_shot]):
		_close.current = false
		_save("%s-tv-%03d" % [event, roundi(float(SHOTS[_shot]) * 100.0)])
		_close_next = float(SHOTS[_shot])
		_shot += 1
		_close.global_position = _focus + Vector3(5.5, 3.2, 6.5)
		_close.look_at(_focus, Vector3.UP)
		_close.current = true
	return false
