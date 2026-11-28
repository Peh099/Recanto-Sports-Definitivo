extends SceneTree
## The end screen every sport shares (game/ui/recanto/fim_de_partida.gd), in
## each of the six: the sport is launched from the real menu, its match is
## ended through the sport's own ending (the call the game makes when a
## match is over) and the screen is pictured. Then an Olympiad match: its
## screen shows the sport's points and "Próximo esporte", which is pressed and
## must lead to the Olympiad panel. Last, "menos movimento nos menus": how
## much of the menu changes in 3 s with it on (and off, to compare).
##
## Ending a match grants XP: the profile is kept safe (save_seguro.gd) and
## put back at the end. The setting is changed in memory only, never saved.
##
##   tools/rodar_oculto.sh tools/captura_fim_de_partida.gd <pasta-de-saida>

const MENU := "res://game/ui/menu.tscn"
const OLIMP := preload("res://game/core/olimpiada.gd")
const SAFE := preload("res://tools/save_seguro.gd")
const BACKUP := "user://atleta_inventario.captura_fim_de_partida.cfg"
const OLIMP_BACKUP := "user://olimpiada.captura_fim_de_partida.json"

var _out := ""
var _config: Node
var _errors: Array = []

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_fim_de_partida"
	DirAccess.make_dir_recursive_absolute(_out)
	_config = root.get_node("GameConfig")
	SAFE.protect(self, BACKUP, 420.0)
	# The Olympiad match saves its olympiad: keep the player's own, if any.
	if FileAccess.file_exists(OLIMP.SAVE_PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(OLIMP.SAVE_PATH), ProjectSettings.globalize_path(OLIMP_BACKUP))
	_run.call_deferred()

func _run() -> void:
	for sport in ["futebol", "golfe", "volei", "tenis", "basquete", "sinuca"]:
		var menu := await _open(MENU)
		_launch(menu, sport)
		var match_node := await _left_menu()
		await _seconds(2.5)
		_end_match(sport, match_node)
		await _seconds(1.2)
		var screen := root.find_child("FimDePartida", true, false)
		_check(screen != null, "%s: a tela de fim de partida não abriu" % sport)
		await _save("%s_fim" % sport)
		# "Jogar de novo": the screen goes and a new match of the sport is on.
		var again := _button_in(screen, "Jogar de novo")
		_check(again != null, "%s: sem o botão Jogar de novo" % sport)
		if again != null:
			again.pressed.emit()
			await _seconds(3.0)
			while _cover_up() or not String(_config.get("_scene_pending")).is_empty():
				await process_frame
			var left := root.find_child("FimDePartida", true, false)
			_check(left == null or left.is_queued_for_deletion(), "%s: a tela continuou depois de Jogar de novo" % sport)
			_check(current_scene != null and current_scene.scene_file_path != MENU, "%s: Jogar de novo voltou ao menu" % sport)
			print("captura_fim_de_partida: %s jogou de novo em %s" % [sport, current_scene.scene_file_path if current_scene != null else "?"])

	# An Olympiad match: points of the sport and "Próximo esporte" → the panel.
	var state := OLIMP.create([OLIMP.YOU, "Luis"], ["sinuca", "futebol"], 1, 777)
	_config.set_meta("olimpiada", state)
	var menu := await _open(MENU)
	menu.call("_olimp_launch")
	var table := await _left_menu()
	await _seconds(2.5)
	_end_match("sinuca", table)
	await _seconds(1.2)
	await _save("olimpiada_fim")
	var screen := root.find_child("FimDePartida", true, false)
	var next: Button = null
	if screen != null:
		for button in screen.find_children("*", "Button", true, false):
			if (button as Button).text in ["Próximo esporte", "Resultado final"]:
				next = button
	_check(next != null, "olimpíada: sem o botão Próximo esporte")
	if next != null:
		next.pressed.emit()
		menu = await _settle_menu()
		await _seconds(1.5)
		_check(menu.get("_visible_page") == menu.get("_olimp_panel"), "olimpíada: Próximo esporte não levou ao painel")
		await _save("olimpiada_painel_depois")
	_config.remove_meta("olimpiada")
	_config.remove_meta("olimpiada_em_partida")

	# "Menos movimento nos menus": the main menu 3 s apart, on and off.
	for calm in [false, true]:
		_config.set("reduce_motion", calm)
		menu.call("_show", menu.get("_main_menu"))
		await _seconds(1.5)
		var before := await _save("menu_%s_a" % ("parado" if calm else "vivo"))
		await _seconds(3.0)
		var after := await _save("menu_%s_b" % ("parado" if calm else "vivo"))
		print("captura_fim_de_partida: menos movimento %s → %.1f%% dos pixels mudaram em 3 s" % ["ligado" if calm else "desligado", _changed(before, after) * 100.0])
	_config.set("reduce_motion", false)

	SAFE.restore(BACKUP)
	OLIMP.clear_saved()
	if FileAccess.file_exists(OLIMP_BACKUP):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(OLIMP_BACKUP), ProjectSettings.globalize_path(OLIMP.SAVE_PATH))
	print("CAPTURA_FIM_DE_PARTIDA_%s %s" % ["OK" if _errors.is_empty() else "FALHOU", "; ".join(_errors)])
	quit(0 if _errors.is_empty() else 1)

