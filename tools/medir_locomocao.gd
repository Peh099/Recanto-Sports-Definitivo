extends SceneTree
## Measures the basketball gait in the shooting practice, moving the athlete
## with the real keys (W, and Ctrl to run), with and without the ball:
##   cadence      foot strikes per second
##   step         distance covered per step (m)
##   skate        how far a flat planted foot (ankle at standing height)
##                slides on the floor during one contact (m, world space)
##   flight       share of the time with both feet off the floor
##   bob          the hips' vertical travel over a stride (m)
## and saves a side view every 2 physics frames over 0.6 s of each way
## (andar-<n>.png, correr-<n>.png...). Run it through tools/rodar_oculto.sh:
##
##   tools/rodar_oculto.sh tools/medir_locomocao.gd <pasta-de-saida>

const COURT_SCENE := "res://game/basketball/basketball.tscn"
## Ways to move: name, held keys, with the ball, physics frames.
const MODES := [
	["trote-sem-bola", [KEY_W], false, 200],
	["corrida-sem-bola", [KEY_W, KEY_CTRL], false, 200],
	["trote-com-bola", [KEY_W], true, 200],
	["corrida-com-bola", [KEY_W, KEY_CTRL], true, 200],
	# Turning on the spot (the facing turns at TURN_RATE) and start-stop runs.
	["lateral-direita", [KEY_D], false, 200],
	["lateral-esquerda", [KEY_A], false, 200],
	["lateral-com-bola", [KEY_D], true, 200],
	# Guarding the ball (Q) moves at the guard's 2.65 m/s: a defensive slide.
	["deslize-com-bola", [KEY_D, KEY_Q], true, 200],
	["deslize-esquerda-com-bola", [KEY_A, KEY_Q], true, 200],
	["corrida-defesa-corrida", [KEY_W, KEY_CTRL], true, 200],
	# Back: a backpedal guarding the ball (Q, 2.65 m/s), turn and run at 3.8.
	["recuo-com-bola", [KEY_S, KEY_Q], true, 200],
	["recuo-correndo", [KEY_S], false, 200],
	["giro-parado", [], true, 200],
	["arranque-parada", [KEY_W], true, 240],
	# Running a curve to the left (the facing turns left at CURVE_RATE).
	["curva-esquerda", [KEY_W, KEY_CTRL], false, 200],
]
## Turn rate of the giro-parado way (rad/s), and the start-stop rhythm (frames).
const TURN_RATE := 3.0
const CURVE_RATE := 2.0
const START_STOP := 48
## Frames before measuring (speed up), and the frames shown in images.
const SETTLE := 60
const SHOW_FROM := 120
const SHOW_TO := 156
## A foot is flat on the floor when its ankle is within FLAT of its standing
## height, and has lifted once the ankle rises past LIFTED (m).
const FLAT := 0.012
const LIFTED := 0.025

var _court: Node
var _camera: Camera3D
var _out := ""
var _frames := 0
var _mode := -1
var _in_mode := 0
var _held: Array = []
var _strikes := 0
var _down := {}
var _plant := {}
var _skates: Array[float] = []
var _airborne := 0
var _sole_airborne := 0
var _sole_low := INF
var _sole_high := -INF
var _sole_points := {}
var _toe_anchors := {}
var _toe_support_samples := 0
var _toe_support_drift := 0.0
var _transition_support := {}
var _only_mode := ""
var _counted := 0
var _hip_low := INF
var _hip_high := -INF
var _travel := 0.0
var _last_pos := Vector3.INF
var _report: Array[String] = []
## Hand and same-side foot, how far ahead of the hips (m), per frame: their
## correlation is negative when the arms swing against the legs.
var _hands: Array[float] = []
var _feet_ahead: Array[float] = []
var _lag_max := 0.0
## Smallest gap between the two legs (thigh and shin as capsules, m).
var _legs_gap := INF
const LEG_RADII := {"Thigh": 0.085, "Shin": 0.055}
var _lean_min := INF
## Widest the ankles get apart (m) and the largest turn of the hips (rad).
var _spread_max := 0.0
## The body's tilt toward the athlete's left (degrees), summed over the
## frames counted: leaning into a left curve makes it positive.
var _tilt_left := 0.0
var _hip_turn_max := 0.0
var _lean_max := -INF

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://medir_locomocao"
	_only_mode = args[1] if args.size() > 1 and not args[1].begins_with("--") else ""
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set_meta("basketball_settings", {"practice": true, "size": 1, "teams": [0, 1], "bots": [], "duration": 0, "network": ""})
	_court = load(COURT_SCENE).instantiate()
	root.add_child(_court)
	_camera = Camera3D.new()
	_camera.fov = 34.0
	root.add_child(_camera)

