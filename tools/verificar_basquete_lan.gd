extends SceneTree
## Run two instances with -- anfitriao and -- convidado [pasta-de-capturas].

const BACKUP := "user://atleta_inventario.verificar_basquete_lan_%s.cfg"

var _role: String
var _out: String
var _session: Node

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_role = args[0] if not args.is_empty() else ""
	_out = args[1] if args.size() > 1 else ""
	if _role not in ["anfitriao", "convidado"]:
		quit(1)
		return
	if DisplayServer.get_name() != "headless":
		load("res://tools/janela_oculta.gd").hide_window()
	load("res://tools/save_seguro.gd").protect(self, BACKUP % _role, 45.0)
	_run.call_deferred()

func _run() -> void:
	var host := _role == "anfitriao"
	root.get_node("GameConfig").set_meta("basketball_settings", {
		"network": "host" if host else "join", "address": "127.0.0.1",
		"size": 1, "home": 1, "away": 1, "teams": [0, 1], "duration": 180,
	})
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
	if host:
		await _host_shot(court)
	else:
		await _observe_shot(court)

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
	camera.global_position = athlete.to_global(Vector3(2.6, 1.2, -0.55))
	camera.look_at(athlete.to_global(Vector3(0, 0.95, -0.18)))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _finish(ok: bool, detail: String) -> void:
	print("VERIFICAR_BASQUETE_LAN_%s %s: %s" % ["OK" if ok else "FALHOU", _role, detail])
	load("res://tools/save_seguro.gd").restore(BACKUP % _role)
	quit(0 if ok else 1)
