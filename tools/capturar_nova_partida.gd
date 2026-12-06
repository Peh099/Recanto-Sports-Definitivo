extends SceneTree
## Dev tool: opens the menu, then the "Nova partida" page of every sport, and
## saves one screenshot of each (plus the home and main menu) to
## production/qa/evidence/nova-partida-<date>/.
## godot --path . --rendering-method gl_compatibility -s res://tools/capturar_nova_partida.gd

const SPORTS := ["basquete", "tenis", "volei", "futebol", "golfe", "sinuca"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var folder := ProjectSettings.globalize_path("res://production/qa/evidence/nova-partida-%s" % Time.get_date_string_from_system())
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node = load("res://game/ui/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _settle(2.0)
	await _shot(folder, "00-tela-inicial")
	menu.call("_enter_menu")
	await _settle(1.0)
	await _shot(folder, "01-menu-principal")
	var args := OS.get_cmdline_user_args()
	var at := args.find("--iniciar")
	if at != -1 and at + 1 < args.size():
		# Presses Jogar on one sport's page and shoots the match it opens.
		var sport := String(args[at + 1])
		menu.call("_open_match", sport)
		await _settle(3.0)
		var setup: Node = menu.get("_match_setup")
		setup.call("_start")
		await _settle(12.0)
		await _shot(folder, "partida-%s" % sport)
		print("[captura] cena: ", current_scene.scene_file_path if current_scene != null else "?")
		quit()
		return
	for index in SPORTS.size():
		menu.call("_open_match", SPORTS[index])
		await _settle(3.0)
		await _shot(folder, "%02d-nova-partida-%s" % [index + 2, SPORTS[index]])
		if SPORTS[index] == "basquete":
			# The bot picker of the last seat (the visitors' bot, near the bottom right).
			var seats: Node = menu.get("_match_setup").get("_seats")
			var cards := seats.find_children("*", "Button", true, false)
			cards[cards.size() - 1].emit_signal("pressed")
			await _settle(4.0)
			await _shot(folder, "02b-seletor-de-bot")
			for window in menu.find_children("*", "PopupPanel", true, false):
				window.hide()
	menu.call("_open_olympiad")
	await _settle(3.0)
	await _shot(folder, "08-olimpiada")
	print("[captura] pronto: ", folder)
	quit()

func _settle(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _shot(folder: String, title: String) -> void:
	var image := root.get_texture().get_image()
	var path := folder.path_join(title + ".png")
	print("[captura] ", path, " ", error_string(image.save_png(path)))
