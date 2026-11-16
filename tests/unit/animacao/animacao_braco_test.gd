extends GdUnitTestSuite
## Unit tests for ATHLETE_ARM.body_target (game/avatar/athlete_arm.gd): hand
## poses authored for the classic long-armed avatar must keep their meaning
## on the short-armed athlete instead of stretching the arm out.
## Runs with gdUnit4: see tests/README.md.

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

var _body: Node3D

func before_test() -> void:
	_body = auto_free(Node3D.new())
	add_child(_body)

## Asserts [param ok], reporting [param what] when it fails.
func _expect(ok: bool, what: String) -> void:
	assert_bool(ok).override_failure_message(what).is_true()

func _arm() -> RefCounted:
	var hand := MeshInstance3D.new()
	_body.add_child(hand)
	var arm := ARM.new(_body, hand, Color.WHITE)
	var motion := FakeMotion.new()
	motion.experimental_skeleton = Node3D.new()
	_body.add_child(motion.experimental_skeleton)
	arm.model_motion = motion
	return arm

func test_pose_below_classic_shoulder_stays_below_real_shoulder() -> void:
	# Arrange: the dribble guard hand, 27 cm under the classic shoulder.
	var arm := _arm()
	var anchor := Vector3(0.17, 0.89, 0.0)
	# Act
	var goal: Vector3 = arm.body_target(_body, anchor, Vector3(0.18, 0.86, -0.32), 1.10)
	# Assert: still clearly under the real shoulder (0.80), not level with it.
	_expect(goal.y < 0.72, "mão de proteção a %.2f m (ombro real 0.80)" % goal.y)

func test_target_scales_to_the_real_arm_length() -> void:
	var arm := _arm()
	var anchor := Vector3(0.17, 0.89, 0.0)
	var goal: Vector3 = arm.body_target(_body, anchor, Vector3(0.36, 0.82, 0.31), 1.14)
	var reach := goal.distance_to(Vector3(0.16, 0.80, 0.0))
	# Classic offset ≈ 0.43 m on a 0.555 m arm → ≈ 0.24 m on the 0.31 m arm.
	_expect(reach > 0.18 and reach < 0.29, "alcance %.2f m fora do esperado" % reach)

func test_raised_hand_ends_above_real_shoulder() -> void:
	var arm := _arm()
	var goal: Vector3 = arm.body_target(_body, Vector3(0.17, 0.89, 0.0), Vector3(0.29, 1.83, -0.32), 1.48)
	_expect(goal.y > 0.95, "mão do toco a %.2f m, abaixo do esperado" % goal.y)

func test_left_and_right_mirror() -> void:
	var arm := _arm()
	var right: Vector3 = arm.body_target(_body, Vector3(0.17, 0.89, 0.0), Vector3(0.30, 0.70, -0.20), 1.1)
	var left: Vector3 = arm.body_target(_body, Vector3(-0.17, 0.89, 0.0), Vector3(-0.30, 0.70, -0.20), 1.1)
	_expect(absf(right.x + left.x) < 0.001 and absf(right.y - left.y) < 0.001, "lados não espelhados: %s / %s" % [right, left])

func test_hand_target_inside_chest_moves_in_front() -> void:
	# Arrange: a cross-body finish aimed at the middle of the chest.
	var arm := _arm()
	var chest := Vector3(0, 0.75, 0)
	# Act (athlete faces +Z, like the tennis athletes)
	var goal: Vector3 = arm.outside_body(_body, chest, Vector3.BACK)
	# Assert: pushed forward clear of the torso, height kept.
	_expect(goal.z >= 0.23, "mão ficou a %.2f m à frente do peito" % goal.z)
	_expect(absf(goal.y - chest.y) < 0.001, "altura mudou para %.2f" % goal.y)

func test_hand_beside_body_is_untouched() -> void:
	var arm := _arm()
	var beside := Vector3(0.40, 0.60, 0.0)
	_expect(arm.outside_body(_body, beside, Vector3.BACK) == beside, "mão ao lado do corpo foi movida")

func test_hand_inside_head_moves_out() -> void:
	var arm := _arm()
	# Head sphere for the current head scale; the fake shoulders sit at 0.80.
	var center := Vector3(0, 0.80 + ARM.head_rise(), 0)
	var goal: Vector3 = arm.outside_body(_body, center + Vector3(0, -0.03, 0.02), Vector3.BACK)
	_expect(goal.distance_to(center) >= ARM.head_clear() - 0.01, "mão continua dentro da cabeça")
