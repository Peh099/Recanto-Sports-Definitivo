extends SceneTree
## Dribbles in the shooting practice in several ways (standing with each hand,
## running forward, sideways and back) and reports the smallest clearance
## between the ball and the dribbler's legs (thigh with shorts, shin, shoe),
## per way, and how far the palm gets from the ball at the top of the bounce.
## Negative clearance means the ball goes through a leg. Also saves a side view
## of the worst moment of each way.
##
##   godot --path . --windowed --resolution 960x720 -s res://tools/varredura_drible_pernas.gd -- <pasta-de-saida>

const COURT_SCENE := "res://game/basketball/basketball.tscn"
## Leg segments (bone to child bone, or the foot to its toe) and their radius
## in the game's scale, measured from atleta_corpo.scn (thigh includes shorts; the
## shoe is 13 cm wide).
const SEGMENTS := [["Thigh", "Shin", 0.10], ["Shin", "Foot", 0.065], ["Foot", "", 0.065]]
## The ball of the foot from the ankle (m, game scale): ahead and below.
const TOE_AHEAD := 0.21
const TOE_BELOW := 0.07
## Ways to dribble: name, held keys, hand (1 = right, -1 = left), frames.
const MODES := [
	["parado, mão direita", [], 1.0, 150],
	["parado, mão esquerda", [], -1.0, 150],
	["correndo para frente", [KEY_W], 1.0, 150],
	["correndo para a direita", [KEY_D], 1.0, 150],
	["correndo para a esquerda", [KEY_A], 1.0, 150],
	["correndo para trás", [KEY_S], 1.0, 150],
	["correndo, mão esquerda", [KEY_W], -1.0, 150],
]
const SETTLE := 60

var _court: Node
var _camera: Camera3D
var _out := ""
var _frames := 0
var _mode := -1
var _in_mode := 0
var _worst := INF
var _worst_part := ""
var _failed := false
var _held: Array = []
var _invalid := 0
## Largest gap between the dribbling palm and the ball while the hand has it
## (the court's dribble cycle says when), per way.
var _reach := 0.0
const TOP_OF_BOUNCE := 0.47
## Ball speed along the way the athlete moves, as a share of the athlete's
## speed (world space): 1 = moving with the athlete; below 0 = going back.
## The smallest per way, and the ball's last position.
var _along := INF
var _alongs: Array[float] = []
var _last_ball := Vector3.INF
## Most the palm may be off the ball at the top of the bounce.
const REACH_LIMIT := 0.03

func _initialize() -> void:
	# Render off screen, without taking the keyboard focus.
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://varredura_drible"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("basketball_settings", {"practice": true, "size": 1, "teams": [0, 1], "bots": [], "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)
	_camera = Camera3D.new()
	_camera.fov = 34.0
	root.add_child(_camera)

## Ball speed along the athlete's way, sampled every physics step (the ball
## moves in physics steps; a drawn frame may hold none or two of them).
func _physics_process(delta: float) -> bool:
	if _court == null or _mode < 0 or _mode >= MODES.size() or _in_mode < 30:
		_last_ball = Vector3.INF
		return false
	var ball_now: Vector3 = _court.ball.global_position
	var velocity: Vector3 = _court.movement_velocity[0]
	velocity.y = 0.0
	if _last_ball != Vector3.INF and velocity.length() > 1.0:
		var moved := (ball_now - _last_ball) / delta
		moved.y = 0.0
		var share := moved.dot(velocity.normalized()) / velocity.length()
		_along = minf(_along, share)
		_alongs.append(share)
	_last_ball = ball_now
	return false

