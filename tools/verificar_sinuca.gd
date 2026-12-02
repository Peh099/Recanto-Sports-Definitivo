extends SceneTree
const P := preload("res://game/billiards/physics.gd")
var checks := 0
var failures: Array[String] = []
var game: Node3D
var capture := false
var capture_walk := false
var measure_cpu := false
var pose_times := {}
var closest_positioning := INF
var closest_cue_axes := INF
var closest_cue_clearance := INF
var output := "res://production/qa/evidence/sinuca"

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	capture = "--capture" in OS.get_cmdline_user_args()
	capture_walk = capture and "--capture-walk" in OS.get_cmdline_user_args()
	measure_cpu = "--cpu" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	_run.call_deferred()

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok and title not in failures: failures.append(title)

func tick(seconds: float) -> void:
	for i in ceili(seconds*60):
		game._physics_process(1.0/60)
		if game.state == "positioning":
			var active: int = game.rules.turn
			var shooter: Vector3 = game.actors[active].root.position
			var cue: Node3D = game.actors[active].cue
			for index in game.actors.size():
				if index == active:
					continue
				var other: Vector3 = game.actors[index].root.position
				closest_positioning = minf(closest_positioning, Vector2(shooter.x - other.x, shooter.z - other.z).length())
				var other_cue: Node3D = game.actors[index].cue
				var axes := Geometry3D.get_closest_points_between_segments(
					cue.global_position, cue.to_global(Vector3(0, 0, -1.30)),
					other_cue.global_position, other_cue.to_global(Vector3(0, 0, -1.30)))
				var axis_distance := axes[0].distance_to(axes[1])
				closest_cue_axes = minf(closest_cue_axes, axis_distance)
				var lower_bound := axis_distance - 0.029
				if lower_bound < 0.005:
					lower_bound = _cue_clearance(cue, other_cue)
				closest_cue_clearance = minf(closest_cue_clearance, lower_bound)
		if not measure_cpu:
			game._process(1.0/60)
			continue
		var stage: String = game.state
		if stage == "rolling":
			stage = "acompanhamento" if game.stroke_time < 0.85 else "recuperacao"
			if game.stroke_time > 1.35:
				stage = ""
		var start := Time.get_ticks_usec()
		game._process(1.0/60)
		var elapsed := Time.get_ticks_usec() - start
		if stage in ["positioning", "stroke", "acompanhamento", "recuperacao"]:
			if not pose_times.has(stage):
				pose_times[stage] = []
			pose_times[stage].append(elapsed)

func _cue_clearance(first: Node3D, second: Node3D) -> float:
	# Enclose each tapered section in a capsule with its largest radius.
	# Include the wrap boundary so its larger radius does not extend up the shaft.
	var cuts := [0.0, 0.025, 0.13, 0.26, 0.39, 0.52, 0.65, 0.78, 0.92, 1.30]
	var nearest := INF
	for a in range(cuts.size() - 1):
		var a0 := Vector3(0, 0, -cuts[a])
		var a1 := Vector3(0, 0, -cuts[a + 1])
		var ar := _cue_section_radius(cuts[a], cuts[a + 1])
		for b in range(cuts.size() - 1):
			var b0 := Vector3(0, 0, -cuts[b])
			var b1 := Vector3(0, 0, -cuts[b + 1])
			var br := _cue_section_radius(cuts[b], cuts[b + 1])
			var closest := Geometry3D.get_closest_points_between_segments(
				first.to_global(a0), first.to_global(a1), second.to_global(b0), second.to_global(b1))
			nearest = minf(nearest, closest[0].distance_to(closest[1]) - ar - br)
	return nearest

func _cue_section_radius(start: float, finish: float) -> float:
	if start >= 0.92:
		return 0.0145
	return maxf(0.0055, lerpf(0.005, 0.014, finish / 1.30))

func _image(title: String) -> void:
	if not capture: return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(title+".png"))

