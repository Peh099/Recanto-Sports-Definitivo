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
	# The online group dock on the main menu (no Steam here: sample members).
	var catalog: GDScript = load("res://game/volleyball/catalog.gd")
	var look: GDScript = load("res://game/avatar/avatar_look.gd")
	var main_box: Control = menu.call("_box", menu.get("_main_menu"))
	var dock: PanelContainer = menu.call("_new_group_dock")
	main_box.add_child(dock)
	var sample := [{"id": 1, "name": "Pedrao", "owner": true, "look": look.local_look()},
		{"id": 2, "name": "Hian", "owner": false, "look": catalog.bot_look("Hian", Color("#60e3bb"))},
		{"id": 3, "name": "Samuel", "owner": false, "look": catalog.bot_look("Samuel", Color("#60e3bb"))}]
	menu.call("_fill_group_bar", dock, sample, 123456789, false, true, {})
	await _settle(2.0)
	await _shot(folder, "01b-grupo-bolinhas")
	# Solo group dock (code entry + Paste + Join).
	menu.call("_fill_group_bar", dock, [sample[0]], 123456789, false, true, {})
	await _settle(1.0)
	await _shot(folder, "01c-grupo-solo-codigo")
	# Guest view on main menu with an open match from the leader.
	menu.call("_fill_group_bar", dock, sample, 123456789, false, false, {"sport": "volei"})
	var play_btn: Button = menu.get("_play_button")
	var fx: GDScript = load("res://game/ui/recanto/menu_fx.gd")
	var visual: GDScript = load("res://game/ui/recanto/recanto_theme.gd")
	play_btn.text = "PARTIDA  ·  VÔLEI"
	fx.sport_button(play_btn, visual.MINT, 44, true)
	menu.call("_action_icon", play_btn, "right", true, 34)
	await _settle(1.0)
	await _shot(folder, "01d-grupo-convidado-menu")
	dock.queue_free()
	menu.call("_fit_play_button")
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
	# The online group (no Steam here: sample members, set by hand). The
	# leader's view, one member ready; then that member's read-only view.
	var setup_page: Node = menu.get("_match_setup")
	var me_id: int = root.get_node("Net").call("my_steam_id")
	var sample_members := [{"id": me_id, "name": "Pedrao", "owner": true, "ready": true, "look": look.local_look()},
		{"id": 111, "name": "Hian", "owner": false, "ready": true, "look": catalog.bot_look("Hian", Color("#60e3bb"))}]
	menu.call("_open_match", "volei")
	setup_page.set_process(false)
	setup_page.set("_preview_group", true)
	setup_page.set("_members", sample_members)
	setup_page.set("_members_key", setup_page.call("_members_hash", sample_members))
	setup_page.call("_fit")
	await _settle(2.0)
	await _shot(folder, "09-grupo-lider")
	var guest_members := [{"id": me_id, "name": "Hian", "owner": false, "ready": false, "look": catalog.bot_look("Hian", Color("#60e3bb"))},
		{"id": 222, "name": "Pedrao", "owner": true, "ready": true, "look": look.local_look()}]
	setup_page.set("_preview_group", false)
	setup_page.set("guest", true)
	setup_page.set("_members", guest_members)
	setup_page.set("_members_key", setup_page.call("_members_hash", guest_members))
	setup_page.set("_assign", {"1:0": str(me_id)})
	setup_page.call("_fit")
	await _settle(2.0)
	await _shot(folder, "10-grupo-convidado")
	# Guest marked Ready.
	guest_members[0]["ready"] = true
	setup_page.set("_members", guest_members)
	setup_page.call("_fit")
	await _settle(1.0)
	await _shot(folder, "10b-grupo-convidado-pronto")
	setup_page.set("guest", false)
	setup_page.set_process(true)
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
