extends SceneTree
## Run two instances with -- anfitriao and -- convidado [pasta-de-capturas].
## Add --passe, --rebote or --enterrada to both instances to select the scenario.
## --caos [--quadra=basketball|jungle|space]: a 2 × 2 Basquete Caos match
## (design/gdd/basquete-caos.md, fase 3): the guest asks for a Meteoro and
## times it (≤ 150 ms until its own screen shows it), and after 40 s both
## computers must have had the same cards, the same court events and the
## same score.

const BACKUP := "user://atleta_inventario.verificar_basquete_lan_%s.cfg"

var _role: String
var _out: String
var _session: Node
var _pass := false
var _rebound := false
var _dunk := false
var _caos := false
var _arena := "basketball"
const CAOS_SECONDS := 40.0
const CAOS_FILE := "user://verificar_basquete_caos_lan.json"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_role = args[0] if not args.is_empty() else ""
	_pass = "--passe" in args
	_rebound = "--rebote" in args
	_dunk = "--enterrada" in args
	_caos = "--caos" in args
	for arg in args:
		if arg.begins_with("--quadra="):
			_arena = arg.trim_prefix("--quadra=")
	for arg in args.slice(1):
		if not arg.begins_with("--"):
			_out = arg
	if _role not in ["anfitriao", "convidado"]:
		quit(1)
		return
	if DisplayServer.get_name() != "headless":
		load("res://tools/janela_oculta.gd").hide_window()
	load("res://tools/save_seguro.gd").protect(self, BACKUP % _role, 90.0 if _caos else 45.0)
	_run.call_deferred()

func _run() -> void:
	var host := _role == "anfitriao"
	var config := {
		"network": "host" if host else "join", "address": "127.0.0.1",
		"size": 2 if _pass else 1, "home": 2 if _pass else 1,
		"away": 0 if _pass else 1, "teams": [0, 0, 1, 1] if _pass else [0, 1], "duration": 180,
	}
	if _caos:
		config.merge({"size": 2, "home": 1, "away": 1, "teams": [0, 0, 1, 1], "duration": 0, "chaos": true,
			"bots": ["Automático", "Automático", "Automático", "Automático"],
			"scene": "res://game/basketball/%s.tscn" % _arena}, true)
		if host and FileAccess.file_exists(CAOS_FILE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(CAOS_FILE))
	root.get_node("GameConfig").set_meta("basketball_settings", config)
	_session = load("res://game/basketball/basketball_session.tscn").instantiate()
	root.add_child(_session)
	if host:
		for frame in 900:
			if not _session.seats.is_empty():
				break
			await physics_frame
		if _session.seats.is_empty():
			_finish(false, "convidado ausente")
			return
		await _session._host_start()
	for frame in 900:
		if is_instance_valid(_session.court):
			break
		await physics_frame
	var court: Node = _session.court
	if court == null:
		_finish(false, "quadra ausente")
		return
	if _caos and host:
		await _host_caos(court)
	elif _caos:
		await _observe_caos(court)
	elif _dunk and host:
		await _host_dunk(court)
	elif _dunk:
		await _observe_dunk(court)
	elif _rebound and host:
		await _host_rebound(court)
	elif _rebound:
		await _observe_rebound(court)
	elif _pass and host:
		await _host_pass(court)
	elif _pass:
		await _observe_pass(court)
	elif host:
		await _host_shot(court)
	else:
		await _observe_shot(court)

