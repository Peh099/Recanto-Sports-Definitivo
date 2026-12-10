extends SceneTree
## Opens the futebol "Nova partida" page of the menu, picks the Praia do
## Recanto pitch in its "Campo" row and saves a screenshot. Plays nothing.
##   xvfb-run -a godot4 --path . --resolution 1280x720 -s res://tools/captura_menu_futebol_campo.gd -- <pasta>

func _initialize() -> void:
	_run.call_deferred()

func _settle(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://captura_menu_futebol"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var menu: Node = load("res://game/ui/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _settle(2.0)
	menu.call("_enter_menu")
	await _settle(1.0)
	menu.call("_open_match", "futebol")
	await _settle(3.0)
	var setup: Node = menu.get("_match_setup")
	var campo = setup.get("_choices")["campo"]
	campo.select(1)
	await _settle(0.5)
	print("CAPTURA campo=", setup.call("_pick", "campo"))
	root.get_texture().get_image().save_png(out.path_join("menu_campo_praia.png"))
	quit()
