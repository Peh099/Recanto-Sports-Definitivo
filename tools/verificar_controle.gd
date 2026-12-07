extends SceneTree
## QA of the gamepad in the whole game, with a simulated pad (device 0):
##   menus   — the first press brings the focus back; main menu, the shop
##             (card → COMPRAR → B back → categories), LB/RB between profile,
##             inventory and shop, B back to the tile it came from, CONTROLES
##             (change a button with the pad), and the way to a futebol match
##             (sport card → Partida local → setup → Jogar);
##   matches — in basketball, volleyball and futebol the standard buttons and
##             sticks drive the athlete (X main, B second, A jump, RT run, LT
##             special, left stick move, right stick camera/aim), B does not
##             pause, Start pauses and Start closes the pause; in tennis Start
##             opens its menu.
## The player's saved keys are never touched. Screenshots in <pasta>.
##
##   godot --path . --resolution 1600x900 -s res://tools/verificar_controle.gd -- <pasta>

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

func _button(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)

func _press(button: JoyButton, settle := 0.45) -> void:
	_button(button, true)
	await _wait(0.1)
	_button(button, false)
	await _wait(settle)

func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)

## Waits until [param ready] is true (up to [param limit] s): the wardrobe
## takes a few seconds to build the first time it opens.
func _until(ready: Callable, limit := 12.0) -> void:
	var waited := 0.0
	while not ready.call() and waited < limit:
		await _wait(0.2)
		waited += 0.2
	await _wait(0.3)

func _focus() -> Control:
	return root.gui_get_focus_owner()

func _focus_text() -> String:
	var focus := _focus()
	if focus == null:
		return ""
	if focus is Button and not (focus as Button).text.is_empty():
		return (focus as Button).text
	for label in focus.find_children("*", "Label", true, false):
		return (label as Label).text
	return focus.name

func _run() -> void:
	await _menus()
	await _matches()
	print("VERIFICAR_CONTROLE_%s %s" % ["OK" if _failures.is_empty() else "FALHOU", _failures])
	quit(0 if _failures.is_empty() else 1)

# --------------------------------------------------------------------- menus ---
func _menus() -> void:
	change_scene_to_file("res://game/ui/menu.tscn")
	await _wait(2.5)
	var menu := current_scene
	await _press(JOY_BUTTON_A)
	_check(_focus_text().begins_with("Entrar no jogo"), "primeiro toque traz o foco (%s)" % _focus_text())
	await _press(JOY_BUTTON_A, 1.0)
	_check(_focus_text() == "JOGAR", "menu principal com JOGAR em foco (%s)" % _focus_text())
	_shot("controle_menu_principal")
	# The shop: a card, its COMPRAR / EQUIPAR, B back, the categories.
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_DPAD_LEFT)
	_check(_focus_text() == "LOJA", "chega no LOJA (%s)" % _focus_text())
	await _press(JOY_BUTTON_A, 0.2)
	await _until(func(): return menu.get("_wardrobe") != null and (menu.get("_wardrobe") as Control).is_visible_in_tree() and _focus() != null)
	var shop: Node = menu.get("_wardrobe").get("shop")
	var cards: Dictionary = shop.get("_cards")
	_check(_focus() != null and _focus() in cards.values(), "loja abre com um item em foco (%s)" % (_focus().get_path() if _focus() != null else "nada"))
	_shot("controle_loja")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	var card := _focus()
	await _press(JOY_BUTTON_A, 0.8)
	_check(_focus() == shop.get("_detail_button"), "A no item leva ao botão de compra (%s)" % _focus_text())
	_shot("controle_loja_item")
	await _press(JOY_BUTTON_B)
	_check(_focus() == card, "B volta ao item")
	await _press(JOY_BUTTON_DPAD_UP)
	_check(_focus() != null and (shop.get("_pills") as Node).is_ancestor_of(_focus()), "para cima chega nas categorias (%s)" % _focus_text())
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A, 0.8)
	_check(_focus() != null and _focus().get_meta("ativa", false), "A troca a categoria e o foco fica nela (%s)" % _focus_text())
	# LB / RB between the sections.
	await _press(JOY_BUTTON_LEFT_SHOULDER, 1.0)
	_check(int(menu.get("_wardrobe_section")) == 1, "LB vai para o Inventário")
	await _press(JOY_BUTTON_LEFT_SHOULDER, 1.0)
	_check(int(menu.get("_wardrobe_section")) == 0, "LB vai para o Perfil")
	_check(_focus() != null and _focus().is_visible_in_tree(), "o Perfil recebe o foco (%s)" % _focus_text())
	for i in 9:
		await _press(JOY_BUTTON_DPAD_DOWN, 0.15)
	_check(_focus() is Range or _focus_text() == "ALEATÓRIO", "o direcional desce pelo perfil até o fim (%s)" % _focus_text())
	_shot("controle_perfil")
	await _press(JOY_BUTTON_B, 1.0)
	_check(_focus_text() == "LOJA", "B volta ao menu no botão de onde saiu (%s)" % _focus_text())
	# CONTROLES: change a futebol button with the pad.
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check(_focus_text() == "CONTROLES", "chega no CONTROLES (%s)" % _focus_text())
	await _press(JOY_BUTTON_A, 1.0)
	var controls: Control = menu.get("_controls")
	var soccer_list: Node = controls.find_children("*", "VBoxContainer", true, false).filter(func(n): return n.get("sport") == "futebol")[0]
	var cell: Button = soccer_list.find_child("Controle_trocar", true, false)
	cell.grab_focus()
	await _wait(0.3)
	await _press(JOY_BUTTON_A, 0.3)
	await _press(JOY_BUTTON_RIGHT_SHOULDER, 0.4)
	_check(KEYS.pad_key("futebol", "trocar") == "RB", "trocar de jogador mudou para RB pelo controle (%s)" % KEYS.pad_key("futebol", "trocar"))
	_check(_focus() == cell, "o foco fica na célula trocada")
	_shot("controle_controles")
	KEYS.reset("futebol")
	await _press(JOY_BUTTON_B, 1.0)
	# The way to a match.
	await _press(JOY_BUTTON_DPAD_UP)
	await _press(JOY_BUTTON_DPAD_UP)
	_check(_focus_text() == "JOGAR", "volta ao JOGAR (%s)" % _focus_text())
	await _press(JOY_BUTTON_A, 1.0)
	for i in 3:
		await _press(JOY_BUTTON_DPAD_RIGHT, 0.2)
	_check(_focus() != null and _focus().tooltip_text == "FUTEBOL", "cartão FUTEBOL em foco (%s)" % (_focus().tooltip_text if _focus() != null else ""))
	await _press(JOY_BUTTON_A, 1.0)
	_check(_focus_text() == "PARTIDA LOCAL", "modos com Partida local em foco (%s)" % _focus_text())
	await _press(JOY_BUTTON_A, 1.0)
	_check(_focus_text() == "Jogar", "configuração com Jogar em foco (%s)" % _focus_text())
	_shot("controle_configuracao")
	await _press(JOY_BUTTON_A, 0.5)
	var waited := 0.0
	while (current_scene == null or current_scene.scene_file_path != "res://game/soccer/soccer.tscn") and waited < 20.0:
		await _wait(0.25)
		waited += 0.25
	_check(current_scene != null and current_scene.scene_file_path == "res://game/soccer/soccer.tscn", "A no Jogar começa a partida de futebol")

