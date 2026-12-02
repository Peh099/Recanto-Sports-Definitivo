extends SceneTree
## QA: the in-match settings show the controls of the sport being played.
## For basketball, volleyball and futebol it opens the pause menu, then
## "Controles": the key list must be that sport's; it changes a key there,
## closes the submenu and checks the match's texts show the new key. In
## tennis it opens "Controles" on its own menu (keys + gamepad). Screenshots
## <sport>_controles.png. The player's saved keys are never touched.
##
##   godot --path . --resolution 1600x900 -s res://tools/verificar_controles_pausa.gd -- <pasta-de-saida>

const KEYS := preload("res://game/core/teclas_esportes.gd")
var _out := ""
var _failures: Array[String] = []

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	KEYS.use_store(KEYS.make_store())
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _check(ok: bool, what: String) -> void:
	print(("OK     " if ok else "FALHOU ") + what)
	if not ok:
		_failures.append(what)

func _press_key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)

## Pause menu -> Controles -> change [param command] to [param code] -> back.
## Waits for the pre-match presentation (a layer-90 CanvasLayer) to end:
## it takes any key to skip itself.
func _after_intro() -> void:
	var waited := 0.0
	while waited < 15.0 and root.find_children("*", "CanvasLayer", true, false).any(func(l): return l.layer == 90 and l.is_inside_tree()):
		await _wait(0.25)
		waited += 0.25

func _pause_keys(sport: String, court: Node, command: String, code: Key, expected: String) -> void:
	await _after_intro()
	var pause: Control = court.pause_menu
	pause.set_open(true)
	await _wait(0.6)
	var button: Button = pause.find_child("KeysBtn", true, false)
	_check(button != null and button.is_visible_in_tree(), "%s: botão Controles na pausa" % sport)
	if button == null:
		return
	button.pressed.emit()
	await _wait(0.5)
	var lists := pause.find_children("*", "VBoxContainer", true, false).filter(func(n): return n.get("sport") != null and String(n.get("sport")) != "")
	_check(lists.size() == 1 and lists[0].sport == sport and lists[0].is_visible_in_tree(), "%s: a lista de teclas é a deste esporte" % sport)
	if lists.is_empty():
		return
	var key_button: Button = lists[0].find_child("Tecla_" + command, true, false)
	key_button.pressed.emit()
	await _wait(0.2)
	_press_key(code)
	await _wait(0.3)
	_shot(sport + "_controles")
	_check(KEYS.key(sport, command) == OS.get_keycode_string(code), "%s: %s trocado para %s" % [sport, command, OS.get_keycode_string(code)])
	pause.call("_close_keys")
	await _wait(0.3)
	_check(pause.get("_controls_label") != null and String(pause.get("_controls_label").text).contains(expected),
		"%s: 'Como jogar' mostra a tecla nova" % sport)
	pause.set_open(false)
	KEYS.reset(sport)

func _run() -> void:
	var config := root.get_node("GameConfig")
	config.set_meta("basketball_settings", {"teams": [0, 1], "duration": 180,
		"scene": "res://game/basketball/basketball.tscn", "size": 1, "bots": ["Automático", "Automático"],
		"home": 1, "away": 1, "network": "", "address": "", "practice": false})
	change_scene_to_file("res://game/basketball/basketball.tscn")
	await _wait(6.5)
	await _pause_keys("basquete", current_scene, "proteger", KEY_G, "G: proteger")

	config.set_meta("recanto_volleyball", {"map": 4, "team_size": 2, "points": 7, "allies": [], "rivals": []})
	change_scene_to_file("res://game/volleyball/volleyball.tscn")
	await _wait(6.5)
	var court := current_scene
	await _pause_keys("volei", court, "levantar", KEY_G, "G: levantar")

	config.set_meta("futebol_settings", {"size": 3})
	change_scene_to_file("res://game/soccer/soccer.tscn")
	await _wait(6.5)
	court = current_scene
	court.pause_menu.set_open(true)
	await _wait(0.4)
	court.pause_menu.find_child("KeysBtn", true, false).pressed.emit()
	await _wait(0.4)
	KEYS.change("futebol", "carrinho", {"t": "key", "c": KEY_G})
	court.pause_menu.call("_close_keys")
	_check(court.painel._bind_of("carrinho", false) == {"t": "key", "c": KEY_G}, "futebol: o card de comandos mostra a tecla nova")
	court.pause_menu.set_open(false)
	KEYS.reset("futebol")
	await _pause_keys("futebol", court, "trocar", KEY_G, "G ou LB: trocar")

	var bots: Array[Dictionary] = []
	for slot in range(4):
		bots.append(config.bot_character(slot % 2, slot).to_dict())
	config.set_meta("tennis_entry", {"kind": "local", "team": 0, "count": 2, "length": 0, "simple": 0,
		"difficulty": 1, "local_two": false, "fill_bots": true, "bots": bots})
	change_scene_to_file("res://game/tennis/tennis.tscn")
	await _wait(6.5)
	court = current_scene
	court.pause = true
	court.menu.show()
	await _wait(0.4)
	court._open_controller_menu()
	await _wait(0.5)
	_check(court.key_list != null and court.key_list.is_visible_in_tree() and court.key_list.sport == "tenis", "tênis: Controles mostra as teclas do tênis")
	_check(court.controller_settings.is_visible_in_tree(), "tênis: e o controle (gamepad) junto")
	court.key_list.find_child("Tecla_flat", true, false).pressed.emit()
	await _wait(0.2)
	_press_key(KEY_G)
	await _wait(0.3)
	_shot("tenis_controles")
	_check(KEYS.key("tenis", "flat") == "G", "tênis: flat trocado para G")
	court._close_controller_menu()
	_check(court.menu_help.text.contains("e G para golpear"), "tênis: a ajuda do menu mostra a tecla nova")
	KEYS.reset("tenis")
	print("VERIFICAR_CONTROLES_PAUSA_%s %s" % ["OK" if _failures.is_empty() else "FALHOU", _failures])
	quit(0 if _failures.is_empty() else 1)

func _finalize() -> void:
	KEYS.use_store(null)
