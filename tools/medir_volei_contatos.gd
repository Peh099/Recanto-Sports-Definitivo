extends SceneTree
## Plays a 3×3 volleyball match with bots (the local player idle) and measures
## the animation against the ball: at every touch, the gap between the drawn
## ball's surface and the palms that touched it (0 = on the skin), and over
## the whole run the worst arm-inside-body gap (volley_touch.arm_clearance),
## and how long the arms were at the touch (1 = the sculpted arm; includes
## athlete_motion.arm_length_scale() and the cartoon stretch).
## Saves a few frames right at touches.
##
##   tools/rodar_oculto.sh tools/medir_volei_contatos.gd <pasta-de-saida> [segundos]

const SCENE := "res://game/volleyball/volleyball.tscn"
const TOUCH := preload("res://game/avatar/volley_touch.gd")
const ANIMATOR := preload("res://game/volleyball/volley_animation.gd")
const KIND_NAMES := ["manchete", "levantamento", "ataque", "largada", "bloqueio", "carom"]

var _match: Node
var _out := ""
var _seconds := 60.0
var _time := 0.0
var _seen := {}
var _gaps := {}
var _arm := [INF, ""]
var _shots := 0
var _debug := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://medir_volei_contatos"
	if args.size() > 1:
		_seconds = float(args[1])
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 2, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _process(delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_time += delta
	if _match.replay.playing:
		_match._end_replay()
	for s in _match.seats:
		if s.motion == null or s.motion.experimental_skeleton == null:
			continue
		var detail: Array = TOUCH.arm_clearance_detail(s.motion)
		if float(detail[0]) < float(_arm[0]):
			_arm = [float(detail[0]), "%s, %s, clipe %s" % [s.name, detail[1], _match.view.pose_of(s)[0]]]
	var snap: Dictionary = _match.view.last_snap
	if not snap.is_empty() and float(_seen.get(snap.seat, -INF)) != float(snap.clock):
		_seen[snap.seat] = float(snap.clock)
		var name: String = KIND_NAMES[clampi(int(snap.kind), 0, KIND_NAMES.size() - 1)]
		var list: Array = _gaps.get(name, [])
		var who = _match.seat_by_id(int(snap.seat))
		var length := 0.0
		if who.motion != null:
			for side in [-1.0, 1.0]:
				length = maxf(length, who.motion.arm_stretch(side) * who.motion.arm_length_scale())
		list.append([float(snap.gap), float(snap.raw), length])
		if int(snap.kind) == 2 and _debug < 6:
			_debug += 1
			var at: Vector3 = who.contact.at
			print("ataque: bola ao peito %.2f m (alcance %.2f), altura da bola sobre os pés %.2f, no ar %s, mãos à bola %.2f m, %s" % [
				at.distance_to(who.body.chest()), 1.15 * who.body.reach_scale + 0.85, at.y - who.body.position.y,
				who.body.airborne, float(snap.raw), who.name])
		_gaps[name] = list
		if _shots < 8:
			_shots += 1
			root.get_texture().get_image().save_png(_out.path_join("toque-%02d-%s.png" % [_shots, name]))
	if _time > _seconds:
		for name in _gaps:
			var list: Array = _gaps[name]
			var total := 0.0
			var top := 0.0
			var raw := 0.0
			var arm := 0.0
			var arm_top := 0.0
			for g in list:
				total += g[0]
				top = maxf(top, g[0])
				raw += g[1]
				arm += g[2]
				arm_top = maxf(arm_top, g[2])
			print("%-13s %3d toques · bola desenhada à palma: média %.3f m, maior %.3f m · mãos à bola real: média %.2f m · braço %.2f× (maior %.2f×)" % [name, list.size(), total / list.size(), top, raw / list.size(), arm / list.size(), arm_top])
		print("braço x corpo, pior folga %+.3f m (%s)" % [_arm[0], _arm[1]])
		quit(0)
		return true
	return false
