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
## Append --saque=pe or --saque=salto after the duration to stage that serve.
## Add --replay to replay the recorded serve impact using the regular renderer.
## Add --bloqueio to stage a ball entering an active block at the net.
## Add --aterrissagem-em-movimento for the same block with lateral velocity.
## Add --mergulho to capture a forward dive and the rise from the floor.
## Add --mergulho-lateral to stage a low ball during a lateral dive.
## Use --recuperacao-passe or --recuperacao-manchete to inspect the release.
## Add --replay-passe to replay the staged recovery.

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
var _pass_requested := false
var _pass_cpu := false
var _pass_bump := false
var _pass_replay := false
var _pass_clock := INF
var _pass_done := false
var _pass_previous := Vector3.INF
var _pass_step := 0.0
var _pass_samples := 0
var _pass_capture := false
var _attack_seat := -1
var _attack_started := -1.0
var _recovery_frames := [0.12, 0.16, 0.20, 0.30]
var _recovery_camera: Camera3D
var _serve_samples := 0
var _serve_peak_gap := 0.0
var _toss_frames := [0.04, 0.14, 0.30, 0.48]
var _serve_captured := false
var _serve_mode := ""
var _serve_forced := false
var _replay_requested := false
var _replay_started := false
var _replay_captured := false
var _serve_clock := INF
var _serve_seat := -1
var _block_requested := false
var _block_staged := false
var _landing_seen := false
var _landing_motion := false
var _landing_replay := false
var _landing_clock := INF
var _landing_capture_time := INF
var _landing_feet := {}
var _landing_drift := 0.0
var _landing_height := Vector2(INF, -INF)
var _landing_samples := 0
var _landing_support_captured := false
var _dive_requested := false
var _dive_lateral := false
var _dive_ball_sent := false
var _dive_contact := false
var _dive_staged := false
var _dive_frames := [0.15, 0.42, 0.68, 0.92]
var _dive_start := 0.0
var _dive_min_palm := INF

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://medir_volei_contatos"
	if args.size() > 1:
		_seconds = float(args[1])
	for arg in args:
		if arg.begins_with("--saque="):
			_serve_mode = arg.trim_prefix("--saque=")
	_pass_cpu = "--cpu-passe" in args
	_pass_bump = "--recuperacao-manchete" in args
	_pass_requested = "--recuperacao-passe" in args or _pass_bump
	_pass_replay = _pass_requested and "--replay-passe" in args
	_replay_requested = "--replay" in args
	_landing_replay = "--replay-aterrissagem" in args
	_landing_motion = "--aterrissagem-em-movimento" in args or _landing_replay
	_block_requested = "--bloqueio" in args or _landing_motion
	_dive_lateral = "--mergulho-lateral" in args
	_dive_requested = "--mergulho" in args or _dive_lateral
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 1, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)
	_recovery_camera = Camera3D.new()
	_recovery_camera.fov = 38.0
	root.add_child(_recovery_camera)

