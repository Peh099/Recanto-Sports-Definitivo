extends SceneTree
## QA of futebol on LAN (game/soccer/LAN.md): run two Godot processes on this
## computer, the host and a guest. The guest joins, marks Pronto and plays its
## athlete from a scripted input (runs toward the host's goal, sprinting,
## pressing pass); the host starts a 3x3 and checks that the guest's athlete
## obeyed, the guest checks that snapshots arrive and follow the host's clock
## and score. Then the guest leaves and the host checks a bot took over.
##
##   godot --headless --path . -s res://tools/verificar_futebol_lan.gd -- --papel=anfitriao
##   godot --path . --resolution 1600x900 -s res://tools/verificar_futebol_lan.gd -- --papel=convidado [pasta-de-capturas]
##
## With --caos (both processes) the match is Futebol Caos: the host gives the
## guest's athlete two powers, the guest presses Poder 1 over the network,
## the host checks it was used and the guest that the powers reached it.
##
## Prints VERIFICAR_FUTEBOL_LAN_OK or _FALHOU (exit code 0 / 1).

const BACKUP := "user://atleta_inventario.verificar_futebol_lan_%s.cfg"
const DRIBBLE_SEED := 4.37
var _role := ""
var _out := ""
var _feint := false
var _slide := false
var _kneel := false
var _chaos := false