func _physics_process(_delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _frames < 20:
		return false
	if not _court.developer_third_person:
		_court._set_developer_third_person(true)
		for layer in _court.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		for tag in _court.find_children("*", "Label3D", true, false):
			tag.visible = false
	if _court.pause_menu != null and _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
	if _mode < 0 or _in_mode >= int(MODES[_mode][3]):
		if _mode >= 0:
			_finish_mode()
		_mode += 1
		while _mode < MODES.size() and not _only_mode.is_empty() and MODES[_mode][0] != _only_mode:
			_mode += 1
		_in_mode = 0
		_reset_counts()
		if _mode >= MODES.size():
			_hold([])
			for line in _report:
				print(line)
			print("medir_locomocao: pronto em %s" % _out)
			quit(0)
			return true
		_court.roster[0].position = Vector3(0, 0, -8.5 if String(MODES[_mode][0]).begins_with("recuo") else 9.0)
		_court.view_yaw = 0.0
		_hold(MODES[_mode][1])
	_in_mode += 1
	if MODES[_mode][0] == "giro-parado":
		_court.view_yaw += TURN_RATE / float(Engine.physics_ticks_per_second)
	elif MODES[_mode][0] == "curva-esquerda":
		_court.view_yaw += CURVE_RATE / float(Engine.physics_ticks_per_second)
	elif MODES[_mode][0] == "arranque-parada":
		_hold(MODES[_mode][1] if (_in_mode / START_STOP) % 2 == 0 else [])
	elif MODES[_mode][0] == "corrida-defesa-corrida":
		_hold([KEY_D, KEY_Q] if _in_mode >= 120 and _in_mode < 144 else MODES[_mode][1])
	var actor: Node3D = _court.roster[0]
	# Run the length of the court: back to the far end before reaching this one.
	if absf(actor.position.z) > 9.0 or absf(actor.position.x) > 4.0:
		var shift := Vector3(-actor.position.x, 0, 0) if absf(actor.position.x) > 4.0 else Vector3(0, 0, -signf(actor.position.z) * 18.0)
		actor.position += shift
		_court.ball.position += shift
		_court.dribble_from += shift
		_last_pos = Vector3.INF
		_plant.clear()
		_toe_anchors.clear()
	_court.stamina[0] = 1.0
	if MODES[_mode][2]:
		_court.owner_index = 0
		_court.ball_gathered = false
	else:
		_court.owner_index = -1
		_court.ball.position = Vector3(6.0, 0.23, 0.0)
		_court.ball_velocity = Vector3.ZERO
	if _in_mode >= SETTLE:
		_measure(actor)
	var basis: Basis = actor.global_basis.orthonormalized()
	# Sideways ways are seen from the front (the legs side by side).
	var eye := Vector3(0.0, 0.8, -3.0) if (String(MODES[_mode][0]).begins_with("lateral") or String(MODES[_mode][0]).begins_with("deslize") or String(MODES[_mode][0]).begins_with("curva")) else Vector3(3.0, 0.8, 0.0)
	_camera.look_at_from_position(actor.global_position + basis * eye, actor.global_position + Vector3.UP * 0.55)
	_camera.current = true
	return false

func _process(_delta: float) -> bool:
	if _mode >= 0 and _mode < MODES.size() and _in_mode >= SHOW_FROM and _in_mode <= SHOW_TO and _in_mode % 2 == 0:
		root.get_texture().get_image().save_png(_out.path_join("%s-%02d.png" % [MODES[_mode][0], _in_mode - SHOW_FROM]))
	return false

func _measure(actor: Node3D) -> void:
	var motion = _court.MOTION.from_rig(_court.rigs[0])
	var skeleton: Skeleton3D = motion.experimental_skeleton
	var both_up := true
	var lowest_sole := INF
	if _sole_points.is_empty():
		# Same Recanto athlete shoe footprint already measured for tennis.
		var geometry = preload("res://game/tennis/tennis_body.gd").new()
		_sole_points = {".L": geometry.sole_points(-1.0), ".R": geometry.sole_points(1.0)}
	# Measured at the ankle (an exact skeleton point): a foot is flat on the
	# floor when its ankle is at its standing height (FLAT above it at most);
	# it is off once it rises past LIFTED (no flicker near the floor).
	var rest_ankle: float = _court.ankle_heights.get(0, 0.116)
	for suffix in [".L", ".R"]:
		var bone := skeleton.find_bone("Foot" + suffix)
		var shoe := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
		var rest := skeleton.global_transform * skeleton.get_bone_global_rest(bone)
		var sole := INF
		var neutral := INF
		for point: Vector3 in _sole_points[suffix]:
			sole = minf(sole, (shoe * point).y)
			neutral = minf(neutral, (rest * point).y)
		lowest_sole = minf(lowest_sole, sole - neutral)
		if MODES[_mode][0] == "recuo-com-bola" and _court.gaits.has(0):
			var side := 1.0 if suffix == ".R" else -1.0
			var support: Dictionary = _court.gaits[0]._feet[side]
			if support.planted:
				var points: Array = _sole_points[suffix]
				var local_toe: Vector3 = (points[1] + points[3]) * 0.5
				var toe := shoe * local_toe
				var flat := Vector2(toe.x, toe.z)
				if not _toe_anchors.has(side):
					_toe_anchors[side] = flat
				_toe_support_drift = maxf(_toe_support_drift, flat.distance_to(_toe_anchors[side]))
				_toe_support_samples += 1
			else:
				_toe_anchors.erase(side)
		var ankle := shoe.origin
		var height: float = ankle.y - actor.global_position.y - rest_ankle
		var on_floor: bool = height < FLAT or (_down.get(suffix, false) and height < LIFTED)
		if on_floor:
			both_up = false
			if not _down.get(suffix, false):
				_strikes += 1
				_plant[suffix] = ankle
			elif _plant.has(suffix) and height < FLAT:
				var slide: Vector3 = ankle - (_plant[suffix] as Vector3)
				slide.y = 0.0
				_plant[suffix + "max"] = maxf(float(_plant.get(suffix + "max", 0.0)), slide.length())
				if OS.get_cmdline_user_args().has("--depurar-deslize") and slide.length() > 0.12:
					var want: Vector3 = motion.gait_feet.get(1.0 if suffix == ".R" else -1.0, {}).get("ankle", Vector3.ZERO)
					print("   alvo-real %.3f, alvo-plantio %.3f, settled %s" % [Vector2(want.x - ankle.x, want.z - ankle.z).length(), Vector2(want.x - _plant[suffix].x, want.z - _plant[suffix].z).length(), _court.gaits[0].settled])
					print("deslize %s %s quadro %d (%d no ciclo) %.2f m, peso %.2f, freio %.2f" % [MODES[_mode][0], suffix, _in_mode, _in_mode % (START_STOP * 2), slide.length(), _court.gait_shares.get(0, 0.0), _court.gaits[0].brake])
		elif _down.get(suffix, false) and _plant.has(suffix + "max"):
			_skates.append(float(_plant[suffix + "max"]))
			_plant.erase(suffix + "max")
		_down[suffix] = on_floor
	if OS.get_cmdline_user_args().has("--depurar") and _mode == 0 and _in_mode >= 100 and _in_mode < 140:
		var feet: Dictionary = motion.gait_feet
		var line := "q%d fase %.2f" % [_in_mode, _court.gait_phase[0]]
		for side in [1.0, -1.0]:
			var suffix := ".R" if side > 0.0 else ".L"
			var real := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot" + suffix)).origin)
			if feet.has(side):
				var want: Vector3 = feet[side].ankle
				line += "  %s alvo y %.3f real y %.3f erro %.3f" % [suffix, want.y - actor.global_position.y, real.y - actor.global_position.y, want.distance_to(real)]
		print(line)
	var ankle_l := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot.L")).origin)
	var ankle_r := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot.R")).origin)
	_spread_max = maxf(_spread_max, Vector2(ankle_l.x - ankle_r.x, ankle_l.z - ankle_r.z).length())
	_hip_turn_max = maxf(_hip_turn_max, absf(_court.body_frames[0].rotation.y))
	_tilt_left += rad_to_deg(asin(clampf(skeleton.global_basis.y.normalized().dot(-actor.global_basis.x.normalized()), -1.0, 1.0)))
	if MODES[_mode][0] == "corrida-defesa-corrida":
		var segment := "entrada" if _in_mode < 120 else ("defesa" if _in_mode < 144 else "retorno")
		var counts: Vector2i = _transition_support.get(segment, Vector2i.ZERO)
		_transition_support[segment] = counts + Vector2i(int(both_up), 1)
	_sole_airborne += int(lowest_sole > FLAT)
	_sole_low = minf(_sole_low, lowest_sole)
	_sole_high = maxf(_sole_high, lowest_sole)
	if both_up:
		_airborne += 1
	_counted += 1
	var hips := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin)
	var ahead: Vector3 = -actor.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var free_hand := 1.0 if not MODES[_mode][2] else (-1.0 if _court.visible_hand > 0.0 else 1.0)
	var hand_rig := 1.0 if free_hand < 0.0 else -1.0
	var suffix_side := ".R" if hand_rig > 0.0 else ".L"
	var palm: Vector3 = motion.experimental_palm(hand_rig).origin
	var foot := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot" + suffix_side)).origin)
	_hands.append((palm - hips).dot(ahead))
	_feet_ahead.append((foot - hips).dot(ahead))
	_hip_low = minf(_hip_low, hips.y)
	_lag_max = maxf(_lag_max, absf(float(_court.body_lags.get(0, 0.0))))
	var segments := {}
	for suffix in [".L", ".R"]:
		for pair in [["Thigh", "Shin"], ["Shin", "Foot"]]:
			var a := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(pair[0] + suffix)).origin)
			var b := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(pair[1] + suffix)).origin)
			segments[pair[0] + suffix] = [a, b]
	for upper in ["Thigh", "Shin"]:
		for lower in ["Thigh", "Shin"]:
			var l: Array = segments[upper + ".L"]
			var r: Array = segments[lower + ".R"]
			var closest := Geometry3D.get_closest_points_between_segments(l[0], l[1], r[0], r[1])
			var gap: float = (closest[0] as Vector3).distance_to(closest[1]) - float(LEG_RADII[upper]) - float(LEG_RADII[lower])
			_legs_gap = minf(_legs_gap, gap)
	var lean: float = _court.lean_now.get(0, 0.0)
	_lean_min = minf(_lean_min, lean)
	_lean_max = maxf(_lean_max, lean)
	_hip_high = maxf(_hip_high, hips.y)
	if _last_pos != Vector3.INF:
		_travel += Vector2(actor.global_position.x - _last_pos.x, actor.global_position.z - _last_pos.z).length()
	_last_pos = actor.global_position

