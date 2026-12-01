extends SceneTree
## Regression check: the futebol ball never gets stuck where nobody can play it.
## Runs a local match with autoplay and puts the ball in the spots that used
## to trap it, then checks it comes back into play:
##   1) a hard shot wide of the goal (it used to pass the end wall and stay
##      between the goal line and the net, outside the mouth);
##   2) a slow ball resting on the goal line inside the mouth (not a goal yet,
##      out of every player's reach);
##   3) a dead ball in a corner;
##   4) a ball dropped behind the goal line beside the post.
##
##   godot --path . --resolution 1280x720 -s res://tools/verificar_futebol_bola.gd
##   Add -- --conducao <pasta> to capture the dribble at jogging and sprint pace.

const BACKUP := "user://atleta_inventario.verifica_bola.cfg"
var _failed := false
var court: Node

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 120.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func _check(ok: bool, what: String) -> void:
	print(("OK     " if ok else "FALHOU ") + what)
	if not ok:
		_failed = true

## In play: inside the pitch, or a goal was scored.
func _in_play() -> bool:
	var p: Vector3 = court.ball.position
	return court.state == "goal" or court.owner_index >= 0 or (absf(p.x) <= court.HALF_LENGTH - 0.15 and absf(p.z) <= court.HALF_WIDTH)

func _scenario(name: String, position: Vector3, velocity: Vector3, limit: float) -> void:
	court.state = "play"
	court.owner_index = -1
	court.ball.position = position
	court.ball_velocity = velocity
	var waited := 0.0
	while waited < limit and not (_in_play() and court.ball_velocity.length() < 30.0 and waited > 0.3):
		await _wait(0.1)
		waited += 0.1
	var p: Vector3 = court.ball.position
	_check(_in_play(), "%s: bola em jogo após %.1f s (x=%.2f z=%.2f, dono=%d, estado=%s)" % [name, waited, p.x, p.z, court.owner_index, court.state])
	await _wait(0.2)

func _check_kick_contact(shot: bool) -> void:
	var player = court.athletes[court.human_index]
	for athlete in court.athletes:
		athlete.pending.clear()
		athlete.tackle_t = 0.0
		athlete.stun = 0.0
		athlete.velocity = Vector3.ZERO
		athlete.intent = Vector3.ZERO
		if athlete != player:
			athlete.node.position = Vector3(4.0, 0.0, float(athlete.index) - 4.0)
	court.owner_index = player.index
	player.node.position = Vector3.ZERO
	var direction := Vector3.RIGHT
	court.ball.position = direction * 0.42 + Vector3.UP * court.BALL_R
	court._kick(player, direction * 12.0, shot)
	var expected := 0.42 if shot else 0.45
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var impact := Vector3.ZERO
	for frame in 120:
		impact = court.ball.position
		court._step_athletes(dt, true)
		court._step_ball(dt)
		court._animate_all(dt)
		if court.owner_index != player.index:
			break
	var phase := 1.0 - float(player.anim_t) / float(player.anim_len)
	_check(court.owner_index == -1 and phase >= expected - 0.00001
		and phase <= expected + dt / float(player.anim_len), "%s libera na fase %.3f (alvo %.2f)" % [player.anim, phase, expected])
	var skeleton: Skeleton3D = player.motion.experimental_skeleton
	for side in [".R", ".L"]:
		var foot := skeleton.find_bone("Foot" + side)
		var toe := skeleton.find_bone("Toes" + side)
		if foot < 0 or toe < 0:
			continue
		var ankle := skeleton.to_global(skeleton.get_bone_global_pose(foot).origin)
		var toes := skeleton.to_global(skeleton.get_bone_global_pose(toe).origin)
		var foot_at := Geometry3D.get_closest_point_to_segment(impact, ankle, toes)
		var error := impact - foot_at
		if side == ".L":
			# The kick channel maps to Foot.L in the imported rig. This
			# measures the bone segment, allowing for the shoe surrounding it.
			_check(absf(error.length() - court.BALL_R) < 0.09,
				"%s chega à bola com o pé da batida" % player.anim)
		print("%s %s: distância do eixo do pé à superfície da bola %.3f m · erro frente %.3f, altura %.3f, lado %.3f" %
			[player.anim, side, error.length() - court.BALL_R, error.dot(direction), error.y, error.dot(direction.cross(Vector3.UP))])

