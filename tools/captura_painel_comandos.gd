extends SceneTree
## Opens a sport's match and saves pictures of its command card
## (game/ui/painel_comandos.gd): the compact card in play, then the F1 sheet
## on each of its tabs. Does not touch the saved profile.
##
##   godot --path . --windowed --resolution 1280x720 -s res://tools/captura_painel_comandos.gd -- <pasta-de-saida> <esporte>
##
## <esporte>: basquete, futebol, golfe, tenis, volei or sinuca.

## sport -> [scene, GameConfig meta, settings].
const SPORTS := {
	"basquete": ["res://game/basketball/basketball.tscn", "basketball_settings",
		{"practice": false, "size": 1, "teams": [0, 1], "bots": [], "duration": 0, "network": ""}],
	"futebol": ["res://game/soccer/soccer.tscn", "futebol_settings", {}],
	"golfe": ["res://game/golf/golfe.tscn", "golfe_settings", {}],
	"tenis": ["res://game/tennis/tennis.tscn", "tennis_entry", {"kind": "local", "team": 0, "count": 2,
		"length": 0, "simple": 0, "difficulty": 1, "local_two": false, "fill_bots": true, "bots": []}],
	"volei": ["res://game/volleyball/volleyball.tscn", "recanto_volleyball", {"map": 0, "chaos": true, "team_size": 2, "points": 7, "allies": [], "rivals": []}],
	"sinuca": ["res://game/billiards/billiards.tscn", "sinuca_settings",
		{"size": 1, "hotseat": false, "network": "", "address": "", "roster": ["Você", "Hian"]}],
}
## Frames the card is up before its picture (past the VS presentation),
## then between the sheet's pictures.
const SETTLE := 120
## Frame of the presentation picture.
const INTRO_AT := 140
const STEP := 40

var _out := ""
var _sport := ""
var _frames := 0
var _start := -1
var _ready_frames := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_painel_comandos"
	_sport = args[1] if args.size() > 1 else "basquete"
	DirAccess.make_dir_recursive_absolute(_out)
	var entry: Array = SPORTS[_sport]
	var config := root.get_node("GameConfig")
	if not String(entry[1]).is_empty():
		config.set_meta(entry[1], entry[2])
	config.goto_scene(entry[0])

func _panel() -> Node:
	for layer in root.find_children("*", "CanvasLayer", true, false):
		var script: Script = layer.get_script()
		if script != null and script.resource_path.ends_with("painel_comandos.gd"):
			return layer
	return null

func _save(name: String) -> void:
	var path := _out.path_join("%s_%s.png" % [_sport, name])
	root.get_texture().get_image().save_png(path)
	print("captura_painel_comandos: ", path)

func _process(_delta: float) -> bool:
	_frames += 1
	# The opening presentation (versus_intro.gd), while it is up.
	if _frames == INTRO_AT:
		_save("apresentacao")
	var panel := _panel()
	if _start < 0:
		if panel != null and not panel.call("_is_blocked"):
			_ready_frames += 1
			if _ready_frames > SETTLE:
				_start = _frames
				_save("card")
		if _frames > 6000:
			push_error("captura_painel_comandos: o card não apareceu")
			return true
		return false
	var t := _frames - _start
	if t % STEP == 0:
		var tabs: Array = panel.get("_tabs")
		var index := t / STEP - 1
		if index >= tabs.size():
			return true
		panel.call("set_open", true)
		panel.call("_pick_tab", index)
	elif t % STEP == STEP / 2 and panel.call("is_open"):
		_save("f1_aba%d" % (t / STEP))
	return false