func _finish_mode() -> void:
	if MODES[_mode][0] == "corrida-defesa-corrida":
		_report.append("corrida-defesa-corrida, quadros sem apoio/total: %s" % str(_transition_support))
	_report.append("BASQUETE_SOLA %s · %d/%d quadros sem apoio · menor sola de %+.3f a %+.3f m em relação à pose neutra" % [
		MODES[_mode][0], _sole_airborne, _counted, _sole_low, _sole_high])
	if _toe_support_samples > 0:
		_report.append("BASQUETE_PONTA %d amostras em apoio · deslizamento máximo %.3f m" % [_toe_support_samples, _toe_support_drift])
	var seconds := _counted / float(Engine.physics_ticks_per_second)
	var cadence := _strikes / maxf(seconds, 0.001)
	var speed := _travel / maxf(seconds, 0.001)
	_skates.sort()
	var skate_median := _skates[_skates.size() / 2] if not _skates.is_empty() else 0.0
	var skate_max := _skates[_skates.size() - 1] if not _skates.is_empty() else 0.0
	_report.append("%s: velocidade %.2f m/s, cadência %.2f passos/s, passo %.2f m, deslize do pé no apoio mediana %.3f m (máx %.3f), voo %.0f%% do tempo, sobe-desce do quadril %.3f m" % [
		MODES[_mode][0], speed, cadence, speed / maxf(cadence, 0.001), skate_median, skate_max,
		100.0 * _airborne / maxf(_counted, 1), _hip_high - _hip_low])
	_report[_report.size() - 1] += ", braço×perna do mesmo lado %+.2f (negativo = oposição), folga entre as pernas %.3f m, atraso máx do corpo no giro %.0f°, inclinação do tronco %+.0f° a %+.0f°" % [
		_correlation(_hands, _feet_ahead), _legs_gap, rad_to_deg(_lag_max), rad_to_deg(_lean_min), rad_to_deg(_lean_max)]
	_report[_report.size() - 1] += ", abertura máx entre os tornozelos %.2f m, giro do quadril máx %.0f°, corpo inclinado para a esquerda %+.1f°" % [_spread_max, rad_to_deg(_hip_turn_max), _tilt_left / maxf(_counted, 1)]