func _check_feint(output: String) -> void:
	var carrier = court.athletes[court.human_index]
	var challenger = court.athletes.filter(func(athlete): return athlete.team != carrier.team and not athlete.keeper)[0]
	carrier.node.position = Vector3.ZERO
	carrier.velocity = Vector3.FORWARD * 4.5
	court.owner_index = carrier.index
	var chest: int = carrier.motion.experimental_skeleton.find_bone("Chest")
	var camera := Camera3D.new()
	if DisplayServer.get_name() != "headless":
		root.add_child(camera)
		camera.look_at_from_position(Vector3(2.3, 1.3, -2.7), Vector3.UP * 0.8)
		camera.make_current()
		DirAccess.make_dir_recursive_absolute(output)
	for direction in [-1.0, 1.0]:
		carrier.anim_t = 0.0
		court._animate_all(1.0 / 120.0)
		var neutral: Quaternion = carrier.motion.experimental_skeleton.get_bone_pose_rotation(chest)
		challenger.node.position = Vector3.RIGHT * direction * 0.55
		challenger.facing = Vector3.LEFT * direction
		challenger.tackle_t = 0.4
		# Select a roll above the tackle ceiling, then let the match consume it.
		var prior_state: int = court._rng.state
		while true:
			var roll_state: int = court._rng.state
			if court._rng.randf() > 0.98:
				court._rng.state = roll_state
				break
		court._tackle_contact(challenger)
		court._rng.state = prior_state
		_check(carrier.anim == ("fut_finta_r" if direction < 0.0 else "fut_finta_l") and court.owner_index == carrier.index, "finta conserva posse e reage ao lado %s" % direction)
		carrier.anim_t = carrier.anim_len * 0.52
		court._animate_all(1.0 / 120.0)
		var posed: Quaternion = carrier.motion.experimental_skeleton.get_bone_pose_rotation(chest)
		var angle := rad_to_deg(neutral.angle_to(posed))
		_check(angle > 15.0 and angle < 32.0, "rotação do peito na finta %.2f graus" % angle)
		if camera.is_inside_tree():
			await process_frame
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png(output.path_join("finta-%d.png" % int(direction))) == OK, "captura de finta")
	if not camera.is_inside_tree():
		camera.free()

func _check_early_slide(against_carrier := false) -> void:
	var athlete = court.athletes[court.human_index]
	court.state = "play"
	court.owner_index = -1
	athlete.node.position = Vector3.ZERO
	athlete.facing = Vector3.RIGHT
	athlete.intent = Vector3.RIGHT
	athlete.tackle_cool = 0.0
	athlete.stamina = 1.0
	court.ball.position = Vector3(0.55, court.BALL_R, 0.0)
	court.ball_velocity = Vector3.ZERO
	var rng_state: int = court._rng.state
	if against_carrier:
		var carrier = court.athletes.filter(func(other): return other.team != athlete.team and not other.keeper)[0]
		carrier.node.position = Vector3(0.68, 0, 0.24)
		carrier.facing = Vector3.FORWARD
		carrier.velocity = carrier.facing * 4.0
		carrier.intent = carrier.facing
		court.owner_index = carrier.index
		court.ball.position = Vector3(0.66, court.BALL_R, 0.22)
		while true:
			var roll_state: int = court._rng.state
			if court._rng.randf() < 0.30:
				court._rng.state = roll_state
				break
	court._tackle(athlete)
	court._step_athletes(1.0 / 120.0, true)
	court._rng.state = rng_state
	court._animate_all(1.0 / 120.0)
	var phase: float = 1.0 - athlete.anim_t / athlete.anim_len
	_check(court.owner_index == -1 and court.ball_velocity.length() > 1.0 and athlete.anim == "fut_carrinho" and absf(phase - 0.20) < 0.001,
		"carrinho cedo abre a perna no toque, fase %.3f" % phase)
	var skeleton: Skeleton3D = athlete.motion.experimental_skeleton
	var closest := INF
	for name in ["Toes.L", "Toes.R"]:
		var toe := skeleton.find_bone(name)
		var tip := skeleton.to_global(skeleton.get_bone_global_pose(toe).origin)
		var gap := absf(tip.distance_to(court.ball.global_position) - float(court.BALL_R))
		closest = minf(closest, gap)
		print("FUTEBOL_CARRINHO ", name, " à superfície=", gap)

	_check(closest <= 0.075, "ponta do pé chega à bola no carrinho preparado")