func _bridge_image(title: String, from_left := false) -> void:
	if not capture:
		return
	var actor = game.actors[0]
	var bridge: Vector3 = actor.animator.palm_surface(actor.FREE_HAND)[0]
	var direction: Vector3 = actor.cue.global_basis.z
	var side := direction.cross(Vector3.UP)
	var camera: Camera3D = game.camera
	var old := camera.global_transform
	var avatar_was_visible: bool = actor.root.visible
	var avatar_cue_was_visible: bool = actor.cue.visible
	var cue_was_visible: bool = game.view_cue.visible
	actor.root.show()
	actor.cue.show()
	game.view_cue.hide()
	camera.look_at_from_position(bridge + side * (-1.45 if from_left else 1.45) + Vector3.UP * 0.75 - direction * 0.55, bridge)
	await _image(title)
	camera.global_transform = old
	actor.root.visible = avatar_was_visible
	actor.cue.visible = avatar_cue_was_visible
	game.view_cue.visible = cue_was_visible

func _walk_corner(index: int) -> void:
	var actor = game.actors[index]
	var saved: float = actor.track
	var origin: Transform3D = actor.root.transform
	var camera: Camera3D = game.camera
	var view := camera.global_transform
	var both_down := 0
	var planted_at := {}
	var max_slide := 0.0
	var skeleton: Skeleton3D = actor.animator.experimental_skeleton
	var bones := {1.0: skeleton.find_bone("Foot.R"), -1.0: skeleton.find_bone("Foot.L")}
	var dt := 1.0 / 60.0
	for frame in 200:
		actor.update(dt, saved + 1.75, Vector3.ZERO, false, Vector3.ZERO, Vector3.FORWARD, -1.0, 0.0)
		if actor.walk_weight > 0.95 and actor.walk_gait._feet[1.0].planted and actor.walk_gait._feet[-1.0].planted:
			both_down += 1
		for side: float in [1.0, -1.0]:
			# The ankle deliberately travels during the heel-to-toe roll.
			if actor.walk_weight <= 0.95 or not actor.walk_gait._feet[side].planted \
					or absf(float(actor.animator.gait_feet[side].pitch)) > 0.04:
				planted_at.erase(side)
				continue
			var world := skeleton.to_global(skeleton.get_bone_global_pose(bones[side]).origin)
			var ankle := Vector2(world.x, world.z)
			if not planted_at.has(side):
				planted_at[side] = ankle
			max_slide = maxf(max_slide, ankle.distance_to(planted_at[side]))
		if frame == 45 and capture:
			var focus: Vector3 = actor.root.position + Vector3.UP * 0.62
			camera.look_at_from_position(focus - Vector3(1.9, -0.47, 1.8), focus)
			await _image("01c-passada-curva-%d" % index)
		if capture_walk and index == 1 and frame in [0, 12, 24, 36, 48, 60, 72, 96, 120, 180]:
			var focus: Vector3 = actor.root.position + Vector3.UP * 0.62
			camera.look_at_from_position(focus - Vector3(1.9, -0.47, 1.8), focus)
			await _image("caminhada-%03d" % frame)
	check(both_down > 0, "cue-carrying walk has double support")
	check(actor.walk_weight <= 0.01, "walk settles after reaching the cueing spot")
	print("SINUCA_WALK avatar=%d double_support_samples=%d flat_ankle_slide_m=%.3f" % [index, both_down, max_slide])
	actor.track = saved
	actor.root.transform = origin
	actor.update(dt, saved, Vector3.ZERO, false, Vector3.ZERO, Vector3.FORWARD, -1.0, 0.0)
	camera.global_transform = view

