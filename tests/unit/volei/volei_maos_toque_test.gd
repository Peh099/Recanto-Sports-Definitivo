extends GdUnitTestSuite
## Unit tests for where the volleyball athlete's hands meet the ball
## (game/volleyball/volley_animation.gd set_point / attack_palm) and for the
## walking arms of the court stride (game/avatar/athlete_motion.gd).
## Runs with gdUnit4: see tests/README.md.

const ANIMATOR := preload("res://game/volleyball/volley_animation.gd")
const TOUCH := preload("res://game/avatar/volley_touch.gd")

## athlete_motion.gd with a two-bone rig (hips, head) and a fixed shoulder
## and arm length, facing +z (the athlete's forward).
class FakeAthlete extends "res://game/avatar/athlete_motion.gd":
	var shoulder_at := {1.0: Vector3(0.2, 1.4, 0.0), -1.0: Vector3(-0.2, 1.4, 0.0)}
	var arm := 0.6
	func _init() -> void:
		super(null)
	func experimental_shoulder(side: float) -> Vector3:
		return shoulder_at[side]
	func experimental_arm_length(_side: float) -> float:
		return arm

var _rig: Skeleton3D

func _athlete() -> FakeAthlete:
	var motion := FakeAthlete.new()
	_rig = Skeleton3D.new()
	_rig.add_bone("Hips")
	_rig.set_bone_rest(0, Transform3D(Basis.IDENTITY, Vector3(0, 0.8, 0)))
	_rig.add_bone("Head")
	_rig.set_bone_rest(1, Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0)))
	add_child(_rig)
	motion.experimental_skeleton = _rig
	return motion

func after_test() -> void:
	if is_instance_valid(_rig):
		_rig.free()

## [param point] in the head's frame (athlete space, +z forward).
func _from_head(motion, point: Vector3) -> Vector3:
	return point - TOUCH.head_center(motion)

func test_set_waits_with_the_ball_above_and_in_front_of_the_forehead() -> void:
	# Arrange: a ball high above and behind the head.
	var motion := _athlete()
	var ball := TOUCH.head_center(motion) + Vector3(0.0, 1.4, -0.5)
	# Act
	var local := _from_head(motion, ANIMATOR.set_point(motion, Basis.IDENTITY, ball, INF))
	# Assert: in front of and above the forehead, not straight up.
	assert_float(local.z).is_greater_equal(ANIMATOR.SET_WINDOW.z - 0.001)
	assert_float(local.y).is_between(ANIMATOR.SET_WINDOW.y - 0.001, ANIMATOR.SET_TOP + 0.001)

func test_set_touch_moves_a_ball_behind_the_head_forward_by_at_most_the_shift() -> void:
	# Arrange
	var motion := _athlete()
	var ball := TOUCH.head_center(motion) + Vector3(0.0, 0.3, -0.2)
	# Act
	var moved := ANIMATOR.set_point(motion, Basis.IDENTITY, ball)
	# Assert: toward the front, no farther than the drawn ball can follow.
	assert_float(moved.z).is_greater(ball.z)
	assert_float(moved.distance_to(ball)).is_less_equal(ANIMATOR.WINDOW_SHIFT + 0.001)

func test_set_keeps_a_ball_already_over_the_forehead() -> void:
	# Arrange
	var motion := _athlete()
	var ball := TOUCH.head_center(motion) + Vector3(0.05, 0.4, 0.3)
	# Act
	var moved := ANIMATOR.set_point(motion, Basis.IDENTITY, ball)
	# Assert
	assert_float(moved.distance_to(ball)).is_less(0.001)

func test_spike_palm_is_on_top_of_the_ball_above_the_shoulder() -> void:
	# Arrange: the ball where the strike wants it, high and in front of the
	# hitting shoulder.
	var motion := _athlete()
	var basis := Basis.IDENTITY
	var shoulder: Vector3 = motion.experimental_shoulder(ANIMATOR.HIT_SIDE)
	var strike: Vector3 = shoulder + (basis * ANIMATOR.hit_x(ANIMATOR.ATTACK_REACH)).normalized() * motion.arm * ANIMATOR.ATTACK_ARM_SHARE
	var ball: Vector3 = strike + ANIMATOR.attack_direction(basis) * (ANIMATOR.BALL_RADIUS + TOUCH.SKIN)
	# Act
	var palm := ANIMATOR.attack_palm(motion, basis, ball)
	# Assert: the palm is above the ball (hitting down onto it) and above the
	# shoulder, the ball in front of the shoulder.
	assert_float(palm.y - ball.y).is_greater(ANIMATOR.BALL_RADIUS * 0.8)
	assert_float(palm.y).is_greater(shoulder.y)
	assert_float(ball.z).is_greater(shoulder.z)