func _check_knee_celebration(output: String) -> void:
	var striker = court.athletes[court.human_index]
	striker.node.position = Vector3.ZERO
	striker.anim_t = 0.0
	court.last_kicker = striker.index
	court._in_net = 1.0 if striker.team == 0 else -1.0
	court.ball.position = Vector3(court._in_net * (court.HALF_LENGTH + 0.5), court.BALL_R, 0.0)
	var prior: int = court.score[striker.team]
	court._check_goal()
	_check(court.score[striker.team] == prior + 1 and striker.celebration_left > 0.0, "gol inicia celebração")
	striker.celebrate_clip = "fut_comemora_joelho"
	var skeleton: Skeleton3D = striker.motion.experimental_skeleton
	var hip := skeleton.find_bone("Hips")
	var height: Array[float] = []
	var camera := Camera3D.new()
	if DisplayServer.get_name() != "headless":
		root.add_child(camera)
		camera.look_at_from_position(Vector3(2.4, 1.1, 2.1), Vector3.UP * 0.75)
		camera.make_current()
		DirAccess.make_dir_recursive_absolute(output)
	for frame in 125:
		striker.celebration_left = court.celebration_time - float(frame) / 60.0
		court._animate_all(1.0 / 60.0)
		if frame in [0, 52, 124]:
			height.append(skeleton.to_global(skeleton.get_bone_global_pose(hip).origin).y)
			if camera.is_inside_tree():
				await process_frame
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png(output.path_join("joelho-%03d.png" % frame)) == OK, "captura da celebração")
	_check(height[0] - height[1] > 0.12 and absf(height[2] - height[0]) < 0.09,
		"celebração abaixa e volta a ficar de pé: %s" % [height])
	if not camera.is_inside_tree():
		camera.free()

