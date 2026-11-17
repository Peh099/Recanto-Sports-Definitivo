extends SceneTree
## Plays a basketball match with bots and reports how the bots play, with the
## local player (slot 0) standing still out of the way (the bots must play a
## match on their own):
##   bola solta      times the ball was loose, how long until someone took
##                   it (median, max) and how many took over 3 s
##   travado         seconds a bot stood next to a loose ball on the floor
##                   (within REACH) without taking it
##   vai-e-volta     direction reversals per bot per minute (a bot flicking
##                   back and forth in front of another)
##   posses, passes (and how many to the player), arremessos, placar
## Run it headless at a fixed step (fast, no window):
##
##   godot4 --headless --fixed-fps 60 --path . -s res://tools/simular_bots.gd -- [tamanho] [segundos]
##
## With --imagens <pasta> (run windowed, e.g. through tools/rodar_oculto.sh)
## it saves a side view of each shot as it leaves the hand.
## Extra flags: --depurar prints the court every second the ball stays loose
## over 3 s; --depurar-volta prints each reversal while on a loose ball.

const COURT_SCENE := "res://game/basketball/basketball.tscn"
## A bot this close to a loose ball on the floor (m, flat) counts as at it.
const REACH := 1.1
## Where the player waits (court space), out of the play.
const PLAYER_AT := Vector3(6.0, 0, 0)
## Direction reversals are read every SAMPLE seconds at over MOVING m/s.
const SAMPLE := 0.1
const MOVING := 0.8

