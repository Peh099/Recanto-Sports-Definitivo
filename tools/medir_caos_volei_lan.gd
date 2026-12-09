extends Node
## Measures how smooth the Caos events look on a volleyball LAN guest. The
## host fires the plane and the wave three times; the guest records, frame by
## frame, how often each one steps BACKWARD against its own travel (a piece
## pulled back by an older network position: the "lag"), and how far.
## Two headless processes:
##   godot4 --headless --path . res://tools/medir_caos_volei_lan.tscn -- --papel=anfitriao --porta=17941
##   godot4 --headless --path . res://tools/medir_caos_volei_lan.tscn -- --papel=convidado --porta=17941
## Prints MEDIR_CAOS {...}.
const SESSION := preload("res://game/volleyball/lan_session.gd")
var session: Node
var role := "anfitriao"
var port := 17941

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--papel="):
			role = arg.get_slice("=", 1)
		if arg.begins_with("--porta="):
			port = int(arg.get_slice("=", 1))
	_run.call_deferred()

func _until(condition: Callable, seconds := 25.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return false

func _run() -> void:
	AppData.boot_succeeded()
	var config := get_tree().root.get_node("GameConfig")
	var host := role == "anfitriao"
	config.set_meta("volleyball_lan", {"network": "host" if host else "join", "address": "127.0.0.1", "port": port})
	config.set_meta("recanto_volleyball", {"team_size": 2, "map": 1, "chaos": true, "points": 7, "sets": 2})
	session = SESSION.new()
	get_tree().root.add_child(session)
	if host:
		await _until(func(): return session.players.size() == 2 and session.players.values().all(func(p): return p.ready))
		session._host_start()
		await _until(func(): return session.started)
		await _until(func(): return not session.court.presenting, 12.0)
		var hazards: Node = session.court.chaos.hazards
		for round in 3:
			hazards.flyby(1.0)
			session.broadcast_event("hazard", ["plane", 1.0, Vector3.ZERO])
			await get_tree().create_timer(3.6).timeout
			hazards.start_wave(1.0, session.court.half_width, session.court.half_length)
			session.broadcast_event("hazard", ["wave", 1.0, Vector3.ZERO])
			await get_tree().create_timer(4.4).timeout
		await get_tree().create_timer(1.0).timeout
		print("MEDIR_CAOS ", JSON.stringify({"papel": role, "ok": true}))
		get_tree().quit()
		return
	await _until(func(): return session.players.has(session.api.get_unique_id()))
	session._toggle_ready()
	await _until(func(): return session.started)
	var hazards: Node = session.court.chaos.hazards
	var plane: Node3D = hazards.get("_plane")
	var wave: Node3D = hazards.get("_wave")
	var stats := {"plane": {"frames": 0, "back": 0, "worst": 0.0}, "wave": {"frames": 0, "back": 0, "worst": 0.0}}
	var last := {"plane": plane.position.x, "wave": wave.position.z}
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until and session.started:
		await get_tree().process_frame
		for name in ["plane", "wave"]:
			var node: Node3D = plane if name == "plane" else wave
			var now: float = node.position.x if name == "plane" else node.position.z
			var step: float = now - float(last[name])
			last[name] = now
			if not node.visible or absf(step) > 8.0:
				continue  # hidden, or put back at the start of a new pass
			var entry: Dictionary = stats[name]
			entry.frames += 1
			# Both travel toward +x / +z here (direction 1.0): a step < 0 is a pull back.
			if step < -0.001:
				entry.back += 1
				entry.worst = maxf(float(entry.worst), -step)
	print("MEDIR_CAOS ", JSON.stringify({"papel": role, "stats": stats}))
	get_tree().quit()
