extends SceneTree
## Plays one sport with bots for a while and measures the body physics
## (game/avatar/body_guard.gd) on every athlete, every frame: how often the
## guard had to fix a pose (an arm or a held object that the sport's own pose
## put inside the body or an obstacle) and the worst gap left after the fix
## (below 0 = still inside). Saves a few frames and medidas-<esporte>.txt.
##
##   tools/rodar_oculto.sh tools/medir_fisica_esportes.gd <pasta-de-saida> <esporte> [segundos]
## <esporte>: basquete, volei, tenis, sinuca, golfe, futebol, abertura (the
## opening cutscene with the six sports).

const SPORTS := {
	"basquete": ["res://game/basketball/basketball.tscn", "basketball_settings",
		{"practice": false, "size": 2, "teams": [0, 0, 1, 1], "bots": ["Automático", "Luis", "Hian", "Aleatório"], "duration": 0, "network": ""}],
	"volei": ["res://game/volleyball/volleyball.tscn", "recanto_volleyball", {"map": 2, "team_size": 3, "points": 25}],
	"tenis": ["res://game/tennis/tennis.tscn", "", {}],
	"sinuca": ["res://game/billiards/billiards.tscn", "sinuca_settings", {"size": 2, "hotseat": true}],
	"golfe": ["res://game/golf/golfe.tscn", "golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": false, "race": false}],
	"futebol": ["res://game/soccer/soccer.tscn", "futebol_settings", {}],
	"abertura": ["res://game/ui/recanto/sports_intro.tscn", "", {}],
}
const SHOTS := 6

var GUARD: GDScript
var _out := ""
var _sport := ""
var _seconds := 25.0
var _time := 0.0
var _game: Node
var _frames := 0
var _checked := 0
var _fixed := 0
var _worst := INF
var _worst_label := ""
var _worst_at := 0.0
var _labels := {}
var _shots_taken := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	GUARD = load("res://game/avatar/body_guard.gd")
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://medir_fisica"
	_sport = args[1] if args.size() > 1 else "basquete"
	if args.size() > 2:
		_seconds = float(args[2])
	DirAccess.make_dir_recursive_absolute(_out)
	var entry: Array = SPORTS[_sport]
	var config := root.get_node_or_null("GameConfig")
	if config != null and String(entry[1]) != "":
		config.set_meta(entry[1], entry[2])
	_game = load(entry[0]).instantiate()
	root.add_child(_game)

func _process(delta: float) -> bool:
	_frames += 1
	if _frames < 30:
		return false
	_time += delta
	if _sport == "tenis" and _frames == 30 and _game.has_method("_start_match"):
		_game.smoke = true
	for layer in _game.find_children("*", "CanvasLayer", true, false):
		if _frames == 31:
			(layer as CanvasLayer).visible = false
	# Each guard's report is from the previous frame: the frame now on screen.
	for node in root.find_children("BodyGuard", "", true, false):
		var report: Dictionary = node.get("last_report")
		if report.is_empty():
			continue
		_checked += 1
		if int(report.fixes) > 0:
			_fixed += 1
			_labels[String(report.label)] = int(_labels.get(String(report.label), 0)) + 1
		if float(report.gap) < _worst:
			_worst = float(report.gap)
			_worst_label = String(report.label)
			_worst_at = _time
	if _shots_taken < SHOTS and _time >= float(_shots_taken + 1) * _seconds / float(SHOTS + 1):
		root.get_texture().get_image().save_png(_out.path_join("%s-%02d.png" % [_sport, _shots_taken + 1]))
		_shots_taken += 1
	if _time < _seconds:
		return false
	var lines := PackedStringArray([
		"%s: %.0f s, %d poses de atleta conferidas" % [_sport, _time, _checked],
		"  poses corrigidas pela física: %d (%.1f%%)" % [_fixed, 100.0 * _fixed / maxf(_checked, 1)],
		"  pior folga depois da física: %+.3f m (%s, t %.1f s)" % [_worst, _worst_label, _worst_at],
	])
	var top := _labels.keys()
	top.sort_custom(func(a, b): return int(_labels[a]) > int(_labels[b]))
	for i in mini(top.size(), 6):
		lines.append("  corrigido %4d× — onde ficou o pior depois: %s" % [_labels[top[i]], top[i]])
	var file := FileAccess.open(_out.path_join("medidas-%s.txt" % _sport), FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	print("\n".join(lines))
	return true