static func _correlation(a: Array[float], b: Array[float]) -> float:
	var n := mini(a.size(), b.size())
	if n < 3:
		return 0.0
	var ma := 0.0
	var mb := 0.0
	for i in n:
		ma += a[i]
		mb += b[i]
	ma /= n
	mb /= n
	var cov := 0.0
	var va := 0.0
	var vb := 0.0
	for i in n:
		cov += (a[i] - ma) * (b[i] - mb)
		va += (a[i] - ma) * (a[i] - ma)
		vb += (b[i] - mb) * (b[i] - mb)
	return cov / maxf(sqrt(va * vb), 0.000001)

func _reset_counts() -> void:
	_transition_support.clear()
	_spread_max = 0.0
	_hip_turn_max = 0.0
	_tilt_left = 0.0
	_strikes = 0
	_down.clear()
	_plant.clear()
	_skates.clear()
	_airborne = 0
	_toe_anchors.clear()
	_toe_support_samples = 0
	_toe_support_drift = 0.0
	_sole_airborne = 0
	_sole_low = INF
	_sole_high = -INF
	_counted = 0
	_hip_low = INF
	_hip_high = -INF
	_hands.clear()
	_feet_ahead.clear()
	_lag_max = 0.0
	_legs_gap = INF
	_lean_min = INF
	_lean_max = -INF
	_travel = 0.0
	_last_pos = Vector3.INF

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
