extends SceneTree
## Opens the golf setup page of the main menu (game/ui/sports_launcher.gd)
## with the Caos mode picked, and saves a picture of it. Does not play a
## match or touch the saved profile.
##
##   tools/rodar_oculto.sh tools/captura_menu_golfe.gd <pasta-de-saida>

const MENU := "res://game/ui/menu.tscn"
## Frames to wait for the menu to settle, then for the page to show.
const OPEN_AT := 90
const SHOT_AT := 180

var _out := ""
var _frames := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_menu_golfe"
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("GameConfig").goto_scene(MENU)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == OPEN_AT:
		var menu := current_scene
		menu.call("_open_golf_setup", "")
		menu.get("_golf_mode").call("select", 1)
	if _frames == SHOT_AT:
		root.get_texture().get_image().save_png(_out.path_join("menu_golfe_caos.png"))
		print("captura_menu_golfe: pronto em %s" % _out)
		return true
	return false