func _run() -> void:
	root.get_node("GameConfig").set_meta("futebol_settings", {"duration": 600})
	change_scene_to_file("res://game/soccer/soccer.tscn")
	await _wait(1.0)
	court = current_scene
	# Let the pre-match presentation start and finish (it holds the match).
	var started := 0.0
	while not court.presenting and started < 3.0:
		await _wait(0.1)
		started += 0.1
	while court.presenting:
		await _wait(0.2)
	var args := OS.get_cmdline_user_args()
	if "--poses" in args:
		_measure_poses()
		_finalize()
		quit(0)
		return
	if "--comemoracao" in args:
		court.set_physics_process(false)
		await _check_knee_celebration(args[1] if args.size() > 1 else "user://captura_comemoracao")
		_finalize()
		quit(1 if _failed else 0)
		return
	if "--carrinho" in args or "--carrinho-lateral" in args:
		court.set_physics_process(false)
		_check_early_slide("--carrinho-lateral" in args)
		if args.size() > 1 and DisplayServer.get_name() != "headless":
			var camera := Camera3D.new()
			root.add_child(camera)
			camera.look_at_from_position(Vector3(1.7, 1.05, 2.5), Vector3(0.2, 0.5, 0))
			camera.make_current()
			await process_frame
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png(args[1]) == OK, "captura de carrinho")
		_finalize()
		quit(1 if _failed else 0)
		return
	if "--finta" in args:
		court.set_physics_process(false)
		await _check_feint(args[1] if args.size() > 1 else "user://captura_finta")
		_finalize()
		quit(1 if _failed else 0)
		return
	if "--conducao" in args:
		court.set_physics_process(false)
		await _check_dribble(args[1] if args.size() > 1 else "user://captura_conducao")
		_finalize()
		quit(1 if _failed else 0)
		return
	court.autoplay = true
	court.state = "play"
	await _wait(0.5)
	var L: float = court.HALF_LENGTH
	await _scenario("chute forte para fora (ao lado do gol)", Vector3(L - 0.3, 1.0, 5.0), Vector3(32.0, 2.0, 0.0), 4.0)
	var before: Array = court.score.duplicate()
	await _scenario("chute por cima do travessão", Vector3(L - 0.3, 2.8, 0.5), Vector3(30.0, 1.0, 0.0), 4.0)
	_check(court.score == before, "chute por cima do travessão não vale gol (placar %s)" % [court.score])
	if court.state == "goal":
		court.score = before
	await _scenario("bola parada na linha do gol", Vector3(L + 0.05, court.BALL_R, 0.8), Vector3.ZERO, 6.0)
	await _scenario("bola parada no canto", Vector3(L - 0.25, court.BALL_R, court.HALF_WIDTH - 0.25), Vector3.ZERO, 8.0)
	await _scenario("bola parada atrás da rede", Vector3(L + 1.2, court.BALL_R, court.GOAL_HALF + 0.8), Vector3.ZERO, 6.0)
	court.set_physics_process(false)
	_check_kick_contact(false)
	_check_kick_contact(true)
	_check_early_slide()
	for keeper in court.athletes:
		if not keeper.keeper:
			continue
		var field_side: float = court._side(keeper.team)
		keeper.node.position = Vector3(-(court.HALF_LENGTH - 1.0) * field_side, 0.0, 0.0)
		keeper.facing = Vector3.RIGHT * field_side
		keeper.node.rotation.y = atan2(keeper.facing.x, keeper.facing.z)
		court.owner_index = -1
		keeper.anim_t = 0.0
		keeper.stun = 0.0
		court.ball.position = keeper.node.position + keeper.facing * 1.15 + Vector3.UP * 1.40
		court.ball_velocity = keeper.facing * 8.0
		court._animate_all(0.0)
		var departing_hand: Vector3 = keeper.motion.palm_surface(1.0)[0]
		court.ball_velocity = -court.ball_velocity
		court._animate_all(0.0)
		var receiving_hand: Vector3 = keeper.motion.palm_surface(1.0)[0]
		_check(receiving_hand.distance_to(court.ball.position) + 0.02 < departing_hand.distance_to(court.ball.position),
			"goleiro %d prepara a mão para bola alta em aproximação" % keeper.index)
		for sample in [[0.35, "fut_encaixe_baixo"], [1.50, "fut_encaixe_alto"]]:
			court.owner_index = -1
			court.last_touch_team = 1 - keeper.team
			keeper.stun = 0.0
			court.ball.position = keeper.node.position + keeper.facing * 0.25 + Vector3.UP * float(sample[0])
			court.ball_velocity = -keeper.facing * 8.0
			court._keeper(keeper, 1.0 / 60.0)
			_check(court.owner_index == keeper.index and keeper.anim == sample[1],
				"goleiro %d encaixa bola a %.2f m com %s" % [keeper.index, sample[0], sample[1]])
		keeper.pending.clear()
		court.owner_index = keeper.index
		court.ball.position = keeper.node.position + keeper.facing * 0.35 + Vector3.UP * 0.95
		court._animate_all(1.0 / 60.0)
		for side in [-1.0, 1.0]:
			var palm: Vector3 = keeper.motion.palm_surface(side)[0]
			var gap := absf(palm.distance_to(court.ball.position) - court.BALL_R)
			_check(gap < 0.06, "goleiro %d: luva %.0f a %.3f m da bola segura" % [keeper.index, side, gap])
		court.owner_index = -1
		var impact: Vector3 = keeper.node.position + keeper.facing * 0.48 + Vector3.UP * 1.20
		court.ball.position = impact
		court.ball_velocity = -keeper.facing * 18.0
		court._keeper_parry(keeper)
		_check(keeper.anim == "fut_defesa_centro" and court.ball_velocity.dot(keeper.facing) > 0.0,
			"goleiro %d usa defesa central e rebate no evento físico" % keeper.index)
		var snapshot: Dictionary = court.NET_STATE.pack(court)
		keeper.parry_point = Vector3.INF
		_check(court.NET_STATE.apply(court, snapshot) and keeper.parry_point.is_equal_approx(impact),
			"goleiro %d: ponto do espalmo atravessa o estado LAN" % keeper.index)
		if args.size() > 1 and "--capturar-goleiro" in args and DisplayServer.get_name() != "headless":
			var camera := Camera3D.new()
			root.add_child(camera)
			var focus: Vector3 = keeper.node.position + Vector3.UP * 0.85
			camera.look_at_from_position(focus + keeper.facing * 2.4 + Vector3(0, 0.45, 1.9), focus)
			camera.make_current()
			court._animate_all(0.0)
			await process_frame
			await RenderingServer.frame_post_draw
			var output := args[1].path_join("goleiro-%d-espalmo.png" % keeper.index)
			_check(root.get_texture().get_image().save_png(output) == OK, "captura do espalmo")
			camera.queue_free()
		court.ball.position += keeper.facing * 0.35
		court._animate_all(0.0)
		var nearer := INF
		for side in [-1.0, 1.0]:
			var palm: Vector3 = keeper.motion.palm_surface(side)[0]
			nearer = minf(nearer, absf(palm.distance_to(impact) - court.BALL_R))
		_check(nearer < 0.10, "goleiro %d: folga da luva no ponto do espalmo %.3f m" % [keeper.index, nearer])
		var output := args[1] if args.size() > 1 and "--capturar-goleiro" in args else ""
		await _check_lateral_parry(keeper, 0.65, -1.0, output)
		await _check_lateral_parry(keeper, 1.37, 1.0, output)
	load("res://tools/save_seguro.gd").restore(BACKUP)
	print("VERIFICA_BOLA_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)

func _check_lateral_parry(keeper, height: float, side: float, output: String) -> void:
	var lateral: Vector3 = keeper.facing.cross(Vector3.UP) * side
	var point: Vector3 = keeper.node.position + keeper.facing * 0.30 + lateral * 0.65 + Vector3.UP * height
	court.ball.position = point
	court.ball_velocity = -keeper.facing * 18.0
	court._keeper_parry(keeper)
	var expected := "fut_defesa_r" if side > 0 else "fut_defesa_l"
	_check(keeper.anim == expected and court.ball_velocity.dot(keeper.facing) > 0.0,
		"espalmo lateral %.2f m usa %s" % [height, expected])
	var skeleton: Skeleton3D = keeper.motion.experimental_skeleton
	var hips := skeleton.find_bone("Hips")
	var chest := skeleton.find_bone("Chest")
	var camera: Camera3D
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		court._message.hide()
		camera = Camera3D.new()
		root.add_child(camera)
		var focus: Vector3 = keeper.node.position + lateral * 0.3 + Vector3.UP * 0.65
		camera.look_at_from_position(focus + keeper.facing * 3.0 - lateral * 1.3 + Vector3.UP * 0.3, focus)
		camera.make_current()
	var recovered := 0.0
	for frame in 50:
		keeper.anim_t = maxf(0.001, keeper.anim_len - float(frame) / 60.0)
		court._animate_all(1.0 / 60.0)
		if frame == 0:
			var gap := INF
			for arm in [-1.0, 1.0]:
				var palm: Vector3 = keeper.motion.palm_surface(arm)[0]
				gap = minf(gap, absf(palm.distance_to(point) - court.BALL_R))
			_check(gap < 0.18, "luva no espalmo lateral a %.3f m da bola" % gap)
		if frame == 49:
			recovered = (skeleton.get_bone_global_pose(chest).origin - skeleton.get_bone_global_pose(hips).origin).normalized().dot(Vector3.UP)
		if camera != null and frame in [0, 30, 49]:
			await process_frame
			await RenderingServer.frame_post_draw
			var filename := "goleiro-%d-%s-%02d.png" % [keeper.index, expected, frame]
			_check(root.get_texture().get_image().save_png(output.path_join(filename)) == OK, "captura do espalmo lateral")
		if frame == 0:
			court.ball.position += keeper.facing * 0.55
	_check(recovered > 0.85, "goleiro recupera tronco vertical no fim do espalmo: %.2f" % recovered)
	if camera != null:
		camera.queue_free()

func _check_dribble(out: String) -> void:
	var player = court.athletes[court.human_index]
	court.owner_index = player.index
	player.facing = Vector3.RIGHT
	player.node.rotation.y = PI * 0.5
	player.anim_t = 0.0
	player.celebration_left = 0.0
	for teammate in court.athletes:
		if teammate != player:
			teammate.node.hide()
	for layer in court.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	var camera := Camera3D.new()
	camera.fov = 38.0
	root.add_child(camera)
	camera.make_current()
	DirAccess.make_dir_recursive_absolute(out)
	var args := OS.get_cmdline_user_args()
	var mesh_sweep := "--malha-sequencia" in args
	var curved := "--curva" in args
	var controlled := "--controles" in args
	var running_pickup := controlled and "--recepcao-em-corrida" in args
	var control_direction := Vector3.RIGHT if "--reta" in args else Vector3.FORWARD
	var seat: Variant = court.controllers.find_key(player.index)
	if controlled and seat == null:
		_check(false, "atleta com controle local")
		return
	var sample_mesh := DisplayServer.get_name() != "headless" and (mesh_sweep or "--malha" in args)
	if sample_mesh:
		# The verifier advances simulation manually. Sample both objects at that pose.
		player.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		court.ball.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for speed in [5.0, 8.0]:
		# Leave room for the curved sprint to finish before reaching the sideline.
		player.node.position = Vector3(-8, 0, 4.0 if curved or controlled else 0.0)
		player.facing = Vector3.RIGHT
		player.node.rotation.y = PI * 0.5
		player.velocity = Vector3.ZERO if controlled else Vector3.RIGHT * speed
		player.stamina = 1.0
		player.touch = 0.0
		if running_pickup:
			court.owner_index = -1
			for frame in 24:
				court._control(int(seat), {"x": 1.0, "z": 0.0, "sprint": speed == 8.0}, 1.0 / 60.0)
				court._step_athletes(1.0 / 60.0, true)
				court._animate_all(1.0 / 60.0)
		court.ball.position = player.node.position + Vector3(0.42, court.BALL_R, 0)
		if running_pickup:
			court.ball_velocity = player.velocity
			court._pickups()
			_check(court.owner_index == player.index, "recepção do atleta em movimento")
			print("FUTEBOL_RECEPCAO velocidade_m_s=", player.velocity.length())
		var peak_gap := 0.0
		var contacts := 0
		var smallest_shin_gap := INF
		var closest_shin_frame := -1
		var top_speed := 0.0
		var slowest_ball_advance := INF
		for frame in 110:
			var before := floori(player.touch - court.DRIBBLE_CONTACT_PHASE)
			if controlled:
				var intent := Vector3.RIGHT if frame < 36 else control_direction
				court._control(int(seat), {"x": intent.x, "z": intent.z, "sprint": speed == 8.0}, 1.0 / 60.0)
				court._step_athletes(1.0 / 60.0, true)
				top_speed = maxf(top_speed, player.velocity.length())
			elif curved:
				var turn := smoothstep(12.0, 36.0, float(frame)) * PI * 0.5
				player.node.rotation.y = PI * 0.5 + turn
				player.facing = Vector3.RIGHT.rotated(Vector3.UP, turn)
				player.velocity = player.facing * speed
			if not controlled:
				player.node.position += player.velocity / 60.0
			var previous_ball: Vector3 = court.ball.position
			court._step_ball(1.0 / 60.0)
			if contacts > 0:
				var advance: float = (court.ball.position - previous_ball).dot(player.facing)
				slowest_ball_advance = minf(slowest_ball_advance, advance)
			court._animate_all(1.0 / 60.0)
			var touching := floori(player.touch - court.DRIBBLE_CONTACT_PHASE) > before
			if sample_mesh:
				# Advance rendering at the same cadence for a point sample and a full sweep.
				player.motion.experimental_skeleton.force_update_all_bone_transforms()
				await RenderingServer.frame_post_draw
				if mesh_sweep or frame == (11 if speed == 5.0 else 2):
					var mesh_gap := _measure_dribble_mesh(player.node, speed, frame, touching)
					if mesh_sweep and mesh_gap < 0.0:
						_check(false, "bola atravessa a malha no quadro %d, folga %.4f m" % [frame, mesh_gap])
			var skeleton: Skeleton3D = player.motion.experimental_skeleton
			for side in [".L", ".R"]:
				var knee := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Shin" + side)).origin)
				var ankle := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot" + side)).origin)
				var axis := Geometry3D.get_closest_point_to_segment(court.ball.position, knee, ankle)
				var shin_gap: float = court.ball.position.distance_to(axis) - court.BALL_R
				if shin_gap < smallest_shin_gap:
					smallest_shin_gap = shin_gap
					closest_shin_frame = frame
			if "--sequencia" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless" and frame <= 36 and frame % 3 == 0:
				var focus: Vector3 = player.node.position + Vector3.UP * 0.66
				camera.look_at_from_position(focus + Vector3(0.6, 0.6, 2.8), focus)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png(out.path_join("conducao-%d-%03d.png" % [speed, frame])) == OK,
					"captura da sequência de condução")
				if speed == 8.0 and frame == 27:
					camera.look_at_from_position(focus + Vector3(2.6, 0.9, -1.4), focus)
					await RenderingServer.frame_post_draw
					await RenderingServer.frame_post_draw
					_check(root.get_texture().get_image().save_png(out.path_join("conducao-8-027-obliqua.png")) == OK,
						"captura oblíqua da condução")
			if not touching:
				continue
			if controlled:
				print("FUTEBOL_CONTROLE_TOQUE quadro=", frame, " velocidade_m_s=", player.velocity.length())
			var gap := INF
			for side in [".L", ".R"]:
				var ankle := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot" + side)).origin)
				var toes := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Toes" + side)).origin)
				var axis := Geometry3D.get_closest_point_to_segment(court.ball.position, ankle, toes)
				gap = minf(gap, court.ball.position.distance_to(axis) - court.BALL_R)
			peak_gap = maxf(peak_gap, gap)
			contacts += 1
			if (contacts == 3 or (contacts == 1 and mesh_sweep)) and DisplayServer.get_name() != "headless":
				var focus: Vector3 = player.node.position + Vector3.UP * 0.66
				camera.look_at_from_position(focus + Vector3(0.6, 0.6, 2.8), focus)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var suffix := "-primeiro-toque" if contacts == 1 else ""
				_check(root.get_texture().get_image().save_png(out.path_join("conducao-%d%s.png" % [speed, suffix])) == OK,
					"captura do toque na condução")
		_check(contacts >= 3 and is_finite(peak_gap), "condução %.1f m/s: %d toques, maior folga %.3f m" % [speed, contacts, peak_gap])
		print("FUTEBOL_CONDUCAO velocidade=%.1f menor_folga_eixo_canela_m=%.4f quadro=%d" %
			[speed, smallest_shin_gap, closest_shin_frame])
		print("FUTEBOL_CONDUCAO velocidade=%.1f menor_avanco_bola_m=%.4f" % [speed, slowest_ball_advance])
		if controlled:
			_check(player.facing.dot(control_direction) > 0.95 and court.owner_index == player.index,
				"controle conclui o percurso com posse")
			print("FUTEBOL_CONTROLE sprint=", speed == 8.0, " pico_m_s=", top_speed)

