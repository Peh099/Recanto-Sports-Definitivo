extends SceneTree
## QA: opens the menu's wardrobe on the shop, tries an item on, buys it,
## captures the "new item" reveal, closes it and opens the inventory, saving a
## screenshot of each moment. Fails if the reveal stays open on the inventory.
## The saved inventory (user://atleta_inventario.cfg) is copied before and
## restored after, so the real profile keeps its credits and items.
##
##   godot --path . --resolution 1600x900 -s res://tools/captura_loja.gd -- <pasta-de-saida>

const SAVE := "user://atleta_inventario.cfg"
const BACKUP := "user://atleta_inventario.captura.cfg"
var LOOK: GDScript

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

func _run() -> void:
	LOOK = load("res://game/avatar/avatar_look.gd")
	await _wait(1.0)
	_menu.call("_open_wardrobe", 2)
	await _wait(0.3)
	var wardrobe: Node = _menu.get("_wardrobe")
	var data: Dictionary = wardrobe.get("data")
	data.credits = maxi(int(data.credits), 900)
	for id in ["cap_black", "glasses_aviator"]:
		if id not in data.owned:
			data.owned.append(id)
	LOOK.save_profile(data)
	wardrobe.call("open_section", 2)
	await _wait(1.2)
	_shot("loja")
	var pick := ""
	for id in LOOK.CATALOG:
		if id not in data.owned and int(LOOK.CATALOG[id].price) >= 150:
			pick = id
			break
	wardrobe.call("_preview", pick)
	await _wait(0.8)
	_shot("loja_provando")
	wardrobe.call("_buy", pick)
	await _wait(0.35)
	_shot("loja_revelacao_entrada")
	await _wait(2.2)
	_shot("loja_revelacao")
	var go_on := _button(wardrobe, "CONTINUAR")
	if go_on == null:
		printerr("FALHOU: botão CONTINUAR da revelação não apareceu")
		_failed = true
	else:
		go_on.pressed.emit()
	await _wait(0.6)
	_shot("loja_depois")
	wardrobe.call("open_section", 1)
	await _wait(1.0)
	_shot("inventario")
	if not wardrobe.find_children("*", "CanvasLayer", true, false).is_empty():
		printerr("FALHOU: a revelação continuou aberta no inventário")
		_failed = true
	_restore()
	print("CAPTURA_LOJA_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)

func _restore() -> void:
	if FileAccess.file_exists(BACKUP):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(BACKUP), ProjectSettings.globalize_path(SAVE))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP))
