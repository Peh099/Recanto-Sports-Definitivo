extends SceneTree
## Captures the ball indicator on the real game screen (HUD on), in a 1-on-1
## match with the local player at mid court facing the far basket and the
## ball held still at:
##   frente    ahead, in view (marker over the ball)
##   esquerda  far to the left (arrow pointing left)
##   atras     behind the player (arrow pointing down)
##   cesta     stuck high on the basket behind (arrow down, distance)
## Run it through tools/rodar_oculto.sh:
##
##   tools/rodar_oculto.sh tools/captura_indicador_bola.gd <pasta-de-saida>

const COURT_SCENE := "res://game/basketball/basketball.tscn"
const SPOTS := [
	["frente", Vector3(1.2, 0.23, -5.0)],
	["esquerda", Vector3(-6.0, 0.23, 1.5)],
	["atras", Vector3(1.5, 0.23, 4.0)],
	["cesta", Vector3(0.0, 3.95, 11.85)],
]
const FRAMES_PER_SPOT := 30

var _court: Node
var _out := ""
var _frames := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_indicador_bola"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("basketball_settings", {"practice": false, "size": 1, "bots": ["Automático", "Automático"], "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)

func _process(_delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _frames < 20:
		return false
	if _court.pause_menu != null and _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
	var step := (_frames - 20) / FRAMES_PER_SPOT
	if step >= SPOTS.size():
		print("captura_indicador_bola: pronto em %s" % _out)
		quit(0)
		return true
	_court.opening_tip = false
	_court.owner_index = -1
	_court.flight_kind = "loose"
	_court.clock = _court.POSSESSION_SECONDS
	_court.ball.position = SPOTS[step][1]
	_court.ball_velocity = Vector3.ZERO
	_court.view_yaw = 0.0
	_court.roster[0].position = Vector3(0, 0, 0)
	_court.roster[1].position = Vector3(5.5, 0, -9.0)
	if (_frames - 20) % FRAMES_PER_SPOT == FRAMES_PER_SPOT - 1:
		root.get_texture().get_image().save_png(_out.path_join("%s.png" % SPOTS[step][0]))
	return false