func _process(_delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _frames == 20:
		_court._set_developer_third_person(true)
		for layer in _court.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		for tag in _court.find_children("*", "Label3D", true, false):
			tag.visible = false
	# The legs only exist in third person; keep it on (the first-person view
	# uses a closer dribble).
	if _frames >= 20 and not _court.developer_third_person:
		_court._set_developer_third_person(true)
	# A window that loses focus can open the pause menu, which freezes the ball.
	if _court.pause_menu != null and _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
		# Measure this way again from the start, once the pose has settled.
		_in_mode = 0
	if _frames < SETTLE:
		return false
	if _mode < 0 or _in_mode >= int(MODES[_mode][3]):
		if _mode >= 0:
			_report()
		_mode += 1
		_in_mode = 0
		_worst = INF
		_reach = 0.0
		_along = INF
		_alongs.clear()
		_last_ball = Vector3.INF
		if _mode >= MODES.size():
			_hold([])
			var verdict := "FALHOU (bola na perna ou longe da mão)" if _failed else "a bola não toca as pernas e fica na mão"
			if _invalid > 0:
				verdict += " (%d quadros sem drible ignorados)" % _invalid
			print("varredura_drible_pernas: %s" % verdict)
			quit(1 if _failed else 0)
			return true
		_court.roster[0].position = Vector3(0, 0, -2.0)
		_court.preferred_hand = MODES[_mode][2]
		_hold(MODES[_mode][1])
	_in_mode += 1
	# Bring the athlete back toward the middle before a sideline or baseline
	# stops them, moving the ball and its path along, so the run never ends
	# against the edge of the court.
	var here: Vector3 = _court.roster[0].position
	if absf(here.x) > 4.5 or absf(here.z) > 8.0:
		var shift := Vector3(-here.x, 0.0, -2.0 - here.z)
		_court.roster[0].position += shift
		_court.ball.position += shift
		_court.dribble_from += shift
		_last_ball = Vector3.INF
	_court.owner_index = 0
	_court.ball_gathered = false
	_court.shot_charge = -1.0
	_court.pass_charge = -1.0
	_court.stamina[0] = 1.0
	var actor: Node3D = _court.roster[0]
	var basis: Basis = actor.global_basis.orthonormalized()
	_camera.look_at_from_position(actor.global_position + basis * Vector3(2.2, 0.9, -0.3), actor.global_position + Vector3.UP * 0.5 + basis * Vector3(0, 0, -0.2))
	_camera.current = true
	# The hand switch eases in; measure once it has settled.
	if _in_mode < 30:
		return false
	# With --quadros, a frame every 3 over one bounce of each way (frames 60 to 90).
	if OS.get_cmdline_user_args().has("--quadros") and _in_mode >= 60 and _in_mode <= 90 and _in_mode % 3 == 0:
		root.get_texture().get_image().save_png(_out.path_join("seq-%d-%02d.png" % [_mode, _in_mode - 60]))
	var gap := _clearance()
	# The ball is never this far from a dribbler's legs: the dribble was not running.
	if gap[0] > 0.6:
		_invalid += 1
		return false
	if OS.get_cmdline_user_args().has("--depurar") and _in_mode % 10 == 0 and _mode == 0:
		var motion = _court.MOTION.from_rig(_court.rigs[0])
		var sk: Skeleton3D = motion.experimental_skeleton
		var line := "bola %s" % actor.to_local(_court.ball.global_position).snapped(Vector3.ONE * 0.01)
		for b in ["Foot.L", "Foot.R", "Shin.L"]:
			var pose := sk.get_bone_global_pose(sk.find_bone(b))
			line += "  %s %s" % [b, actor.to_local(sk.to_global(pose.origin)).snapped(Vector3.ONE * 0.01)]
		print(line + "  folga %.3f %s" % gap)
	var ball_local: Vector3 = actor.to_local(_court.ball.global_position)
	var cycle: Dictionary = _court.get("dribble_cycle") if _court.get("dribble_cycle") != null else {}
	var holding: bool = ball_local.y > TOP_OF_BOUNCE
	if not cycle.is_empty():
		holding = _court.DRIBBLE_PATH.in_hand(cycle, _court.dribble_time)
	if holding:
		var motion = _court.MOTION.from_rig(_court.rigs[0])
		var palm := INF
		for side in [1.0, -1.0]:
			palm = minf(palm, (motion.palm_surface(side)[0] as Vector3).distance_to(_court.ball.global_position) - _court.BALL_RADIUS)
		if palm > _reach:
			_reach = palm
			root.get_texture().get_image().save_png(_out.path_join("mao-%d.png" % _mode))
	if gap[0] < _worst:
		_worst = gap[0]
		_worst_part = gap[1]
		root.get_texture().get_image().save_png(_out.path_join("pior-%d.png" % _mode))
	return false

func _report() -> void:
	if is_inf(_worst):
		print("%s: MEDIÇÃO INVÁLIDA (o drible não rodou)" % MODES[_mode][0])
		_failed = true
		return
	var along := ""
	if not is_inf(_along):
		_alongs.sort()
		var low: float = _alongs[int(_alongs.size() * 0.05)]
		var high: float = _alongs[int(_alongs.size() * 0.95)]
		along = "; bola no mundo a %.0f%%–%.0f%% da velocidade do corpo (90%% dos quadros), mínimo %.0f%%" % [low * 100.0, high * 100.0, _along * 100.0]
	print("%s: folga mínima bola-perna %.3f m (%s); palma longe da bola na mão até %.3f m%s" % [MODES[_mode][0], _worst, _worst_part, _reach, along])
	_failed = _failed or _worst < 0.0 or _reach > REACH_LIMIT or (not is_inf(_along) and _along < 0.0)

## Holds [param keys] down (releases the others), as a player would.
func _hold(keys: Array) -> void:
	for key in _held:
		if not keys.has(key):
			_key(key, false)
	for key in keys:
		_key(key, true)
	_held = keys.duplicate()

func _key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)

## [clearance, part] from the ball to the nearest leg segment.
func _clearance() -> Array:
	var motion = _court.MOTION.from_rig(_court.rigs[0])
	var skeleton: Skeleton3D = motion.experimental_skeleton
	var ball: Vector3 = _court.ball.global_position
	var best := [INF, ""]
	for suffix in [".R", ".L"]:
		for segment in SEGMENTS:
			var bone := skeleton.find_bone(segment[0] + suffix)
			var pose := skeleton.get_bone_global_pose(bone)
			var from := skeleton.to_global(pose.origin)
			var to: Vector3
			if segment[1] == "":
				# The toe: ahead of the ankle the way the athlete faces, below it,
				# turned with the foot from its rest (the bone's own axes are not
				# the foot's).
				var turn := pose.basis.orthonormalized() * skeleton.get_bone_global_rest(bone).basis.orthonormalized().inverse()
				var inverse := skeleton.global_basis.orthonormalized().inverse()
				var ahead: Vector3 = -(_court.roster[0] as Node3D).global_basis.z
				var scale := skeleton.global_basis.get_scale().x
				var toe := (inverse * ahead).normalized() * TOE_AHEAD / scale + (inverse * Vector3.DOWN).normalized() * TOE_BELOW / scale
				to = skeleton.to_global(pose.origin + turn * toe)
			else:
				to = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(segment[1] + suffix)).origin)
			var near := Geometry3D.get_closest_point_to_segment(ball, from, to)
			var gap: float = ball.distance_to(near) - _court.BALL_RADIUS - float(segment[2])
			if gap < best[0]:
				best = [gap, "%s%s" % [segment[0], suffix]]
	return best
