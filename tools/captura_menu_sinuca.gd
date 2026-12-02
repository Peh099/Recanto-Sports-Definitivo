extends SceneTree
## Opens the sinuca pages of the main menu (game/ui/sports_launcher.gd) and
## saves a picture of each: modes, local setup in 2 × 2, LAN room setup.
## Does not play a match or touch the saved profile.
##
##   godot --path . --windowed --resolution 1280x720 -s res://tools/captura_menu_sinuca.gd -- <pasta-de-saida>

const MENU := "res://game/ui/menu.tscn"
## Frame -> [what to open, picture name].
const STEPS := {
	90: ["modes", ""], 160: ["", "menu_sinuca_modos"],
	170: ["setup", ""], 250: ["", "menu_sinuca_local"],
	260: ["host", ""], 340: ["", "menu_sinuca_sala"],
}

var _out := ""
var _frames := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_menu_sinuca"
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("GameConfig").goto_scene(MENU)

func _process(_delta: float) -> bool:
	_frames += 1
	if not STEPS.has(_frames):
		return false
	var step: Array = STEPS[_frames]
	var menu := current_scene
	match String(step[0]):
		"modes":
			menu.call("_show", menu.get("_sinuca_modes"))
		"setup":
			menu.call("_open_sinuca_setup", "")
			menu.get("_sinuca_size").call("select", 1)
			menu.call("_sinuca_rebuild_rivals")
		"host":
			menu.set("_visible_page", null)
			menu.call("_open_sinuca_setup", "host")
	if not String(step[1]).is_empty():
		root.get_texture().get_image().save_png(_out.path_join(String(step[1]) + ".png"))
		print("captura_menu_sinuca: ", step[1])
	return _frames >= 340
