extends SceneTree
## The flagstick's physics (game/golf/bola_golfe.gd _pin) in the real golf
## scene: a putt at medium speed straight at the pole (it should be stopped
## and drop in, "Bateu na bandeira e caiu!") and a hard one (it should bounce
## back out), each pictured as the flag wobbles and once the ball is at rest.
## No round is finished, so the profile is never touched.
##
##   tools/rodar_oculto.sh tools/captura_golfe_bandeira.gd <pasta-de-saida>

const MENU := "res://game/ui/menu.tscn"

var _out := ""
var _config: Node

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_golfe_bandeira"
	DirAccess.make_dir_recursive_absolute(_out)
	_config = root.get_node("GameConfig")
	_run.call_deferred()

func _run() -> void:
	# A fresh round for each putt: after a hole the game moves on by itself.
	for shot in [["medio", 3.4], ["forte", 9.5]]:
		_config.goto_scene(MENU)
		await _settled(func(s: Node): return s.scene_file_path == MENU)
		current_scene.call("_golf_launch")
		await _settled(func(s: Node): return s.scene_file_path.begins_with("res://game/golf/"))
		# Past the match's intro.
		await _seconds(7.0)
		var golf := current_scene
		var ball: Variant = _putt(golf, float(shot[1]))
		await _seconds(0.25)
		await _save("%s_batendo" % shot[0])
		await _seconds(0.25)
		await _save("%s_bandeira_balanca" % shot[0])
		await _seconds(2.5)
		await _save("%s_fim" % shot[0])
		print("captura_golfe_bandeira: putt %s (%.1f m/s) → %s, batidas no mastro %d, velocidade na batida %.1f m/s" % [
			shot[0], float(shot[1]), String(ball.state), int(ball.pin_hits), float(ball.pin_speed)])
	print("captura_golfe_bandeira: pronto em %s" % _out)
	quit()

## The current golfer's ball, 1.4 m short of the pin on the green, rolled
## straight at it at [param speed] m/s; the scene follows it like a shot.
func _putt(golf: Node, speed: float) -> Variant:
	var g: Variant = golf.get("golfers")[int(golf.get("current"))]
	var pin: Vector3 = golf.get("COURSE").pin(golf.get("hole_data"))
	var ground: Callable = golf.get("ground")
	var start := pin + Vector3(-1.4, 0.0, 0.0)
	start.y = float(ground.call(start.x, start.z).h) + 0.01
	g.holed = false
	g.ball.launch(start, Vector3(speed, 0.0, 0.0), 0.0, 0.0, 1.0)
	golf.set("state", "voo")
	golf.set("state_time", 0.0)
	return g.ball

func _settled(is_there: Callable) -> void:
	while current_scene == null or not is_there.call(current_scene) or not String(_config.get("_scene_pending")).is_empty() or _cover_up():
		await process_frame
	await _seconds(0.5)

func _cover_up() -> bool:
	for child in root.get_children():
		var script: Script = child.get_script()
		if child != current_scene and script != null and script.resource_path.ends_with("/sports_showcase.gd"):
			return true
	return false

func _seconds(time: float) -> void:
	await create_timer(time, true, false, true).timeout

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_golfe_bandeira: %s" % name)
