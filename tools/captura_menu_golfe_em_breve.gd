extends SceneTree
## Shows golf as "EM BREVE" (sports_launcher.gd COMING_SOON): saves the sport
## cards page and the Olympiad setup page, and prints whether the golf card
## and the golf Olympiad button can be used. Plays nothing.
##   godot --path . --resolution 1280x720 -s res://tools/captura_menu_golfe_em_breve.gd -- <pasta>

func _initialize() -> void:
	_run.call_deferred()

func _settle(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://captura_menu_golfe"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var menu: Node = load("res://game/ui/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _settle(2.0)
	menu.call("_enter_menu")
	await _settle(1.0)
	menu.call("_show", menu.get("_sport_choose"))
	await _settle(1.5)
	root.get_texture().get_image().save_png(out.path_join("esportes-golfe-em-breve.png"))
	var golf_card: Button = null
	for button in menu.get("_sport_choose").find_children("*", "Button", true, false):
		if button.tooltip_text.begins_with("GOLFE"):
			golf_card = button
	print("CAPTURA card golfe: ", golf_card.tooltip_text if golf_card else "nao achado", " disabled=", golf_card.disabled if golf_card else "-")
	# Pressing it must not leave the page.
	if golf_card:
		golf_card.pressed.emit()
	await _settle(1.0)
	print("CAPTURA depois de clicar: pagina de esportes visivel=", menu.get("_sport_choose").visible)
	menu.call("_show", menu.get("_olimp_setup"))
	await _settle(1.5)
	var olimp_golf: Button = menu.get("_olimp_sport_buttons")["golfe"]
	print("CAPTURA olimpiada golfe: '", olimp_golf.text, "' disabled=", olimp_golf.disabled, " marcado=", olimp_golf.button_pressed,
		" ordem=", menu.get("_olimp_order"))
	root.get_texture().get_image().save_png(out.path_join("olimpiada-golfe-em-breve.png"))
	quit()
