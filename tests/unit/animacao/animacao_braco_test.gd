extends SceneTree
## Unit tests for ATHLETE_ARM.body_target (game/avatar/athlete_arm.gd): hand
## poses authored for the classic long-armed avatar must keep their meaning
## on the short-armed athlete instead of stretching the arm out.
## Runs on its own (gdUnit4 is not installed):
##   godot --headless --path . -s res://tests/unit/animacao/animacao_braco_test.gd
## Every method named test_* is run; the exit code is the number of failures.

const ARM := preload("res://game/avatar/athlete_arm.gd")

## Stand-in for athlete_motion.gd with an imported skeleton whose shoulder is
## at 0.80 m and whose arm is 0.31 m long (the measured athlete).
class FakeMotion extends RefCounted:
	var experimental_skeleton: Node3D
	func experimental_shoulder(side: float) -> Vector3:
		return Vector3(0.16 * signf(side), 0.80, 0.0)
	func experimental_arm_length(_side: float) -> float:
		return 0.31
	func experimental_palm(side: float) -> Transform3D:
		return Transform3D(Basis(), experimental_shoulder(side) + Vector3.DOWN * 0.3)

var _failures := 0
var _ran := 0
var _current := ""
var _body: Node3D

func _initialize() -> void:
	_body = Node3D.new()
	root.add_child(_body)
	_run.call_deferred()

func _run() -> void:
	for method in get_method_list():
		var name: String = method.name
		if name.begins_with("test_"):
			_current = name
			_ran += 1
			if call(name) != true:
				_failures += 1
				printerr("FALHOU %s — o teste parou com erro de script" % name)
	print("%s: %d teste(s), %d falha(s)" % [get_script().resource_path.get_file(), _ran, _failures])
	quit(_failures)

func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALHOU %s — %s" % [_current, what])

func _arm() -> RefCounted:
	var hand := MeshInstance3D.new()
	_body.add_child(hand)
	var arm := ARM.new(_body, hand, Color.WHITE)
	var motion := FakeMotion.new()
	motion.experimental_skeleton = Node3D.new()
	_body.add_child(motion.experimental_skeleton)
	arm.model_motion = motion
	return arm

func test_pose_below_classic_shoulder_stays_below_real_shoulder() -> bool:
	# Arrange: the dribble guard hand, 27 cm under the classic shoulder.
	var arm := _arm()
	var anchor := Vector3(0.17, 0.89, 0.0)
	# Act
	var goal: Vector3 = arm.body_target(_body, anchor, Vector3(0.18, 0.86, -0.32), 1.10)
	# Assert: still clearly under the real shoulder (0.80), not level with it.
	_expect(goal.y < 0.72, "mão de proteção a %.2f m (ombro real 0.80)" % goal.y)
	return true

func test_target_scales_to_the_real_arm_length() -> bool:
	var arm := _arm()
	var anchor := Vector3(0.17, 0.89, 0.0)
	var goal: Vector3 = arm.body_target(_body, anchor, Vector3(0.36, 0.82, 0.31), 1.14)
	var reach := goal.distance_to(Vector3(0.16, 0.80, 0.0))
	# Classic offset ≈ 0.43 m on a 0.555 m arm → ≈ 0.24 m on the 0.31 m arm.
	_expect(reach > 0.18 and reach < 0.29, "alcance %.2f m fora do esperado" % reach)
	return true

func test_raised_hand_ends_above_real_shoulder() -> bool:
	var arm := _arm()
	var goal: Vector3 = arm.body_target(_body, Vector3(0.17, 0.89, 0.0), Vector3(0.29, 1.83, -0.32), 1.48)
	_expect(goal.y > 0.95, "mão do toco a %.2f m, abaixo do esperado" % goal.y)
	return true

func test_left_and_right_mirror() -> bool:
	var arm := _arm()
	var right: Vector3 = arm.body_target(_body, Vector3(0.17, 0.89, 0.0), Vector3(0.30, 0.70, -0.20), 1.1)
	var left: Vector3 = arm.body_target(_body, Vector3(-0.17, 0.89, 0.0), Vector3(-0.30, 0.70, -0.20), 1.1)
	_expect(absf(right.x + left.x) < 0.001 and absf(right.y - left.y) < 0.001, "lados não espelhados: %s / %s" % [right, left])
	return true

func test_hand_target_inside_chest_moves_in_front() -> bool:
	# Arrange: a cross-body finish aimed at the middle of the chest.
	var arm := _arm()
	var chest := Vector3(0, 0.75, 0)
	# Act (athlete faces +Z, like the tennis athletes)
	var goal: Vector3 = arm.outside_body(_body, chest, Vector3.BACK)
	# Assert: pushed forward clear of the torso, height kept.
	_expect(goal.z >= 0.23, "mão ficou a %.2f m à frente do peito" % goal.z)
	_expect(absf(goal.y - chest.y) < 0.001, "altura mudou para %.2f" % goal.y)
	return true

func test_hand_beside_body_is_untouched() -> bool:
	var arm := _arm()
	var beside := Vector3(0.40, 0.60, 0.0)
	_expect(arm.outside_body(_body, beside, Vector3.BACK) == beside, "mão ao lado do corpo foi movida")
	return true

func test_hand_inside_head_moves_out() -> bool:
	var arm := _arm()
	# Head sphere for the current head scale; the fake shoulders sit at 0.80.
	var center := Vector3(0, 0.80 + ARM.head_rise(), 0)
	var goal: Vector3 = arm.outside_body(_body, center + Vector3(0, -0.03, 0.02), Vector3.BACK)
	_expect(goal.distance_to(center) >= ARM.head_clear() - 0.01, "mão continua dentro da cabeça")
	return true
