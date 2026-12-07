extends SceneTree
## Opens the basketball setup page of the main menu (game/ui/sports_launcher.gd),
## with "Modo: Caos" picked, and saves a picture of it. Does not play a match
## or touch the saved profile.
##
##   tools/rodar_oculto.sh tools/captura_menu_basquete.gd <pasta-de-saida> [sala]
##
## "sala": the page that creates a LAN room (the Modo shows there since fase 3).

const MENU := "res://game/ui/menu.tscn"
## Frames to wait for the menu to settle, then for the page to show.
const OPEN_AT := 90
const SHOT_AT := 180

var _out := ""
var _frames := 0
var _room := false

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_menu_basquete"
	_room = "sala" in args
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("GameConfig").goto_scene(MENU)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == OPEN_AT:
		var menu := current_scene
		menu.call("_open_basketball_setup", "host" if _room else "")
		menu.get("_basketball_style").call("select", 1)
	if _frames == SHOT_AT:
		root.get_texture().get_image().save_png(_out.path_join("menu_basquete_caos_sala.png" if _room else "menu_basquete_caos.png"))
		print("captura_menu_basquete: pronto em %s" % _out)
		return true
	return false
