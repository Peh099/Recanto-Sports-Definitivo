extends Node
## Run two headless processes with -- --volei-role=host/client --volei-port=17828.
const SESSION := preload("res://game/volleyball/lan_session.gd")
var session: Node
var role := "host"
var port := 17828
var map_index := 1
## Modo Caos (-- --volei-caos), on the venue of --volei-map.
var chaos := false
var team_size := 2
var rematch := false
var started_at := 0
var report := {}
var replay_capture := ""
var verify_landing := false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--volei-role="):
			role = arg.get_slice("=", 1)
		if arg.begins_with("--volei-port="):
			port = int(arg.get_slice("=", 1))
		if arg.begins_with("--volei-map="):
			map_index = int(arg.get_slice("=", 1))
		if arg == "--volei-caos":
			chaos = true
		if arg.begins_with("--volei-size="):
			team_size = int(arg.get_slice("=", 1))
		if arg == "--volei-aterrissagem":
			verify_landing = true
		if arg == "--volei-rematch":
			rematch = true
		if arg.begins_with("--volei-replay-capture="):
			replay_capture = arg.trim_prefix("--volei-replay-capture=")
	call_deferred("_run")

func _until(condition: Callable, seconds := 25.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return false

func _check(value: bool, label: String) -> bool:
	report[label] = value
	if not value:
		_finish(false)
	return value

func _run() -> void:
	AppData.boot_succeeded()
	var config := get_tree().root.get_node("GameConfig")
	config.set_meta("volleyball_lan", {"network": role, "address": "127.0.0.1", "port": port})
	config.set_meta("recanto_volleyball", {"team_size": team_size, "map": map_index, "chaos": chaos, "points": 7, "sets": 2})
	session = SESSION.new()
	session.name = "VolleyballLAN"
	get_tree().root.add_child(session)
	started_at = Time.get_ticks_msec()
	if role == "host":
		if not _check(await _until(func(): return session.players.size() == 2 and session.players.values().all(func(p): return p.ready)), "lobby_ready"):
			return
		session._host_start()
		if not _check(await _until(func(): return session.started), "load_handshake"):
			return
		var court = session.court
		var guest_slot := int(session.players.values().filter(func(p): return int(p.slot) != session.local_slot)[0].slot)
		var guest = court.seat_by_id(guest_slot)
		court.referee.rotation[guest.team].erase(guest_slot)
		court.referee.rotation[guest.team].append(guest_slot)
		court.referee.serving_team = guest.team
		court._start_rally(false)
		var initial: Vector3 = guest.body.position
		if not _check(await _until(func(): return absf(guest.body.position.x - initial.x) > 0.3, 16.0), "remote_movement"):
			return
		if not _check(await _until(func(): return session.commands_received >= 1, 8.0), "remote_command"):
			return
		if not _check(await _until(func(): return guest.body.airborne, 8.0), "remote_jump"):
			return
		await get_tree().create_timer(0.4).timeout
		var replay_from := -INF
		if verify_landing:
			if not _check(await _until(func(): return guest.action == "land" and not guest.body.airborne, 5.0), "remote_landing"):
				return
			replay_from = court.referee.clock - 0.10
			await get_tree().create_timer(0.25).timeout
		court.referee.award(0, "teste LAN")
		await get_tree().create_timer(0.5).timeout
		if court.replay.frames.size() >= 2:
			court.replay.start(maxf(replay_from, float(court.replay.frames[0].t)), court.referee.clock, 0.2)
			court.view.replay_started()
			await get_tree().create_timer(0.8).timeout
			court._end_replay()
		if court.chaos != null:
			court.chaos.hazards.open_hole(Vector3(1, 0, 3))
			session.broadcast_event("hazard", ["hole", 1.0, Vector3(1, 0, 3)])
		_check(court.referee.score[0] >= 1, "host_scoring")
		if rematch:
			if not _check(await _until(func(): return session.commands_received >= 5, 6.0), "pause_commands"):
				return
			court.referee.score = [6, 0]
			court.referee.sets = [1, 0]
			court.referee.rally_over = false
			court.referee.award(0, "fim do teste")
			await get_tree().create_timer(0.5).timeout
			session.restart_match()
			_check(await _until(func(): return session.started and session.generation == 2), "rematch")
			court = session.court
			guest = court.seat_by_id(guest_slot)
		if not _check(await _until(func(): return session.players.size() == 1, 15.0), "disconnect"):
			return
		_check(guest.controller == "bot" and guest.body.is_bot, "bot_replacement")
		_check(session.commands_received >= 3, "ordered_commands")
	else:
		if not _check(await _until(func(): return session.players.has(session.api.get_unique_id())), "identity"):
			return
		session._toggle_ready()
		if not _check(await _until(func(): return session.started), "load_handshake"):
			return
		if not _check(await _until(func(): return session.snapshots_received > 2), "snapshots"):
			return
		var court = session.court
		_check(court.seats[session.local_slot].controller == "human", "local_seat")
		if not _check(await _until(func(): return is_instance_valid(court) and not court.presenting, 12.0), "presentation_finished"):
			return
		session.test_input = {"move": Vector2(1, 0), "aim": Vector3(1, 0, -5), "stick": Vector2.ZERO}
		await get_tree().create_timer(0.7).timeout
		session.test_input.move = Vector2.ZERO
		session.request_command("toss")
		await get_tree().create_timer(0.2).timeout
		session.test_input.jump = true
		await get_tree().create_timer(0.4).timeout
		session.test_input.jump = false
		session.test_input.hit = true
		await get_tree().create_timer(0.12).timeout
		session.test_input.hit = false
		session.request_command("callout", 1)
		session.request_command("power", 1)
		if not _check(await _until(func(): return is_instance_valid(court) and court.referee.score[0] >= 1, 8.0), "score_sync"):
			return
		_check(session.snapshots_received >= 10, "continuous_snapshots")
		if not _check(await _until(func(): return court.replay.playing, 5.0), "replay_sync"):
			return
		var frame: Dictionary = court.replay.network_frame
		var seats: Array = frame.get("seats", [])
		var arms: Array = seats[session.local_slot].get("arms", []) if session.local_slot < seats.size() else []
		if not _check(frame.get("ball") is Vector3 and arms.size() == 2 and arms.all(
			func(arm): return arm.wrist.is_finite() and arm.elbow.is_finite() and arm.palm.is_finite()
		), "replay_ball_and_arms"):
			return
		var first_frame := float(frame.t)
		if not _check(await _until(func(): return float(court.replay.network_frame.get("t", -INF)) > first_frame, 0.6), "replay_frames_advance"):
			return
		if verify_landing:
			var landing_received := func() -> bool:
				var replay_seats: Array = court.replay.network_frame.get("seats", [])
				if session.local_slot >= replay_seats.size():
					return false
				var pose: Dictionary = replay_seats[session.local_slot]
				return pose.clip == "land" and pose.grounded and float(pose.phase) > 0.0
			if not _check(await _until(landing_received, 1.2), "replay_landing"):
				return
		if not replay_capture.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var error := get_viewport().get_texture().get_image().save_png(replay_capture)
			if not _check(error == OK, "replay_capture"):
				return
		_check(await _until(func(): return not court.replay.playing, 5.0), "replay_end_sync")
		if court.chaos != null:
			_check(await _until(func(): return court.chaos.hazards.hole_open, 3.0), "chaos_sync")
		session.request_command("pause")
		_check(await _until(func(): return court.paused, 3.0), "pause_sync")
		session.request_command("pause")
		_check(await _until(func(): return not court.paused, 3.0), "resume_sync")
		if rematch:
			_check(await _until(func(): return court.phase == court.Phase.FINISHED, 6.0), "finish_sync")
			_check(await _until(func(): return session.started and session.generation == 2), "rematch_sync")
	_finish(report.values().all(func(value): return value == true))

func _finish(ok: bool) -> void:
	print("VOLLEY_LAN_", role.to_upper(), " ", JSON.stringify({"ok": ok, "checks": report}))
	get_tree().quit(0 if ok else 1)