func _measure_dribble_mesh(athlete: Node3D, speed: float, frame: int, touching: bool) -> float:
	var closest := INF
	var closest_shoe := INF
	var closest_mesh := NodePath()
	var closest_point := Vector3.INF
	var vertices := 0
	for child in athlete.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if not instance.is_visible_in_tree() or instance.skin == null:
			continue
		var baked := instance.bake_mesh_from_current_skeleton_pose()
		if baked == null:
			continue
		var shoe := String(instance.name).begins_with("Item__shoes_")
		for surface in baked.get_surface_count():
			var points: PackedVector3Array = baked.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point in points:
				var world := instance.to_global(point)
				if world.y > court.ball.global_position.y + court.BALL_R:
					continue
				vertices += 1
				var gap: float = world.distance_to(court.ball.global_position) - court.BALL_R
				if shoe:
					closest_shoe = minf(closest_shoe, gap)
				if gap < closest:
					closest = gap
					closest_mesh = athlete.get_path_to(instance)
					closest_point = athlete.to_local(world)
	_check(vertices > 0 and is_finite(closest), "amostra de vértices da malha animada")
	print("FUTEBOL_MALHA velocidade=%.1f quadro=%d vertices=%d distancia_m=%.4f" %
		[speed, frame, vertices, closest])
	print("FUTEBOL_MALHA_PECA ", closest_mesh, " ponto_local=", closest_point)
	if touching:
		_check(is_finite(closest_shoe), "amostra de vértices do calçado no toque")
		print("FUTEBOL_MALHA_TOQUE velocidade=%.1f quadro=%d folga_calcado_m=%.4f" %
			[speed, frame, closest_shoe])
	return closest

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)