## Starts [param sport] locally from the menu, as its own page does.
func _launch(menu: Node, sport: String) -> void:
	match sport:
		"futebol": menu.call("_soccer_launch")
		"golfe": menu.call("_golf_launch")
		"basquete": menu.call("_basketball_launch", "")
		"tenis": menu.get("_tennis_setup_panel").call("_play")
		"volei":
			_config.set_meta("recanto_volleyball", {"map": 1, "team_size": 2, "points": 7, "allies": ["Hian"], "rivals": ["Luis", "Edinho"]})
			_config.goto_scene("res://game/volleyball/volleyball.tscn")
		"sinuca":
			_config.set_meta("sinuca_settings", {"size": 1, "hotseat": false, "network": "", "roster": ["Você", "Luis"]})
			_config.goto_scene("res://game/billiards/billiards.tscn")

## Ends the match the way the sport does when it is over (a win for team 0).
func _end_match(sport: String, node: Node) -> void:
	match sport:
		"futebol":
			node.set("score", [3, 1])
			node.call("_finish")
		"golfe":
			node.call("_finish")
		"volei":
			node.get("referee").set("sets", [2, 1])
			node.call("_on_match_won", 0)
		"tenis":
			node.set("sets", [1, 0])
			node.call("_finish", 0, "Fim de partida")
		"basquete":
			node.set("score", [11, 7])
			node.set("finished", true)
			node.call("_update_hud")
		"sinuca":
			node.get("rules").set("winner", 0)
			node.set("state", "finished")
			node.call("_reward")

func _button_in(screen: Node, text: String) -> Button:
	if screen == null:
		return null
	for button in screen.find_children("*", "Button", true, false):
		if (button as Button).text == text:
			return button
	return null

func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors.append(what)
		push_error("captura_fim_de_partida: " + what)

func _open(path: String) -> Node:
	_config.goto_scene(path)
	return await _settle_menu()

func _settle_menu() -> Node:
	while current_scene == null or current_scene.scene_file_path != MENU or not String(_config.get("_scene_pending")).is_empty() or _cover_up():
		await process_frame
	await _seconds(1.0)
	return current_scene

## Waits for the sport's scene (anything but the menu) to be up.
func _left_menu() -> Node:
	while current_scene == null or current_scene.scene_file_path == MENU or not String(_config.get("_scene_pending")).is_empty() or _cover_up():
		await process_frame
	return current_scene

func _cover_up() -> bool:
	for child in root.get_children():
		var script: Script = child.get_script()
		if child != current_scene and script != null and script.resource_path.ends_with("/sports_showcase.gd"):
			return true
	return false

func _seconds(time: float) -> void:
	await create_timer(time, true, false, true).timeout

func _save(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(_out.path_join(name + ".png"))
	print("captura_fim_de_partida: %s" % name)
	return image

func _changed(a: Image, b: Image) -> float:
	var changed := 0
	var total := 0
	for y in range(0, mini(a.get_height(), b.get_height()), 8):
		for x in range(0, mini(a.get_width(), b.get_width()), 8):
			total += 1
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.02:
				changed += 1
	return float(changed) / maxf(total, 1)
