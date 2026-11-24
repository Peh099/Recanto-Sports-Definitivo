extends SceneTree
## QA of the keyboard standard and key changes (game/core/teclas_esportes.gd):
##   1) menu CONTROLES shows a key list per sport (screenshot);
##   2) clicking futebol "Carrinho" and pressing F changes it, and pressing
##      the left mouse on "Correr" swaps it with "Chutar" (screenshot);
##   3) in a futebol match the standard keys drive the athlete: left mouse
##      shoots, right mouse passes, Ctrl runs, Shift tackles, Q switches.
## The player's saved keys are never touched (saving off).
##
##   godot --path . --resolution 1600x900 -s res://tools/verificar_teclas.gd -- <pasta-de-capturas>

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

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func _mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = Vector2(800, 450)
	Input.parse_input_event(event)

func _run() -> void:
	change_scene_to_file("res://game/ui/menu.tscn")
	await _wait(2.0)
	var menu := current_scene
	menu.call("_enter_menu")
	await _wait(2.5)
	var controls: Control = menu.get("_controls")
	menu.call("_apply_page", controls)
	await _wait(0.8)
	var lists := controls.find_children("*", "VBoxContainer", true, false).filter(func(n): return n.get("sport") != null and String(n.get("sport")) != "")
	_check(lists.size() == 4, "menu CONTROLES tem uma lista de teclas por esporte (%d)" % lists.size())
	_shot("controles_menu")
	var soccer_list: Node = lists.filter(func(n): return n.sport == "futebol")[0]
	var scroll: ScrollContainer = controls.find_children("*", "ScrollContainer", true, false)[0]
	scroll.ensure_control_visible(soccer_list)
	await _wait(0.4)
	var tackle: Button = soccer_list.find_child("Tecla_carrinho", true, false)
	tackle.pressed.emit()
	await _wait(0.2)
	_shot("controles_futebol_aguardando")
	_key(KEY_F, true)
	await _wait(0.1)
	_key(KEY_F, false)
	_check(KEYS.key("futebol", "carrinho") == "F", "Carrinho trocado para F pelo menu (%s)" % KEYS.key("futebol", "carrinho"))
	var run: Button = soccer_list.find_child("Tecla_correr", true, false)
	run.pressed.emit()
	await _wait(0.2)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _wait(0.1)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(KEYS.key("futebol", "correr") == "Mouse esq." and KEYS.key("futebol", "chutar") == "Ctrl",
		"Correr no Mouse esq. troca com Chutar (%s / %s)" % [KEYS.key("futebol", "correr"), KEYS.key("futebol", "chutar")])
	_check(KEYS.key("basquete", "correr") == "Ctrl", "o basquete não mudou")
	await _wait(0.3)
	_shot("controles_futebol_trocadas")
	KEYS.reset("futebol")
	soccer_list.call("refresh")

	# The standard keys drive a futebol athlete.
	root.get_node("GameConfig").set_meta("futebol_settings", {"size": 4})
	change_scene_to_file("res://game/soccer/soccer.tscn")
	await _wait(2.0)
	var court := current_scene
	for entry in [[MOUSE_BUTTON_LEFT, "shoot"], [MOUSE_BUTTON_RIGHT, "pass"]]:
		_mouse(entry[0], true)
		await _wait(0.05)
		_check(bool(court.capture_input()[entry[1]]), "futebol: %s no mouse" % entry[1])
		_mouse(entry[0], false)
		await _wait(0.05)
		_check(not bool(court.capture_input()[entry[1]]), "futebol: %s solto" % entry[1])
	for entry in [[KEY_CTRL, "sprint"], [KEY_SHIFT, "tackle"], [KEY_Q, "switch"]]:
		_key(entry[0], true)
		await _wait(0.05)
		_check(bool(court.capture_input()[entry[1]]), "futebol: %s na tecla %s" % [entry[1], OS.get_keycode_string(entry[0])])
		_key(entry[0], false)
	_key(KEY_W, true)
	await _wait(0.05)
	_check(float(court.capture_input().z) < -0.9, "futebol: W anda para frente")
	_key(KEY_W, false)
	_check(court.controls_text().contains("Mouse esq.: chute") or court.controls_text().contains("Mouse esq. ou X"), "pausa do futebol mostra o chute no Mouse esq.")
	print("VERIFICAR_TECLAS_%s %s" % ["OK" if _failures.is_empty() else "FALHOU", _failures])
	quit(0 if _failures.is_empty() else 1)

func _finalize() -> void:
	KEYS.use_store(null)