# ------------------------------------------------------------------- matches ---
## Holds [param button] and returns what [param read] says.
func _while_held(button: JoyButton, read: Callable) -> Variant:
	_button(button, true)
	await _wait(0.1)
	var value: Variant = read.call()
	_button(button, false)
	await _wait(0.1)
	return value

func _while_axis(axis: JoyAxis, value: float, read: Callable) -> Variant:
	_axis(axis, value)
	await _wait(0.1)
	var result: Variant = read.call()
	_axis(axis, 0.0)
	await _wait(0.1)
	return result

func _pause_flow(sport: String, pause: Control) -> void:
	await _press(JOY_BUTTON_B, 0.3)
	_check(not pause.call("is_open"), "%s: B não pausa a partida" % sport)
	await _press(JOY_BUTTON_START, 0.5)
	_check(pause.call("is_open"), "%s: Start pausa" % sport)
	# The pause's Controles with the pad: reach it, open it, B back.
	var keys_button: Button = pause.find_child("KeysBtn", true, false)
	for i in 6:
		if _focus() == keys_button:
			break
		await _press(JOY_BUTTON_DPAD_DOWN, 0.2)
	_check(_focus() == keys_button, "%s: o direcional chega em Controles na pausa (%s)" % [sport, _focus_text()])
	await _press(JOY_BUTTON_A, 0.5)
	var popup: Control = pause.get("_keys_popup")
	_check(popup != null and popup.visible and _focus() != null and popup.is_ancestor_of(_focus()), "%s: A abre os Controles com foco dentro (%s)" % [sport, _focus_text()])
	_shot("controle_%s_pausa_controles" % sport)
	await _press(JOY_BUTTON_B, 0.4)
	_check(popup != null and not popup.visible and pause.call("is_open"), "%s: B volta dos Controles para a pausa" % sport)
	_shot("controle_%s_pausa" % sport)
	await _press(JOY_BUTTON_START, 0.5)
	_check(not pause.call("is_open"), "%s: Start fecha a pausa" % sport)

