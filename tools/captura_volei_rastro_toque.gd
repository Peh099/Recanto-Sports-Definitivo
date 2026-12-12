extends SceneTree
## Captures the volleyball trail colored by the last touch (flight.gd Trail,
## volei.json rastro.cores) on the real match screen, bots on every seat:
##   rastro-<estilo>.png  one shot per trail style, a few frames after the touch
##   impacto-<estilo>.png the hard-spike flash during the hit-stop
## Prints the styles seen, the hit-stops measured and the blockers knocked
## down by very hard spikes.
##
##   godot --path . --resolution 1280x720 -s res://tools/captura_volei_rastro_toque.gd -- <pasta-de-saida>

const SCENE := "res://game/volleyball/volleyball.tscn"
const MAX_FRAMES := 20000
const NAMES := ["manchete", "levantamento", "largada", "flutuante", "ataque", "ataque-forte", "ataque-muito-forte", "toco"]

var _match: Node
var _out := ""
var _frame := 0
var _seen := {}
var _style := -1
var _style_from := 0
var _impact_shots := {}
var _knocked := 0
var _was_down := {}
var _holds: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_rastro_toque"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 1, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_volei_rastro_toque: ", name, " (bola %.1f m/s, potencia %.2f)" % [_match.ball.velocity.length(), _match.ball.last_power])

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_frame += 1
	var me = _match.seat_by_id(_match.local_id)
	if me != null and me.controller == "human":
		me.controller = "bot"
	var live: bool = _match.phase == _match.Phase.LIVE and not _match.replay.playing
	var style: int = _match.ball.trail
	if style != _style:
		_style = style
		_style_from = _frame
	# Hit-stop: shoot the flash while the match holds.
	if _match._hitstop > 0.0 and style >= 5 and not _impact_shots.has(style):
		_impact_shots[style] = true
		_holds.append("%s %.3f s" % [NAMES[style], _match._hitstop])
		_shot("impacto-" + NAMES[style])
	if live and not _seen.has(style) and _frame - _style_from == 9 and not _match.ball.frozen:
		_seen[style] = true
		_shot("rastro-" + NAMES[style])
	for s in _match.seats:
		var down: bool = s.body.down > 0.0
		if down and not bool(_was_down.get(s.id, false)) and _match.ball.trail == 6 and s.contact.get("kind", -1) == 4:
			_knocked += 1
			_shot("derrubou-bloqueio-%d" % _knocked)
		_was_down[s.id] = down
	var done := _seen.size() >= 6 and _impact_shots.size() >= 1
	if done or _frame > MAX_FRAMES:
		var names: Array = []
		for key in _seen:
			names.append(NAMES[key])
		print("captura_volei_rastro_toque: quadros %d, estilos %s" % [_frame, ", ".join(names)])
		print("captura_volei_rastro_toque: paradinhas %s; bloqueadores derrubados %d" % [str(_holds), _knocked])
		quit(0)
		return true
	return false
