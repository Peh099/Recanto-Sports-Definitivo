extends SceneTree
## Measures futebol play with bots only (both teams, no window, fast):
## the keeper's distributions (how many a rival touches first), goals by
## how many passes came before the shot (team play against solo runs),
## lofted passes, strikes in the air, dribbles, feint combos, bicycles and
## how often the ball changes team (perdas_por_min: interceptions + tackles).
##   godot4 --headless --path . -s res://tools/medir_futebol_jogo.gd -- [segundos] [semente] [tamanho] [mapa]
## Prints MEDIR_FUTEBOL {...}.

const SCENE := "res://game/soccer/soccer.tscn"
const STEPS_PER_FRAME := 120
const DT := 1.0 / 60.0

var _court: Node
var _seconds := 900.0
var _sim := 0.0
var _goals := 0
var _goal_rows := {}
## Distribution being followed: the keeper's team, until somebody gets it.
var _throw_team := -1
var _throws := 0
var _throws_lost := 0
var _seen_throws := 0
var _throw_info := {}
var _shots_seen := 0
var _shot_key := ""
var _shot_rows := {}
var _lost_log: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_seconds = float(args[0])
	if args.size() > 1:
		seed(int(args[1]))
	var size := int(args[2]) if args.size() > 2 else 4
	var map := int(args[3]) if args.size() > 3 else 0
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("futebol_settings", {"size": size, "mode": "tempo", "duration": 100000, "map": map,
			"training": args.size() > 4 and args[4] == "treino"})
	_court = load(SCENE).instantiate()
	root.add_child(_court)

func _process(_delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	if _sim == 0.0:
		_court.autoplay = true
		_court.presenting = false
		_court.set_physics_process(false)
	for i in STEPS_PER_FRAME:
		var owner_before: int = _court.owner_index
		_court._physics_process(DT)
		_sim += DT
		_watch(owner_before)
		if _sim >= _seconds:
			_report()
			quit(0)
			return true
	return false

func _watch(owner_before: int) -> void:
	var c := _court
	var shots := int(c.stats.get("chutes", 0))
	if shots > _shots_seen:
		_shots_seen = shots
		var chain = c.get("_shot_chain")
		_shot_key = "?" if chain == null else ("0" if int(chain) == 0 else ("1" if int(chain) == 1 else "2+"))
		var solo = c.get("_shot_solo")
		if solo != null and float(solo) > 2.5:
			_shot_key += " solo"
		_shot_rows[_shot_key] = int(_shot_rows.get(_shot_key, 0)) + 1
	var stats: Dictionary = c.stats
	var throws := int(stats.get("reposicoes", -1))
	if throws < 0:
		# Old code: count a keeper's release as a distribution.
		if owner_before >= 0 and c.athletes[owner_before].keeper and c.owner_index < 0:
			_seen_throws += 1
			_throw_team = c.athletes[owner_before].team
			_throws += 1
	elif throws > _seen_throws:
		_seen_throws = throws
		_throw_team = -1
		_throws += 1
		_throw_info = {}
	# The keeper's throw leaves his hands (released): start following it.
	if throws >= 0 and owner_before >= 0 and c.athletes[owner_before].keeper and c.owner_index < 0:
		_throw_team = c.athletes[owner_before].team
		var rivals: Array = []
		for o in c.athletes:
			if o.team != _throw_team:
				rivals.append(o.node.position)
		var mate = c.athletes[int(c.get("throw_target"))] if c.get("throw_target") != null and int(c.get("throw_target")) >= 0 else null
		_throw_info = {"t": _sim, "v": c.ball_velocity.length(), "vy": c.ball_velocity.y, "from": c.ball.position,
			"mate": mate, "mate_d": c.ball.position.distance_to(mate.node.position) if mate != null else -1.0}
	if _throw_team >= 0 and c.owner_index >= 0 and c.owner_index != owner_before:
		if c.athletes[c.owner_index].team != _throw_team:
			_throws_lost += 1
			if _lost_log.size() < 12 and not _throw_info.is_empty():
				var got = c.athletes[c.owner_index]
				var mate = _throw_info.mate
				_lost_log.append("v=%.1f vy=%.1f alvo a %.1fm; perdeu apos %.2fs; alvo estava a %.1fm da bola, quem pegou a %.1fm do goleiro" % [float(_throw_info.v), float(_throw_info.vy),
					float(_throw_info.mate_d), _sim - float(_throw_info.t), mate.node.position.distance_to(c.ball.position) if mate != null else -1.0,
					got.node.position.distance_to(_throw_info.from)])
		_throw_team = -1
	var goals := int(c.score[0]) + int(c.score[1])
	if goals > _goals:
		_goals = goals
		_goal_rows[_shot_key] = int(_goal_rows.get(_shot_key, 0)) + 1
		_throw_team = -1

func _report() -> void:
	var stats: Dictionary = _court.stats
	var out := {
		"minutos": snappedf(_sim / 60.0, 0.1),
		"gols": _goals,
		"gols_por_passes": _goal_rows,
		"chutes_por_passes": _shot_rows,
		"reposicoes": _throws,
		"reposicoes_perdidas": "%d (%.0f%%)" % [_throws_lost, 100.0 * _throws_lost / maxf(1.0, _throws)],
		"passes": stats.get("passes", 0), "chutes": stats.get("chutes", 0),
		"passes_altos": stats.get("passes_altos", "-"), "aereos": stats.get("aereos", "-"),
		"dribles": stats.get("dribles", "-"), "carrinhos": stats.get("carrinhos", 0), "cinematicos": stats.get("cinematicos", "-"), "cinematicos_tipo": stats.get("cinematicos_tipo", {}),
		"defesas": stats.get("defesas", 0), "posse_trocas": stats.get("posse_trocas", 0),
		"bicicletas": stats.get("bicicletas", "-"), "fintas": stats.get("fintas", "-"), "fintas_certas": stats.get("fintas_certas", "-"),
		"perdas_por_min": snappedf((int(stats.get("posse_trocas", 0)) + int(stats.get("carrinhos", 0))) / maxf(0.1, _sim / 60.0), 0.1),
	}
	print("MEDIR_FUTEBOL ", JSON.stringify(out))
	for line in _lost_log:
		print("MEDIR_FUTEBOL_PERDIDA ", line)