func _matches() -> void:
	var config := root.get_node("GameConfig")
	# Futebol (already loading from the menus).
	await _wait(7.0)
	var court := current_scene
	var read := func(key: String): return court.capture_input()[key]
	_check(await _while_held(JOY_BUTTON_X, read.bind("shoot")), "futebol: X chuta")
	_check(await _while_held(JOY_BUTTON_B, read.bind("pass")), "futebol: B passa")
	_check(await _while_held(JOY_BUTTON_A, read.bind("pass")), "futebol: A também passa")
	_check(await _while_held(JOY_BUTTON_LEFT_SHOULDER, read.bind("switch")), "futebol: LB troca de jogador")
	_check(await _while_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0, read.bind("sprint")), "futebol: RT corre")
	_check(await _while_axis(JOY_AXIS_TRIGGER_LEFT, 1.0, read.bind("tackle")), "futebol: LT dá carrinho")
	_check(float(await _while_axis(JOY_AXIS_LEFT_X, 1.0, read.bind("x"))) > 0.9, "futebol: analógico esq. move")
	_shot("controle_futebol")
	await _pause_flow("futebol", court.pause_menu)
	# Basketball.
	config.set_meta("basketball_settings", {"teams": [0, 1], "duration": 180,
		"scene": "res://game/basketball/basketball.tscn", "size": 1, "bots": ["Automático", "Automático"],
		"home": 1, "away": 1, "network": "", "address": "", "practice": false})
	change_scene_to_file("res://game/basketball/basketball.tscn")
	await _wait(7.5)
	court = current_scene
	var input := func(key: String): return court.lan_input()[key]
	_check(await _while_held(JOY_BUTTON_X, input.bind("shoot")), "basquete: X arremessa")
	_check(await _while_held(JOY_BUTTON_B, input.bind("pass")), "basquete: B passa")
	_check(await _while_held(JOY_BUTTON_A, input.bind("jump")), "basquete: A pula")
	_check(await _while_held(JOY_BUTTON_Y, input.bind("steal")), "basquete: Y rouba")
	_check(await _while_held(JOY_BUTTON_LEFT_SHOULDER, input.bind("guard")), "basquete: LB protege")
	_check(await _while_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0, input.bind("run")), "basquete: RT corre")
	_check((await _while_axis(JOY_AXIS_LEFT_Y, -1.0, input.bind("move"))).y < -0.9, "basquete: analógico esq. move")
	var yaw_before: float = court.view_yaw
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(0.4)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(absf(court.view_yaw - yaw_before) > 0.2, "basquete: analógico dir. gira a câmera (%.2f rad)" % absf(court.view_yaw - yaw_before))
	_shot("controle_basquete")
	await _pause_flow("basquete", court.pause_menu)
	# Volleyball.
	config.set_meta("recanto_volleyball", {"map": 1, "team_size": 2, "points": 7, "allies": [], "rivals": []})
	change_scene_to_file("res://game/volleyball/volleyball.tscn")
	await _wait(7.5)
	court = current_scene
	var vread := func(key: String): return court.capture_lan_input()[key]
	_check(await _while_held(JOY_BUTTON_X, vread.bind("hit")), "vôlei: X toca")
	_check(await _while_held(JOY_BUTTON_B, vread.bind("block")), "vôlei: B mergulha ou bloqueia")
	_check(await _while_held(JOY_BUTTON_A, vread.bind("jump")), "vôlei: A pula")
	_check(await _while_held(JOY_BUTTON_Y, vread.bind("set")), "vôlei: Y levanta")
	_check(await _while_axis(JOY_AXIS_TRIGGER_LEFT, 1.0, vread.bind("strafe")), "vôlei: LT anda de lado")
	_check((await _while_axis(JOY_AXIS_LEFT_X, 1.0, vread.bind("stick"))).x > 0.9, "vôlei: analógico esq. move")
	var aim_left: Vector3 = await _while_axis(JOY_AXIS_RIGHT_X, -1.0, vread.bind("aim"))
	var aim_right: Vector3 = await _while_axis(JOY_AXIS_RIGHT_X, 1.0, vread.bind("aim"))
	_check(aim_left.distance_to(aim_right) > 3.0, "vôlei: analógico dir. mira (%.1f m)" % aim_left.distance_to(aim_right))
	_shot("controle_volei")
	await _pause_flow("volei", court.pause_menu)
	# Tennis: Start opens its own menu.
	var bots: Array[Dictionary] = []
	for slot in range(4):
		bots.append(config.bot_character(slot % 2, slot).to_dict())
	config.set_meta("tennis_entry", {"kind": "local", "team": 0, "count": 2, "length": 0, "simple": 0,
		"difficulty": 1, "local_two": false, "fill_bots": true, "bots": bots})
	change_scene_to_file("res://game/tennis/tennis.tscn")
	await _wait(7.0)
	court = current_scene
	await _press(JOY_BUTTON_START, 0.5)
	_check(court.menu.visible, "tênis: Start abre o menu")
	_shot("controle_tenis_pausa")

func _finalize() -> void:
	KEYS.use_store(null)
