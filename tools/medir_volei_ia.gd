extends SceneTree
## Measures the volleyball AI with bots only (3×3, normal), fast and with no
## window: what happens after each attack (spike in a rally, not the serve)
## and how often teammates crowd each other.
##   defendido  the defending team touched the spike (not a block)
##   aproveitada  ...and the ball then went back over (or they won the point)
##   bloqueado  a block touched it
##   ponto      it landed in for the attacking team
##   erro       out / net / fault (the defending team won the point untouched)
##   aperto     share of live ticks with two teammates under APERTO m apart
##
##   godot --headless --path . -s res://tools/medir_volei_ia.gd -- [segundos] [semente]

const SCENE := "res://game/volleyball/volleyball.tscn"
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const APERTO := 0.9
const TICKS_PER_FRAME := 60

var _match: Node
var _seconds := 900.0
var _sim := 0.0
var _last_sig := ""
## The spike being followed: {team, dug}.
var _spike := {}
var _stats := {"ataques": 0, "defendido": 0, "aproveitada": 0, "bloqueado": 0, "ponto": 0, "erro": 0}
var _live_ticks := 0
## Digs that still lost the point: "reason | touches | dive" -> count.
var _lost := {}
var _tight_ticks := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_seconds = float(args[0])
	if args.size() > 1:
		seed(int(args[1]))
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 2, "team_size": 3, "points": 25, "sets": 3, "difficulty": "normal"})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	if _sim == 0.0:
		for s in _match.seats:
			s.controller = "bot"
		_match.referee.point_scored.connect(_on_point)
		_match.set_physics_process(false)
		_match.presenting = false
		_match._effects_ready = true
	for i in TICKS_PER_FRAME:
		if _match.replay.playing:
			_match._end_replay()
		_match._tick(_match.DT)
		_sim += _match.DT
		_watch()
		if _match.phase == _match.Phase.FINISHED or _sim >= _seconds:
			_report()
			quit(0)
			return true
	return false

func _watch() -> void:
	var r = _match.referee
	if _match.phase == _match.Phase.LIVE:
		_live_ticks += 1
		for team in 2:
			var tight := false
			var mates: Array = _match.seats.filter(func(s): return s.team == team and not s.body.airborne and s.body.down <= 0.0)
			for a in mates.size():
				for b in range(a + 1, mates.size()):
					var pa: Vector3 = mates[a].body.position
					var pb: Vector3 = mates[b].body.position
					if Vector2(pa.x - pb.x, pa.z - pb.z).length() < APERTO:
						tight = true
			if tight:
				_tight_ticks += 1
	# Block watch: while a spike flies, how close it comes to a live block
	# (and whether anyone was blocking at all).
	if not _spike.is_empty() and not _spike.dug:
		for s in _match.seats:
			if s.team == int(_spike.team):
				continue
			var plan = _match.bots[s.team].plans.get(s.id)
			if plan != null and plan.block:
				_spike.planned = true
				if s.body.airborne:
					_spike.jumped = true
			if s.body.blocking:
				_spike.blocker = true
				var center: Vector3 = s.body.block_center(-_match.side(s.team))
				_spike.near = minf(float(_spike.get("near", INF)), _match.ball.position.distance_to(center))
	var sig := "%d:%d:%d:%d" % [r.last_toucher, r.last_kind, r.touches, r.last_team]
	if sig == _last_sig:
		return
	_last_sig = sig
	if r.last_toucher < 0:
		return
	# A new touch.
	if not _spike.is_empty():
		if int(r.last_team) != int(_spike.team):
			if int(r.last_kind) == KIND.BLOCK:
				_stats.bloqueado += 1
				_spike = {}
			elif not _spike.dug:
				_spike.dug = true
				_spike.touches = 1
				var digger = _match.seat_by_id(int(r.last_toucher))
				_spike.diving = digger != null and digger.body.diving > 0.0
				_stats.defendido += 1
			else:
				_spike.touches = int(_spike.get("touches", 1)) + 1
		elif _spike.dug:
			# The attackers play the ball again: the dig went back over.
			_stats.aproveitada += 1
			_spike = {}
	if int(r.last_kind) == KIND.SPIKE and int(r.touches) >= 2:
		if not _spike.is_empty() and _spike.dug and int(r.last_team) != int(_spike.team):
			# The defenders dug it and attacked back: a dig that worked.
			_stats.aproveitada += 1
		if not _spike.is_empty():
			_block_seen(_spike)
		_stats.ataques += 1
		_spike = {"team": int(r.last_team), "dug": false}

## Block summary of one spike: nobody blocking, or how near the ball passed
## to the block's centre (m).
var _blocks := {}

func _block_seen(spike: Dictionary) -> void:
	var key := "sem bloqueador"
	if spike.get("jumped", false) and not spike.get("blocker", false):
		key = "pulou sem bloquear"
	elif spike.get("planned", false) and not spike.get("blocker", false):
		key = "planejou, nao pulou"
	if spike.get("blocker", false):
		var near := float(spike.get("near", INF))
		key = "bola a <1.1 m do bloqueio" if near < 1.1 else ("bola a 1.1-2 m" if near < 2.0 else "bola a >2 m")
	_blocks[key] = int(_blocks.get(key, 0)) + 1

func _on_point(winner: int, reason: String) -> void:
	if _spike.is_empty():
		return
	_block_seen(_spike)
	if _spike.dug:
		if winner != int(_spike.team):
			_stats.aproveitada += 1
		else:
			var key := "%s | toques %d | %s" % [reason, int(_spike.get("touches", 1)), "mergulho" if _spike.get("diving", false) else "em pe"]
			_lost[key] = int(_lost.get(key, 0)) + 1
	elif winner == int(_spike.team):
		_stats.ponto += 1
	else:
		_stats.erro += 1
	_spike = {}

func _report() -> void:
	var n := maxi(int(_stats.ataques), 1)
	print("medir_volei_ia: %.0f s simulados, placar sets %s pontos %s" % [_sim, str(_match.referee.sets), str(_match.referee.score)])
	print("medir_volei_ia: ataques %d | defendido %.0f%% | aproveitada %.0f%% | bloqueado %.0f%% | ponto %.0f%% | erro %.0f%%" % [
		_stats.ataques, 100.0 * _stats.defendido / n, 100.0 * _stats.aproveitada / n,
		100.0 * _stats.bloqueado / n, 100.0 * _stats.ponto / n, 100.0 * _stats.erro / n])
	for key in _blocks:
		print("medir_volei_ia: bloqueio: %s x%d" % [key, _blocks[key]])
	for key in _lost:
		print("medir_volei_ia: defesa perdida: %s x%d" % [key, _lost[key]])
	print("medir_volei_ia: aperto (companheiros a menos de %.1f m) %.1f%% do tempo de bola viva" % [APERTO, 100.0 * _tight_ticks / maxi(_live_ticks, 1)])