var _court: Node
var _frames := 0
var _seconds := 90.0
var _size := 3
var _loose_since := -1.0
var _loose_times: Array[float] = []
var _stuck := 0.0
var _reversals := {}
var _last_heading := {}
var _sample_left := 0.0
var _possessions := 0
var _passes := 0
var _passes_to_player := 0
var _shots := 0
var _last_owner := -2
var _last_flight := ""
var _time := 0.0
## Direction reversals by what the bot was doing; how possessions ended;
## shots made / taken.
var _reversal_kinds := {}
var _endings := {}
var _made := 0
var _last_score := [0, 0]
var _shot_open := false
## Per shot and pass: the angle (degrees) between where the thrower's body
## (and head) points and where the ball goes.
var _shot_angles: Array[float] = []
## The last athlete who had the ball (the shooter when a shot flies).
var _holder := -1
## Where shot images go ("" = none), the camera, and the shooter to frame
## this frame (-1 = none).
var _pictures := ""
var _camera: Camera3D
var _picture_of := -1
var _picture_count := 0
var _pass_angles: Array[float] = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].is_valid_int():
		_size = clampi(int(args[0]), 1, 3)
	if args.size() > 1 and args[1].is_valid_float():
		_seconds = float(args[1])
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		var bots: Array = []
		for i in _size * 2:
			bots.append("Automático")
		config.set_meta("basketball_settings", {"practice": false, "size": _size, "bots": bots, "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)
	var at := args.find("--imagens")
	if at >= 0 and at + 1 < args.size():
		_pictures = args[at + 1]
		DirAccess.make_dir_recursive_absolute(_pictures)
		_camera = Camera3D.new()
		_camera.fov = 40.0
		root.add_child(_camera)

func _physics_process(delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _frames < 10:
		return false
	if _court.pause_menu != null and _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
	_time += delta
	# The player stays out of the way, doing nothing.
	var player: Node3D = _court.roster[0]
	player.position = Vector3(PLAYER_AT.x, player.position.y, PLAYER_AT.z)
	for i in _court.stamina.size():
		_court.stamina[i] = 1.0
	_count(delta)
	if _time >= _seconds:
		_report()
		quit(0)
		return true
	return false

func _count(delta: float) -> void:
	var owner: int = _court.owner_index
	var score: Array = _court.score
	if score[0] + score[1] > _last_score[0] + _last_score[1]:
		if _shot_open:
			_made += 1
		_shot_open = false
		_end("cesta")
	_last_score = [score[0], score[1]]
	if owner != _last_owner and owner >= 0 and _last_owner >= 0:
		_end("roubo ou toco" if _court._team(owner) != _court._team(_last_owner) else "")
	if owner >= 0:
		_holder = owner
	if owner != _last_owner:
		if owner >= 0:
			_possessions += 1
			if _loose_since >= 0.0:
				_loose_times.append(_time - _loose_since)
			_loose_since = -1.0
		elif _loose_since < 0.0:
			_loose_since = _time
		_last_owner = owner
	var flight: String = _court.flight_kind
	if flight != _last_flight:
		if flight == "pass":
			_passes += 1
			if _court.pass_thrower >= 0 and _court.pass_target >= 0:
				_pass_angles.append(_body_angle(_court.pass_thrower, _court.roster[_court.pass_target].position))
			if _court.pass_target == 0:
				_passes_to_player += 1
		elif flight in ["shot", "dunk_reach"]:
			_shots += 1
			_shot_open = true
			if _holder >= 0:
				_shot_angles.append(_body_angle(_holder, _court._hoop(_court._team(_holder))))
				if _camera != null:
					_picture_of = _holder
		_last_flight = flight
	var ball: Vector3 = _court.ball.position
	if OS.get_cmdline_user_args().has("--depurar") and owner < 0 and _loose_since >= 0.0 and _time - _loose_since > 3.0 and int(_time * 60.0) % 60 == 0:
		var line := "  [%.0f s] bola %s vel %s tipo %s papéis %s" % [_time, ball, _court.ball_velocity, _court.flight_kind, _court.bot_roles]
		for i in _court.roster.size():
			var t = _court.bot_tactics.get(i)
			line += "\n     %d em %s alvo %s" % [i, _court.roster[i].position, t.target if t != null else "-"]
		print(line)
	if owner < 0 and ball.y < 0.5 and not _court.opening_tip and _court.flight_kind == "loose" and _court.basket_display_left <= 0.0:
		for i in range(1, _court.roster.size()):
			var at: Vector3 = _court.roster[i].position
			if Vector2(at.x - ball.x, at.z - ball.z).length() < REACH:
				_stuck += delta
				break
	_sample_left -= delta
	if _sample_left <= 0.0:
		_sample_left = SAMPLE
		for i in range(1, _court.roster.size()):
			var v: Vector3 = _court.movement_velocity[i]
			var flat := Vector2(v.x, v.z)
			if flat.length() < MOVING:
				continue
			var heading := flat.normalized()
			if _last_heading.has(i) and heading.dot(_last_heading[i]) < -0.5:
				_reversals[i] = int(_reversals.get(i, 0)) + 1
				var tactics = _court.bot_tactics.get(i)
				var doing: String = tactics.doing if tactics != null else "?"
				_reversal_kinds[doing] = int(_reversal_kinds.get(doing, 0)) + 1
				if OS.get_cmdline_user_args().has("--depurar-volta") and doing == "BolaLivre":
					print("  volta %d [%.1f s] perseguindo %s tipo %s alvo %s bola %s vel bola %s papéis bola %s/%s passe para %d" % [i, _time, tactics.chase, _court.flight_kind, tactics.target, _court.ball.position, _court.ball_velocity, _court.bot_roles.get("bola0"), _court.bot_roles.get("bola1"), _court.pass_target])
			_last_heading[i] = heading

## Degrees between athlete [param index]'s drawn body (hips turn included)
## and [param point], flat.
func _body_angle(index: int, point: Vector3) -> float:
	var ahead: Vector3 = -(_court.body_frames[index] as Node3D).global_basis.z
	var to_point: Vector3 = point - _court.roster[index].position
	return rad_to_deg(absf(Vector2(ahead.x, ahead.z).angle_to(Vector2(to_point.x, to_point.z))))

static func _summary(angles: Array[float]) -> String:
	if angles.is_empty():
		return "nenhum"
	var sorted := angles.duplicate()
	sorted.sort()
	var behind := angles.filter(func(a: float) -> bool: return a > 90.0).size()
	return "%d, mediana %.0f°, máx %.0f°, de costas (> 90°) %d" % [sorted.size(), sorted[sorted.size() / 2], sorted[sorted.size() - 1], behind]

func _process(_delta: float) -> bool:
	if _camera == null or _picture_of < 0:
		return false
	var shooter: Node3D = _court.roster[_picture_of]
	var rim: Vector3 = _court._hoop(_court._team(_picture_of))
	var toward := rim - shooter.position
	toward.y = 0.0
	toward = toward.normalized()
	# From the side, a little in front: face, chest and the ball's way in view.
	var eye := shooter.position + toward.cross(Vector3.UP) * 2.6 + toward * 1.2 + Vector3.UP * 1.1
	_camera.look_at_from_position(eye, shooter.position + Vector3.UP * 0.8 + toward * 0.6)
	_camera.current = true
	if _camera.get_meta("framed", -1) == _picture_of:
		_picture_count += 1
		root.get_texture().get_image().save_png(_pictures.path_join("arremesso-%02d.png" % _picture_count))
		_camera.set_meta("framed", -1)
		_picture_of = -1
	else:
		_camera.set_meta("framed", _picture_of)
	return false

func _end(kind: String) -> void:
	if kind != "":
		_endings[kind] = int(_endings.get(kind, 0)) + 1

func _report() -> void:
	_loose_times.sort()
	var median := _loose_times[_loose_times.size() / 2] if not _loose_times.is_empty() else 0.0
	var longest := _loose_times[_loose_times.size() - 1] if not _loose_times.is_empty() else 0.0
	var slow := _loose_times.filter(func(t: float) -> bool: return t > 3.0).size()
	var minutes := _seconds / 60.0
	var flicks: Array[String] = []
	for i in range(1, _court.roster.size()):
		flicks.append("%d:%.1f" % [i, float(_reversals.get(i, 0)) / minutes])
	print("simular_bots %dx%d, %.0f s:" % [_size, _size, _seconds])
	print("  bola solta: %d vezes, mediana %.1f s, máx %.1f s, %d acima de 3 s" % [_loose_times.size(), median, longest, slow])
	print("  travado ao lado da bola no chão: %.1f s" % _stuck)
	print("  vai-e-volta por minuto (bot:vezes): %s" % ", ".join(flicks))
	print("  vai-e-volta por situação: %s" % str(_reversal_kinds))
	print("  cestas %d de %d arremessos; trocas de posse: %s" % [_made, _shots, str(_endings)])
	print("  corpo × direção da bola — arremessos: %s; passes: %s" % [_summary(_shot_angles), _summary(_pass_angles)])
	print("  posses %d, passes %d (para o jogador %d), arremessos %d, placar %s" % [_possessions, _passes, _passes_to_player, _shots, str(_court.score)])
