extends SceneTree
## Close-up contact sheets of the volleyball athlete's movement, side view:
##   andar.png     the player walking (W held, speed scaled down)
##   correr.png    the player running (W held)
##   disparar.png  the player sprinting (W + Ctrl)
##   correr-frente.png  running, seen from ahead (trunk and pelvis turn)
##   levantamento-N.png  a set by whoever plays it (bots), frames around the touch
##   ataque-N.png        a spike, frames around the hit
## Each sheet is 10 frames left to right, top to bottom.
##
##   godot --path . -s res://tools/captura_volei_movimentos.gd -- <pasta-de-saida>

const SCENE := "res://game/volleyball/volleyball.tscn"
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const CELL := Vector2i(360, 420)
const COLS := 5
const SHEET_FRAMES := 10
## Frames kept before a touch (every BUFFER_STEP physics frames) and after.
const BEFORE := 7
const AFTER := 3
const BUFFER_STEP := 2
const WANT_SETS := 2
const WANT_SPIKES := 2

var _match: Node
var _cam: Camera3D
var _out := ""
var _frame := 0
var _step := 0
var _mark := 0
var _gait_frames: Array[Image] = []
var _ring: Array[Image] = []
var _follow: Object = null
var _last_contact := {}
var _pending := {}
var _sets := 0
var _spikes := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_volei_movimentos"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("recanto_volleyball", {"map": 2, "team_size": 3, "points": 25})
	_match = load(SCENE).instantiate()
	root.add_child(_match)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func _skip_intro() -> void:
	for child in _match.get_children():
		if child is CanvasLayer and child.has_signal("finished") and child.get_script() != null \
				and String(child.get_script().resource_path).ends_with("versus_intro.gd"):
			child.emit_signal("finished")
			child.queue_free()

## Side view of [param node] from the nearer side line (athletes face the
## net, so this is their profile), chest high.
func _aim_at(node: Node3D) -> void:
	var look := node.global_position + Vector3(0, 0.9, 0)
	var from := look + Vector3(5.6, 0.15, 0.0)
	if look.x > 0.0:
		from = look + Vector3(-5.6, 0.15, 0.0)
	_cam.look_at_from_position(from, look)

func _grab() -> Image:
	var image := root.get_texture().get_image()
	var size := image.get_size()
	var w := int(size.y * float(CELL.x) / CELL.y)
	var crop := image.get_region(Rect2i((size.x - w) / 2, 0, w, size.y))
	crop.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
	return crop

func _sheet(frames: Array, name: String) -> void:
	var rows := ceili(float(frames.size()) / COLS)
	var sheet := Image.create(CELL.x * COLS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.12))
	for i in frames.size():
		var frame: Image = frames[i]
		frame.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % COLS) * CELL.x, (i / COLS) * CELL.y))
	sheet.save_png(_out.path_join(name + ".png"))
	print("captura_volei_movimentos: ", name)

func _process(_delta: float) -> bool:
	if _match == null or not _match.is_node_ready():
		return false
	_frame += 1
	if _match.presenting:
		_skip_intro()
	if _match.replay.playing:
		_match._end_replay()
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 30.0
		_match.add_child(_cam)
	_cam.make_current()
	if _frame == 40:
		for layer in _match.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
	var me = _match.seat_by_id(_match.local_id)
	if _step in [1, 2, 3, 4]:
		# Between rallies (dead ball, the clock held) everyone may move and
		# no serve freezes the athlete.
		_match.phase = _match.Phase.DEAD
		_match.phase_time = 0.0
	match _step:
		0:
			if _frame > 40 and not _match.presenting:
				# The subject: a teammate bot without accessories, driven by
				# the keys for the walk / run / sprint sheets.
				for s in _match.seats:
					if s.team == me.team and s != me:
						me.controller = "bot"
						s.controller = "human"
						s.carded = false
						_match.local_id = s.id
						break
				_mark = _frame
				_step = 1
		1, 2, 3, 4:
			_gait(me, ["andar", "correr", "disparar", "correr-frente"][_step - 1], [0.32, 1.0, 1.0, 1.0][_step - 1], _step == 3)
		5:
			_play()
	if _frame > 60 * 240:
		print("captura_volei_movimentos: tempo esgotado (sets %d, ataques %d)" % [_sets, _spikes])
		quit(1)
		return true
	return false

## Walk / run / sprint straight along the court and keep 10 frames.
func _gait(me, name: String, scale: float, sprint: bool) -> void:
	var t := _frame - _mark
	if t == 1:
		me.body.position = Vector3(-1.5, 0.0, _match.side(me.team) * 11.0)
		me.body.velocity = Vector3.ZERO
		me.body.move_scale = scale
		_key(KEY_W, true)
		if sprint:
			_key(KEY_CTRL, true)
	if _step == 4:
		# From ahead of the runner: the trunk's turn against the hips.
		var look: Vector3 = me.node.global_position + Vector3(0, 0.9, 0)
		_cam.look_at_from_position(look + Vector3(0.0, 0.2, -signf(look.z) * 5.0), look)
	else:
		_aim_at(me.node)
	if t >= 45 and (t - 45) % 3 == 0 and _gait_frames.size() < SHEET_FRAMES:
		_gait_frames.append(_grab())
	if _gait_frames.size() >= SHEET_FRAMES:
		_key(KEY_W, false)
		_key(KEY_CTRL, false)
		me.body.move_scale = 1.0
		_sheet(_gait_frames, name)
		_gait_frames.clear()
		_mark = _frame
		_step += 1
		if _step == 5:
			me.controller = "bot"

## Bots play; the camera follows whoever is nearest the ball on its side and
## keeps a short history, saved around each set and spike that athlete plays.
func _play() -> void:
	var ball: Vector3 = _match.ball.position
	var best = null
	var best_d := INF
	for s in _match.seats:
		if signf(s.body.position.z) != signf(ball.z) and absf(ball.z) > 0.5:
			continue
		var d := Vector2(s.body.position.x - ball.x, s.body.position.z - ball.z).length()
		if d < best_d:
			best_d = d
			best = s
	if best != null and best != _follow and _pending.is_empty():
		_follow = best
		_ring.clear()
	if _follow == null:
		return
	_aim_at(_follow.node)
	if _frame % BUFFER_STEP == 0:
		_ring.append(_grab())
		if _ring.size() > BEFORE:
			_ring.pop_front()
		if not _pending.is_empty():
			(_pending.frames as Array).append(_ring.back())
			if (_pending.frames as Array).size() >= BEFORE + AFTER:
				_sheet(_pending.frames, _pending.name)
				_pending = {}
	for s in _match.seats:
		var contact: Dictionary = s.contact
		var clock = contact.get("clock", null)
		if clock == null or _last_contact.get(s.id) == clock:
			continue
		_last_contact[s.id] = clock
		if s != _follow or not _pending.is_empty():
			continue
		var kind := int(contact.get("kind", -1))
		if kind == KIND.SET and _sets < WANT_SETS:
			_sets += 1
			_pending = {"name": "levantamento-%d" % _sets, "frames": _ring.duplicate()}
		elif kind == KIND.SPIKE and not bool(contact.get("serve", false)) and _spikes < WANT_SPIKES:
			_spikes += 1
			_pending = {"name": "ataque-%d" % _spikes, "frames": _ring.duplicate()}
	if _sets >= WANT_SETS and _spikes >= WANT_SPIKES and _pending.is_empty():
		quit(0)
