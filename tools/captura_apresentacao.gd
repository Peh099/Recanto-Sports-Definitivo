extends SceneTree
## QA: starts a local match of each sport (basketball 3x3, tennis doubles,
## volleyball 3x3) and saves the pre-match presentation
## (game/ui/recanto/versus_intro.gd) at the "VS" and countdown beats, then
## the court once play is released. Fails if the match is not on hold during
## the presentation or does not start after it.
##
##   godot --path . --resolution 1600x900 -s res://tools/captura_apresentacao.gd -- <pasta-de-saida>

var _out := ""
var _failed := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FALHOU: " + what)
		_failed = true

func _sport(name: String, scene: String) -> void:
	change_scene_to_file(scene)
	await _wait(1.6)
	var court := current_scene
	_check(court != null and court.get("presenting") == true, "%s: partida não ficou em espera na apresentação" % name)
	_shot(name + "_vs")
	await _wait(1.5)
	_shot(name + "_contagem")
	await _wait(3.2)
	_check(court != null and court.get("presenting") == false, "%s: partida não começou depois da apresentação" % name)
	_shot(name + "_jogo")

func _run() -> void:
	var config := root.get_node("GameConfig")
	config.set_meta("basketball_settings", {"teams": [0, 0, 0, 1, 1, 1], "duration": 300,
		"scene": "res://game/basketball/basketball.tscn", "size": 3, "bots": ["Automático", "Automático", "Automático", "Automático", "Automático", "Automático"],
		"home": 3, "away": 3, "network": "", "address": "", "practice": false})
	await _sport("basquete", "res://game/basketball/basketball.tscn")
	var bots: Array[Dictionary] = []
	for slot in range(4):
		bots.append(config.bot_character(slot % 2, slot).to_dict())
	config.set_meta("tennis_entry", {"kind": "local", "team": 0, "count": 4, "length": 0, "simple": 0,
		"difficulty": 1, "local_two": false, "fill_bots": true, "bots": bots})
	await _sport("tenis", "res://game/tennis/tennis.tscn")
	config.set_meta("recanto_volleyball", {"map": 4, "team_size": 2, "points": 7, "allies": [], "rivals": []})
	await _sport("volei", "res://game/volleyball/volleyball.tscn")
	print("CAPTURA_APRESENTACAO_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)
