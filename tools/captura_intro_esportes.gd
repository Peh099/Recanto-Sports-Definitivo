extends SceneTree
## Captures the opening film as the game plays it (sports_intro.tscn): the
## film with the player's athlete drawn live over it (intro_atleta.gd), at
## the given times (s) of the film. One PNG per time.
##
##   godot --path . --windowed --resolution 1920x1080 -s res://tools/captura_intro_esportes.gd -- <pasta> [t1 t2 ...]
## --video: every frame (quadro_00000.png...) until the film ends; run with
## --fixed-fps 30 and join them with ffmpeg into a video of the intro.

const INTRO := "res://game/ui/recanto/sports_intro.tscn"

var _out := ""
var _times: Array[float] = []
var _intro: Node
var _video: VideoStreamPlayer
var _taken := 0
var _video_mode := false
var _frame := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_intro"
	for i in range(1, args.size()):
		if args[i] == "--video":
			_video_mode = true
		else:
			_times.append(float(args[i]))
	if _times.is_empty():
		_times = [6.3, 6.9, 7.4, 8.4, 8.9, 9.4]
	DirAccess.make_dir_recursive_absolute(_out)
	_intro = load(INTRO).instantiate()
	root.add_child(_intro)

func _process(_delta: float) -> bool:
	if _video == null:
		for node in _intro.find_children("*", "VideoStreamPlayer", true, false):
			_video = node
		return false
	if _video_mode:
		if _video.stream_position > 0.0 or _frame > 0:
			root.get_texture().get_image().save_png(_out.path_join("quadro_%05d.png" % _frame))
			_frame += 1
		if _frame > 30 and (not _video.is_playing() or _frame >= 30 * 15):
			print("captura_intro_esportes: %d quadros em %s" % [_frame, _out])
			return true
		return false
	if _taken >= _times.size():
		print("captura_intro_esportes: pronto em %s" % _out)
		return true
	if _video.stream_position >= _times[_taken]:
		root.get_texture().get_image().save_png(_out.path_join("intro-%05.2fs.png" % _times[_taken]))
		_taken += 1
	return false
