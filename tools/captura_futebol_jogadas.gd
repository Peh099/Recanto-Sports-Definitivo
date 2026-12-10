extends SceneTree
## Screenshots of the futebol changes of 2026-12-10: each pitch (futebol.json
## mapas) in play, the Trave Maluca (one goal wide, the other narrow) and the
## keeper's giant hands against normal ones. Bots play both teams.
##   xvfb-run -a godot4 --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/captura_futebol_jogadas.gd -- <pasta>

const SCENE := "res://game/soccer/soccer.tscn"
var _out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_futebol_jogadas"
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("CAPTURA ", name)

func _match(settings: Dictionary) -> Node:
	root.get_node("GameConfig").set_meta("futebol_settings", settings)
	var court: Node = load(SCENE).instantiate()
	root.add_child(court)
	court.autoplay = true
	# Let the team presentation play out (the match waits for it).
	await _wait(0.5)
	var end := Time.get_ticks_msec() + 15000
	while court.presenting and Time.get_ticks_msec() < end:
		await _wait(0.2)
	return court

func _look(court: Node, from: Vector3, at: Vector3) -> void:
	court.set_physics_process(false)
	court.camera.position = from
	court.camera.look_at(at)

func _run() -> void:
	var names: Array = load("res://game/soccer/jogadas_futebol.gd").map_names()
	for i in names.size():
		var court := await _match({"size": 4, "map": i, "mode": "tempo", "duration": 300})
		await _wait(4.0)
		await _shot("campo_%d_%s" % [i, String(names[i]).to_lower().replace(" ", "_")])
		court.queue_free()
		await _wait(0.3)
	# Trave Maluca and the giant hands (Caos, Arena Recanto).
	var court := await _match({"size": 3, "map": 0, "mode": "tempo", "duration": 300, "chaos": true})
	await _wait(2.0)
	var keeper = court.athletes[court.team_size]
	_look(court, keeper.node.position + Vector3(-3.2, 1.6, 2.6), keeper.node.position + Vector3.UP * 1.0)
	court._animate_all(1.0 / 60.0)
	await _shot("maos_normais")
	court.set_physics_process(true)
	court.giant_hands = [9.0, 9.0]
	await _wait(0.4)
	_look(court, keeper.node.position + Vector3(-3.2, 1.6, 2.6), keeper.node.position + Vector3.UP * 1.0)
	court._animate_all(1.0 / 60.0)
	await _shot("maos_gigantes")
	court.set_physics_process(true)
	court.goal_size = [0.55, 1.6]
	court._goal_left = 9.0
	court._refresh_goal_frames()
	await _wait(1.5)
	_look(court, Vector3(9.0, 6.0, 11.0), Vector3(17.0, 1.0, 0.0))
	await _shot("trave_gol_maior")
	_look(court, Vector3(-9.0, 6.0, 11.0), Vector3(-17.0, 1.0, 0.0))
	await _shot("trave_gol_menor")
	quit(0)
