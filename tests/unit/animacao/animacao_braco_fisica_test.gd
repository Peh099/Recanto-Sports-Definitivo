extends GdUnitTestSuite
## Unit tests for the longer arm baked into the athlete
## (game/avatar/arm_lengthen.gd) and the body physics
## (game/avatar/body_collider.gd, body_guard.gd): the arm grows evenly while
## the hand keeps its size, the solids and their gaps, and the solver taking
## arms, held objects and the whole body out of the body and of obstacles.

const ARM := preload("res://game/avatar/arm_lengthen.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
## An arm hanging out to the side: shoulder, elbow, wrist (m).
const SHOULDER := Vector3(0.16, 0.84, 0.0)
const ELBOW := Vector3(0.35, 0.73, 0.0)
const WRIST := Vector3(0.46, 0.62, 0.05)
const K := 1.45
## recanto/avatar/comprimento_braco in project.godot.
const PROJECT_ARM := 1.2

var _holder: Node3D

func before_test() -> void:
	_holder = auto_free(Node3D.new())
	add_child(_holder)

## Asserts [param ok], reporting [param what] when it fails.
func _expect(ok: bool, what: String) -> void:
	assert_bool(ok).override_failure_message(what).is_true()

func _athlete() -> MOTION:
	var avatar: Node3D = LOOK.attach(_holder, {})
	return avatar.get_meta("motion") as MOTION

# --- Arm bake (pure) ----------------------------------------------------------

func test_project_arm_is_120_percent_and_keeps_the_tuned_reach() -> void:
	assert_float(ARM.factor()).is_equal_approx(PROJECT_ARM, 0.001)
	# At rest the arm is short; toward a far target it draws out to the reach
	# (145%) every sport was tuned with.
	assert_float(ARM.factor() * _athlete().kept_reach()).is_equal_approx(MOTION.REACH_TUNED, 0.001)

func test_hand_moves_rigidly_with_the_wrist() -> void:
	var joints := [SHOULDER, ELBOW, WRIST]
	var a := ARM.displacement("hand", WRIST, joints, K)
	var b := ARM.displacement("hand", WRIST + Vector3(0.05, -0.03, 0.02), joints, K)
	# Every hand point moves the same way: the hand keeps its size.
	_expect(a.is_equal_approx(b), "mão deformada: %s vs %s" % [a, b])
	_expect(a.is_equal_approx((WRIST - SHOULDER) * (K - 1.0)), "mão fora do punho alongado")

func test_upper_arm_stretches_evenly() -> void:
	var joints := [SHOULDER, ELBOW, WRIST]
	var half := ARM.displacement("upper", SHOULDER.lerp(ELBOW, 0.5), joints, K)
	var full := ARM.displacement("upper", ELBOW, joints, K)
	assert_float(half.length() * 2.0).is_equal_approx(full.length(), 0.0001)
	# The shoulder itself stays put; past the elbow it no longer grows.
	_expect(ARM.displacement("upper", SHOULDER, joints, K).is_zero_approx(), "ombro se moveu")
	_expect(ARM.displacement("upper", ELBOW + (ELBOW - SHOULDER), joints, K).is_equal_approx(full), "braço cresceu além do cotovelo")

func test_forearm_joins_upper_arm_and_hand() -> void:
	var joints := [SHOULDER, ELBOW, WRIST]
	# At the elbow the forearm moves like the end of the upper arm, at the
	# wrist like the hand: no seam at either joint.
	_expect(ARM.displacement("forearm", ELBOW, joints, K).is_equal_approx(ARM.displacement("upper", ELBOW, joints, K)), "costura no cotovelo")
	_expect(ARM.displacement("forearm", WRIST, joints, K).is_equal_approx(ARM.displacement("hand", WRIST, joints, K)), "costura no punho")

func test_bones_are_sorted_by_arm_part() -> void:
	assert_array(ARM.classify("UpperArmTwist.L")).is_equal(["upper", ".L"])
	assert_array(ARM.classify("ForearmTwist.R")).is_equal(["forearm", ".R"])
	assert_array(ARM.classify("Fingers2.R")).is_equal(["hand", ".R"])
	assert_array(ARM.classify("Thigh.R")).is_equal(["", ""])

# --- Solids (pure) ------------------------------------------------------------

func test_box_gap_inside_and_outside() -> void:
	var table := COLLIDER.box(Transform3D(Basis(), Vector3(0, 0.4, 0)), Vector3(0.9, 0.4, 1.6))
	var inside := COLLIDER.gap_to(table, Vector3(0.85, 0.5, 0.0))
	assert_float(float(inside[0])).is_equal_approx(-0.05, 0.0001)
	# The way out is the nearest face (+x), not up.
	_expect((inside[1] as Vector3).is_equal_approx(Vector3.RIGHT), "saída pela face errada: %s" % inside[1])
	var outside := COLLIDER.gap_to(table, Vector3(1.0, 0.5, 0.0))
	assert_float(float(outside[0])).is_equal_approx(0.1, 0.0001)

func test_capsule_gap_follows_the_segment() -> void:
	var thigh := COLLIDER.capsule(Vector3(0, 0.5, 0), Vector3(0, 0.3, 0), 0.07)
	assert_float(float(COLLIDER.gap_to(thigh, Vector3(0.1, 0.4, 0))[0])).is_equal_approx(0.03, 0.0001)
	assert_float(float(COLLIDER.gap_to(thigh, Vector3(0, 0.6, 0))[0])).is_equal_approx(0.03, 0.0001)

func test_rod_and_disc_samples() -> void:
	var rod := COLLIDER.rod_points(Vector3.ZERO, Vector3(0, 0, -1), 5)
	assert_int(rod.size()).is_equal(5)
	_expect(rod[4].is_equal_approx(Vector3(0, 0, -1)), "ponta da haste fora do lugar")
	var disc := COLLIDER.disc_points(Vector3(0, 0.6, 0), Vector2(0.2, 0.25), 8)
	assert_int(disc.size()).is_equal(17)

# --- On the real athlete ------------------------------------------------------

func test_athlete_arm_is_baked_and_hand_keeps_its_size() -> void:
	var motion := _athlete()
	var rig := motion.experimental_skeleton
	await get_tree().process_frame
	assert_float(float(rig.get_meta("arm_baked", 1.0))).is_equal_approx(PROJECT_ARM, 0.001)
	assert_float(motion.current_arm_length_scale()).is_equal_approx(1.0, 0.0001)
	var sculpt: Dictionary = rig.get_meta("arm_sculpt_joints")
	var joints: Array = sculpt[".R"]
	var sculpt_arm: float = (joints[0] as Vector3).distance_to(joints[1]) + (joints[1] as Vector3).distance_to(joints[2])
	var now := rig.get_bone_rest(rig.find_bone("Forearm.R")).origin.length() + rig.get_bone_rest(rig.find_bone("Hand.R")).origin.length()
	assert_float(now / sculpt_arm).is_equal_approx(PROJECT_ARM, 0.002)
	# The fingers hang off the hand at their sculpted offset.
	var finger := rig.find_bone("Fingers1.R")
	var hand := rig.find_bone("Hand.R")
	assert_float((rig.get_bone_global_rest(finger).origin - rig.get_bone_global_rest(hand).origin).length()).is_equal_approx(
		rig.get_bone_rest(finger).origin.length(), 0.0001)

func test_athlete_body_mesh_is_baked() -> void:
	var motion := _athlete()
	var body: MeshInstance3D
	for node in _holder.find_children("Corpo", "MeshInstance3D", true, false):
		body = node
	_expect(body != null and float(body.get_meta("arm_baked", 1.0)) > 1.1, "malha do corpo sem o braço alongado")

func test_solver_takes_crossed_arms_out_of_the_trunk() -> void:
	var motion := _athlete()
	await get_tree().process_frame
	for side in [-1.0, 1.0]:
		# Each hand aimed through the chest at the other shoulder.
		var goal := motion.experimental_shoulder(-side) + Vector3(0, -0.12, 0.02)
		motion.reach_experimental_arm(side, goal, Vector3(side * 0.2, -0.3, 0.3), Vector3(-side, 0, 0), Vector3(0, 0, -1))
	var before: float = COLLIDER.self_clearance(motion)[0]
	var report := COLLIDER.solve(motion)
	_expect(before < -0.01, "a pose de teste já começa fora do corpo (%.3f)" % before)
	_expect(float(report.gap) >= -COLLIDER.TOLERANCE, "braço ainda dentro: %.3f m (%s)" % [report.gap, report.label])

func test_held_racket_is_carried_out_of_the_body() -> void:
	var motion := _athlete()
	await get_tree().process_frame
	var racket: Node3D = auto_free(Node3D.new())
	_holder.add_child(racket)
	# A rod held in the right hand, its far end aimed into the belly.
	var palm: Vector3 = motion.palm_surface(1.0)[0]
	var belly := COLLIDER.bone(motion, "Spine")
	racket.global_transform = Transform3D(Basis.looking_at(belly - palm), palm)
	var item := COLLIDER.held(racket, [1.0], COLLIDER.rod_points(Vector3.ZERO, Vector3(0, 0, -palm.distance_to(belly) - 0.05), 8), 0.012, "raquete")
	var before: float = COLLIDER.held_gap(item, COLLIDER.body_shapes(motion))[0]
	var grip_before := racket.global_transform.affine_inverse() * (motion.palm_surface(1.0)[0] as Vector3)
	COLLIDER.solve(motion, [], [item])
	var after: float = COLLIDER.held_gap(item, COLLIDER.body_shapes(motion))[0]
	_expect(before < 0.0, "a raquete de teste não começa dentro do corpo")
	_expect(after > before, "raquete não saiu: %.3f → %.3f" % [before, after])
	# The racket stays in the hand.
	var grip_after := racket.global_transform.affine_inverse() * (motion.palm_surface(1.0)[0] as Vector3)
	assert_float(grip_after.distance_to(grip_before)).is_less(0.01)

func test_push_out_keeps_the_body_out_of_a_table() -> void:
	var motion := _athlete()
	await get_tree().process_frame
	# A table edge 5 cm into the hips (the athlete faces +z).
	var hips := COLLIDER.bone(motion, "Hips")
	var table := COLLIDER.box(Transform3D(Basis(), Vector3(hips.x, 0.4, hips.z + 0.9 + COLLIDER.TORSO_DEPTH - 0.05)), Vector3(0.9, 0.42, 0.9))
	var moved := COLLIDER.push_out(motion, _holder, [table])
	_expect(moved.length() > 0.04, "atleta não foi empurrado (%.3f m)" % moved.length())
	assert_float(moved.y).is_equal_approx(0.0, 0.0001)
	for sample in COLLIDER.body_samples(motion):
		var gap: float = float(COLLIDER.gap_to(table, sample[0])[0]) - float(sample[1])
		_expect(gap > -0.005, "corpo dentro da mesa: %.3f m" % gap)

func test_guard_is_installed_on_every_athlete() -> void:
	var motion := _athlete()
	var guard := preload("res://game/avatar/body_guard.gd").of(_holder)
	_expect(guard != null, "atleta sem a física do corpo")
	assert_int(guard.process_priority).is_greater(0)