func _initialize() -> void:
	_kneel = "--comemoracao" in OS.get_cmdline_user_args()
	_feint = "--finta" in OS.get_cmdline_user_args()
	_slide = "--carrinho" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--papel="):
			_role = arg.trim_prefix("--papel=")
		elif arg == "--caos":
			_chaos = true
		elif not arg.begins_with("--"):
			_out = arg
	if DisplayServer.get_name() != "headless":
		load("res://tools/janela_oculta.gd").hide_window()
	load("res://tools/save_seguro.gd").protect(self, BACKUP % _role, 110.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func _shot(name: String) -> void:
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _end(ok: bool, why: String) -> void:
	print("VERIFICAR_FUTEBOL_LAN_%s %s: %s" % ["OK" if ok else "FALHOU", _role, why])
	load("res://tools/save_seguro.gd").restore(BACKUP % _role)
	quit(0 if ok else 1)

func _run() -> void:
	var config := root.get_node("GameConfig")
	if _role == "anfitriao":
		config.set_meta("futebol_settings", {"size": 3, "mode": "tempo", "duration": 300, "roster": [["Luis", "Aleatório", "Você"], ["Marcos", "Aleatório", "Aleatório"]], "chaos": _chaos})
		config.set_meta("futebol_lan", {"network": "host"})
	elif _role == "convidado":
		config.set_meta("futebol_lan", {"network": "join", "address": "127.0.0.1"})
		await _wait(1.5)
	else:
		_end(false, "use --papel=anfitriao ou --papel=convidado")
		return
	change_scene_to_file("res://game/soccer/lan_futebol.tscn")
	await _wait(0.5)
	var session := current_scene
	if _role == "anfitriao":
		await _host(session)
	else:
		await _guest(session)

func _host(session: Node) -> void:
	var waited := 0.0
	while waited < 25.0:
		var guests: Array = session.players.keys().filter(func(id): return int(id) != 1)
		if guests.size() == 1 and bool(session.players[guests[0]].ready):
			break
		await _wait(0.25)
		waited += 0.25
	if session.players.size() != 2:
		_end(false, "o convidado não entrou")
		return
	var guest_id: int = session.players.keys().filter(func(id): return int(id) != 1)[0]
	var guest_seat := int(session.players[guest_id].seat)
	session._host_start()
	await _wait(1.0)
	var court: Node = session.court
	if court == null:
		_end(false, "a partida não começou")
		return
	# Skip the presentation on the host (the guest's stays on screen).
	court.presenting = false
	if _kneel:
		await _wait(7.0)
		var scorer = court.athletes[court.local_seat]
		var previous_score: int = court.score[scorer.team]
		court.last_kicker = scorer.index
		court._in_net = 1.0 if scorer.team == 0 else -1.0
		court.ball.position = Vector3(court._in_net * (court.HALF_LENGTH + 0.5), court.BALL_R, 0)
		court._check_goal()
		scorer.celebrate_clip = "fut_comemora_joelho"
		if court.score[scorer.team] != previous_score + 1 or scorer.celebration_left <= 0.0:
			_end(false, "gol não iniciou comemoração")
			return
		await _wait(3.0)
		_end(true, "gol processado e comemoração enviada")
		return
	if _chaos:
		court.athletes[guest_seat].powers = ["raio", "gelo"]
	var names: Array = court.athletes.map(func(a): return a.name)
	print("FUTEBOL LAN atletas %s · vaga do convidado %d" % [names, guest_seat])
	var bots: Array = names.filter(func(n): return n != names[court.local_seat] and n != names[guest_seat])
	var friends_only: bool = bots.all(func(n): return preload("res://game/soccer/regras_futebol.gd").BOTS.has(n))
	var start_x: float = court.athletes[guest_seat].node.position.x
	var waited_move := 0.0
	var staged_dribble := false
	while start_x - court.athletes[guest_seat].node.position.x < 3.0 and waited_move < 15.0:
		await _wait(0.25)
		waited_move += 0.25
		if not staged_dribble and start_x - court.athletes[guest_seat].node.position.x > 0.35:
			var carrier = court.athletes[guest_seat]
			# A nonzero phase shows that the guest actually got the host's value.
			carrier.touch = DRIBBLE_SEED
			court.owner_index = carrier.index
			court.ball.position = carrier.node.position + carrier.facing * 0.42 + Vector3.UP * court.BALL_R
			if _feint:
				var challenger = court.athletes[court.local_seat]
				challenger.node.global_position = carrier.node.to_global(Vector3.LEFT * 0.6)
				carrier.anim_t = 0.0
				carrier.pending.clear()
				court._show_feint(carrier, challenger)
			staged_dribble = true
	var guest_athlete: int = int(court.controllers.get(guest_seat, guest_seat))
	var moved: float = start_x - court.athletes[guest_seat].node.position.x
	print("FUTEBOL LAN convidado andou %.1f m para o gol da casa; controla %d; passes %d" % [moved, guest_athlete, court.stats.passes])
	# Exercise an authoritative kick even when the guest never gains possession.
	var passer = court.athletes[court.local_seat]
	if _slide:
		var carrier = court.athletes[guest_seat]
		var from: Vector3 = passer.node.position
		passer.facing = Vector3.RIGHT
		passer.intent = Vector3.RIGHT
		passer.tackle_cool = 0.0
		passer.stamina = 1.0
		carrier.node.position = from + Vector3(0.66, 0, 0.20)
		court.owner_index = carrier.index
		court.ball.position = from + Vector3(0.55, court.BALL_R, 0.18)
		var random_state: int = court._rng.state
		while true:
			var trial_state: int = court._rng.state
			if court._rng.randf() < 0.30:
				court._rng.state = trial_state
				break
		court._tackle(passer)
		court._tackle_contact(passer)
		court._rng.state = random_state
		if court.owner_index >= 0 or passer.anim != "fut_carrinho":
			_end(false, "o anfitrião não desarmou o portador")
			return
		await _wait(0.35)
	court.owner_index = passer.index
	court._kick(passer, Vector3.RIGHT * 12.0 + Vector3.UP * 1.2, false)
	var waited_leave := 0.0
	while court.controllers.has(guest_seat) and waited_leave < 20.0:
		await _wait(0.25)
		waited_leave += 0.25
	var bot_took_over: bool = not court.controllers.has(guest_seat) and not court.athletes[guest_seat].human
	print("FUTEBOL LAN depois da saída: controles %s" % [court.controllers])
	# Caos: the guest's Poder 1 (raio) was used on the host, gelo left.
	var remote_power: bool = not _chaos or (court.chaos and court.stats.poderes > 0 and not court.athletes[guest_seat].powers.is_empty() \
		and court.athletes[guest_seat].powers[0] == "gelo")
	var ok: bool = friends_only and court.athletes[guest_seat].name != "" and moved > 3.0 and bot_took_over and remote_power
	_end(ok, "bots amigos %s · convidado andou %.1f m · bot assumiu %s · poder do convidado %s" % [friends_only, moved, bot_took_over, remote_power])

func _guest(session: Node) -> void:
	var waited := 0.0
	while not session.connected and waited < 10.0:
		await _wait(0.25)
		waited += 0.25
	await _wait(0.8)
	await _shot("lan_sala_convidado")
	session._toggle_ready()
	waited = 0.0
	while session.court == null and waited < 15.0:
		await _wait(0.25)
		waited += 0.25
	if session.court == null:
		_end(false, "a partida não chegou")
		return
	var court: Node = session.court
	await _wait(1.2)
	await _shot("lan_apresentacao_convidado")
	waited = 0.0
	while court.presenting and waited < 12.0:
		await _wait(0.25)
		waited += 0.25
	if _kneel:
		await _check_remote_kneel(court)
		return
	# Run toward the home goal (-x), sprinting, pressing pass now and then.
	var t := 0.0
	var clock_start := -1.0
	var saw_pass := false
	var saw_chaos := not _chaos
	var dribble_start := -1.0
	var dribble_advance := 0.0
	var captured_dribble := false
	var saw_feint := false
	var saw_slide := false
	while t < 4.0:
		session.test_input = {"x": -1.0, "z": 0.0, "sprint": true, "pass": dribble_advance > 0.25 and int(t * 2.0) % 2 == 1,
			"power1": _chaos and t > 0.5 and t < 0.8}
		await _wait(0.1)
		t += 0.1
		saw_pass = saw_pass or _sees_pass(court)
		saw_chaos = saw_chaos or (court.chaos and court.athletes.any(func(a): return not a.powers.is_empty()))
		if _slide and not saw_slide and court.owner_index < 0:
			for athlete in court.athletes:
				if athlete.anim == "fut_carrinho" and athlete.anim_t > 0.0:
					var phase: float = 1.0 - athlete.anim_t / athlete.anim_len
					if phase >= 0.19 and phase <= 0.60:
						saw_slide = true
						print("FUTEBOL_LAN_CARRINHO fase=", phase, " posse=", court.owner_index)
						await _shot("lan_carrinho_convidado")
						break
		if _feint and not saw_feint:
			var carrier = court.athletes[court.local_seat]
			if carrier.anim == "fut_finta_r" and carrier.anim_t > 0.0 and carrier.anim_t < carrier.anim_len:
				saw_feint = true
				print("FUTEBOL_LAN_FINTA lado=", carrier.anim, " fase=", 1.0 - carrier.anim_t / carrier.anim_len)
				await _shot("lan_finta_convidado")
		if court.owner_index == court.local_seat:
			var touch: float = court.athletes[court.local_seat].touch
			if dribble_start < 0.0 and touch >= DRIBBLE_SEED:
				dribble_start = touch
			if dribble_start >= 0.0:
				dribble_advance = maxf(dribble_advance, touch - dribble_start)
				if not captured_dribble and dribble_advance > 0.25:
					captured_dribble = true
					await _shot("lan_conducao_convidado")
		if clock_start < 0.0 and session.snapshots_received > 0:
			clock_start = float(court.match_seconds)
	for frame in 60:
		if saw_pass:
			break
		await physics_frame
		saw_pass = _sees_pass(court)
	await _shot("lan_jogo_convidado")
	var snapshots: int = session.snapshots_received
	var clock_ran: bool = clock_start > 0.0 and float(court.match_seconds) < clock_start
	print("FUTEBOL LAN convidado: %d estados recebidos, relógio %.1f → %.1f, placar %s, você é %d (%s)" % [
		snapshots, clock_start, court.match_seconds, court.score, court.local_seat, court.athletes[court.local_seat].name])
	session.test_input = {}
	var ok: bool = snapshots > 40 and clock_ran and court.athletes[court.local_seat].own and saw_pass and dribble_advance > 0.25 and saw_chaos
	if _feint:
		ok = ok and saw_feint
	if _slide:
		ok = ok and saw_slide
	_end(ok, "%d estados · relógio andou %s · passe %s · avanço do ciclo %.2f · caos chegou %s" %
		[snapshots, clock_ran, saw_pass, dribble_advance, saw_chaos])

func _check_remote_kneel(court: Node) -> void:
	var early := INF
	var lowered := INF
	var recovered := INF
	for frame in 900:
		await physics_frame
		for athlete in court.athletes:
			if athlete.own or athlete.celebrate_clip != "fut_comemora_joelho" or athlete.celebration_left <= 0.0:
				continue
			var elapsed: float = court.celebration_time - athlete.celebration_left
			var skeleton: Skeleton3D = athlete.motion.experimental_skeleton
			var hip := skeleton.find_bone("Hips")
			var height: float = skeleton.to_global(skeleton.get_bone_global_pose(hip).origin).y - athlete.node.global_position.y
			if elapsed < 0.16:
				early = minf(early, height)
			elif elapsed > 0.65 and elapsed < 1.1 and is_inf(lowered):
				lowered = height
				await _shot("lan_comemoracao_joelhos")
			elif elapsed > 1.9:
				recovered = minf(recovered, height)
		if is_finite(recovered) and is_finite(lowered):
			break
	var ok := is_finite(early) and early - lowered > 0.12 and absf(recovered - early) < 0.12
	_end(ok, "altura do quadril no convidado: início %.3f, joelhos %.3f, recuperação %.3f" % [early, lowered, recovered])

func _sees_pass(court: Node) -> bool:
	for athlete in court.athletes:
		if athlete.anim == "fut_passe" and athlete.anim_t > 0.0:
			return true
	return false

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP % _role)
