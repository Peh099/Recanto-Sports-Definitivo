extends SceneTree
## Run a host with --lan-host and a guest with --lan-join 127.0.0.1.
## Both processes take --lan-test. With a proxy, the guest uses its listen port.

const VISUAL := preload("res://game/tennis/athlete_visual.gd")
const DT := 1.0 / 120.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var court = load("res://game/tennis/tennis.tscn").instantiate()
	root.add_child(court)
	var hosting := "--lan-host" in OS.get_cmdline_user_args()
	var deadline := Time.get_ticks_msec() + 30000
	var announced_listening := false
	while not court.lan.started:
		if hosting and court.lan.active and not announced_listening:
			announced_listening = true
			print("TENNIS_SMASH_LAN listening port=", int(court.lan.port.value))
		if Time.get_ticks_msec() >= deadline:
			_fail("lobby handshake (active=%s, connected=%s, peers=%d, status=%s)" % [
				court.lan.active, court.lan.connected, court.lan.api.get_peers().size(), court.lan.status.text])
			return
		await process_frame
	deadline = Time.get_ticks_msec() + 30000
	var args := OS.get_cmdline_user_args()
	var lean := "--verify-short-lean-profile" in args
	if lean or "--verify-short-robust-profile" in args:
		var model := court.rigs[0].get_node_or_null("SportsAvatar") as Node3D
		var width := 0.88 if lean else 1.12
		if model == null or not model.scale.is_equal_approx(Vector3(width, 0.90, width) * 0.82):
			_fail("the host's short profile was not applied to the model (scale=%s)" %
				[str(model.scale) if model != null else "missing"])
			return
		print("TENNIS_SMASH_LAN short profile applied")
	if "--short-robust" in OS.get_cmdline_user_args():
		var avatar_look := load("res://game/avatar/avatar_look.gd")
		var appearance := {"height": -1.0, "weight": 1.0}
		for slot in court.player_count:
			avatar_look.replace(court.rigs[slot], appearance)
			court._set_arm_look(slot, appearance)
	if hosting:
		court.lan.auto_test = false
		await create_timer(6.0).timeout
		var actor: int = court.lan.local_slot
		var player: Node3D = court.athletes[actor]
		court._reset_point()
		court.state = "rally"
		court.crossed = true
		court.last_hit = 1 - court._team(actor)
		court.chance_owner = court._team(actor)
		court.chance_position = player.position
		var contact := player.to_global(Vector3(0.32, 1.78, 0.30))
		var approach := 0.25
		var incoming := Vector3(0, 0, court._side(actor) * 8.0)
		court.ball.global_position = contact - incoming * approach + Vector3.UP * (0.5 * court.G * approach * approach)
		court.velocity = incoming
		while (contact.z - court.ball.global_position.z) * court._side(actor) > 0.015:
			if court.state != "rally" or Time.get_ticks_msec() >= deadline:
				_fail("incoming ball did not reach the smash position")
				return
			await physics_frame
		court.charging[actor] = true
		court.held[actor] = true
		court.shot_kind[actor] = 2
		var at: Vector3 = court.ball.global_position
		court._try_hit(actor)
		court._update_racket(actor, DT)
		print("TENNIS_SMASH_LAN host launch speed=", court.velocity.length())
		if court.forehand_contact_event.get("at", Vector3.INF) != at:
			_fail("host did not strike the incoming ball")
			return
		if not _check_contact(court, actor, at, "host"):
			return
		await create_timer(0.12).timeout
		if court.ball.global_position.distance_to(at) < 0.2:
			_fail("outgoing ball did not advance after contact")
			return
		print("TENNIS_SMASH_LAN outgoing displacement=", court.ball.global_position.distance_to(at))
		await create_timer(1.0).timeout
	else:
		court.lan.auto_test = false
		var record_transition := "--capture-live-sequence" in OS.get_cmdline_user_args()
		var preparation: Array[Dictionary] = []
		var previous_racket: Node3D = court.rackets[0]
		while true:
			await process_frame
			var event: Dictionary = court.forehand_contact_event
			if event.get("overhead", false) and int(event.serial) == court._seen_forehand_serial:
				if record_transition and int(event.actor) == 0:
					print("TENNIS_SMASH_LAN preparation samples=", preparation)
					print("TENNIS_SMASH_LAN contact sample=", _racket_sample(previous_racket))
				if not _check_contact(court, int(event.actor), event.at, "client"):
					return
				var offset: float = court.ball.global_position.distance_to(event.at)
				print("TENNIS_SMASH_LAN client ball offset=", offset)
				if offset > 0.025:
					_fail("client drew the ball away from the racket on the impact frame")
					return
				if "--capture-live-sequence" in args and DisplayServer.get_name() != "headless":
					var diagnostic_camera := Camera3D.new()
					root.add_child(diagnostic_camera)
					diagnostic_camera.fov = 48.0
					var player: Node3D = court.athletes[int(event.actor)]
					var target := player.global_position + Vector3.UP * 1.3
					diagnostic_camera.look_at_from_position(target + player.global_basis * Vector3(4, 0.20, 1.3), target)
					# The match restores its own camera in physics; select this one after that.
					var select_camera := func(): diagnostic_camera.make_current()
					RenderingServer.frame_pre_draw.connect(select_camera)
					var frames: Array[Image] = []
					var samples: Array = []
					var racket: Node3D = court.rackets[int(event.actor)]
					for tick in 12:
						await RenderingServer.frame_post_draw
						frames.append(root.get_texture().get_image())
						samples.append({"time_ms": Time.get_ticks_msec(), "ball": court.ball.global_position,
							"racket_grip": racket.global_position, "racket_handle": racket.global_basis.y.normalized()})
					RenderingServer.frame_pre_draw.disconnect(select_camera)
					var direction: Vector3 = court.velocity.normalized()
					var largest_step := 0.0
					for tick in range(1, samples.size()):
						var displacement: Vector3 = samples[tick].ball - samples[tick - 1].ball
						largest_step = maxf(largest_step, displacement.length())
						if displacement.dot(direction) < -0.025:
							_fail("client ball moved backward in the live sequence")
							return
					print("TENNIS_SMASH_LAN live largest step=", largest_step)
					var directory := args[args.find("--capture-live-sequence") + 1]
					DirAccess.make_dir_recursive_absolute(directory)
					for tick in frames.size():
						if frames[tick].save_png(directory.path_join("frame-%02d.png" % tick)) != OK:
							_fail("could not save live sequence")
							return
					print("TENNIS_SMASH_LAN live samples=", samples)
					quit()
					return
				if "--capture-output" in args and DisplayServer.get_name() != "headless":
					court.set_physics_process(false)
					var camera := Camera3D.new()
					root.add_child(camera)
					camera.fov = 48.0
					var player: Node3D = court.athletes[int(event.actor)]
					var target := player.global_position + Vector3.UP * 1.3
					camera.look_at_from_position(target + player.global_basis * Vector3(4, 0.20, 1.3), target)
					camera.make_current()
					await RenderingServer.frame_post_draw
					if root.get_texture().get_image().save_png(args[args.find("--capture-output") + 1]) != OK:
						_fail("could not save client capture")
						return
					if "--capture-clean" in args:
						# Preserve the unmodified capture above; this second view isolates contact.
						for part in court.trail:
							part.hide()
						await RenderingServer.frame_post_draw
						if root.get_texture().get_image().save_png(args[args.find("--capture-clean") + 1]) != OK:
							_fail("could not save clean client capture")
							return
					court.set_physics_process(true)
				var origin: Vector3 = event.at
				var direction: Vector3 = court.velocity.normalized()
				var previous := origin
				var previous_usec := Time.get_ticks_usec()
				var largest_step := 0.0
				for tick in 40:
					await physics_frame
					var drawn: Vector3 = court.ball.global_position
					if (drawn - previous).dot(direction) < -0.025:
						_fail("client ball moved backward after the smash")
						return
					largest_step = maxf(largest_step, drawn.distance_to(previous))
					var now_usec := Time.get_ticks_usec()
					print("TENNIS_SMASH_LAN step=", tick, " ms=", (now_usec - previous_usec) / 1000.0,
						" distance=", drawn.distance_to(previous), " snapshot speed=", court.velocity.length())
					previous_usec = now_usec
					previous = drawn
				var advance := (previous - origin).dot(direction)
				print("TENNIS_SMASH_LAN client advance=", advance, " largest step=", largest_step)
				if advance < 0.2:
					_fail("client ball did not continue along the outgoing trajectory")
					return
				break
			if record_transition:
				preparation.append(_racket_sample(previous_racket))
				if preparation.size() > 12:
					preparation.pop_front()
			if Time.get_ticks_msec() >= deadline:
				_fail("client did not render the host impact")
				return
	quit()

func _racket_sample(racket: Node3D) -> Dictionary:
	return {"time_ms": Time.get_ticks_msec(), "racket_grip": racket.global_position,
		"racket_handle": racket.global_basis.y.normalized()}

func _check_contact(court, actor: int, contact: Vector3, role: String) -> bool:
	var gap := VISUAL.forehand_string_gap(court.rackets[actor], contact, true)
	print("TENNIS_SMASH_LAN ", role, " gap=", gap, " radius=", court.R)
	if absf(gap - court.R) <= 0.025:
		return true
	var player: Node3D = court.athletes[actor]
	print("TENNIS_SMASH_LAN ", role, " contact_local=", player.to_local(contact),
		" serve_pose=", court.serve_pose[actor], " swing=", court.swing_time[actor],
		" nearest_strings=", VISUAL.forehand_string_gap(court.rackets[actor], contact))
	_fail(role + " racket missed the ball")
	return false

func _fail(message: String) -> void:
	printerr("TENNIS_SMASH_LAN_FAIL ", message)
	quit(1)
