extends SceneTree
## QA of the soundtrack: opens the menu, the shop page and a local match of
## each sport and checks MusicManager plays the expected electro-funk track
## (key, file and that the player is running), then fires the victory and
## defeat stings. Prints one line per check.
##
##   godot --path . --resolution 1280x720 -s res://tools/verificar_musica.gd

var _failed := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	create_timer(120.0, true, false, true).timeout.connect(func():
		printerr("FALHOU: tempo esgotado")
		quit(1))
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _check(where: String, key: String) -> void:
	var music := root.get_node("MusicManager")
	var player: AudioStreamPlayer = music.get_node_or_null(key)
	var path := player.stream.resource_path if player != null and player.stream != null else "(nenhum)"
	var ok: bool = music.current() == key and player != null and player.playing and path.get_file().begins_with("eletrofunk_")
	print(("OK     " if ok else "FALHOU ") + "%s: tocando '%s' (%s)" % [where, music.current(), path.get_file()])
	if not ok:
		_failed = true

func _run() -> void:
	var config := root.get_node("GameConfig")
	change_scene_to_file("res://game/ui/menu.tscn")
	await _wait(2.5)
	_check("menu", "recanto_menu")
	var menu := current_scene
	menu.call("_open_wardrobe", 0)
	await _wait(2.0)
	_check("perfil", "recanto_menu")
	menu.call("_open_wardrobe", 1)
	await _wait(2.0)
	_check("inventário", "vestiario")
	menu.call("_open_wardrobe", 2)
	await _wait(2.0)
	_check("loja", "vestiario")
	menu.call("_show", menu.get("_main_menu"))
	await _wait(2.0)
	_check("volta ao menu", "recanto_menu")
	config.set_meta("basketball_settings", {"teams": [0, 1], "duration": 180,
		"scene": "res://game/basketball/basketball.tscn", "size": 1, "bots": ["Automático", "Automático"],
		"home": 1, "away": 1, "network": "", "address": "", "practice": false})
	change_scene_to_file("res://game/basketball/basketball.tscn")
	await _wait(2.5)
	_check("basquete", "basquete")
	var bots: Array[Dictionary] = []
	for slot in range(4):
		bots.append(config.bot_character(slot % 2, slot).to_dict())
	config.set_meta("tennis_entry", {"kind": "local", "team": 0, "count": 2, "length": 0, "simple": 0,
		"difficulty": 1, "local_two": false, "fill_bots": true, "bots": bots})
	change_scene_to_file("res://game/tennis/tennis.tscn")
	await _wait(2.5)
	_check("tênis", "tenis")
	config.set_meta("recanto_volleyball", {"map": 1, "team_size": 2, "points": 7, "allies": [], "rivals": []})
	change_scene_to_file("res://game/volleyball/volleyball.tscn")
	await _wait(2.5)
	_check("vôlei", "volei")
	config.set_meta("futebol_settings", {"duration": 120})
	change_scene_to_file("res://game/soccer/soccer.tscn")
	await _wait(2.5)
	_check("futebol", "futebol")
	var music := root.get_node("MusicManager")
	music.stinger("vitoria")
	await _wait(0.6)
	_check("vitória", "vitoria")
	music.stinger("derrota")
	await _wait(0.6)
	_check("derrota", "derrota")
	print("VERIFICA_MUSICA_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)