func _run() -> void:
	if capture: DirAccess.make_dir_recursive_absolute(output)
	root.content_scale_size = Vector2i(1600,900)
	root.size = Vector2i(1600,900)
	var config := root.get_node("GameConfig")
	# The sinuca setup page of the main menu (sports_launcher.gd).
	var menu: Control = load("res://game/ui/menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu._open_sinuca_setup("")
	check(menu._sinuca_pickers.size() == 1,"setup starts in singles")
	menu._sinuca_size.select(1)
	menu._sinuca_rebuild_rivals()
	check(menu._sinuca_pickers.size() == 3 and menu._sinuca_settings().roster.size() == 4,"setup offers at most four athletes")
	for i in 30: await process_frame
	await _image("00-configuracao")
	menu.queue_free()
	await process_frame
	config.set_meta("sinuca_settings",{"size":2,"hotseat":true})
	game = load("res://game/billiards/billiards.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await process_frame
	# The pre-match presentation is checked by eye (captura_painel_comandos.gd);
	# here the table starts at once.
	for layer in game.find_children("*","CanvasLayer",true,false):
		if layer.get_script() != null and String(layer.get_script().resource_path).ends_with("versus_intro.gd"): layer.queue_free()
	game.presenting = false
	check(game.actors.size() == 4,"four existing modeled athletes")
	check(game.physics.balls.size() == 16,"white plus fifteen triangular-rack balls")
	var waiting: Array[Vector3] = []
	for actor in game.actors: waiting.append(actor.root.position)
	tick(3)
	for i in game.actors.size():
		check(game.actors[i].root.position.distance_to(waiting[i]) < 0.0001,"waiting athletes do not wander")
		check(game.actors[i].carry_grip_error < 0.008,"waiting cue stays in the real hand")
		check(game.actors[i].carry_head_clearance > 0.015,"waiting cue clears head and hair")
		if i != 0: check(game.actors[i].cue.visible,"opponents hold their own visible cues")
	check(game.camera_mode == 0 and game.camera.projection == Camera3D.PROJECTION_PERSPECTIVE,"first person is the default")
	check(not game.actors[0].root.visible and game.actors[1].root.visible,"own head cannot occlude first-person aiming; opponents remain visible")
	await _image("01-mesa")
	await _walk_corner(1)
	await _walk_corner(2)
	game.toggle_view()
	tick(0.3)
	await _image("01a-triangulo-inicial")
	game.toggle_view()
	tick(0.05)
	if capture:
		game.camera.look_at_from_position(game.actors[1].root.position+game.actors[1].root.basis*Vector3(1.0,1.1,1.8),game.actors[1].root.position+Vector3.UP*0.78)
		await _image("01b-espera-segurando-taco")
		game._process(1.0/60)
	check(not game._accept_command(1,{"action":"chalk"}),"wrong turn rejects chalk")
	var old: float = game.chalk[0]
	check(game._accept_command(0,{"action":"chalk"}),"chalk starts intentionally")
	tick(0.6)
	check(game.chalk[0] == old,"giz does not refill before animation completes")
	var chalking_actor = game.actors[0]
	var point: Vector3 = game.view_chalk.position - game.view_cue.basis.z * 0.011
	check(point.distance_to(game.view_cue.position) < 0.001,"first-person chalk face meets the tip")
	game.toggle_view()
	tick(0.06)
	point = chalking_actor.chalk_mesh.position - chalking_actor.cue.basis.z * 0.011
	check(point.distance_to(chalking_actor.cue.position) < 0.001,"avatar chalk face meets the tip")
	var chalk_gap: float = chalking_actor.chalk_mesh.position.distance_to(chalking_actor.animator.palm_surface(chalking_actor.FREE_HAND)[0])
	check(chalk_gap < 0.08,"chalk remains in reach of the supporting hand (%.3f m)" % chalk_gap)
	check((chalking_actor.cue.position - chalking_actor.cue.basis.z * chalking_actor.CUE_LENGTH).y > 0.0,"cue butt clears the floor during chalking")
	if capture:
		var focus: Vector3 = chalking_actor.cue.position - Vector3.UP * 0.20
		var side: Vector3 = chalking_actor.root.global_basis.x
		game.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		game.camera.look_at_from_position(focus + side * 1.8 + chalking_actor.root.global_basis.z * 0.9 + Vector3.UP * 0.28,focus)
		await _image("02a-giz-maos")
	game.toggle_view()
	tick(0.02)
	await _image("02-giz")
	check(not game._accept_command(0,{"action":"chalk"}),"cannot restart chalk action")
	tick(0.65)
	check(game.chalk[0] == 1 and game.state == "aim","chalk finishes and restores coverage")
	check(not game._accept_command(0,{"action":"place","p":Vector2.ZERO}),"white outside D rejected")
	check(game._accept_command(0,{"action":"place","p":P.SPOTS[0]}),"white placed inside D")
	tick(0.05)
	check(game.view_cue.visible,"first-person cue is visible while aiming")
	var before_angle: float = game.angle
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(12,0)
	motion.position = Vector2(600,400)
	game._unhandled_input(motion)
	check(game.angle == before_angle,"hover does not move a first-person aim")
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	game._unhandled_input(motion)
	check(game.angle > before_angle,"right drag adjusts first-person aim")
	game.angle = before_angle
	await _image("02b-mira-primeira-pessoa")
	game.options_panel.show()
	game._process(1.0/60)
	check(not game.power_panel.visible,"effect controls are not covered by the force slider")
	await _image("02c-opcoes")
	game.options_panel.hide()
	game._process(1.0/60)
	check(game.power_panel.visible,"force slider returns when options close")
	check(not game._accept_command(1,{"action":"shot","direction":Vector2.UP,"power":1,"spin":Vector2.ZERO,"ball":1,"pocket":0}),"wrong turn cannot shoot")
	check(not game._accept_command(0,{"action":"shot","direction":Vector2.UP,"power":NAN,"spin":Vector2.ZERO,"ball":1,"pocket":0}),"invalid shot rejected")
	var d: Vector2 = (game.physics.balls[1].p-game.physics.balls[0].p).normalized()
	check(game._accept_command(0,{"action":"shot","direction":d,"power":0.86,"spin":Vector2.ZERO,"ball":1,"pocket":0}),"legal opening queued")
	check(game.state == "positioning","shooter walks into stance before cue strike")
	check(not game._accept_command(0,{"action":"chalk"}),"cannot chalk during pending strike")
	var impact := false
	var bridge_before := Vector3.INF
	for i in 900:
		tick(1.0/60)
		if game.state == "stroke" and game.stroke_time >= 0.10 and not bridge_before.is_finite():
			bridge_before = game.actors[0].animator.palm_surface(game.actors[0].FREE_HAND)[0]
			await _bridge_image("03a-ponte-preparo")
			await _bridge_image("03a-ponte-preparo-esquerda", true)
			# The bridge arm (the left) stays out of the body and the table.
			var collider: GDScript = load("res://game/avatar/body_collider.gd")
			var shooter = game.actors[0]
			# Measured as drawn in third person (first person hides the shooter,
			# and the body physics skips an athlete nobody sees).
			var was_shown: bool = shooter.root.visible
			shooter.root.show()
			shooter.guard._process(0.0)
			shooter.root.visible = was_shown
			var table: Array = shooter.table_shapes(game.global_transform)
			var left_arm: Array = collider.arm_gap(shooter.animator, shooter.FREE_HAND, collider.body_shapes(shooter.animator), table)
			var right_arm: Array = collider.arm_gap(shooter.animator, shooter.CUE_HAND, collider.body_shapes(shooter.animator), table)
			# The chibi's shoulder is below the rail's top: the bridge forearm comes
			# up over the rail's edge and rests on it (a rail bridge). Its skin may
			# touch the edge (the gap counts the limb's 0.035 m radius), its middle
			# may not go into the table.
			check(float(left_arm[0]) > -0.035, "bridge arm stays out of the body and the table (%.3f m, %s)" % [left_arm[0], left_arm[3]])
			check(float(right_arm[0]) > -0.01, "cue arm stays out of the body and the table (%.3f m, %s)" % [right_arm[0], right_arm[3]])
		if game.state == "rolling":
			impact = true
			break
	check(impact,"cue makes contact after positioning")
	var impact_grip: float = game.actors[0].last_grip_error
	var impact_metrics: Dictionary = game.actors[0].grip_metrics.duplicate()
	check(impact_grip < 0.002,"cue grip contacts the real palm at impact")
	check(game.chalk[0] < 1,"every shot wears chalk")
	await _image("03-tacada")
	await _bridge_image("03b-ponte-impacto")
	tick(0.12)
	await _bridge_image("03c-ponte-acompanhamento")
	var bridge_after: Vector3 = game.actors[0].animator.palm_surface(game.actors[0].FREE_HAND)[0]
	var bridge_drift := bridge_before.distance_to(bridge_after)
	check(bridge_before.is_finite() and bridge_drift < 0.02, "bridge hand stays on the same spot through the stroke (%.3f m)" % bridge_drift)
	print("SINUCA_BRIDGE drift_m=", bridge_drift)
	var shooter = game.actors[0]
	var previous_cue: Quaternion = shooter.cue.quaternion
	var max_step := 0.0
	for frame in 60:
		tick(1.0 / 60.0)
		var current: Quaternion = shooter.cue.quaternion
		max_step = maxf(max_step, previous_cue.angle_to(current))
		previous_cue = current
		if frame == 43:
			await _image("03d-recuperacao")
	check(shooter.stance < 0.05, "shooter returns to the carry stance after follow-through")
	check(max_step < deg_to_rad(18), "cue rotates continuously through recovery")
	print("SINUCA_RECOVERY max_cue_step_deg=", rad_to_deg(max_step))
	for stage in pose_times:
		var samples: Array = pose_times[stage]
		samples.sort()
		var total := 0.0
		for value in samples:
			total += value
		print("SINUCA_CPU %s · %d amostras · média %.3f ms · p95 %.3f ms" % [
			stage, samples.size(), total / samples.size() / 1000.0, samples[int(samples.size() * 0.95)] / 1000.0])
	for i in 2400:
		tick(1.0/60)
		if game.state in ["aim","break_choice"]: break
	check(game.state in ["aim","break_choice"],"opening simulation settles and resumes")
	check(game.last_shot_events.any(func(e): return e.type == "contact"),"physical opening generated contacts")
	for ball in game.physics.balls:
		check(ball.p.is_finite() and ball.v.is_finite() and ball.w.is_finite(),"finite physical state")
	for actor in game.actors:
		check(absf(actor.root.position.x) >= 1.024 or absf(actor.root.position.z) >= 1.749,"athletes stay outside table")
		var sk: Skeleton3D = actor.animator.experimental_skeleton
		for bone in sk.get_bone_count(): check(sk.get_bone_global_pose(bone).is_finite(),"finite skeleton")
		for side in [1.0,-1.0]: check(actor.animator.wrist_bend(side) <= 32.01,"wrist stays within anatomical bend limit")
	var packet: PackedByteArray = game._snapshot()
	var restored: Dictionary = bytes_to_var(packet.decompress_dynamic(32768,FileAccess.COMPRESSION_DEFLATE))
	check(packet.size() < 1300 and restored.balls.size() == 16,"LAN snapshot fits one packet and round trips")
	var physical_white: Vector2 = game.physics.balls[0].p
	game.toggle_view()
	tick(2)
	check(game.camera_mode == 1 and game.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,"overview is a true orthographic table view")
	check(game.physics.balls[0].p == physical_white,"changing view never moves the balls")
	check(game.actors.all(func(actor): return actor.root.visible),"all characters remain visible in overview")
	await _image("04-superior")
	game.toggle_view()
	tick(0.1)
	check(game.camera_mode == 0,"one button returns to first person")
	# Real match reset stays capped at 2v2 and restores all seven marks.
	game.rules.winner = 0
	check(game._accept_command(0,{"action":"restart"}),"host may restart completed match")
	check(game.rules.team_size == 2 and game.physics.balls.all(func(b): return b.live),"restart preserves 2v2 and all eight balls")
	print("SINUCA_POSITIONING nearest_actor_m=", closest_positioning)
	if "--positioning-matrix" in OS.get_cmdline_user_args():
		for player in game.actors.size():
			game.rules.turn = player
			for white in [Vector3(-0.58, 0.8, -0.95), Vector3(0.58, 0.8, 0.95)]:
				for direction in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
					game.actors[player].stance = 0.0
					game.state = "positioning"
					game.shot_white = white
					game.shot_direction = direction
					closest_positioning = INF
					closest_cue_axes = INF
					closest_cue_clearance = INF
					for step in 520:
						tick(1.0 / 60)
						if game.state != "positioning":
							break
					check(game.state == "stroke", "prepared positioning reaches the stroke")
					print("SINUCA_ROUTE player=", player, " white=", white, " direction=", direction,
						" nearest_actor_m=", closest_positioning, " nearest_cue_axes_m=", closest_cue_axes,
						" cue_clearance_bound_m=", closest_cue_clearance)
	print("SINUCA_VERIFY ",JSON.stringify({"checks":checks,"failures":failures,"impact_metrics":impact_metrics,"impact_grip_m":impact_grip,"recovery_grip_m":game.actors[0].last_grip_error,"snapshot_bytes":game._snapshot().size()}))
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
