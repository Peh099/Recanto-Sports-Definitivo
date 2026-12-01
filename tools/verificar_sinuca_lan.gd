extends SceneTree
## Launch one --host and three --join processes at --max-fps 60; reports go to the chosen path.
## --chalk-only isolates chalking; --capture <png> saves the contact frame.
var game: Node3D
var is_host := false
var report := ""
var elapsed := 0.0
var prepared := false
var stage := 0
var wait := 0.0
var saw_chalk := false
var saw_shot := false
var saw_assignment := false
var rejected_probe := false
var saw_tip_contact := false
var capture_path := ""
var chalk_only := false
var followed_through := false
var recovered := false
var recovery_samples := 0
var recovery_max_step := 0.0
var recovery_previous := Quaternion.IDENTITY

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	is_host = "--host" in args
	chalk_only = "--chalk-only" in args
	if "--report" in args: report = args[args.find("--report")+1]
	if "--capture" in args: capture_path = args[args.find("--capture")+1]
	_start.call_deferred()

func _start() -> void:
	root.get_node("GameConfig").set_meta("sinuca_settings",{"size":2,"network":"host" if is_host else "join","address":"127.0.0.1"})
	game = load("res://game/billiards/billiards.tscn").instantiate()
	root.add_child(game)

func _process(dt: float) -> bool:
	if game == null: return false
	elapsed += dt
	wait += dt
	if is_host:
		if game.peers.size() == 4 and not prepared:
			prepared = true
			game.rules.turn = 1
			game.rules.breaking = false
			game._prepare_turn()
		if game.state == "chalking" and game.rules.turn == 1: saw_chalk = true
		if game.state == "rolling": saw_shot = true
	else:
		saw_assignment = saw_assignment or game.local_slot >= 0
		if game.local_slot == 1 and game._my_turn():
			if stage == 0:
				game._command({"action":"chalk"})
				stage = 1
				wait = 0
			elif not chalk_only and stage == 1 and wait > 1.7 and game.chalk[1] > 0.99:
				game._command({"action":"place","p":Vector2(0.115,0.97)})
				stage = 2
				wait = 0
			elif stage == 2 and wait > 0.3 and not game.rules.ball_in_hand:
				game.called = 1
				game.angle = (game.physics.balls[1].p-game.physics.balls[0].p).angle()
				game.power = 0.3
				game.aim_locked = true
				game._request_shot()
				stage = 3
		elif game.local_slot > 1 and not rejected_probe:
			game._command({"action":"chalk"})
			rejected_probe = true
		if game.state == "chalking": saw_chalk = true
		if game.state == "rolling": saw_shot = true
	if game.state == "chalking" and game.rules.turn == 1 and game.state_time > 0.45:
		if chalk_only and game.local_slot != 1 and game.camera_mode == 0:
			game.toggle_view()
		var actor = game.actors[1]
		var own: bool = game.camera_mode == 0
		var cue: Node3D = game.view_cue if own else actor.cue
		var chalk: Node3D = game.view_chalk if own else actor.chalk_mesh
		var face := chalk.global_position - cue.global_basis.z * 0.011
		if not saw_tip_contact and chalk.visible and face.distance_to(cue.global_position) < 0.001:
			saw_tip_contact = true
			if not capture_path.is_empty() and DisplayServer.get_name() != "headless":
				RenderingServer.frame_post_draw.connect(_capture, CONNECT_ONE_SHOT)
	if not chalk_only and game.state == "rolling" and game.rules.turn == 1:
		_sample_recovery()
	if elapsed > 28:
		var success: bool = (prepared if is_host else saw_assignment and game.actors.size() == 4)
		success = success and saw_chalk and saw_tip_contact and (chalk_only or (saw_shot and followed_through and recovered and recovery_samples >= 3 and recovery_max_step < 24.0))
		var data := {"success":success,"host":is_host,"slot":game.local_slot,"peers":game.peers.size(),"actors":game.actors.size(),"chalk":saw_chalk,"tip_contact":saw_tip_contact,"shot":saw_shot,"follow_through":followed_through,"recovered":recovered,"recovery_samples":recovery_samples,"cue_max_step_deg":recovery_max_step,"state":game.state,"stage":stage}
		if not report.is_empty():
			var file := FileAccess.open(report,FileAccess.WRITE)
			file.store_string(JSON.stringify(data))
		print("SINUCA_LAN_VERIFY ",JSON.stringify(data))
		quit(0 if success else 1)
	return false

func _capture() -> void:
	root.get_texture().get_image().save_png(capture_path)

func _sample_recovery() -> void:
	var shooter = game.actors[1]
	if game.stroke_time < 0.55 and shooter.stance > 0.95:
		followed_through = true
	if not followed_through or recovered or game.stroke_time < 0.55:
		return
	var cue_pose: Quaternion = shooter.cue.quaternion
	if recovery_samples > 0:
		recovery_max_step = maxf(recovery_max_step, rad_to_deg(recovery_previous.angle_to(cue_pose)))
	recovery_previous = cue_pose
	recovery_samples += 1
	if shooter.stance < 0.05:
		recovered = true
		if not capture_path.is_empty() and DisplayServer.get_name() != "headless":
			RenderingServer.frame_post_draw.connect(_capture_recovery, CONNECT_ONE_SHOT)

func _capture_recovery() -> void:
	root.get_texture().get_image().save_png(capture_path.get_basename() + "-recuperacao.png")