## The host plays the Caos match, hands the guest the ball with a full meter
## at 14 s, freezes at CAOS_SECONDS and writes what it had.
func _host_caos(court: Node) -> void:
	if court.chaos == null:
		_finish(false, "o Caos não ligou no anfitrião")
		return
	var guest: int = _session.seats.values()[0]
	var time := 0.0
	var staged := false
	var next_card := 8.0
	while time < CAOS_SECONDS:
		await physics_frame
		if court.presenting:
			continue
		time += 1.0 / 60.0
		court.pause_menu.set_open(false)
		for i in court.stamina.size():
			court.stamina[i] = 1.0
		var events = court.chaos.events
		if events != null and events.kind == "" and events._wait > 3.0:
			events._wait = 3.0
		if time >= next_card:
			next_card += 8.0
			court.chaos._card_pending = true
		if not staged and time >= 14.0:
			staged = true
			var rim: Vector3 = court._hoop(court._team(guest))
			court.opening_tip = false
			court.basket_display_left = 0.0
			court._take(guest, true)
			court.possession_guard = 3.0
			court.roster[guest].position = Vector3(0.5, 0.0, rim.z - signf(rim.z) * 6.0)
			court.chaos.energy[guest] = 1.0
	court.set_physics_process(false)
	await create_timer(1.0).timeout
	var record := {"cartas": court.chaos.stats.cartas, "eventos": court.chaos.events.stats.eventos if court.chaos.events != null else [],
		"placar": court.score, "especiais": court.chaos.stats.especiais}
	var file := FileAccess.open(CAOS_FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()
	print("BASQUETE_LAN_CAOS anfitrião ", record)
	await create_timer(6.0).timeout
	_finish(true, "partida no Caos jogada e registrada")

## The guest asks for its Meteoro when the host hands it the ball (timing
## the answer), then compares its cards, events and score with the host's.
func _observe_caos(court: Node) -> void:
	if court.chaos == null or not court.chaos.mirror:
		_finish(false, "o Caos não ligou como espelho no convidado")
		return
	var me: int = court.local_slot
	var asked := -1
	var latency := -1
	for frame in 60 * 70:
		await physics_frame
		court.pause_menu.set_open(false)
		if asked < 0 and court.owner_index == me and court.chaos.energy[me] >= 1.0 and not court.presenting:
			asked = Time.get_ticks_msec()
			court.chaos.stats.erase("especial_visto")
			_session.request_power(1)
		if asked >= 0 and latency < 0 and court.chaos.stats.has("especial_visto"):
			latency = int(court.chaos.stats.especial_visto) - asked
			print("BASQUETE_LAN_CAOS especial do convidado em %d ms" % latency)
			if not _out.is_empty() and DisplayServer.get_name() != "headless":
				await create_timer(0.25).timeout
				await _capture_screen("caos-convidado-meteoro-%s" % _arena)
		if FileAccess.file_exists(CAOS_FILE):
			await create_timer(0.5).timeout
			break
	if not FileAccess.file_exists(CAOS_FILE):
		_finish(false, "o anfitrião não registrou a partida")
		return
	var host: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAOS_FILE))
	var mine := {"cartas": court.chaos.stats.cartas, "eventos": court.chaos.events.stats.eventos if court.chaos.events != null else [],
		"placar": court.score}
	print("BASQUETE_LAN_CAOS convidado ", mine)
	if not _out.is_empty() and DisplayServer.get_name() != "headless":
		await _capture_screen("caos-convidado-fim-%s" % _arena)
	var same_cards: bool = JSON.stringify(host.cartas) == JSON.stringify(mine.cartas)
	var same_events: bool = JSON.stringify(host.eventos) == JSON.stringify(mine.eventos)
	var same_score: bool = int(host.placar[0]) == int(mine.placar[0]) and int(host.placar[1]) == int(mine.placar[1])
	var fast := latency >= 0 and latency <= 150
	_finish(same_cards and same_events and same_score and fast and not (host.eventos as Array).is_empty(),
		"cartas iguais=%s eventos iguais=%s placar igual=%s especial em %d ms" % [same_cards, same_events, same_score, latency])

