extends SceneTree
## Launch one --host and three --join processes; reports go to the chosen path.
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

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	is_host = "--host" in args
	if "--report" in args: report = args[args.find("--report")+1]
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
			elif stage == 1 and wait > 1.7 and game.chalk[1] > 0.99:
				game._command({"action":"place","p":Vector2(0.115,0.97)})
				stage = 2
				wait = 0
			elif stage == 2 and wait > 0.3 and not game.rules.ball_in_hand:
				game.called = 1
				game.angle = (game.physics.balls[1].p-game.physics.balls[0].p).angle()
				game.power = 0.3
				game._request_shot()
				stage = 3
		elif game.local_slot > 1 and not rejected_probe:
			game._command({"action":"chalk"})
			rejected_probe = true
		if game.state == "chalking": saw_chalk = true
		if game.state == "rolling": saw_shot = true
	if elapsed > 28:
		var success: bool = (prepared and saw_chalk and saw_shot) if is_host else (saw_assignment and saw_chalk and saw_shot and game.actors.size() == 4)
		var data := {"success":success,"host":is_host,"slot":game.local_slot,"peers":game.peers.size(),"actors":game.actors.size(),"chalk":saw_chalk,"shot":saw_shot,"state":game.state,"stage":stage}
		if not report.is_empty():
			var file := FileAccess.open(report,FileAccess.WRITE)
			file.store_string(JSON.stringify(data))
		print("SINUCA_LAN_VERIFY ",JSON.stringify(data))
		quit(0 if success else 1)
	return false