func _process(delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	if _pass_cpu and not _match.presenting and _match.phase_time >= 0.12:
		_sample_pass_recovery()
		if not is_finite(_pass_clock):
			quit(1)
			return true
		_measure_pass_cpu()
		quit(0)
		return true
	_time += delta
	if _pass_requested and not _match.presenting and _match.phase_time >= 0.12:
		_sample_pass_recovery()
	if _block_requested and not _block_staged and not _match.presenting and _match.phase_time >= 0.12:
		_block_staged = true
		_stage_block()
	if _block_staged and not _landing_seen:
		var blocker = _match.seat_by_id(_match.local_id)
		if not blocker.body.airborne and blocker.action == "land":
			_landing_seen = true
			_landing_clock = _match.referee.clock
			_landing_capture_time = _time
			var pose: Array = _match.view.pose_of(blocker)
			var velocity: Vector3 = blocker.body.velocity
			print("VOLEI_ATERRISSAGEM %s · %.3f m/s · clipe=%s fase=%.3f" % [
				"em movimento" if _landing_motion else "parada",
				Vector2(velocity.x, velocity.z).length(), pose[0], pose[1]])
			_capture_action(blocker, "bloqueio-aterrissagem")
	if _landing_seen and _time - _landing_capture_time <= 0.18 and not _match.replay.playing:
		_measure_landing_feet(_match.seat_by_id(_match.local_id))
		if not _landing_support_captured and _time - _landing_capture_time >= 0.10:
			_landing_support_captured = true
			_capture_action(_match.seat_by_id(_match.local_id), "bloqueio-aterrissagem-apoio")
	if _dive_requested and not _dive_staged and not _match.presenting and _match.phase_time >= 0.12:
		_dive_staged = true
		_dive_start = _time
		var diver = _match.seat_by_id(_match.local_id)
		_match.phase = _match.Phase.LIVE
		_match.ball.hold(Vector3(0, 8.0, 0))
		diver.body.position = Vector3(0.0, 0.0, _match.side(diver.team) * 5.0)
		var direction: Vector3 = diver.body.facing.rotated(Vector3.UP, PI * 0.5) if _dive_lateral else diver.body.facing
		diver.body.start_dive(direction, 1.8)
	if _dive_staged and not _dive_frames.is_empty():
		var diver = _match.seat_by_id(_match.local_id)
		if _dive_lateral and not _dive_ball_sent and _time - _dive_start >= 0.20:
			_dive_ball_sent = true
			var at: Vector3 = diver.body.position + diver.body.facing * 0.65 + Vector3.UP * 0.42
			_match.ball.hold(at)
			_match.ball.release(-diver.body.facing * 3.0)
			_match.referee.last_toucher = -1
			_match._dive_receives()
		if diver.body.diving > 0.0 or diver.body.down > 0.0:
			for side in [-1.0, 1.0]:
				var palm: Vector3 = diver.motion.palm_surface(side)[0]
				_dive_min_palm = minf(_dive_min_palm, palm.y)
		if _time - _dive_start >= _dive_frames[0]:
			_capture_action(diver, "mergulho-%03d" % roundi(_dive_frames.pop_front() * 1000.0))
	if _match.replay.playing and not _replay_started:
		_match._end_replay()
	if _landing_replay and not _replay_started and _match.referee.clock >= _landing_clock + 0.2:
		var blocker = _match.seat_by_id(_match.local_id)
		_match.replay.focus = blocker.body.position
		_replay_started = _match.replay.start(_landing_clock - 0.15, _match.referee.clock, 0.45)
		if _replay_started:
			_match.view.replay_started()
	if _landing_replay and _replay_started and not _replay_captured and _match.replay.playing:
		var blocker = _match.seat_by_id(_match.local_id)
		var frame: Dictionary = _match.replay.current()
		var pose: Dictionary = frame.seats[_match.seats.find(blocker)]
		if pose.clip == "land" and pose.grounded:
			_replay_captured = true
			print("VOLEI_REPLAY_ATERRISSAGEM fase=%.3f" % pose.phase)
			_capture_action(blocker, "bloqueio-aterrissagem-replay")
	if _pass_replay and _pass_done and not _replay_started:
		var setter = _match.seat_by_id(_match.local_id)
		_match.replay.focus = setter.body.position
		_replay_started = _match.replay.start(_pass_clock - 0.08, _match.referee.clock, 0.45)
		if _replay_started:
			_match.view.replay_started()
	if _pass_replay and _replay_started and not _replay_captured and _match.replay.playing and _match.replay.time() >= _pass_clock + 0.24:
		_replay_captured = true
		_capture_action(_match.seat_by_id(_match.local_id), "passe-recuperacao-replay")
	if _replay_requested and not _replay_started and _match.referee.clock >= _serve_clock + 0.28:
		_match.replay.focus = _match.seat_by_id(_serve_seat).contact.get("at", _match.ball.position)
		_replay_started = _match.replay.start(_serve_clock - 0.40, _match.referee.clock, 0.45)
		if _replay_started:
			_match.view.replay_started()
	if _replay_started and not _replay_captured and _match.replay.playing and _match.replay.time() >= _serve_clock:
		_replay_captured = true
		_capture_serve(_match.seat_by_id(_serve_seat), "replay")
	if _match.phase == _match.Phase.SERVE_PREP:
		var server = _match.seat_by_id(_match.referee.server_of(_match.referee.serving_team))
		if server != null and server.motion != null and server.motion.experimental_skeleton != null:
			var palm: Vector3 = server.motion.palm_surface(-ANIMATOR.HIT_SIDE)[0]
			var gap := absf(palm.distance_to(_match.ball.position) - _match.ball.radius())
			_serve_samples += 1
			_serve_peak_gap = maxf(_serve_peak_gap, gap)
		if _serve_mode in ["pe", "salto"] and not _serve_forced and not _match.presenting and _match.phase_time >= 0.12:
			_serve_forced = true
			server.controller = "bot"
			var jumping := _serve_mode == "salto"
			_match._bot_serve = {"jump": jumping, "floater": false, "power": 0.8,
				"target": Vector3(0, 0, -_match.side(server.team) * 5.0)}
			_match._toss(server, 12.0 if jumping else 7.0, Vector3.ZERO)
	if _match.phase == _match.Phase.TOSSED and not _toss_frames.is_empty() and _match.phase_time >= _toss_frames[0]:
		var server = _match.seat_by_id(_match.referee.server_of(_match.referee.serving_team))
		_capture_serve(server, "lancamento-%03d" % roundi(_toss_frames.pop_front() * 1000.0))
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
		if bool(snap.get("serve", false)):
			name = "saque-salto" if bool(snap.get("serve_airborne", false)) else "saque-pe"
		var list: Array = _gaps.get(name, [])
		var who = _match.seat_by_id(int(snap.seat))
		if _dive_lateral and not _dive_contact and who.id == _match.local_id and who.body.diving > 0.0 and int(snap.kind) == 0:
			_dive_contact = true
			_capture_action(who, "mergulho-contato")
		if name.begins_with("saque") and not _serve_captured:
			_serve_captured = true
			_serve_clock = float(snap.clock)
			_serve_seat = who.id
			_capture_serve(who, "contato")
		if name == "bloqueio" and _block_requested and not _gaps.has(name):
			_capture_action(who, "bloqueio-contato")
		var length := 0.0
		if who.motion != null:
			for side in [-1.0, 1.0]:
				length = maxf(length, who.motion.arm_stretch(side) * who.motion.arm_length_scale())
		list.append([float(snap.gap), float(snap.raw), length, float(snap.physical_gap),
			float(snap.travel_since_impact), float(snap.get("rendered_offset", snap.raw))])
		if int(snap.kind) == 2 and _debug < 6:
			if _attack_seat < 0:
				_attack_seat = who.id
				_attack_started = _time
			_debug += 1
			var at: Vector3 = who.contact.at
			print("ataque: bola ao peito %.2f m (alcance %.2f), altura da bola sobre os pés %.2f, no ar %s, folga física %.2f m, %s" % [
				at.distance_to(who.body.chest()), 1.15 * who.body.reach_scale + 0.85, at.y - who.body.position.y,
				who.body.airborne, float(snap.physical_gap), who.name])
		_gaps[name] = list
		if _shots < 8:
			_shots += 1
			root.get_texture().get_image().save_png(_out.path_join("toque-%02d-%s.png" % [_shots, name]))
	if _attack_seat >= 0 and not _recovery_frames.is_empty() and _time - _attack_started >= _recovery_frames[0]:
		var at: float = _recovery_frames.pop_front()
		var attacker = _match.seat_by_id(_attack_seat)
		var target: Vector3 = attacker.body.position + Vector3.UP * 0.88
		_recovery_camera.look_at_from_position(target + Vector3(2.5, 0.4, _match.side(attacker.team) * -1.6), target)
		_recovery_camera.make_current()
		RenderingServer.frame_post_draw.connect(_capture_recovery.bind(at, _time - _attack_started), CONNECT_ONE_SHOT)
	if _time > _seconds:
		print("saque em preparação: %d amostras, maior folga à palma %.3f m" % [_serve_samples, _serve_peak_gap])
		for name in _gaps:
			var list: Array = _gaps[name]
			var total := 0.0
			var top := 0.0
			var raw := 0.0
			var arm := 0.0
			var arm_top := 0.0
			var physical := 0.0
			var travel := 0.0
			var rendered_peak := 0.0
			for g in list:
				total += g[0]
				top = maxf(top, g[0])
				raw += g[1]
				arm += g[2]
				arm_top = maxf(arm_top, g[2])
				physical += g[3]
				travel += g[4]
				rendered_peak = maxf(rendered_peak, g[5])
			print("%-13s %3d toques · folga desenhada média %.3f m (máx %.3f) · folga física média %.3f m · deslocamento visual médio %.3f m · braço %.2f× (máx %.2f×)" % [name, list.size(), total / list.size(), top, physical / list.size(), raw / list.size(), arm / list.size(), arm_top])
			print("%s · avanço físico antes de desenhar: média %.3f m · deslocamento final na tela: máx %.3f m" % [name, travel / list.size(), rendered_peak])
		print("braço x corpo, pior folga %+.3f m (%s)" % [_arm[0], _arm[1]])
		var found := _serve_mode.is_empty() or _gaps.has("saque-" + _serve_mode)
		if _landing_replay:
			found = found and _replay_captured
		if _block_requested:
			print("VOLEI_APOIO %d quadros · deslocamento horizontal máximo %.3f m · altura relativa de %+.3f a %+.3f m" % [_landing_samples, _landing_drift, _landing_height.x, _landing_height.y])
			found = found and _gaps.has("bloqueio") and _landing_seen and _landing_samples > 0
		if _dive_requested:
			print("mergulho: altura mínima da palma %.3f m" % _dive_min_palm)
			found = found and _dive_frames.is_empty() and is_finite(_dive_min_palm)
			if _dive_lateral:
				print("mergulho lateral: contato=%s" % _dive_contact)
				found = found and _dive_contact
		if _replay_requested:
			print("saque em replay: quadro do impacto capturado=%s" % _replay_captured)
			found = found and _replay_captured
		if _pass_requested:
			print("VOLEI_RECUPERACAO_PASSE amostras=%d passo máximo=%.3f m" % [_pass_samples, _pass_step])
			found = found and _gaps.has("manchete" if _pass_bump else "levantamento") and _pass_samples >= 5 and _pass_step < 0.20 and (not _pass_replay or _replay_captured)
		if not found:
			push_error("A captura ou a medição solicitada não passou.")
		quit(0 if found else 1)
		return true
	return false

func _measure_landing_feet(blocker) -> void:
	var rig: Skeleton3D = blocker.motion.experimental_skeleton
	if rig == null:
		return
	_landing_samples += 1
	for name in ["Foot.L", "Foot.R"]:
		var bone := rig.find_bone(name)
		var ankle := rig.to_global(rig.get_bone_global_pose(bone).origin)
		var plane := Vector2(ankle.x, ankle.z)
		if not _landing_feet.has(name):
			_landing_feet[name] = plane
		_landing_drift = maxf(_landing_drift, plane.distance_to(_landing_feet[name]))
		var rest_y: float = rig.to_global(rig.get_bone_global_rest(bone).origin).y - blocker.node.position.y
		_landing_height.x = minf(_landing_height.x, ankle.y - rest_y)
		_landing_height.y = maxf(_landing_height.y, ankle.y - rest_y)

func _stage_block() -> void:
	var blocker = _match.seat_by_id(_match.local_id)
	var side: float = _match.side(blocker.team)
	blocker.body.position = Vector3(0.0, 1.0, side * 0.8)
	blocker.body.airborne = true
	blocker.body.velocity = Vector3(4.0, 0.0, 0.0) if _landing_motion else Vector3.ZERO
	blocker.body.blocking = true
	blocker.body.block_time = 0.45
	blocker.body.block_cooldown = 0.0
	_match.phase = _match.Phase.LIVE
	_match.referee.last_team = 1 - blocker.team
	var at: Vector3 = blocker.body.block_center(-side)
	at.y = maxf(at.y, _match.net_height + _match.ball.radius())
	_match.ball.hold(at)
	_match.ball.release(Vector3(0.0, -0.2, side * 10.0))
	_match._blocks()

func _capture_serve(server, name: String) -> void:
	await _capture_action(server, "saque-" + name)

func _capture_action(server, name: String) -> void:
	var target: Vector3 = server.body.position + Vector3.UP * 1.25
	var offset := Vector3(4.2, 0.8, _match.side(server.team) * -3.0)
	if name.begins_with("bloqueio-aterrissagem"):
		target = server.node.position + Vector3.UP * 0.85
		offset = Vector3(2.4, 1.15, signf(server.node.position.z) * 2.7)
	elif name.begins_with("mergulho"):
		target = server.body.position + Vector3.UP * 0.45
		offset = Vector3(3.1, 0.85, _match.side(server.team) * 1.2)
	else:
		target.y += clampf((_match.ball.position.y - target.y) * 0.45, 0.0, 1.4)
	_recovery_camera.look_at_from_position(target + offset, target)
	_recovery_camera.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	_match.camera.make_current()

func _capture_recovery(at: float, elapsed: float) -> void:
	var file := _out.path_join("ataque-recuperacao-%03d.png" % roundi(at * 1000.0))
	if root.get_texture().get_image().save_png(file) == OK:
		print("ataque: recuperação capturada em %.3f s" % elapsed)
	_match.camera.make_current()

func _sample_pass_recovery() -> void:
	if _pass_done:
		return
	var setter = _match.seat_by_id(_match.local_id)
	if not is_finite(_pass_clock):
		_match.phase = _match.Phase.LIVE
		_match.referee.last_team = 1 - setter.team
		setter.body.position = Vector3(0, 0, _match.side(setter.team) * 4.0)
		var position: Vector3 = setter.body.position + Vector3.UP * (0.82 if _pass_bump else 1.55) + Vector3.FORWARD * _match.side(setter.team) * 0.3
		_match.ball.hold(position)
		_match.ball.release(Vector3.DOWN * 2.0)
		if _match._do_touch(setter, ANIMATOR.KIND.BUMP if _pass_bump else ANIMATOR.KIND.SET, 0.6, Vector3(0, 0, _match.side(setter.team) * 2.0)) and not setter.contact.is_empty():
			_pass_clock = setter.contact.clock
		return
	var since: float = _match.referee.clock - _pass_clock
	var recovery_end: float = ANIMATOR.PASS_RECOVERY_END if _pass_bump else ANIMATOR.PASS_TRACKING_END
	if since > recovery_end + 0.04:
		_pass_done = true
	if _pass_done or _match.replay.playing or since < 0.15:
		return
	var palm: Vector3 = setter.node.to_local(setter.motion.palm_surface(1.0)[0])
	if _pass_previous.is_finite():
		var step := palm.distance_to(_pass_previous)
		if step > 0.20:
			print("VOLEI_PASSO ", since, " ", step, " ", setter.contact, " ", setter.action)
		_pass_step = maxf(_pass_step, step)
	_pass_previous = palm
	_pass_samples += 1
	if not _pass_capture and since >= 0.24:
		_pass_capture = true
		_capture_action(setter, "manchete-recuperacao" if _pass_bump else "levantamento-recuperacao")
## Times the six athlete pose updates with the same clock on every cycle.
func _measure_pass_cpu() -> void:
	const DT := 1.0 / 60.0
	const WARMUP := 6
	const CYCLES := 24
	var setter = _match.seat_by_id(_match.local_id)
	var samples := {"contato": PackedFloat64Array(), "recuperacao": PackedFloat64Array(), "rastreamento": PackedFloat64Array()}
	for cycle in WARMUP + CYCLES:
		var contact_clock := _pass_clock + cycle
		setter.contact.clock = contact_clock
		for frame in 37:
			var phase := frame * DT
			_match.referee.clock = contact_clock + phase
			setter.action_time = phase
			var begin := Time.get_ticks_usec()
			_match.view._place_athletes(DT)
			var elapsed := Time.get_ticks_usec() - begin
			if cycle >= WARMUP:
				var stage := "contato" if phase < 0.16 else ("recuperacao" if phase < 0.36 else "rastreamento")
				samples[stage].push_back(float(elapsed))
	for stage in samples:
		var values: PackedFloat64Array = samples[stage]
		values.sort()
		var total := 0.0
		for sample in values:
			total += sample
		print("VOLEI_CPU %s · %d atletas · %d amostras · média %.3f ms · p95 %.3f ms" % [
			stage, _match.seats.size(), values.size(), total / values.size() / 1000.0, values[int(values.size() * 0.95)] / 1000.0])
