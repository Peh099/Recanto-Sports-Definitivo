extends SceneTree
## QA: opens the menu's wardrobe on the athlete profile and saves a screenshot
## of each section (ROSTO, CABELO, CORPO, FICHA with attributes, style and
## specialties, PARTIDAS with a sample history) and of the randomize button.
## Fails if the old profile picker is still there.
## The saved inventory (user://atleta_inventario.cfg) is copied before and
## restored after, so the real profile keeps its look, items and history.
##
##   godot --path . --resolution 1600x900 -s res://tools/captura_perfil.gd -- <pasta-de-saida>

const SAVE := "user://atleta_inventario.cfg"
const BACKUP := "user://atleta_inventario.captura_perfil.cfg"

var _menu: Node
var _out := ""
var _failed := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	if FileAccess.file_exists(SAVE):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE), ProjectSettings.globalize_path(BACKUP))
	_menu = load("res://game/ui/menu.tscn").instantiate()
	root.add_child(_menu)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _button(under: Node, text: String) -> Button:
	for button in under.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			return button
	return null

func _sample_history() -> void:
	var look: GDScript = load("res://game/avatar/avatar_look.gd")
	var file := ConfigFile.new()
	file.load(SAVE)
	var now := int(Time.get_unix_time_from_system())
	file.set_value(look.profile_key(), "historico", [
		{"sport": "volei", "won": true, "mine": 2, "theirs": 1, "unit": "sets", "xp": 120, "credits": 60, "at": now - 300},
		{"sport": "basquete", "won": true, "mine": 21, "theirs": 17, "unit": "pontos", "xp": 120, "credits": 60, "at": now - 7200},
		{"sport": "tenis", "won": false, "mine": 0, "theirs": 1, "unit": "sets", "xp": 50, "credits": 20, "at": now - 90000},
		{"sport": "basquete", "won": true, "mine": 15, "theirs": 11, "unit": "pontos", "xp": 120, "credits": 160, "at": now - 260000},
	])
	file.save(SAVE)

func _run() -> void:
	_sample_history()
	await _wait(1.0)
	_menu.call("_open_wardrobe", 0)
	var wardrobe: Node = _menu.get("_wardrobe")
	await _wait(1.2)
	_shot("perfil_rosto")
	for old in ["Criar perfil"]:
		if _button(wardrobe, old) != null:
			printerr("FALHOU: '%s' ainda aparece no perfil" % old)
			_failed = true
	for section in ["CABELO", "CORPO", "FICHA", "PARTIDAS"]:
		var chip := _button(wardrobe, section)
		if chip == null:
			printerr("FALHOU: seção %s não encontrada" % section)
			_failed = true
			continue
		chip.pressed.emit()
		await _wait(0.6)
		_shot("perfil_" + section.to_lower())
		if section == "FICHA":
			# Style, specialties and the effect in volleyball, further down.
			var screen: Node = wardrobe.get("profile_screen")
			var scroll: ScrollContainer = screen.get("_scroll")
			for step in [1, 2]:
				scroll.scroll_vertical = 330 * step
				await _wait(0.4)
				_shot("perfil_ficha_%d" % step)
	_button(wardrobe, "ROSTO").pressed.emit()
	await _wait(0.4)
	var dice := _button(wardrobe, "ALEATÓRIO")
	if dice == null:
		printerr("FALHOU: botão ALEATÓRIO não encontrado")
		_failed = true
	else:
		dice.pressed.emit()
		await _wait(0.25)
		_shot("perfil_aleatorio")
	wardrobe.call("_flush_save")
	_restore()
	print("CAPTURA_PERFIL_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)

func _restore() -> void:
	if FileAccess.file_exists(BACKUP):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(BACKUP), ProjectSettings.globalize_path(SAVE))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP))
