extends SceneTree
## Screenshot of the futebol Treino (only your team, empty rival half): the
## match playing by itself a few seconds after the start.
##   xvfb-run -a godot4 --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/captura_futebol_treino.gd -- <pasta>

func _initialize() -> void:
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://captura_futebol_treino"
	DirAccess.make_dir_recursive_absolute(out)
	root.get_node("GameConfig").set_meta("futebol_settings", {"size": 4, "map": 0, "training": true})
	var court: Node = load("res://game/soccer/soccer.tscn").instantiate()
	root.add_child(court)
	court.autoplay = true
	await _wait(0.6)
	root.get_texture().get_image().save_png(out.path_join("treino_inicio.png"))
	await _wait(5.0)
	root.get_texture().get_image().save_png(out.path_join("treino_jogando.png"))
	print("CAPTURA treino ", court.athletes.size(), " atletas, placar ", court.score)
	quit()
