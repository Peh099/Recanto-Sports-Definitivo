extends SceneTree
## Opens the volleyball setup page of the main menu (game/ui/sports_launcher.gd),
## with its "Modo: Normal | Caos" row, and saves a picture of it. Does not play a match
## or touch the saved profile.
##
##   tools/rodar_oculto.sh tools/captura_menu_volei.gd <pasta-de-saida>

const MENU := "res://game/ui/menu.tscn"
## Frames to wait for the menu to settle, then for the page to show.
const OPEN_AT := 90
const SHOT_AT := 180

var _out := ""
var _frames := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_menu_volei"
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("GameConfig").goto_scene(MENU)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == OPEN_AT:
		var menu := current_scene
		menu.call("_show", menu.get("_volleyball_setup"))
	if _frames == SHOT_AT:
		root.get_texture().get_image().save_png(_out.path_join("menu_volei_caos.png"))
		print("captura_menu_volei: pronto em %s" % _out)
		return true
	return false
