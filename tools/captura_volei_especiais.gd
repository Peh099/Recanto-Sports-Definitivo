extends SceneTree
## Captures the Modo Caos specials up close, frame by frame (3×3 with bots,
## map 0, bots with full energy): each time an athlete uses a power, a
## camera of its own follows them and saves frames from the press on:
##   superataque-N-fFF.png   the super attack (and its flight, to the impact)
##   superdefesa-N-fFF.png   the super defense
##   contra-N-fFF.png        the counter (forced on a defender in mid-flight)
## and prints, per power, how far the athlete's hands were from the ball
## at the touch (match_view.last_snap.raw: the drawn ball jumps that far)
## and how long after the press the touch came.
##
##   tools/rodar_oculto.sh tools/captura_volei_especiais.gd <pasta-de-saida> [quantos]

const SCENE := "res://game/volleyball/volleyball.tscn"
## Frames saved after the press (60 per second).
const FRAMES := [0, 3, 6, 10, 15, 22, 30, 42, 56, 74]

var _match: Node
var _out := ""
var _frame := 0
var _per_kind := 2
var _energy := {}
var _seen := {"superataque": 0, "superdefesa": 0, "contra": 0}
var _shot := {}
var _camera: Camera3D
var _counter_done := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_especiais"
	if args.size() > 1:
		_per_kind = int(args[1])
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 0, "chaos": true, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _done() -> bool:
	for kind in _seen:
		if int(_seen[kind]) < _per_kind:
			return false
	return _shot.is_empty()

func _begin(kind: String, s) -> void:
	_seen[kind] = int(_seen[kind]) + 1
	_shot = {"kind": kind, "n": int(_seen[kind]), "seat": s.id, "start": _frame, "snap": _match.view.last_snap.duplicate()}
	print("%s %d por %s (time %d)" % [kind, int(_seen[kind]), s.name, s.team])

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_frame += 1
	if _camera == null:
		_camera = Camera3D.new()
		_camera.fov = 50.0
		_match.add_child(_camera)
	if _match.replay.playing:
		_match._end_replay()
	var chaos = _match.chaos
	chaos._wait = 99.0
	if _shot.is_empty():
		Engine.time_scale = 2.0
		_camera.current = false
		for s in _match.seats:
			var before: float = float(_energy.get(s.id, 0.0))
			if before >= 1.0 and s.energy <= 0.0:
				var winding: bool = not chaos._windup.is_empty() and int(chaos._windup.seat) == s.id
				var kind: String = "superataque" if winding or (chaos.flight_left > 0.0 and chaos._flight_owner == s.id) else "superdefesa"
				if int(_seen[kind]) < _per_kind:
					_begin(kind, s)
					break
		# A counter: a defender presses X in the middle of a super attack.
		if _shot.is_empty() and chaos.flight_left > 0.3 and int(_seen.contra) < _per_kind and not _counter_done:
			_counter_done = true
			for s in _match.seats:
				if s.team != chaos._flight_team and s.body.is_free():
					chaos._counter(s)
					_begin("contra", s)
					break
		if chaos.flight_left <= 0.0:
			_counter_done = false
		for s in _match.seats:
			if s.controller == "bot" and int(_seen.superataque) + int(_seen.superdefesa) < _per_kind * 2:
				s.energy = 1.0
			_energy[s.id] = s.energy
		if _done() or _frame > 20000:
			print("captura_volei_especiais: pronto em ", _out)
			quit(0)
			return true
		return false
	Engine.time_scale = 1.0
	var k := _frame - int(_shot.start)
	var s = _match.seat_by_id(int(_shot.seat))
	var snap: Dictionary = _match.view.last_snap
	if not snap.is_empty() and int(snap.seat) == s.id and not _shot.has("printed") \
			and (_shot.snap.is_empty() or float(snap.clock) != float(_shot.snap.get("clock", -1.0))):
		_shot.printed = true
		print("  mãos à bola no toque: %.2f m (%.2f s depois do aperto)" % [float(snap.raw), k / 60.0])
	var at: Vector3 = s.node.global_position + Vector3.UP * 1.0
	var face: Vector3 = Vector3(s.body.facing.x, 0.0, s.body.facing.z).normalized()
	if face == Vector3.ZERO:
		face = Vector3.FORWARD
	var right := face.cross(Vector3.UP).normalized()
	_camera.global_position = at + right * 3.4 + face * 1.6 + Vector3.UP * 0.6
	_camera.look_at(at, Vector3.UP)
	_camera.current = true
	if k in FRAMES:
		root.get_texture().get_image().save_png(_out.path_join("%s-%d-f%02d.png" % [_shot.kind, int(_shot.n), k]))
	if k >= FRAMES[-1]:
		for seat in _match.seats:
			_energy[seat.id] = seat.energy
		_shot = {}
	return false
