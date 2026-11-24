extends GdUnitTestSuite
const MOTION := preload("res://game/avatar/athlete_motion.gd")

func _motion() -> RefCounted:
	var avatar: Node3D = auto_free(Node3D.new())
	var skeleton := Skeleton3D.new()
	avatar.add_child(skeleton)
	for side in [".R", ".L"]:
		var forearm := skeleton.get_bone_count()
		skeleton.add_bone("Forearm" + side)
		skeleton.add_bone("Hand" + side)
		skeleton.set_bone_parent(forearm + 1, forearm)
		skeleton.set_bone_rest(forearm + 1, Transform3D(Basis.IDENTITY, Vector3(0, -0.1, 0)))
		skeleton.add_bone("Fingers1" + side)
	var motion := MOTION.new(avatar)
	motion.experimental_skeleton = skeleton
	return motion

func test_other_sports_keep_their_existing_wrist_frame() -> void:
	var motion := _motion()
	assert_bool(motion.anatomical_wrist).is_false()
	assert_bool(motion.continuous_forearm_twist).is_false()
	assert_bool(motion.wrist_neutral(1.0).is_equal_approx(Quaternion.IDENTITY)).is_true()

func test_carry_does_not_flip_pronation_at_the_rotation_seam() -> void:
	var motion := _motion()
	motion.anatomical_wrist = true
	motion.continuous_forearm_twist = true
	var skeleton: Skeleton3D = motion.experimental_skeleton
	var lower := skeleton.find_bone("Forearm.R")
	var hand := skeleton.find_bone("Hand.R")
	for angle in [179.0, -179.0, 178.0, -178.0]:
		skeleton.set_bone_pose_rotation(lower, Quaternion.IDENTITY)
		var goal := Basis(Vector3.DOWN, deg_to_rad(angle)) * Basis(motion.wrist_neutral(1.0))
		motion._twist_and_bend(lower, hand, goal, Vector3.DOWN)
		assert_float(float(motion.last_roll[lower])).is_greater(99.0)

func test_carry_limits_pronation_speed_during_a_pose_change() -> void:
	var motion := _motion()
	motion.anatomical_wrist = true
	motion.continuous_forearm_twist = true
	motion.forearm_twist_step = deg_to_rad(3.0)
	var skeleton: Skeleton3D = motion.experimental_skeleton
	var lower := skeleton.find_bone("Forearm.R")
	var hand := skeleton.find_bone("Hand.R")
	motion.last_roll[lower] = 0.0
	var goal := Basis(Vector3.DOWN, deg_to_rad(90.0)) * Basis(motion.wrist_neutral(1.0))
	motion._twist_and_bend(lower, hand, goal, Vector3.DOWN)
	assert_float(float(motion.last_roll[lower])).is_equal_approx(3.0, 0.001)

func test_tennis_neutral_aligns_both_hands_with_their_forearms() -> void:
	var motion := _motion()
	motion.anatomical_wrist = true
	for side in [1.0, -1.0]:
		var fingers := MOTION._hand_axis(MOTION.HAND_FINGERS, side)
		var neutral: Quaternion = motion.wrist_neutral(side)
		assert_float((neutral * fingers).normalized().dot(Vector3.DOWN)).is_greater(0.9999)

func test_bind_angle_is_not_mistaken_for_wrist_flexion() -> void:
	var motion := _motion()
	motion.anatomical_wrist = true
	var neutral: Quaternion = motion.wrist_neutral(1.0)
	var hand: int = motion.experimental_skeleton.find_bone("Hand.R")
	assert_float(rad_to_deg(neutral.get_angle())).is_greater(32.0)
	motion.experimental_skeleton.set_bone_pose_rotation(hand, neutral)
	assert_float(motion.wrist_bend(1.0)).is_equal_approx(0.0, 0.05)
	motion.experimental_skeleton.set_bone_pose_rotation(hand, Quaternion(Vector3.RIGHT, deg_to_rad(20)) * neutral)
	assert_float(motion.wrist_bend(1.0)).is_equal_approx(20.0, 0.05)
