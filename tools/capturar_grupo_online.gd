extends SceneTree
## Dev tool (online group, no Steam: sample members set by hand):
## 1. the leader's "Nova partida" page placing members, a member's request
##    for an empty seat on the other team, and the member's own view;
## 2. the loading screen that replaced the sport rooms (host waiting for a
##    member who never arrives), for all six sports.
## Pictures go to production/qa/evidence/grupo-online-<date>/; prints
## CAPTURA_GRUPO_OK or CAPTURA_GRUPO_FALHOU.
##   tools/rodar_oculto.sh tools/capturar_grupo_online.gd

var _folder := ""
var _errors: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print("[captura] ", "ok   " if ok else "FALHA ", what)
	if not ok:
		_errors.append(what)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	_folder = ProjectSettings.globalize_path("res://production/qa/evidence/grupo-online-%s" % Time.get_date_string_from_system())
	DirAccess.make_dir_recursive_absolute(_folder)
	var menu: Node = load("res://game/ui/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _settle(2.0)
	menu.call("_enter_menu")
	await _settle(1.0)
	var catalog: GDScript = load("res://game/volleyball/catalog.gd")
	var look: GDScript = load("res://game/avatar/avatar_look.gd")
	var me_id: int = root.get_node("Net").call("my_steam_id")
	var setup: Node = menu.get("_match_setup")
	menu.call("_open_match", "basquete")
	await _settle(2.0)
	setup.set_process(false)
	setup.set("_preview_group", true)
	# 2 × 2, no bots: the member takes the first empty seat (the rivals').
	var formato: Object = setup.get("_choices").formato
	formato.call("select", 1)
	setup.get("_bots_by_mode").online = {}
	var members := [{"id": me_id, "name": "Pedrao", "owner": true, "ready": true, "look": look.local_look(), "seat": ""},
		{"id": 111, "name": "Hian", "owner": false, "ready": true, "look": catalog.bot_look("Hian", Color("#60e3bb")), "seat": ""}]
	setup.set("_members", members)
	setup.call("_fit")
	await _settle(2.0)
	var assign: Dictionary = setup.get("_assign")
	_check(String(assign.find_key("111")) == "1:0", "membro entra na primeira vaga vazia do rival (%s)" % str(assign))
	await _shot("01-lider-membro-no-rival")
	# The member asks for the empty seat next to the leader.
	members[1]["seat"] = "0:1|1"
	setup.set("_members", members)
	setup.call("_fit")
	await _settle(1.5)
	assign = setup.get("_assign")
	_check(String(assign.find_key("111")) == "0:1", "pedido de vaga vazia troca o membro de time (%s)" % str(assign))
	await _shot("02-lider-membro-trocou-de-time")
	# A seat with a bot is not taken by a request.
	setup.get("_bots_by_mode").online["1:1"] = "Samuel"
	members[1]["seat"] = "1:1|2"
	setup.set("_members", members)
	setup.call("_fit")
	await _settle(1.5)
	assign = setup.get("_assign")
	_check(String(assign.find_key("111")) == "0:1", "pedido para vaga com bot é ignorado (%s)" % str(assign))
	# Vôlei and sinuca: "Seu lado" online (the leader on the visitors).
	for sport in ["volei", "sinuca"]:
		menu.call("_open_match", sport)
		await _settle(1.5)
		setup.set_process(false)
		setup.set("_preview_group", true)
		setup.set("_members", members.map(func(m): return m.merged({"seat": ""}, true)))
		setup.get("_choices").lado.call("select", 1)
		setup.call("_fit")
		await _settle(1.5)
		var you := ""
		var occupants: Dictionary = setup.call("_occupants")
		for key in occupants:
			if occupants[key].kind == "you":
				you = key
		_check(you == "1:0" and setup.call("_section", "lado").visible, "%s: líder no Visitante (%s)" % [sport, you])
		await _shot("02b-lider-visitante-%s" % sport)
	menu.call("_open_match", "volei")
	await _settle(1.0)
	setup.set("_preview_group", false)
	setup.call("_fit")
	_check(not setup.call("_section", "lado").visible, "vôlei local: sem \"Seu lado\" (você sempre em casa)")
	menu.call("_open_match", "basquete")
	await _settle(1.0)
	# The member's view: empty seats are buttons to move.
	var guest_members := [{"id": me_id, "name": "Hian", "owner": false, "ready": true, "look": catalog.bot_look("Hian", Color("#60e3bb")), "seat": ""},
		{"id": 222, "name": "Pedrao", "owner": true, "ready": true, "look": look.local_look(), "seat": ""}]
	setup.set("_preview_group", false)
	setup.set("guest", true)
	setup.set("_members", guest_members)
	setup.set("_assign", {"1:0": str(me_id)})
	setup.call("_fit")
	await _settle(2.0)
	var clickable: Array = setup.get("_seats").find_children("*", "Button", true, false).filter(func(b): return b.focus_mode != Control.FOCUS_NONE)
	_check(clickable.size() == 1, "convidado vê a vaga vazia (sem bot) clicável (%d)" % clickable.size())
	await _shot("03-convidado-vagas-livres")
	setup.set("guest", false)
	# Loading screens: host of a group match waiting for a member.
	var olimp := {"name": "Pedrao", "seats": {"Pedrao": 0, "Hian": 1}, "expected": ["Hian"], "group": true}
	var venue: String = load("res://game/stage/stage.gd").info("basketball_2v2").venue
	_config().set_meta("basketball_settings", {"teams": [0, 1], "duration": 0, "scene": venue, "size": 1,
		"bots": ["Pedrao", "Automático"], "home": 1, "away": 1, "network": "host", "address": "",
		"practice": false, "chaos": false, "olimpiada": olimp})
	await _open_room("res://game/basketball/basketball_session.tscn", "04-carregando-basquete")
	_config().set_meta("recanto_volleyball", {"map": 0, "team_size": 2, "points": 15, "chaos": false, "allies": [], "rivals": []})
	_config().set_meta("volleyball_lan", {"network": "host", "olimpiada": olimp})
	await _open_room("res://game/volleyball/lan_session.tscn", "05-carregando-volei")
	var soccer: GDScript = load("res://game/soccer/regras_futebol.gd")
	_config().set_meta("futebol_settings", soccer.normalize({"size": 2, "side": 0}))
	_config().set_meta("futebol_lan", {"network": "host", "olimpiada": {"name": "Pedrao", "seats": {"Pedrao": 1, "Hian": 3}, "expected": ["Hian"], "group": true}})
	await _open_room("res://game/soccer/lan_futebol.tscn", "06-carregando-futebol")
	var golf: GDScript = load("res://game/golf/golfe_config.gd")
	_config().set_meta("golfe_settings", golf.normalize({"rivals": [golf.RANDOM], "holes": 3, "course": 0}))
	_config().set_meta("golfe_lan", {"network": "host", "olimpiada": olimp})
	await _open_room("res://game/golf/lan_golfe.tscn", "07-carregando-golfe")
	_config().set_meta("tennis_entry", {"kind": "host", "team": 0, "count": 2, "length": 0, "simple": 0,
		"difficulty": 1, "local_two": false, "fill_bots": true, "bots": [], "bot_names": {}, "olimpiada": olimp})
	await _open_room("res://game/tennis/tennis.tscn", "08-carregando-tenis")
	# The leader on the visitors' side: slot 1 (the member breaks at slot 0).
	_config().set_meta("sinuca_settings", {"size": 1, "hotseat": false, "network": "host", "address": "",
		"roster": ["Hian", "Pedrao"], "olimpiada": {"name": "Pedrao", "seats": {"Pedrao": 1, "Hian": 0}, "expected": ["Hian"], "group": true}})
	await _open_room("res://game/billiards/billiards.tscn", "09-carregando-sinuca")
	print("CAPTURA_GRUPO_OK" if _errors.is_empty() else "CAPTURA_GRUPO_FALHOU %s" % "; ".join(_errors))
	quit(0 if _errors.is_empty() else 1)

## Opens a sport room as the group's host and shoots its loading screen.
func _open_room(path: String, title: String) -> void:
	if current_scene != null:
		current_scene.queue_free()
	var room: Node = load(path).instantiate()
	root.add_child(room)
	current_scene = room
	await _settle(5.0)
	var cover := room.find_child("GroupLoading", true, false)
	_check(cover != null, "%s: tela de carregamento no lugar da sala" % path.get_file())
	if path.ends_with("billiards.tscn"):
		_check(int(room.get("local_slot")) == 1 and (room.get("peers") as Dictionary).get(1) == 1, "sinuca: anfitrião na vaga do Visitante (slot %s)" % str(room.get("local_slot")))
	await _shot(title)
	if is_instance_valid(room):
		room.queue_free()
	current_scene = null
	await _settle(0.5)

func _settle(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _shot(title: String) -> void:
	var image := root.get_texture().get_image()
	var path := _folder.path_join(title + ".png")
	print("[captura] ", path, " ", error_string(image.save_png(path)))

func _config() -> Node:
	return root.get_node("GameConfig")
