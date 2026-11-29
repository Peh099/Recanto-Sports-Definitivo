extends SceneTree
## Run a host with --lan-host and a guest with --lan-join 127.0.0.1.
## Both processes take --lan-test and the same --lan-port.

const VISUAL := preload("res://game/tennis/athlete_visual.gd")
const DT := 1.0 / 120.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var court = load("res://game/tennis/tennis.tscn").instantiate()
	root.add_child(court)
	var hosting := "--lan-host" in OS.get_cmdline_user_args()
	var deadline := Time.get_ticks_msec() + 30000
	while not court.lan.started:
		if Time.get_ticks_msec() >= deadline:
			_fail("lobby handshake")
			return
		await process_frame
	if hosting:
		court.lan.auto_test = false
		court.set_physics_process(false)
		var actor: int = court.lan.local_slot
		var player: Node3D = court.athletes[actor]
		court.state = "rally"
		court.crossed = true
		court.last_hit = 1 - court._team(actor)
		court.chance_owner = court._team(actor)
		court.chance_position = player.position
		var contact := player.to_global(Vector3(0.32, 1.78, 0.30))
		court.ball.global_position = contact
		court.velocity = Vector3(0, -2, court._side(actor) * 10.0)
		# Allow the guest presentation to finish and receive the incoming ball.
		await create_timer(6.0).timeout
		for tick in 36:
			court._update_racket(actor, DT)
		court.charging[actor] = true
		court.held[actor] = true
		court.shot_kind[actor] = 2
		court._try_hit(actor)
		court._update_racket(actor, DT)
		if not _check_contact(court, actor, contact, "host"):
			return
		await create_timer(4.0).timeout
	else:
		court.lan.auto_test = false
		while true:
			await process_frame
			var event: Dictionary = court.forehand_contact_event
			if event.get("overhead", false) and int(event.serial) == court._seen_forehand_serial:
				if not _check_contact(court, int(event.actor), event.at, "client"):
					return
				var args := OS.get_cmdline_user_args()
				if "--capture-output" in args and DisplayServer.get_name() != "headless":
					court.set_physics_process(false)
					var camera := Camera3D.new()
					root.add_child(camera)
					camera.fov = 39.0
					var player: Node3D = court.athletes[int(event.actor)]
					var target := player.global_position + Vector3.UP
					camera.look_at_from_position(target + player.global_basis * Vector3(3, 0.20, 1), target)
					camera.make_current()
					await RenderingServer.frame_post_draw
					if root.get_texture().get_image().save_png(args[args.find("--capture-output") + 1]) != OK:
						_fail("could not save client capture")
						return
				break
			if Time.get_ticks_msec() >= deadline:
				_fail("client did not render the host impact")
				return
	quit()

func _check_contact(court, actor: int, contact: Vector3, role: String) -> bool:
	var gap := VISUAL.forehand_string_gap(court.rackets[actor], contact, true)
	print("TENNIS_SMASH_LAN ", role, " gap=", gap, " radius=", court.R)
	if absf(gap - court.R) <= 0.025:
		return true
	_fail(role + " racket missed the ball")
	return false

func _fail(message: String) -> void:
	printerr("TENNIS_SMASH_LAN_FAIL ", message)
	quit(1)
