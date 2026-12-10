extends SceneTree
## Measures the volleyball bots' first touch (reception) with bots only
## (3×3, fast, no window). Every ball that crosses the net and would land IN
## (predicted at the crossing, confirmed if it lands) is followed until the
## receiving team touches it ("recebida") or it hits their floor ("caiu").
## By kind: saque, ataque (a spike), outra (pass, set, free ball over); and by
## where it comes down from the nearest receiving bot when it crossed:
## "atras" (deeper than that bot by more than 0.5 m) or "frente".
## With "livre" as 4th argument every attack and serve is re-aimed, the tick
## it is struck, at a random point of the other court with a random power
## (serves also get a random spin): a person's shots, with the rally's own
## positions; "jogo" keeps the bots' own aim.
## [tamanho] is the team size; "humano" makes one athlete of team 0 a person
## who never moves or plays (the worst teammate): only team 0's receptions
## are then counted, minus balls that land within 1.5 m of that person.
##   godot4 --headless --path . -s res://tools/medir_volei_recepcao.gd -- [segundos] [semente] [dificuldade] [livre|jogo] [tamanho] [humano]
## Prints MEDIR_RECEPCAO {...}.

const SCENE := "res://game/volleyball/volleyball.tscn"
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const TICKS_PER_FRAME := 60

var _match: Node
var _seconds := 900.0
var _level := "normal"
var _free := false
var _size := 3
var _human := false
var _read_ticks := 0
var _read_speed := 0.0
var _read_with_receiver := 0
var _speeds: Array[float] = []
## Received attacks by how far the nearest receiver was when it crossed.
var _got := {}
var _rng := RandomNumberGenerator.new()
var _sim := 0.0
var _side := 0.0
## The ball being followed: {team, kind, where, touches_at_cross}.
var _follow := {}
var _stats := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_seconds = float(args[0])
	if args.size() > 1:
		seed(int(args[1]))
	if args.size() > 1:
		_rng.seed = int(args[1])
	if args.size() > 2:
		_level = String(args[2])
	if args.size() > 3:
		_free = String(args[3]) == "livre"
	if args.size() > 4:
		_size = int(args[4])
	if args.size() > 5:
		_human = String(args[5]) == "humano"
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 2, "team_size": _size, "points": 25, "sets": 3, "difficulty": _level})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	if _sim == 0.0:
		for s in _match.seats:
			s.controller = "bot"
		if _human:
			var person = _match.seats.filter(func(s): return s.team == 0)[0]
			person.controller = "human"
			person.body.is_bot = false
		_match.set_physics_process(false)
		_match.presenting = false
		_match._effects_ready = true
	for i in TICKS_PER_FRAME:
		if _match.replay.playing:
			_match._end_replay()
		# Read before the tick: crossing the net zeroes the touch count.
		var before := {"touches": int(_match.referee.touches), "kind": int(_match.referee.last_kind),
			"serve": bool(_match.referee.serve_in_air)}
		_match._tick(_match.DT)
		_sim += _match.DT
		if _free:
			_reaim(before)
		for b in _match.bots:
			if b.get("_reading") == true and float(_match.referee.clock) < float(b.get("_read_until")):
				_read_ticks += 1
				if int(b.receiver) >= 0:
					var rs = _match.seat_by_id(int(b.receiver))
					_read_speed = maxf(_read_speed, Vector2(rs.body.velocity.x, rs.body.velocity.z).length())
					_read_with_receiver += 1
		_watch(before)
		if _match.phase == _match.Phase.FINISHED or _sim >= _seconds:
			_report()
			quit(0)
			return true
	return false

## Re-aims an attack or a serve struck this tick (see the header).
func _reaim(before: Dictionary) -> void:
	var r = _match.referee
	var ball = _match.ball
	var serve: bool = bool(r.serve_in_air) and not bool(before.serve)
	var spike: bool = int(r.last_kind) == KIND.SPIKE and int(r.touches) >= 2 and int(before.kind) != KIND.SPIKE \
		and not bool(r.serve_in_air)
	if not serve and not spike:
		return
	var team := int(r.last_team)
	var s: float = -_match.side(team)
	var hw: float = _match.half_width
	var hl: float = _match.half_length
	var target := Vector3(_rng.randf_range(-hw + 0.3, hw - 0.3), 0.0, s * _rng.randf_range(1.0, hl - 0.3))
	var power := _rng.randf_range(0.6, 1.25)
	ball.launch(KIND.SPIKE, ball.position, target, power, {"driven": true} if serve else {"clear": true})
	if serve and _rng.randf() < 0.5:
		ball.spin = Vector2(_rng.randf_range(-5.5, 5.5), _rng.randf_range(-3.5, 5.0))

func _count(kind: String, where: String, outcome: String) -> void:
	var key := "%s|%s" % [kind, where]
	if not _stats.has(key):
		_stats[key] = {"recebida": 0, "caiu": 0}
	_stats[key][outcome] += 1

