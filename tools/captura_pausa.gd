extends SceneTree
## QA: starts a local match of each sport, waits for the pre-match
## presentation, opens the pause menu and saves a screenshot of it
## (<sport>_pausa.png). In volleyball the menu is opened with the Esc key,
## the match must pause, and "Continuar partida" must resume it.
## With "--volei" only volleyball runs.
##
##   godot --path . --resolution 1600x900 -s res://tools/captura_pausa.gd -- <pasta-de-saida> [--volei]

var _out := ""
var _failed := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FALHOU: " + what)
		_failed = true

func _cancel() -> void:
	var press := InputEventAction.new()
	press.action = "ui_cancel"
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventAction.new()
	release.action = "ui_cancel"
	release.pressed = false
	Input.parse_input_event(release)

## The Esc key: pauses every match (Start on the gamepad; B no longer does).
func _esc() -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_ESCAPE
		key.keycode = KEY_ESCAPE
		key.pressed = down
		Input.parse_input_event(key)

func _button(under: Node, text: String) -> Button:
	for button in under.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and (button.text == text or button.find_children("*", "Label", true, false).any(func(l): return l.text == text)):
			return button
	return null

func _run() -> void:
	var config := root.get_node("GameConfig")
	if not "--volei" in OS.get_cmdline_user_args():
		config.set_meta("basketball_settings", {"teams": [0, 1], "duration": 180,
			"scene": "res://game/basketball/basketball.tscn", "size": 1, "bots": ["Automático", "Automático"],
			"home": 1, "away": 1, "network": "", "address": "", "practice": false})
		change_scene_to_file("res://game/basketball/basketball.tscn")
		await _wait(6.5)
		current_scene.pause_menu.set_open(true)
		await _wait(0.8)
		_shot("basquete_pausa")
		current_scene.pause_menu.set_open(false)
		var bots: Array[Dictionary] = []
		for slot in range(4):
			bots.append(config.bot_character(slot % 2, slot).to_dict())
		config.set_meta("tennis_entry", {"kind": "local", "team": 0, "count": 2, "length": 0, "simple": 0,
			"difficulty": 1, "local_two": false, "fill_bots": true, "bots": bots})
		change_scene_to_file("res://game/tennis/tennis.tscn")
		await _wait(6.5)
		current_scene.pause = true
		current_scene.menu.show()
		await _wait(0.8)
		_shot("tenis_pausa")
	config.set_meta("recanto_volleyball", {"map": 3, "team_size": 2, "points": 7, "allies": [], "rivals": []})
	change_scene_to_file("res://game/volleyball/volleyball.tscn")
	await _wait(6.5)
	var court := current_scene
	# The presentation takes any key to skip itself: wait for it to end.
	var waited := 0.0
	while waited < 15.0 and root.find_children("*", "CanvasLayer", true, false).any(func(l): return l.layer == 90):
		await _wait(0.25)
		waited += 0.25
	_esc()
	await _wait(0.8)
	_check(court.pause_menu.is_open(), "vôlei: Esc não abriu o menu")
	_check(court.paused, "vôlei: a partida não pausou com o menu aberto")
	_shot("volei_pausa")
	var how := _button(court.pause_menu, "Como jogar")
	_check(how != null, "vôlei: opção Como jogar não aparece")
	if how != null:
		how.pressed.emit()
		await _wait(0.6)
		_shot("volei_como_jogar")
		_cancel()
		await _wait(0.4)
	var resume := _button(court.pause_menu, "Continuar partida")
	_check(resume != null, "vôlei: opção Continuar partida não aparece")
	if resume != null:
		resume.pressed.emit()
		await _wait(0.6)
		_check(not court.paused and not court.pause_menu.is_open(), "vôlei: Continuar partida não retomou o jogo")
		_shot("volei_retomado")
	print("CAPTURA_PAUSA_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)