## Samples only the synchronous pose update at fixed phases.
func _measure_poses() -> void:
	court.set_physics_process(false)
	var carrier = court.athletes[court.human_index]
	const DT := 1.0 / 120.0
	const WARMUP := 120
	const SAMPLES := 480
	for action in ["conducao", "fut_passe", "fut_chute", "fut_carrinho"]:
		var times := PackedFloat64Array()
		court.owner_index = carrier.index if action == "conducao" else -1
		carrier.velocity = carrier.facing * 4.0 if action == "conducao" else Vector3.ZERO
		carrier.anim = action
		carrier.anim_len = carrier.motion.clip_length(action)
		for frame in WARMUP + SAMPLES:
			carrier.touch = float(frame) * 0.03
			carrier.anim_t = carrier.anim_len * (1.0 - float(frame % 120) / 120.0)
			var begin := Time.get_ticks_usec()
			court._animate_all(DT)
			if frame >= WARMUP:
				times.push_back(float(Time.get_ticks_usec() - begin))
		var total := 0.0
		for value in times:
			total += value
		times.sort()
		print("FUTEBOL_CPU %s · %d atletas · %d amostras · média %.3f ms · p95 %.3f ms" % [
			action, court.athletes.size(), times.size(), total / times.size() / 1000.0, times[int(times.size() * 0.95)] / 1000.0])
