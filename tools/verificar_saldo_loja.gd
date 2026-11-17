extends SceneTree
## Buys a shop item from the menu (wardrobe "LOJA" page) and checks the
## header's credits drop at once, without closing the shop. The saved
## inventory (user://atleta_inventario.cfg) is copied before and restored
## after, so the real profile keeps its credits and items. Saves the header
## before and after the purchase as images. Run it through rodar_oculto.sh:
##
##   tools/rodar_oculto.sh tools/verificar_saldo_loja.gd <pasta-de-saida>

const SAVE := "user://atleta_inventario.cfg"
const BACKUP := "user://atleta_inventario.verificacao.cfg"

var _menu: Node
var _out := ""
var _frames := 0
var _before := ""
var _bought := ""
var _failed := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://verificar_saldo_loja"
	DirAccess.make_dir_recursive_absolute(_out)
	if FileAccess.file_exists(SAVE):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE), ProjectSettings.globalize_path(BACKUP))
	_menu = load("res://game/ui/menu.tscn").instantiate()
	root.add_child(_menu)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 30:
		_menu.call("_open_wardrobe", 2)
	elif _frames == 60:
		var look = load("res://game/avatar/avatar_look.gd")
		var wardrobe: Node = _menu.get("_wardrobe")
		# Enough credits for the cheapest item not owned yet.
		var profile: Dictionary = look.read_profile()
		var cheapest := ""
		for id in look.CATALOG:
			if id not in profile.owned and (cheapest == "" or int(look.CATALOG[id].price) < int(look.CATALOG[cheapest].price)):
				cheapest = id
		var data: Dictionary = wardrobe.get("data")
		data.credits = maxi(int(data.credits), int(look.CATALOG[cheapest].price) + 100)
		look.save_profile(data)
		wardrobe.call("open_section", 2)
		_menu.get("_player_chip").refresh()
		_bought = cheapest
	elif _frames == 70:
		_before = _header()
		root.get_texture().get_image().save_png(_out.path_join("antes.png"))
		_menu.get("_wardrobe").call("_buy", _bought)
	elif _frames == 140:
		var after := _header()
		root.get_texture().get_image().save_png(_out.path_join("depois.png"))
		var price := int(load("res://game/avatar/avatar_look.gd").CATALOG[_bought].price)
		_failed = int(after) != int(_before) - price
		print("%s: cabeçalho %s -> %s após comprar %s (%d), loja aberta" % ["FALHOU" if _failed else "OK", _before, after, _bought, price])
		_restore()
		quit(1 if _failed else 0)
		return true
	return false

func _header() -> String:
	return String(_menu.get("_player_chip").credits.text)

func _restore() -> void:
	if FileAccess.file_exists(BACKUP):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(BACKUP), ProjectSettings.globalize_path(SAVE))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP))
