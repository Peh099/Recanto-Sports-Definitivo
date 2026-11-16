extends SceneTree
## Sweeps every racket stroke of the opening (abertura.gd STROKE, SERVE,
## CHEER) in steps of STEP beats on a lone tennis player and prints the
## smallest clearance between the racket (handle, head, rim) and the player's
## head (with hair) and torso. Negative means the racket goes into the body.
## Unlike sampling the running opening, it checks every moment of each stroke.
##
##   godot --path . --windowed --resolution 320x240 -s res://tools/varredura_raquete.gd

const STEP := 0.01
## Body model: head sphere above the Head bone (with hair) and the torso
## capsule from the hips to the neck (meters).
const HEAD_RISE := 0.22
const HEAD_RADIUS := 0.25
const TORSO_RADIUS := 0.14

var _opening: GDScript
var _athlete: Node3D
var _motion
var _racket: Node3D
var _strokes := {}
var _names: Array = []
var _stroke := 0
var _s := 0.0
var _worst := INF
var _worst_s := 0.0
var _worst_part := ""
var _failed := false

func _initialize() -> void:
	# Render off screen, without taking the keyboard focus.
	load("res://tools/janela_oculta.gd").hide_window()
	_opening = load("res://game/ui/recanto/abertura.gd")
	_strokes = {"golpe de fundo": _opening.STROKE, "saque": _opening.SERVE, "comemoração": _opening.CHEER}
	_names = _strokes.keys()
	var look_script: GDScript = load("res://game/avatar/avatar_look.gd")
	_athlete = Node3D.new()
	root.add_child(_athlete)
	var avatar: Node3D = look_script.attach(_athlete, look_script.clean(_opening.CAST[_opening.SMASHER].look))
	_motion = avatar.get_meta("motion")
	_motion.measured_palm = true
	_motion.wrist_limit = 90.0
	_racket = load("res://game/ui/recanto/sports_props.gd").tennis_racket(_opening.GRIP_HANDLE)
	root.add_child(_racket)
	_s = _start()

func _start() -> float:
	return float(_strokes[_names[_stroke]][0][0]) - 0.1

func _process(delta: float) -> bool:
	var keys: Array = _strokes[_names[_stroke]]
	_motion.animate("idle", delta, 0.9, true, -1.0, true)
	_motion.set_hand_wrap(1.0, _opening.GRIP_WRAP)
	_opening._swing(_athlete, _motion, _s, 0.0, keys)
	_opening.grip(_racket, _motion)
	var gap := _clearance()
	if gap[0] < _worst:
		_worst = gap[0]
		_worst_s = _s
		_worst_part = gap[1]
	_s += STEP
	if _s > float(keys[keys.size() - 1][0]) + 0.1:
		print("%s: folga mínima %.3f m (%s, %+.2f batida do golpe)" % [_names[_stroke], _worst, _worst_part, _worst_s])
		_failed = _failed or _worst < 0.0
		_stroke += 1
		_worst = INF
		if _stroke >= _names.size():
			print("varredura_raquete: %s" % ("RAQUETE ENTRA NO CORPO" if _failed else "sem contato com o corpo"))
			quit(1 if _failed else 0)
			return true
		_s = _start()
	return false

## [clearance, "head" or "torso"] for the current racket pose.
func _clearance() -> Array:
	var skeleton: Skeleton3D = _motion.experimental_skeleton
	var head_pose := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var neck := head_pose.origin
	var head := neck + head_pose.basis.y.normalized() * HEAD_RISE
	var hips := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin)
	var best := [INF, ""]
	var points: Array[Vector3] = []
	for y in [-0.1, 0.05, 0.2, 0.48]:
		points.append(_racket.global_transform * Vector3(0, y, 0))
	for k in 16:
		var a := TAU * k / 16.0
		points.append(_racket.global_transform * Vector3(cos(a) * 0.3, 0.48 + sin(a) * 0.3, 0))
	for point in points:
		var to_head := point.distance_to(head) - HEAD_RADIUS
		var to_torso := point.distance_to(Geometry3D.get_closest_point_to_segment(point, hips, neck)) - TORSO_RADIUS
		if minf(to_head, to_torso) < best[0]:
			best = [minf(to_head, to_torso), "cabeça" if to_head < to_torso else "tronco"]
	return best
