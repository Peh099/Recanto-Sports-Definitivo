extends SceneTree
## Captures the volleyball ball trail (game/volleyball/ball_trail.gd) on the
## real match screen, 3×3 with bots playing for the local seat too:
##   rastro-rapido-N.png  the ball faster than 13 m/s (spikes, hard serves)
##   rastro-lento-N.png   the ball slower than 9 m/s (passes, sets)
##   rastro-replay.png    the trail in the instant replay
##   camera-ombro.png, camera-perseguicao.png, camera-cinema.png
##                        the camera styles added with the trail (C cycles)
## Prints how many bot dives each team started per ball (at most 1 expected).
##
##   xvfb-run -a godot4 --path . --windowed --resolution 1280x720 --fixed-fps 60 \
##     -s res://tools/captura_volei_rastro.gd -- <pasta-de-saida>

const SCENE := "res://game/volleyball/volleyball.tscn"
const MAX_FRAMES := 9000

var _match: Node
var _out := ""
var _frame := 0
var _fast := 0
var _slow := 0
var _replay := false
var _last_shot := -1000
var _was_diving := {}
var _dives_this_ball := [0, 0]
var _touches_seen := -1
var _worst := 0
var _cam := 4
var _cam_from := -1

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_rastro"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 1, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura_volei_rastro: ", name, " (bola %.1f m/s)" % _match.ball.velocity.length())
	_last_shot = _frame

func _count_dives() -> void:
	var key: int = _match.referee.touches * 10 + _match.referee.touch_team
	if key != _touches_seen:
		_touches_seen = key
		_dives_this_ball = [0, 0]
	for s in _match.seats:
		var diving: bool = s.body.diving > 0.0
		if diving and not bool(_was_diving.get(s.id, false)) and s.controller == "bot":
			_dives_this_ball[s.team] += 1
			_worst = maxi(_worst, _dives_this_ball[s.team])
		_was_diving[s.id] = diving

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_frame += 1
	var me = _match.seat_by_id(_match.local_id)
	if me != null and me.controller == "human":
		me.controller = "bot"
	_count_dives()
	var live: bool = _match.phase == _match.Phase.LIVE and not _match.replay.playing
	var speed: float = _match.ball.velocity.length()
	if live and _frame - _last_shot > 90:
		if speed > 13.0 and _fast < 3:
			_fast += 1
			_shot("rastro-rapido-%d" % _fast)
		elif speed < 9.0 and _match.ball.position.y > 2.0 and _slow < 2 and _frame > 600:
			_slow += 1
			_shot("rastro-lento-%d" % _slow)
	if _match.replay.playing and not _replay and _match.replay.progress() >= 0.45:
		_replay = true
		_shot("rastro-replay")
	var trail_done := _fast >= 3 and _slow >= 2 and _replay
	if trail_done and _cam <= 6 and live:
		if _cam_from < 0:
			_match.view.camera_mode = _cam
			_cam_from = _frame
		elif _frame - _cam_from >= 70:
			_shot("camera-" + ["ombro", "perseguicao", "cinema"][_cam - 4])
			_cam += 1
			_cam_from = -1
	if (trail_done and _cam > 6) or _frame > MAX_FRAMES:
		print("captura_volei_rastro: quadros %d, rapido %d, lento %d, replay %s" % [_frame, _fast, _slow, _replay])
		print("captura_volei_rastro: maior numero de mergulhos de bots do mesmo time na mesma bola = %d" % _worst)
		quit(0)
		return true
	return false
