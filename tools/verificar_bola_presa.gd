extends SceneTree
## Checks that a loose ball never stays stuck out of reach on a basket:
##   braco    the ball set still on top of the backboard's support arm
##   tabela   the ball set still on top of the backboard
##   presa    the ball held still up high every frame (wedged): the lodged
##            ball rule must hand it to the defense
## For each, how long until the ball is on the floor or someone has it.
## Prints OK / FALHOU per case and exits 1 if any fails. Headless:
##
##   godot4 --headless --fixed-fps 60 --path . -s res://tools/verificar_bola_presa.gd

const COURT_SCENE := "res://game/basketball/basketball.tscn"
## Case name, where the ball is set (court space), whether it is held there.
const CASES := [
	["braco", Vector3(0.0, 3.72 + 0.235, 11.85), false],
	["tabela", Vector3(0.3, 4.0 + 0.235, 11.33), false],
	["presa", Vector3(0.0, 3.3, 11.0), true],
]
## Seconds each case may take to free the ball.
const LIMIT := 3.0

var _court: Node
var _frames := 0
var _case := -1
var _time := 0.0
var _failed := false

func _initialize() -> void:
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("basketball_settings", {"practice": false, "size": 1, "bots": ["Automático", "Automático"], "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)

func _physics_process(delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _frames < 20:
		return false
	if _court.pause_menu != null and _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
	if _case < 0:
		_next()
		return false
	_time += delta
	var spec: Array = CASES[_case]
	# Everyone stays away from the basket: only the rules may free the ball.
	for i in _court.roster.size():
		_court.roster[i].position = Vector3(-5.0 + i * 2.0, 0.0, 0.0)
	if spec[2] and _court.owner_index < 0:
		_court.ball.position = spec[1]
		_court.ball_velocity = Vector3.ZERO
	var freed: bool = _court.owner_index >= 0 or _court.ball.position.y < 2.0
	if freed or _time > LIMIT:
		var how := "posse de %d" % _court.owner_index if _court.owner_index >= 0 else "bola desceu a %.2f m" % _court.ball.position.y
		print("%s %s: %s em %.2f s" % ["OK" if freed else "FALHOU", spec[0], how if freed else "presa a %.2f m" % _court.ball.position.y, _time])
		_failed = _failed or not freed
		_next()
	return false

func _next() -> void:
	_case += 1
	if _case >= CASES.size():
		quit(1 if _failed else 0)
		return
	_time = 0.0
	_court.opening_tip = false
	_court.owner_index = -1
	_court.shot_team = 0
	_court.clock = _court.POSSESSION_SECONDS
	_court.flight_kind = "loose"
	_court.flight_time = 1.0
	_court.ball.position = CASES[_case][1]
	_court.ball_velocity = Vector3.ZERO
