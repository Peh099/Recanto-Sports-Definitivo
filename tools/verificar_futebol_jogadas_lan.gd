extends Node
## QA of the futebol plays over a real LAN connection (two processes on this
## computer, run as a scene so the autoloads load): Futebol Caos on the
## Praia do Recanto pitch, 3 × 3. The guest
##   1. uses the Trave Maluca (Poder 1): the host widens the guest's rival
##      goal and narrows its own; the guest sees the sizes and the frames;
##   2. holds pass with the ball and lets go: the host plays a lofted pass;
##   3. shoots, then holds a key: the host puts spin on the shot.
##   godot4 --headless --path . res://tools/verificar_futebol_jogadas_lan.tscn -- --papel=anfitriao --porta=17950
##   godot4 --headless --path . res://tools/verificar_futebol_jogadas_lan.tscn -- --papel=convidado --porta=17950
## Prints VERIFICAR_FUTEBOL_JOGADAS {...} (exit 0 when every check passed).

var role := "anfitriao"
var port := 17950
var checks := {}
var session: Node

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--papel="):
			role = arg.get_slice("=", 1)
		elif arg.begins_with("--porta="):
			port = int(arg.get_slice("=", 1))
	_run.call_deferred()

func _until(condition: Callable, seconds := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return false

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _finish() -> void:
	var ok := not checks.is_empty() and checks.values().all(func(v): return v == true)
	print("VERIFICAR_FUTEBOL_JOGADAS ", JSON.stringify({"papel": role, "ok": ok, "checks": checks}))
	get_tree().quit(0 if ok else 1)

func _run() -> void:
	AppData.boot_succeeded()
	var config := get_tree().root.get_node("GameConfig")
	var host := role == "anfitriao"
	config.set_meta("futebol_settings", {"size": 3, "mode": "tempo", "duration": 300, "chaos": true, "map": 1,
		"roster": [["Luis", "Aleatório", "Você"], ["Marcos", "Aleatório", "Aleatório"]]})
	config.set_meta("futebol_lan", {"network": "host" if host else "join", "address": "127.0.0.1", "port": port})
	if not host:
		await _wait(1.5)
	session = load("res://game/soccer/lan_futebol.tscn").instantiate()
	get_tree().root.add_child(session)
	if host:
		await _host()
	else:
		await _guest()
	_finish()

## Keeps the other athletes still so nobody takes the guest's ball.
func _freeze_others(court: Node, keep: int) -> void:
	for a in court.athletes:
		if a.index != keep:
			a.stun = 3.0
			a.velocity = Vector3.ZERO

func _host() -> void:
	checks.lobby = await _until(func(): return session.players.size() == 2 and session.players.values().all(func(p): return p.ready), 25.0)
	if not checks.lobby:
		return
	var guest_id: int = session.players.keys().filter(func(id): return int(id) != 1)[0]
	var seat := int(session.players[guest_id].seat)
	session._host_start()
	checks.started = await _until(func(): return session.court != null and session.court.state == "play", 15.0)
	if not checks.started:
		return
	var court: Node = session.court
	court.presenting = false
	var guest = court.athletes[seat]
	# 1. Trave Maluca.
	guest.powers = ["trave"]
	checks.trave_host = await _until(func(): return float(court.goal_size[1 - guest.team]) > 1.2 and float(court.goal_size[guest.team]) < 0.8, 10.0)
	# 2. Lofted pass.
	var lofted_before := int(court.stats.passes_altos)
	_freeze_others(court, guest.index)
	court.ball.position = guest.node.position + guest.facing * 0.5 + Vector3.UP * court.BALL_R
	court._grab(guest)
	checks.passe_alto = await _until(func(): return int(court.stats.passes_altos) > lofted_before, 10.0)
	await _wait(1.5)
	# 3. Spin on a shot (with the athlete the guest plays now: a pass hands
	# control to the receiver).
	guest = court.athletes[int(court.controllers.get(seat, seat))]
	_freeze_others(court, guest.index)
	court.ball.position = guest.node.position + guest.facing * 0.5 + Vector3.UP * court.BALL_R
	court.ball_velocity = Vector3.ZERO
	court._grab(guest)
	var spun := 0.0
	var end := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < end and spun < 1.0:
		spun = maxf(spun, court.ball_spin.length())
		await get_tree().process_frame
	checks.chute_efeito = spun >= 1.0
	await _wait(2.0)

func _guest() -> void:
	checks.entrou = await _until(func(): return session.players.has(session.api.get_unique_id()), 20.0)
	if not checks.entrou:
		return
	session._toggle_ready()
	checks.partida = await _until(func(): return session.court != null and session.snapshots_received > 5, 25.0)
	if not checks.partida:
		return
	var court: Node = session.court
	checks.mapa_praia = String(court.pitch.get("nome", "")) == "Praia do Recanto"
	var me: int = int(court.controllers.get(court.local_seat, court.local_seat))
	# 1. Trave Maluca: press Poder 1 once it arrived.
	checks.poder_chegou = await _until(func(): return "trave" in court.athletes[me].powers, 15.0)
	session.test_input = {"power1": true}
	await _wait(0.3)
	session.test_input = {}
	var team: int = court.athletes[me].team
	checks.trave_convidado = await _until(func(): return float(court.goal_size[1 - team]) > 1.2 and float(court.goal_size[team]) < 0.8, 10.0)
	checks.trave_desenhada = await _until(func(): return float(court._goal_drawn[1 - team]) > 1.2, 5.0)
	# 2. Ball at my feet: hold pass, let go.
	checks.bola_1 = await _until(func(): return court.owner_index == me, 10.0)
	session.test_input = {"pass": true}
	await _wait(0.45)
	session.test_input = {"x": 0.0, "z": 0.0}
	await _wait(1.0)
	# 3. Ball again: shoot, then hold D (+x is ahead for team 0; use the screen's side key).
	checks.bola_2 = await _until(func(): return court.owner_index == int(court.controllers.get(court.local_seat, court.local_seat)), 10.0)
	session.test_input = {"shoot": true}
	await _wait(0.3)
	# Let go with no key (the shot goes the way he faces), then bend it.
	session.test_input = {"x": 0.0, "z": 0.0}
	await _wait(0.1)
	session.test_input = {"z": 1.0}
	await _wait(0.7)
	session.test_input = {}
	await _wait(1.0)
