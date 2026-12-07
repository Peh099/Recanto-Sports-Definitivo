extends SceneTree
## Opens a basketball LAN room as host (game/basketball/basketball_session.gd)
## with the Caos picked and saves a picture of its lobby, where the host
## chooses "Modo: Normal | Caos" (design/gdd/basquete-caos.md, fase 3).
## Plays nothing; the room closes when the tool ends.
##
##   tools/rodar_oculto.sh tools/captura_sala_basquete.gd <pasta-de-saida>

const SHOT_AT := 150

var _out := ""
var _frames := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_sala_basquete"
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("GameConfig").set_meta("basketball_settings", {"network": "host", "address": "",
		"size": 2, "home": 1, "away": 1, "teams": [0, 0, 1, 1], "duration": 0, "chaos": true,
		"bots": ["Automático", "Automático", "Automático", "Automático"], "scene": "res://game/basketball/basketball.tscn"})
	root.add_child(load("res://game/basketball/basketball_session.tscn").instantiate())

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == SHOT_AT:
		root.get_texture().get_image().save_png(_out.path_join("sala_basquete_caos.png"))
		print("captura_sala_basquete: pronto em %s" % _out)
		return true
	return false