func test_spike_palm_follows_a_low_ball_by_at_most_the_shift() -> void:
	# Arrange: a ball at chest height, well below the strike point.
	var motion := _athlete()
	var basis := Basis.IDENTITY
	var ball := Vector3(0.1, 1.1, 0.45)
	# Act
	var palm := ANIMATOR.attack_palm(motion, basis, ball)
	var drawn := palm + ANIMATOR.attack_direction(basis) * (ANIMATOR.BALL_RADIUS + TOUCH.SKIN)
	# Assert: the ball the palm meets is no farther from the real one than
	# the drawn ball may move (match_view snaps it within one radius).
	assert_float(drawn.distance_to(ball)).is_less_equal(ANIMATOR.WINDOW_SHIFT + 0.001)
	assert_float(palm.y).is_greater(ball.y)

func test_walking_arms_swing_with_soft_elbows() -> void:
	# Arrange: the same stride, as a walk and as a slow jog.
	var walking := _athlete()
	walking._gait_run = 0.0
	walking.walk_blend = 1.0
	var jogging := FakeAthlete.new()
	jogging._gait_run = 0.0
	# Act
	var walk: Array[Vector3] = walking._pump_arm(1.0, Vector3.DOWN)
	var jog: Array[Vector3] = jogging._pump_arm(1.0, Vector3.DOWN)
	# Assert: a walk hangs the forearm nearly straight; a jog bends it.
	assert_float(rad_to_deg(walk[0].angle_to(walk[1]))).is_less(40.0)
	assert_float(rad_to_deg(jog[0].angle_to(jog[1]))).is_greater(60.0)

func test_stride_style_defaults_leave_other_sports_unchanged() -> void:
	# Arrange / Act: a motion nobody set a style on.
	var motion := FakeAthlete.new()
	# Assert
	assert_float(motion.trunk_twist_scale).is_equal(1.0)
	assert_float(motion.pelvis_swing).is_equal(0.0)
	assert_float(motion.pelvis_roll).is_equal(0.0)
	assert_float(motion.hip_shift).is_equal(0.0)
	assert_float(motion.trunk_roll).is_equal(0.0)
	assert_float(motion.trunk_bob).is_equal(0.0)
	assert_float(motion.run_lean_extra).is_equal(0.0)
	assert_float(motion.arm_swing_scale).is_equal(1.0)
	assert_float(motion.walk_blend).is_equal(0.0)
	assert_bool(motion.ease_wrists).is_false()

class SpyArmAthlete extends FakeAthlete:
	var targets := {}
	func reach_experimental_arm(side: float, world_target: Vector3, _world_pole: Vector3, _fingers: Vector3, _palm: Vector3) -> void:
		targets[side] = world_target
	func palm_offset(_side: float, _fingers: Vector3, _normal: Vector3) -> Vector3:
		return Vector3.ZERO
	func palm_surface(side: float) -> Array:
		return [targets.get(side, Vector3.ZERO), Vector3.UP, Vector3.FORWARD]

func test_spike_support_arm_pulls_down_beside_left_hip_at_contact() -> void:
	var motion := SpyArmAthlete.new()
	var anim: RefCounted = ANIMATOR.new()
	var ball := Vector3(-0.15, 2.05, 0.45)
	anim._spike_support_arm(motion, Basis.IDENTITY, ball, 1.0)
	var left_side: float = -ANIMATOR.HIT_SIDE
	assert_bool(motion.targets.has(left_side)).is_true()
	var left_wrist: Vector3 = motion.targets[left_side]
	var left_shoulder: Vector3 = motion.experimental_shoulder(left_side)
	# Left support hand pulls down below the shoulder and stays far from the ball.
	assert_float(left_wrist.y).is_less(left_shoulder.y - 0.25)
	assert_float(left_wrist.distance_to(ball)).is_greater(0.8)

func test_idle_ready_platform_breathes_and_sways_smoothly() -> void:
	var motion := SpyArmAthlete.new()
	var anim: RefCounted = ANIMATOR.new()
	anim._ready_platform(motion, Basis.IDENTITY, Vector3.ZERO, 0.0, false)
	var at_0: Vector3 = motion.targets[1.0]
	anim._ready_platform(motion, Basis.IDENTITY, Vector3.ZERO, 1.55, false)
	var at_peak: Vector3 = motion.targets[1.0]
	# Hands rise gently with breath rather than staying frozen in place.
	assert_float(at_peak.y - at_0.y).is_between(0.015, 0.045)
	assert_float(absf(at_peak.x - at_0.x)).is_greater(0.005)