func _watch(before: Dictionary) -> void:
	var m := _match
	var ball = m.ball
	var r = m.referee
	# The landing ends the rally in the same tick: count it before anything.
	if not _follow.is_empty() and ball.grounded:
		if r.is_in(ball.position, ball.radius()) and m.REFEREE.team_of_side(ball.position.z) == int(_follow.team) \
				and not (int(r.touch_team) == int(_follow.team) and int(r.touches) >= 1):
			_count(_follow.kind, _follow.where, "caiu")
			_why(ball.position)
		_follow = {}
	if m.phase != m.Phase.LIVE:
		_follow = {}
		_side = 0.0
		return
	if not _follow.is_empty():
		if int(r.last_kind) == KIND.BLOCK and int(r.last_team) == int(_follow.team):
			_follow = {}  # blocked at the net: not a reception
		elif int(r.touch_team) == int(_follow.team) and int(r.touches) >= 1:
			_count(_follow.kind, _follow.where, "recebida")
			if _follow.kind == "ataque":
				var g := float(_follow.gap)
				var b := "<1m" if g < 1.0 else ("1-2m" if g < 2.0 else ("2-3m" if g < 3.0 else ">3m"))
				_got[b] = int(_got.get(b, 0)) + 1
			_follow = {}
	var now := signf(ball.position.z)
	if _side != 0.0 and now != _side and not ball.frozen and _follow.is_empty():
		var team: int = m.REFEREE.team_of_side(ball.position.z)
		var landing: Vector3 = ball.predict_at_height(0.0)
		if r.is_in(landing, ball.radius()):
			var kind := "outra"
			if bool(before.serve):
				kind = "saque"
			elif int(before.kind) == KIND.SPIKE:
				kind = "ataque"
			var nearest = null
			var best := INF
			for s in m.seats:
				if s.team != team:
					continue
				var d := Vector2(landing.x - s.body.position.x, landing.z - s.body.position.z).length()
				if d < best:
					best = d
					nearest = s
			var where := "frente"
			if nearest != null and absf(landing.z) > absf(nearest.body.position.z) + 0.5:
				where = "atras"
			if _human:
				var person = _match.seats.filter(func(s): return s.controller == "human")[0]
				var near_person := Vector2(landing.x - person.body.position.x, landing.z - person.body.position.z).length() < 1.5
				if team != 0 or near_person:
					_side = now
					return
			_follow = {"team": team, "kind": kind, "where": where, "gap": best}
			if kind == "ataque":
				_speeds.append(ball.velocity.length())
	_side = now

## Why a ball dropped: the nearest bot's distance to it, whether a receiver
## had been picked and what it tried (dive), and how long the ball flew on
## this side. Keys are bucketed so a long run reads as a table.
var _drops := {}

func _why(at: Vector3) -> void:
	var team := int(_follow.team)
	var brain = _match.bots[team]
	var best := INF
	for s in _match.seats:
		if s.team == team:
			best = minf(best, Vector2(at.x - s.body.position.x, at.z - s.body.position.z).length())
	var rec = _match.seat_by_id(int(brain.receiver)) if int(brain.receiver) >= 0 else null
	var state := "sem receptor"
	if rec != null and rec.controller != "bot":
		state = "receptor humano"
	elif rec != null:
		state = "mergulhou" if rec.body.diving > 0.0 or rec.body.down > 0.0 else ("no ar" if rec.body.airborne else "em pe")
	var gap := "<1m" if best < 1.0 else ("1-2m" if best < 2.0 else ("2-3m" if best < 3.0 else ">3m"))
	var key := "%s|%s|%s|%s" % [_follow.kind, _follow.where, state, gap]
	_drops[key] = int(_drops.get(key, 0)) + 1

func _report() -> void:
	var out := {}
	var totals := {"recebida": 0, "caiu": 0}
	for key in _stats:
		var e: Dictionary = _stats[key]
		var n := int(e.recebida) + int(e.caiu)
		out[key] = "%d/%d (%.0f%%)" % [e.recebida, n, 100.0 * float(e.recebida) / maxf(1.0, n)]
		totals.recebida += int(e.recebida)
		totals.caiu += int(e.caiu)
	var all := int(totals.recebida) + int(totals.caiu)
	out["total"] = "%d/%d (%.0f%%)" % [totals.recebida, all, 100.0 * float(totals.recebida) / maxf(1.0, all)]
	out["segundos"] = int(_sim)
	out["dificuldade"] = _level
	out["modo"] = "livre" if _free else "jogo"
	out["tamanho"] = _size
	_speeds.sort()
	if not _speeds.is_empty():
		out["ataque_vel_p10_p50_p90"] = [snappedf(_speeds[int(_speeds.size() * 0.1)], 0.1), snappedf(_speeds[_speeds.size() / 2], 0.1), snappedf(_speeds[int(_speeds.size() * 0.9)], 0.1)]
	out["ataque_recebido_por_distancia"] = _got
	out["leitura_receptor_vel_max"] = snappedf(_read_speed, 0.01)
	out["leitura_com_receptor_s"] = snappedf(_read_with_receiver * _match.DT, 0.1)
	out["leitura_s"] = snappedf(_read_ticks * _match.DT, 0.1)
	out["humano"] = _human
	print("MEDIR_RECEPCAO ", JSON.stringify(out))
	var keys := _drops.keys()
	keys.sort_custom(func(a, b): return int(_drops[a]) > int(_drops[b]))
	for key in keys:
		print("MEDIR_RECEPCAO_CAIU %s x%d" % [key, _drops[key]])
