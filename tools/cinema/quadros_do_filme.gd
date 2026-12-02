extends SceneTree
## Saves every frame of a Theora film as Godot decodes it (the reference
## libtheora decoder) to <saida>/0000.png..., one per 1/30 s of the film.
##
## FFmpeg's own Theora decoder smears colour blocks after the white flash of
## each cut of the opening film; frames taken from it and encoded again carry
## those smears for good. Re-cutting one sport of the opening (README,
## "Refilmar um esporte só") reads the other sports' frames from here instead.
##
##   godot --path . --windowed --resolution 1280x720 --fixed-fps 30 -s res://tools/cinema/quadros_do_filme.gd -- <saida> [filme.ogv]

const FPS := 30.0
const FILM := "res://game/ui/boot/films/recanto_sports_intro.ogv"

var _out := ""
var _player: VideoStreamPlayer
var _saved := {}
var _last := -1
var _idle := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://quadros_do_filme"
	var path: String = args[1] if args.size() > 1 else FILM
	DirAccess.make_dir_recursive_absolute(_out)
	_player = VideoStreamPlayer.new()
	_player.stream = load(path) if path.begins_with("res://") else _theora(path)
	_player.volume_db = -80.0
	_player.size = Vector2(1920, 1080)
	root.add_child(_player)
	_player.play.call_deferred()

func _theora(path: String) -> VideoStream:
	var stream := VideoStreamTheora.new()
	stream.file = path
	return stream

func _process(_delta: float) -> bool:
	if not _player.is_playing() and _saved.size() > 0:
		_idle += 1
		if _idle > 10:
			_finish()
			return true
		return false
	var index := roundi(_player.stream_position * FPS)
	if index != _last and not _saved.has(index):
		var texture := _player.get_video_texture()
		if texture != null:
			texture.get_image().save_png(_out.path_join("%04d.png" % index))
			_saved[index] = true
	_last = index
	return false

func _finish() -> void:
	var count := 0
	for index in _saved:
		count = maxi(count, int(index) + 1)
	var missing: Array = []
	for index in count:
		if not _saved.has(index):
			missing.append(index)
	print("QUADROS_DO_FILME %d quadros em %s; faltando: %s" % [count, _out, missing])
