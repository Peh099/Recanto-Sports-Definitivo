extends SceneTree
## Captures the Modo Caos events on the athletes and a super attack replay
## (3×3 with bots, the Modo Caos on venue <mapa> (default 0), dynamic camera):
##   evento-<nome>-N.png   wave, tornado, hole, spikes, ice, wind, plane
##   replay-N.png          the replay of a super attack point (crater,
##                         texts and the event pieces as they were)
##
##   tools/rodar_oculto.sh tools/captura_volei_caos.gd <pasta-de-saida> [mapa]

const SCENE := "res://game/volleyball/volleyball.tscn"
const EVENTS := ["wave", "tornado", "hole", "spikes", "ice", "wind", "plane"]
const PER_EVENT := 150

var _match: Node
var _out := ""
var _frame := 0
var _step := 0
var _mark := 0
var _replays := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_caos"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		var map := int(args[1]) if args.size() > 1 else 0
		config.set_meta("recanto_volleyball", {"map": map, "chaos": true, "team_size": 2 if map == 3 else 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _save(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_volei_caos: ", name)

func _start(event: String) -> void:
	var chaos = _match.chaos
	var me = _match.seat_by_id(_match.local_id)
	var at: Vector3 = me.body.position
	at.y = 0.0
	match event:
		"plane": chaos.hazards.flyby(1.0)
		"hole": chaos.hazards.open_hole(at)
		"ice": chaos.hazards.start_ice(at)
		"wave": chaos.hazards.start_wave(-_match.side(me.team), _match.half_width, _match.half_length)
		_: chaos.hazards.weather.start(event, -_match.side(me.team), _match.half_width, _match.half_length)
	chaos._hit_this_event.clear()

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_frame += 1
	var view = _match.view
	if _frame == 2:
		view.camera_mode = 0
		view.camera_zoom = 0.8
	if _step == 0:
		# Bots with full energy use their powers: a super attack point replays.
		for s in _match.seats:
			if s.controller == "bot":
				s.energy = 1.0
		if _match.replay.playing:
			Engine.time_scale = 1.0
			var p: float = _match.replay.progress()
			if _replays < 4 and p >= 0.2 * (_replays + 1):
				_replays += 1
				_save("replay-%d" % _replays)
			return false
		Engine.time_scale = 3.0
		if _replays >= 4 or _frame > 6000:
			if _replays < 4:
				print("captura_volei_caos: sem replay no tempo")
			Engine.time_scale = 1.0
			for s in _match.seats:
				s.energy = 0.0
			_step = 1
			_mark = _frame
		return false
	if _match.replay.playing:
		_match._end_replay()
	_match.chaos._wait = 99.0
	var index := _step - 1
	if index >= EVENTS.size():
		quit(0)
		return true
	var event: String = EVENTS[index]
	var k := _frame - _mark
	if k == 30:
		_start(event)
	if k in [60, 75, 95, 120]:
		_save("evento-%s-%d" % [event, k])
	if k >= PER_EVENT:
		_mark = _frame
		_step += 1
	return false