func _capture_screen(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _host_dunk(court: Node) -> void:
	await create_timer(9.0).timeout
	var rim: Vector3 = court._hoop(0)
	var player: Node3D = court.roster[0]
	court.roster[1].position = Vector3(5, 0, 0)
	court.opening_tip = false
	court.owner_index = 0
	court.boosted_jump[0] = true
	court.jump_height = 1.46
	court.jump_speed = sqrt(2.0 * court._jump_gravity() * (2.85 - court.jump_height))
	court.view_yaw = atan2(0.0, -signf(rim.z))
	player.rotation.y = court.view_yaw
	player.position = rim + Vector3(0, court.jump_height - rim.y, -signf(rim.z) * 1.10)
	var initial_score: int = court.score[0]
	court._shoot(0, court.DUNK_RELEASE, rim)
	if court.dunk_left <= 0.0:
		_finish(false, "enterrada não iniciou")
		return
	for frame in 150:
		await physics_frame
		if court.score[0] == initial_score + 2 and player.position.y <= 0.001:
			await create_timer(0.35).timeout
			_finish(true, "enterrada, cesta e pouso")
			return
	_finish(false, "cesta ou pouso ausentes no anfitrião")

func _observe_dunk(court: Node) -> void:
	court._set_developer_third_person(true)
	var player: Node3D = court.roster[0]
	var initial_score: int = court.score[0]
	var camera := Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov = 50.0
	player.get_viewport().add_child(camera)
	var raised := false
	for frame in 1020:
		await physics_frame
		if not raised and court.dunk_actor == 0 and court.dunk_left > 0.0 and court.dunk_left < 0.22 and player.position.distance_to(court.net_poses[0]) < 1.0:
			raised = true
			if not _out.is_empty() and DisplayServer.get_name() != "headless":
				court.set_physics_process(false)
				await _capture("enterrada-subida", camera, player)
				court.set_physics_process(true)
		if raised and court.score[0] == initial_score + 2 and player.position.y <= 0.04 and court.dunk_landing_age > 0.0:
			var motion = preload("res://game/avatar/athlete_motion.gd").from_rig(court.rigs[0])
			var skeleton: Skeleton3D = motion.experimental_skeleton
			var vertical := 0.0
			for name in ["Foot.L", "Foot.R"]:
				var bone := skeleton.find_bone(name)
				var pose := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
				var rest := skeleton.to_global(skeleton.get_bone_global_rest(bone).origin)
				vertical = maxf(vertical, absf(pose.y - rest.y))
			print("BASQUETE_LAN_ENTERRADA desvio do tornozelo=", vertical)
			if vertical > 0.025:
				_finish(false, "apoio da enterrada fora da tolerância")
				return
			if not _out.is_empty() and DisplayServer.get_name() != "headless":
				court.set_physics_process(false)
				await _capture("enterrada-pouso", camera, player)
			_finish(true, "subida, cesta e pouso sincronizados")
			return
	_finish(false, "enterrada não sincronizada, subida=%s" % raised)

func _host_rebound(court: Node) -> void:
	await create_timer(9.0).timeout
	if _session.seats.is_empty():
		_finish(false, "convidado desconectou antes do rebote")
		return
	var receiver: int = _session.seats.values()[0]
	court.set_physics_process(false)
	court.opening_tip = false
	court.owner_index = -1
	court.flight_kind = "loose"
	court.flight_time = 0.30
	court.roster[0].position = Vector3(3, 0, 3)
	var player: Node3D = court.roster[receiver]
	player.position = Vector3(0, 0.5, 3)
	court.ball.global_position = player.to_global(Vector3(0, 1.40, -0.4))
	court.ball_visual.global_position = court.ball.global_position
	court.ball_velocity = Vector3.DOWN * 3.0
	for frame in 120:
		await physics_frame
		if court.catch_attempts.has(receiver):
			break
	court._step_ball(1.0 / 120.0)
	var caught: bool = court.owner_index == receiver and court.receive_carry_left > 0.0
	await create_timer(0.5).timeout
	_finish(caught, "rebote e transição do convidado=%s" % caught)

func _observe_rebound(court: Node) -> void:
	court._set_developer_third_person(true)
	var reached := false
	var receiver: int = court.local_slot
	for frame in 1020:
		await physics_frame
		if not reached and court._receive_weight(receiver) > 0.5 and court.roster[receiver].global_position.y > 0.45:
			reached = true
			await create_timer(0.13).timeout
			var motion = preload("res://game/avatar/athlete_motion.gd").from_rig(court.rigs[receiver])
			var gap: Array[float] = []
			for side in [-1.0, 1.0]:
				var palm: Vector3 = motion.palm_surface(side)[0]
				gap.append(palm.distance_to(court.ball_visual.global_position) - court.BALL_RADIUS)
			print("BASQUETE_LAN_PALMAS ", gap)
			if gap.any(func(value): return value > 0.18 or value < -0.03):
				_finish(false, "palmas fora da faixa visual de alcance")
				return
			if not _out.is_empty() and DisplayServer.get_name() != "headless":
				court.set_physics_process(false)
				var athlete: Node3D = court.roster[receiver]
				await _capture("rebote-alcance", court.camera, athlete)
				court.set_physics_process(true)
			_session.request_catch()
		if reached and court.owner_index == receiver:
			var carry: bool = court.receive_carry_left > 0.0
			_finish(carry, "alcance visual e posse sincronizados, transição=%s" % carry)
			return
	_finish(false, "rebote não sincronizado, alcance=%s" % reached)

func _host_pass(court: Node) -> void:
	await create_timer(9.0).timeout
	var receiver: int = _session.seats.values()[0]
	var start := Vector3(0, 0, -3.0)
	court.opening_tip = false
	court.owner_index = 0
	court.ball_gathered = true
	court.stamina[0] = 1.0
	court.pass_charge = 0.15
	for frame in 32:
		await physics_frame
		court.roster[0].position = start
		court.roster[receiver].position = start + Vector3.FORWARD * 4.0
		for opponent in [2, 3]:
			court.roster[opponent].position = start + Vector3.RIGHT * (opponent * 2.0)
	court._manual_pass(0, court.pass_charge, Vector3.FORWARD)
	var launched: bool = court.flight_kind == "pass" and court.pass_target == receiver
	var caught := false
	for frame in 120:
		await physics_frame
		if court.owner_index == receiver:
			caught = true
			break
	await create_timer(0.35).timeout
	_finish(launched and caught, "passe=%s, posse do convidado=%s" % [launched, caught])

func _observe_pass(court: Node) -> void:
	court._set_developer_third_person(true)
	court.view_yaw = PI
	court.camera_yaw = PI
	var camera := Camera3D.new()
	camera.fov = 42.0
	root.add_child(camera)
	camera.make_current()
	var prepared := false
	var targeted := false
	var caught := false
	var carry := false
	var reached := false
	var receiver: int = court.local_slot
	for frame in 1020:
		await physics_frame
		if float(court.remote_controls.get(0, {}).get("pass_charge", -1.0)) >= 0.0:
			prepared = true
		if court.pass_target == receiver:
			targeted = true
			if not reached and court._receive_weight(receiver) > 0.1:
				reached = true
				await _capture("alcance", camera, court.roster[receiver])
			if frame % 4 == 0:
				_session.request_catch()
		if targeted and court.owner_index == receiver:
			caught = true
			carry = court.receive_carry_left > 0.0
			await _capture("recepcao", camera, court.roster[receiver])
			break
	_finish(prepared and targeted and reached and caught and carry,
		"preparação=%s, alvo=%s, alcance=%s, recepção=%s, transição visual=%s" %
		[prepared, targeted, reached, caught, carry])

func _host_shot(court: Node) -> void:
	# The rendered guest still plays the pre-match presentation.
	await create_timer(9.0).timeout
	court.opening_tip = false
	court.roster[0].position = Vector3(0, 0, -4.8)
	court.owner_index = 0
	court.ball_gathered = true
	court.stamina[0] = 1.0
	court.preferred_hand = -1.0
	court.shot_charge = 0.08
	await create_timer(0.65).timeout
	var aim: Vector3 = (court._hoop(court._team(0)) - court.ball.position).normalized()
	var serial: int = court.release_serial
	court._shoot(0, court.shot_charge, aim)
	var launched: bool = court.release_serial == serial + 1 and court.flight_kind == "shot"
	await create_timer(1.0).timeout
	_finish(launched, "arremesso canhoto disparado=%s" % launched)

func _observe_shot(court: Node) -> void:
	court._set_developer_third_person(true)
	var camera := Camera3D.new()
	camera.fov = 42.0
	root.add_child(camera)
	camera.make_current()
	var charged := false
	var shot := false
	var release_age := -1.0
	for frame in 900:
		await physics_frame
		if court._charging_shot(0):
			var pose: Dictionary = court.remote_controls.get(0, {})
			if float(pose.get("hand", 1.0)) < 0.0 and court._shot_lift(0) > 0.15:
				if not charged:
					await _capture("preparacao", camera, court.roster[0])
				charged = true
		if court.release_actor == 0 and court.court_release_kind == "shot":
			release_age = court._shot_release(0)
			var pose: Dictionary = court.remote_controls.get(0, {})
			shot = court.owner_index == -1 and release_age >= 0.0 and release_age < 0.35 \
				and float(pose.get("hand", 1.0)) < 0.0 and not pose.has("charge")
			await _capture("soltura", camera, court.roster[0])
			break
	_finish(charged and shot, "preparação=%s, soltura=%s, fase inicial=%.3f" % [charged, shot, release_age])

func _capture(name: String, camera: Camera3D, athlete: Node3D) -> void:
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if _rebound or _dunk:
		var target := athlete.global_position + Vector3.UP
		camera.look_at_from_position(target + Vector3(2.4, 0.7, -2.3), target)
	else:
		camera.global_position = athlete.to_global(Vector3(2.6, 1.2, -0.55))
		camera.look_at(athlete.to_global(Vector3(0, 0.95, -0.18)))
	camera.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _finish(ok: bool, detail: String) -> void:
	print("VERIFICAR_BASQUETE_LAN_%s %s: %s" % ["OK" if ok else "FALHOU", _role, detail])
	load("res://tools/save_seguro.gd").restore(BACKUP % _role)
	quit(0 if ok else 1)
