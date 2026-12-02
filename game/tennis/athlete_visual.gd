extends RefCounted
## Tennis presentation for the existing sports skeleton. Never moves the actor,
## ball or collision shapes: gameplay remains entirely in tennis.gd.

const MOTION := preload("res://game/avatar/athlete_motion.gd")
const HAND_SKIN := preload("res://game/tennis/hand_skin.gd")
const RACKET := preload("res://game/tennis/racket.gd")
const GROUND_ROLL := preload("res://game/tennis/ground_roll.gd")
const TENNIS_BODY := preload("res://game/tennis/tennis_body.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
const RACKET_SCALE := 0.72
const GRIP_WRAP := Vector2(1.62, 0.90)
const GRIP_DEPTH := 0.019
const GRIP_SHIFT := 0.010
const GRIP_THUMB_SHIFT := 0.007
const SUPPORT_HANDLE_Y := 0.14
const SUPPORT_DEPTH := 0.020
const WRIST_LIMIT := 32.0
const GRIP_TURN := PI * 0.5 - atan(0.42 / 0.82)
const READY := [Vector3(0.05, 0.67, 0.20), Vector3(0.40, 0.62, 0.50), Vector3(-0.58, 0.81, 0.0)]
# Palm, handle direction, string normal. Coordinates follow the sports model
# (+Z toward the net, +X the model's right hand), as in the opening's grip.
const FOREHAND := [
	[0.0, Vector3(0.42, 0.73, -0.12), Vector3(0.45, 0.55, -0.70), Vector3.BACK],
	[0.45, Vector3(0.44, 0.68, -0.10), Vector3(0.25, 0.85, -0.20), Vector3.BACK],
	[1.0, Vector3(0.40, 0.80, 0.28), Vector3(0.80, 0.50, 0.30), Vector3(0, 0.12, 1)],
]
const BACKHAND := [
	[0.0, Vector3(0.03, 0.69, 0.16), Vector3(-0.85, 0.40, -0.20), Vector3.BACK],
	[0.45, Vector3(0.02, 0.70, 0.20), Vector3(-0.85, 0.35, 0.10), Vector3.BACK],
	[1.0, Vector3(0.03, 0.77, 0.30), Vector3(-0.82, 0.45, 0.20), Vector3.BACK],
]
const SERVE := [
	[0.0, Vector3(0.18, 0.71, 0.23), Vector3(0.05, 0.95, 0.20), Vector3.LEFT],
	[0.45, Vector3(0.40, 1.02, -0.12), Vector3(0.30, 0.85, -0.35), Vector3.BACK],
	[1.0, Vector3(0.38, 1.08, -0.14), Vector3(0.15, 0.75, -0.65), Vector3.RIGHT],
]
const OVERHEAD := [
	[0.0, Vector3(0.36, 1.00, -0.12), Vector3(0.15, 0.75, -0.65), Vector3.RIGHT],
	[0.35, Vector3(0.21, 1.16, 0.12), Vector3(0.25, 0.95, 0.15), Vector3.BACK],
	[0.65, Vector3(0.30, 0.84, 0.35), Vector3(0.60, 0.10, 0.80), Vector3.LEFT],
	[1.0, Vector3(0.25, 0.66, 0.22), Vector3(0.65, 0.10, 0.70), Vector3.LEFT],
]
const STROKE_DURATION := 0.42
const SMASH_CONTACT := [Vector3(0.25, 1.29, 0.18), Vector3(0.14, 0.98, 0.12), Vector3.BACK]
const SMASH_LOAD_TWIST := 0.58
const FOREHAND_CONTACT_PHASE := 0.18
## The athlete plays right-handed. Every pose below is authored for the
## racket in the ".R" bone, which on this model is the LEFT hand. So each
## frame is posed in a mirror world (the court reflected across its centre
## line: the athlete, the ball and its impact points reflected) and the
## result is reflected back: the whole skeleton mirrored (".L" and ".R"
## swapped), the racket in the right hand on the real ball. The mirror plane
## is fixed in the world, so the feet planted on the court stay put.
const RIGHT_HANDED := true
## The hands as seen in the real (reflected back) pose: the racket in the
## right hand (side -1, the ".L" bone), the ball and the support in the left.
const RACKET_SIDE := -1.0 if RIGHT_HANDED else 1.0
const FREE_SIDE := -RACKET_SIDE
## Reflection across the world plane x = 0 (and, conjugating a transform,
## across its own local x = 0).
const MIRROR := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)

var body := TENNIS_BODY.new()
var _last_position := Vector3.ZERO
var _initialized := false
var _palm := READY[0] as Vector3
var _handle := (READY[1] as Vector3).normalized()
var _strings := (READY[2] as Vector3).normalized()
var _free := Vector3(-0.12, 0.67, 0.31)
var _last_swing := 0.0
var _stroke_time := STROKE_DURATION
var _stroke_from: Array = READY.duplicate()
var _last_twist := 0.0
var _stroke_twist_from := 0.0
var _side := 1.0
var _skeleton_id := 0
var _model_scale := Vector3.ZERO
var _elbow_hint := Vector3(0.65, -0.65, -0.15)
var _overhead_pose := false
var _smash_hand_offset := Vector3.ZERO
var _smash_contact: Array = []
var _smash_target_local := Vector3(0.32, 1.68, 0.30)
var _ready_clock := 0.0
var _ready_weight := 0.0
var _roll_direction := Vector3.RIGHT
var _roll_duration := 0.4
var _last_trick := false
var roll_active := false
var roll_phase := 1.0
var roll_angle := 0.0
var roll_clearance := 0.0
var _arm_rotations := {}
var support_active := false
var support_target := Vector3.ZERO
var support_error := 0.0
var skin_repairs := 0
var _forehand_contact: Array = []
## The pose as computed in the mirror world (local poses by bone), restored
## before each new pose so nothing computed there reads the reflected one.
var _virtual_pose: Array = []
var _virtual_skeleton := 0
## Bones parents first, and each one's mirror partner (".L" ↔ ".R").
var _bone_order := PackedInt32Array()
var _bone_partner := PackedInt32Array()

## Poses the imported athlete and its held racket; returns false for the
## legacy, unskinned avatar so the court can use its original fallback.
## Right-handed: posed in the mirror world, then reflected back (RIGHT_HANDED).
func update(actor: Node3D, rig: Node3D, racket: Node3D, ball: Vector3, state: Dictionary, delta: float) -> bool:
	var motion := MOTION.from_rig(rig) as MOTION
	if not RIGHT_HANDED or motion == null or motion.experimental_skeleton == null:
		return _update_posed(actor, rig, racket, ball, state, delta)
	var real := actor.global_transform
	_enter_mirror(actor, motion.experimental_skeleton)
	var done := _update_posed(actor, rig, racket, MIRROR * ball, mirror_state(state), delta)
	_leave_mirror(actor, rig, racket, motion.experimental_skeleton, real)
	return done

## [param state] (the court's visual state) seen in the mirror world: the
## stroke side and the ball's impact points reflected.
static func mirror_state(state: Dictionary) -> Dictionary:
	var out := state.duplicate()
	out.side = -float(state.get("side", 1.0))
	var preview: Dictionary = state.get("forehand_preview", {})
	if not preview.is_empty():
		preview = preview.duplicate()
		if preview.has("point"):
			preview.point = MIRROR * (preview.point as Vector3)
		out.forehand_preview = preview
	var smash: Vector3 = state.get("smash_impact", Vector3.INF)
	if smash.is_finite():
		out.smash_impact = MIRROR * smash
	var serve: Vector3 = state.get("serve_contact", Vector3.ZERO)
	if serve != Vector3.ZERO:
		out.serve_contact = MIRROR * serve
	out.trick_side = -float(state.get("trick_side", 0.0))
	var trick: Vector3 = state.get("trick_direction", Vector3.ZERO)
	out.trick_direction = Vector3(-trick.x, trick.y, trick.z)
	return out

## Puts [param actor] in the mirror world and the skeleton back in the pose
## computed there last time.
func _enter_mirror(actor: Node3D, skeleton: Skeleton3D) -> void:
	actor.global_transform = MIRROR * actor.global_transform * MIRROR
	if _virtual_skeleton == skeleton.get_instance_id() and _virtual_pose.size() == skeleton.get_bone_count():
		for bone in skeleton.get_bone_count():
			var pose: Array = _virtual_pose[bone]
			skeleton.set_bone_pose_position(bone, pose[0])
			skeleton.set_bone_pose_rotation(bone, pose[1])
			skeleton.set_bone_pose_scale(bone, pose[2])

## Keeps the mirror-world pose, puts [param actor] back at [param real] and
## reflects the athlete (rig, skeleton) and the racket into the real world.
func _leave_mirror(actor: Node3D, rig: Node3D, racket: Node3D, skeleton: Skeleton3D, real: Transform3D) -> void:
	_virtual_skeleton = skeleton.get_instance_id()
	_virtual_pose.resize(skeleton.get_bone_count())
	for bone in skeleton.get_bone_count():
		_virtual_pose[bone] = [skeleton.get_bone_pose_position(bone), skeleton.get_bone_pose_rotation(bone), skeleton.get_bone_pose_scale(bone)]
	var rig_local := rig.transform
	var racket_world := racket.global_transform
	actor.global_transform = real
	rig.transform = MIRROR * rig_local * MIRROR
	racket.global_transform = MIRROR * racket_world * MIRROR
	mirror_skeleton(skeleton)

## Mirrors the skeleton's pose across its own x = 0 plane (the model is
## symmetric there): each bone takes its partner's pose reflected.
func mirror_skeleton(skeleton: Skeleton3D) -> void:
	if _bone_order.size() != skeleton.get_bone_count():
		_bone_order = PackedInt32Array()
		_bone_partner = PackedInt32Array()
		_bone_partner.resize(skeleton.get_bone_count())
		var stack: Array = Array(skeleton.get_parentless_bones())
		while not stack.is_empty():
			var bone: int = stack.pop_front()
			_bone_order.append(bone)
			stack.append_array(Array(skeleton.get_bone_children(bone)))
		for bone in skeleton.get_bone_count():
			var name := skeleton.get_bone_name(bone)
			var other := name
			if name.ends_with(".L"):
				other = name.trim_suffix(".L") + ".R"
			elif name.ends_with(".R"):
				other = name.trim_suffix(".R") + ".L"
			var partner := skeleton.find_bone(other)
			_bone_partner[bone] = partner if partner >= 0 else bone
	var poses: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_global_pose(bone))
	for bone in _bone_order:
		var partner := _bone_partner[bone]
		var reflected := MIRROR * poses[partner] * MIRROR
		var rest_reflected := MIRROR * skeleton.get_bone_global_rest(partner) * MIRROR
		skeleton.set_bone_global_pose(bone, reflected * rest_reflected.affine_inverse() * skeleton.get_bone_global_rest(bone))

func _update_posed(actor: Node3D, rig: Node3D, racket: Node3D, ball: Vector3, state: Dictionary, delta: float) -> bool:
	var motion := MOTION.from_rig(rig) as MOTION
	if motion == null or motion.experimental_skeleton == null:
		return false
	var skeleton := motion.experimental_skeleton
	if _skeleton_id != skeleton.get_instance_id():
		_skeleton_id = skeleton.get_instance_id()
		if not rig.has_meta("tennis_rest_height"):
			rig.set_meta("tennis_rest_height", rig.position.y)
		if not rig.has_meta("tennis_rest_position"):
			rig.set_meta("tennis_rest_position", Vector3(rig.position.x, float(rig.get_meta("tennis_rest_height")), rig.position.z))
		var avatar := rig.get_node_or_null("SportsAvatar") as Node3D
		if avatar != null:
			skin_repairs = HAND_SKIN.apply(avatar)
		_initialized = false
		_arm_rotations.clear()
	if not _model_scale.is_equal_approx(skeleton.global_basis.get_scale()):
		_model_scale = skeleton.global_basis.get_scale()
		_initialized = false
	var reset := not _initialized or delta <= 0.0 or actor.global_position.distance_to(_last_position) > 2.0
	if reset:
		roll_active = false
		roll_phase = 1.0
		roll_angle = 0.0
		_last_trick = false
		_ready_clock = 0.0
		_ready_weight = 0.0
		motion.last_roll.clear()
		_stroke_time = STROKE_DURATION
		_last_swing = 0.0
		_last_twist = 0.0
		_stroke_twist_from = 0.0
		_palm = READY[0]
		_handle = (READY[1] as Vector3).normalized()
		_strings = (READY[2] as Vector3).normalized()
		_arm_rotations.clear()
	var velocity := Vector3.ZERO if reset else (actor.global_position - _last_position) / maxf(delta, 0.0001)
	_last_position = actor.global_position
	velocity.y = 0.0
	var active: bool = state.active
	if not active:
		velocity = Vector3.ZERO
	var speed := velocity.length()
	var grounded := actor.position.y < 0.04
	var commanded_trick: bool = state.trick and active
	if commanded_trick:
		if not _last_trick:
			roll_active = true
			roll_phase = 0.0
			_roll_direction = state.get("trick_direction", actor.global_basis.x * (-1.0 if float(state.trick_side) < 0.0 else 1.0))
			_roll_direction.y = 0.0
			_roll_direction = _roll_direction.normalized() if _roll_direction.length_squared() > 0.001 else actor.global_basis.x
			_roll_duration = maxf(0.2, float(state.get("trick_duration", 0.4)))
		roll_phase = maxf(roll_phase, clampf(float(state.trick_phase), 0.0, 1.0))
	elif roll_active:
		# A successful return can end the gameplay trick early. Finish the
		# visual rotation instead of snapping a half-rolled body upright.
		roll_phase = minf(1.0, roll_phase + delta / _roll_duration)
		roll_active = roll_phase < 1.0 and active
	_last_trick = commanded_trick
	var trick := roll_active
	var tuck := smoothstep(0.0, 0.18, roll_phase) * (1.0 - smoothstep(0.80, 1.0, roll_phase)) if trick else 0.0
	var swing: float = state.swing if active else 0.0
	var serving: bool = state.serving and active
	var holding_ball := bool(state.get("holding_ball", false)) and active
	var overhead: float = state.overhead if active else 0.0
	var charging: bool = state.charging and active
	var special: bool = state.special and active
	var preview: Dictionary = state.get("forehand_preview", {})
	var smash_preview := bool(state.get("smash_preview", false)) and active and not special and not trick
	if overhead <= 0.0:
		_smash_contact.clear()
	_overhead_pose = serving or overhead > 0.0 or smash_preview
	var to_ball := actor.to_local(ball)
	if swing > _last_swing + 0.01:
		_forehand_contact.clear()
		_side = float(state.side)
		_stroke_time = 0.0
		_stroke_from = [_palm, _handle, _strings]
		_stroke_twist_from = _last_twist
	elif not reset:
		_stroke_time += delta
	var stroking := _stroke_time < STROKE_DURATION and active and not serving and overhead <= 0.0
	var preparing := not preview.is_empty() and active and not (stroking or serving or holding_ball or special or trick)
	var preparation := float(preview.get("weight", 0.0)) if preparing else 0.0
	var smash_load_twist := SMASH_LOAD_TWIST
	var smash_short_reach := 0.0
	var smash_arm_limited := 0.0
	if smash_preview or overhead > 0.0:
		var avatar_model := rig.get_node_or_null("SportsAvatar") as Node3D
		if avatar_model != null:
			# A compact turn keeps the hitting shoulder within reach on shorter rigs.
			smash_short_reach = smoothstep(0.0, 0.082, 0.82 - avatar_model.scale.y)
			var arm_length := motion.experimental_arm_length(1.0)
			smash_arm_limited = maxf(0.0, 1.0 - smoothstep(0.27, 0.30, arm_length) - smash_short_reach)
			smash_short_reach += smash_arm_limited
			smash_load_twist = lerpf(SMASH_LOAD_TWIST, -0.10, smash_short_reach)
	var fitted_stroke := stroking and not _forehand_contact.is_empty()
	if charging and swing <= 0.0 and not stroking and absf(to_ball.x) > 0.12:
		_side = signf(to_ball.x)
	_last_swing = swing
	var weight := 1.0 if reset or stroking else 1.0 - exp(-18.0 * delta)
	var twist := 0.0
	if charging:
		twist = _side * 0.85
	if preparing:
		twist = lerpf(0.72, 0.10, preparation)
	if stroking:
		var phase := _stroke_time / STROKE_DURATION
		var turn_start := FOREHAND_CONTACT_PHASE if fitted_stroke else 0.05
		twist = lerpf(_stroke_twist_from, -_side * 0.70, smoothstep(turn_start, 0.85, phase))
	if serving:
		twist = lerpf(0.10, 0.78, smoothstep(0.0, 0.6, float(state.toss)))
	elif overhead > 0.0:
		var load_twist := 0.78 if bool(state.get("service_follow_through", false)) else smash_load_twist
		twist = lerpf(load_twist, -0.55, smoothstep(0.0, 1.0, 1.0 - clampf(overhead / 0.38, 0.0, 1.0)))
	elif smash_preview:
		twist = smash_load_twist
	elif special:
		twist = -0.16
	_last_twist = twist
	# Reference: shoulders stay facing the court during lateral recovery.
	rig.rotation = Vector3.ZERO
	var warming := active and grounded and speed < 0.12 and not (charging or preparing or stroking or serving or overhead > 0.0 or special or trick)
	_ready_clock += delta
	_ready_weight = lerpf(_ready_weight, 1.0 if warming else 0.0, 1.0 - exp(-16.0 * delta))
	var warmup := TENNIS_BODY.ready_hop(_ready_clock, body.tuning) * _ready_weight
	rig.position = (rig.get_meta("tennis_rest_position", Vector3.ZERO) as Vector3) + Vector3.UP * warmup.x
	var basis := rig.global_basis.orthonormalized()
	var stepping := grounded and speed > 0.12 and not trick and not serving
	var run := smoothstep(2.0, 6.3, speed)
	var body_state := state.duplicate()
	body_state.grounded = grounded
	body_state.ready_compression = warmup.y
	body_state.ready_airborne = warmup.x > 0.002
	body_state.ready_pitch = warmup.z
	body_state.trick = trick
	body_state.roll_tuck = tuck
	body_state.charging = charging or (preparing and preparation < 0.60)
	body_state.serve_stance = holding_ball or serving or (overhead > 0.0 and bool(state.get("service_follow_through", false)))
	body_state.smash_extension = 1.0 if smash_preview else (
		smoothstep(0.16, 0.38, overhead) if not body_state.serve_stance else 0.0)
	var smash_impact: Vector3 = state.get("smash_impact", Vector3.INF)
	if overhead > 0.0 and smash_impact.is_finite():
		_smash_target_local = actor.to_local(smash_impact)
	elif smash_preview:
		_smash_target_local = to_ball
	elif overhead <= 0.0:
		_smash_target_local = Vector3(0.32, 1.68, 0.30)
	body_state.smash_target_local = _smash_target_local
	body_state.smash_short_reach = smash_short_reach
	body_state.smash_arm_limited = smash_arm_limited
	if float(body_state.smash_extension) > 0.0:
		var arm_length := motion.experimental_arm_length(1.0)
		var reach_roll := clampf((_smash_target_local.y - 1.68 + _smash_target_local.x - 0.32) * 0.4, -0.12, 0.12)
		body_state.smash_chest_roll = lerpf(0.10, 0.16, smoothstep(0.305, 0.34, arm_length)) + reach_roll
		body_state.smash_chest_roll += smash_short_reach * lerpf(0.30, 0.60, smoothstep(1.68, 1.78, _smash_target_local.y))
	body_state.stroke_phase = _stroke_time / STROKE_DURATION if stroking else -1.0
	body_state.stroke_side = _side
	# A late LAN snapshot can skip the windup. Resolve the body at the same
	# contact key as the racket before resuming the interpolated follow-through.
	body.pose(skeleton, rig, velocity, body_state, twist, ball, delta, reset or bool(state.get("smash_contact", false)))
	# This rig has no clavicle. Lift the shoulder socket for high reaches
	# while the arm solver keeps the upper arm and forearm lengths fixed.
	var shoulder_bone := skeleton.find_bone("UpperArm.R")
	if shoulder_bone >= 0:
		var arm_length := motion.experimental_arm_length(1.0)
		var extension := float(body_state.smash_extension) * smash_short_reach * (1.0 - smoothstep(0.27, 0.31, arm_length))
		extension *= smoothstep(1.68, 1.78, _smash_target_local.y)
		var chest := skeleton.global_basis * skeleton.get_bone_global_pose(skeleton.get_bone_parent(shoulder_bone)).basis
		var elevation := actor.global_basis.orthonormalized() * Vector3(0.0, 0.044, 0.018)
		skeleton.set_bone_pose_position(shoulder_bone, skeleton.get_bone_rest(shoulder_bone).origin + chest.inverse() * elevation * extension)
	# The imported body's knee/neck blend bones were still carrying the
	# previous generic pose after the tennis IK changed the main joints.
	motion.gait_weight = maxf(body.moving_weight, _ready_weight)
	motion._sync_leg_supports()
	motion._sync_neck_support()
	# Keep a moving player's leg cycle while the upper body plays a stroke.
	var key: Array = READY.duplicate()
	var free_goal := Vector3(-0.14, 0.67, 0.33)
	if holding_ball:
		free_goal = Vector3(-0.28, 0.72, 0.19)
	elif serving:
		var toss_time := float(state.toss)
		key = sample(SERVE, clampf(toss_time / 0.6, 0.0, 1.0))
		# The tossing hand rises with the release, then folds back toward the
		# chest while the ball descends. Keep its target continuous at impact.
		var release := smoothstep(0.0, 0.28, toss_time)
		var recovery := smoothstep(0.38, 0.72, toss_time)
		free_goal = Vector3(-0.28, 0.72, 0.19).lerp(Vector3(-0.20, 1.12, 0.27), release)
		free_goal = free_goal.lerp(Vector3(-0.28, 0.72, 0.18), recovery)
		if state.serve_pending:
			key = sample(OVERHEAD, 0.35 * (1.0 - clampf((float(state.hit_at) - float(state.toss)) / 0.105, 0.0, 1.0)))
	elif overhead > 0.0:
		var follow_phase := 1.0 - clampf(overhead / 0.38, 0.0, 1.0)
		var recovery := smoothstep(0.72, 1.0, follow_phase)
		key = _blend_key(sample(OVERHEAD, lerpf(0.35, 1.0, follow_phase)), READY, recovery)
		if not bool(state.get("service_follow_through", false)):
			key = _blend_key(_smash_contact if not _smash_contact.is_empty() else SMASH_CONTACT, key, smoothstep(0.0, 0.45, follow_phase))
		free_goal = Vector3(-0.28, 0.72, 0.18).lerp(free_goal, recovery)
	elif smash_preview:
		key = SMASH_CONTACT
		free_goal = Vector3(-0.28, 0.80, 0.22)
	elif special:
		key = [Vector3(0.40, 0.78, 0.23), Vector3(0.70, 0.45, 0.50), Vector3.BACK]
		free_goal = Vector3(-0.28, 0.82, 0.20)
	elif stroking:
		var contact := _forehand_contact if not _forehand_contact.is_empty() else sample(FOREHAND if _side > 0.0 else BACKHAND, 1.0)
		var finish := [Vector3(-0.06 if _side > 0.0 else 0.42, 0.73, 0.28),
			Vector3(-0.85, 0.30, 0.40) if _side > 0.0 else Vector3(0.85, -0.15, 0.80), Vector3.BACK]
		var keys := [[0.0, _stroke_from[0], _stroke_from[1], _stroke_from[2]]]
		if _side < 0.0:
			# A tap backhand drops the head forward before crossing sides;
			# the shortest upward arc from the ready pose cuts through the face.
			keys.append([0.09, Vector3(0.16, 0.62, 0.31), Vector3(0.20, -0.35, 1), Vector3.LEFT])
		keys.append([0.27 if _side < 0.0 else FOREHAND_CONTACT_PHASE, contact[0], contact[1], contact[2]])
		keys.append([0.65, finish[0], finish[1], finish[2]])
		keys.append([1.0, READY[0], READY[1], READY[2]])
		key = sample(keys, _stroke_time / STROKE_DURATION)
		free_goal = Vector3(-0.32, 0.76, -0.03 if _side > 0.0 else 0.20)
	elif preparing:
		var load := sample(FOREHAND, 0.0)
		var strike := sample(FOREHAND, 1.0)
		var at: Vector3 = rig.to_local(preview.point)
		var height := clampf((at.y - 0.88) * 0.25, -0.17, 0.19)
		strike[0] += Vector3(clampf((at.x - 0.55) * 0.25, -0.07, 0.09), height, 0.0)
		key = _blend_key(load, strike, preparation)
		free_goal = Vector3(-0.25, 0.76, 0.27).lerp(Vector3(-0.32, 0.76, -0.03), preparation)
	elif charging:
		key = sample(FOREHAND if _side > 0.0 else BACKHAND, 0.0)
		free_goal = Vector3(-0.25, 0.76, 0.27) if _side > 0.0 else Vector3(-0.26, 0.73, 0.30)
	elif stepping:
		# Reference: controlled travel keeps the racket in the ready corridor.
		var pump := cos(body.phase * TAU) * lerpf(0.06, 0.13, run)
		key[0] += Vector3(0.0, absf(pump) * 0.05, 0.015 - pump * 0.15)
		free_goal = Vector3(-0.27, lerpf(0.62, 0.71, run) + pump * 0.12, 0.13 + pump)
		var body_travel := basis.inverse() * velocity
		if absf(body_travel.x) > absf(body_travel.z) * 1.3 or body_travel.z < -0.3:
			# Shuffles and backpedals stay ready to return the ball.
			key = READY.duplicate()
			key[0] += Vector3(0.0, 0.005, 0.015)
			free_goal = Vector3(-0.28, 0.70, 0.18)
	if trick:
		free_goal = Vector3(-0.32, 0.77, 0.10)
		key = [Vector3(0.39, 0.78, 0.05), rig.global_basis.inverse() * Vector3.UP.cross(_roll_direction).normalized(), Vector3.UP]
	_palm = _palm.lerp(key[0], weight)
	_handle = _turn_direction(_handle, key[1], weight)
	_strings = _turn_direction(_strings, key[2], weight)
	_free = _free.lerp(free_goal, weight)
	motion.measured_palm = true
	motion.anatomical_wrist = true
	motion.wrist_limit = WRIST_LIMIT
	motion.forearm_roll = true
	motion.continuous_forearm_twist = true
	motion.forearm_twist_step = INF if reset else deg_to_rad(540.0 if stroking or _overhead_pose else 180.0) * delta
	motion.stretch_limit = 1.0
	# Overhead strokes need the elbow raised outside the head. The generic
	# downward elbow hint made the wrist supply the entire racket lift.
	_elbow_hint = Vector3(0.80, 0.55, -0.35) if _overhead_pose else Vector3(0.65, -0.65, -0.15)
	# Global-pose IK introduces tiny round-off translations. Restore the
	# authored joint offsets every update so repeated solves cannot creep.
	for suffix in [".R", ".L"]:
		motion._place_arm_joints(suffix, 1.0)
	motion.set_hand_wrap(1.0, GRIP_WRAP)
	_pose_hand(rig, motion, 1.0, _palm, _handle, _strings)
	_grip(racket, motion)
	if serving and bool(state.serve_pending):
		# Ease the face of the strings toward the ball's fixed impact point.
		# This is a small depth correction to the held hand, never a detached
		# movement of the racket or a change to the ball's physics path.
		var contact: Vector3 = state.get("serve_contact", Vector3.ZERO)
		var head_center: Vector3 = racket.get_meta("head_center", RACKET.HEAD)
		var local_contact := racket.to_local(contact) - head_center
		var surface_depth := signf(local_contact.z) * float(state.serve_radius)
		var needed := clampf(local_contact.z * RACKET_SCALE - surface_depth, -0.04, 0.04)
		var progress := smoothstep(float(state.hit_at) - 0.105, float(state.hit_at), float(state.toss))
		var size := motion.experimental_arm_length(1.0) / 0.32
		_palm += rig.global_basis.orthonormalized().inverse() * racket.global_basis.z.normalized() * (needed * progress / size)
		_pose_hand(rig, motion, 1.0, _palm, _handle, _strings)
		_grip(racket, motion)
	elif smash_preview:
		var strings_center := racket.to_global(racket.get_meta("head_center", RACKET.HEAD))
		var face := racket.global_basis.z.normalized()
		if face.dot(rig.global_basis.z) < 0.0:
			face = -face
		var error := ball - face * float(state.serve_radius) - strings_center
		var arm_scale := motion.experimental_arm_length(1.0) / 0.32
		var offset := rig.global_basis.orthonormalized().inverse() * error.limit_length(0.16) / arm_scale
		_smash_hand_offset = _smash_hand_offset.move_toward(offset, 2.5 * delta)
		_pose_hand(rig, motion, 1.0, _palm + _smash_hand_offset, _handle, _strings)
		_grip(racket, motion)
	elif overhead > 0.0 and not bool(state.get("service_follow_through", false)):
		# Keep the aimed hand through the impact and release the correction
		# progressively as the racket drops into the follow-through.
		var follow := 1.0 - clampf(overhead / 0.38, 0.0, 1.0)
		var offset := _smash_hand_offset * (1.0 - smoothstep(0.0, 0.45, follow)) if _smash_contact.is_empty() else Vector3.ZERO
		_pose_hand(rig, motion, 1.0, _palm + offset, _handle, _strings)
		_grip(racket, motion)
	else:
		_smash_hand_offset = Vector3.ZERO
	_clear_head(rig, motion, racket)
	var arm_delta := delta
	if serving and bool(state.serve_pending):
		arm_delta *= lerpf(1.0, 0.65, smoothstep(float(state.hit_at) - 0.105, float(state.hit_at), float(state.toss)))
	_smooth_arm(motion, 1.0, arm_delta, reset)
	_grip(racket, motion)
	# One-handed backhand: lead with the hitting shoulder while the free arm
	# balances. The short model's arms cannot overlap on a two-handed grip
	# without forcing a hand through the torso or interpenetrating fingers.
	var support := not (holding_ball or _overhead_pose or special or trick or charging or preparing or stroking) and speed < 2.0
	# After a serve or stroke, wait until the handle returns within reach.
	# Chasing an overhead racket with the off hand folds the elbow and pulls
	# the hand across the chest during recovery.
	if support:
		var normal := -racket.global_basis.z.normalized()
		var fingers := racket.global_basis.y.normalized().rotated(normal, GRIP_TURN)
		var at := racket.to_global(Vector3.UP * SUPPORT_HANDLE_Y) - normal * SUPPORT_DEPTH
		var wrist := at - motion.palm_offset(-1.0, fingers, normal)
		# The requested palm frame can be corrected by wrist IK, so include
		# its offset rather than treating the palm as the wrist joint.
		support = wrist.distance_to(motion.experimental_shoulder(-1.0)) <= motion.experimental_arm_length(-1.0) + 0.035
	support_active = support
	var free_fingers := Vector3(0.35, 0.25, 0.90).normalized()
	var free_normal := Vector3.RIGHT
	var free_at := _fit_point(rig, motion, -1.0, _free)
	free_fingers = basis * free_fingers
	free_normal = basis * free_normal
	if stepping:
		free_fingers = basis * Vector3(-0.10, -0.95, 0.15).normalized()
	elif serving:
		free_fingers = basis * Vector3(-0.10, 0.95, 0.25).normalized()
		free_normal = basis * Vector3(0, -0.25, 0.95).normalized()
	if holding_ball:
		free_fingers = basis * Vector3(0, 0.15, 1).normalized()
		free_normal = basis * Vector3.UP
	if support:
		# The second hand closes on the upper handle. This is already a world
		# target: fitting it a second time used to displace the support hand.
		free_normal = -racket.global_basis.z.normalized()
		free_fingers = racket.global_basis.y.normalized().rotated(free_normal, GRIP_TURN)
		free_at = racket.to_global(Vector3.UP * SUPPORT_HANDLE_Y) - free_normal * SUPPORT_DEPTH
	support_target = free_at
	motion.set_hand_wrap(-1.0, Vector2(0.65, 0.35) if holding_ball else (Vector2(0.58, 0.42) if support else (Vector2(0.85, 0.40) if stepping else Vector2(0.18, 0.15))))
	var free_wrist := free_at - motion.palm_offset(-1.0, free_fingers, free_normal)
	for attempt in (6 if support else 1):
		motion.reach_experimental_arm(-1.0, free_wrist,
			basis * Vector3(-0.65, -0.65, -0.15), free_fingers, free_normal)
		if not support:
			break
		# The wrist's bend limit can change the requested hand orientation.
		# Correct from the actual palm, rather than assuming that orientation
		# was achieved. The arm solver still enforces its unchanged lengths.
		var correction := free_at - (motion.palm_surface(-1.0)[0] as Vector3)
		if correction.length() < 0.001:
			break
		free_wrist += correction.limit_length(0.035)
	if stepping and not support and not holding_ball:
		# A relaxed free hand follows the forearm. Asking it to point down
		# while the forearm pumps forward bends the wrist to its limit and
		# makes the runner appear to cup an invisible ball.
		skeleton.set_bone_pose_rotation(skeleton.find_bone("Hand.L"), motion.wrist_neutral(-1.0))
		motion._update_arm_blends(".L")
	_smooth_arm(motion, -1.0, delta, reset)
	support_error = (motion.palm_surface(-1.0)[0] as Vector3).distance_to(support_target) if support else 0.0
	roll_angle = 0.0
	if trick:
		roll_angle = GROUND_ROLL.apply(rig, skeleton, _roll_direction, roll_phase)
		_grip(racket, motion)
		var clearance := GROUND_ROLL.lowest(skeleton, racket, body)
		rig.global_position.y += actor.global_position.y + 0.008 - clearance
		_grip(racket, motion)
		roll_clearance = GROUND_ROLL.lowest(skeleton, racket, body) - actor.global_position.y
	# Body physics (body_guard.gd): the racket never goes into the body; the
	# second hand moves along when it holds the handle too.
	var guard := BODY_GUARD.of(rig)
	if guard != null:
		guard.hold("raquete", COLLIDER.held(racket, [RACKET_SIDE, FREE_SIDE] if support_active else [RACKET_SIDE], racket_points(racket), 0.012, "raquete"))
	_initialized = true
	return true

## Sample points of [param racket] (its local space) for the body physics:
## the handle from above the hand (grip_max: the part in the fist is the
## hand's) to the throat, the head's rim and strings.
static func racket_points(racket: Node3D) -> PackedVector3Array:
	var head: Vector3 = racket.get_meta("head_center", RACKET.HEAD)
	var radii: Vector2 = racket.get_meta("head_radius", RACKET.RADII)
	var points := COLLIDER.rod_points(Vector3.UP * float(racket.get_meta("grip_max", 0.25)), head - Vector3.UP * radii.y, 3)
	points.append_array(COLLIDER.disc_points(head, radii))
	return points

## Fit the real string bed to a forehand impact at the current physics
## position. The arm solver keeps the original bone lengths and the racket
## stays attached to the palm throughout the fit. Right-handed: fitted in the
## mirror world (as update()).
func forehand_impact(rig: Node3D, racket: Node3D, ball_center: Vector3, ball_radius: float, side := 1.0, overhead := false) -> bool:
	var motion := MOTION.from_rig(rig) as MOTION
	var actor := rig.get_parent() as Node3D
	if not RIGHT_HANDED or motion == null or motion.experimental_skeleton == null or actor == null:
		return _forehand_impact_posed(rig, racket, ball_center, ball_radius, side, overhead)
	var real := actor.global_transform
	_enter_mirror(actor, motion.experimental_skeleton)
	var fitted := _forehand_impact_posed(rig, racket, MIRROR * ball_center, ball_radius, -side, overhead)
	_leave_mirror(actor, rig, racket, motion.experimental_skeleton, real)
	return fitted

func _forehand_impact_posed(rig: Node3D, racket: Node3D, ball_center: Vector3, ball_radius: float, side := 1.0, overhead := false) -> bool:
	var motion := MOTION.from_rig(rig) as MOTION
	if motion == null or motion.experimental_skeleton == null or not _initialized:
		return false
	var skeleton := motion.experimental_skeleton
	var bones := PackedInt32Array()
	var previous: Array[Quaternion] = []
	for name in ["UpperArm.R", "Forearm.R", "Hand.R"]:
		var bone := skeleton.find_bone(name)
		bones.append(bone)
		previous.append(skeleton.get_bone_pose_rotation(bone))
	var previous_roll := motion.last_roll.duplicate()
	var previous_wrap: Vector2 = motion.hand_wrap.get(1.0, Vector2.ZERO)
	var basis := rig.global_basis.orthonormalized()
	var shoulder := motion.experimental_shoulder(1.0)
	var direction_to_ball := shoulder.direction_to(ball_center)
	if shoulder.distance_to(ball_center) > motion.experimental_arm_length(1.0) + 0.66:
		return false
	var normal := basis.z
	var authored_handle: Vector3 = basis * (SMASH_CONTACT[1] if overhead else (FOREHAND[-1][2] if side > 0.0 else BACKHAND[-1][2]))
	# A few handle directions cover low balls and balls outside the elbow.
	# Pointing the racket head through the test ball is not sufficient:
	# the final check uses the strings and the head's actual clearances.
	var best: Array[Quaternion] = []
	var best_gap := INF
	var best_roll := previous_roll
	var string_center: Vector3 = racket.get_meta("head_center", RACKET.HEAD)
	var elbow := basis * (Vector3(0.80, 0.55, -0.35) if overhead else (Vector3(0.65, -0.40, -0.14) if side > 0.0 else Vector3(0.05, -0.42, 0.46)))
	motion.set_hand_wrap(1.0, GRIP_WRAP)
	var lateral := basis.x * (1.0 if side > 0.0 else -1.0)
	# The last two cover high balls between those (a high backhand).
	for handle: Vector3 in [authored_handle, direction_to_ball, direction_to_ball + basis.y * 0.5,
			direction_to_ball - basis.y * 0.45, lateral + basis.y * 0.7, basis.y,
			lateral - basis.y * 0.5, basis.y - lateral * 0.5,
			direction_to_ball + basis.y * 0.25, direction_to_ball + lateral * 0.3 + basis.y * 0.3]:
		handle = handle.normalized()
		var face := (normal - handle * normal.dot(handle)).normalized()
		if face.is_zero_approx():
			continue
		var fingers := handle.rotated(face, -GRIP_TURN)
		var string_offset := Vector3.UP * (0.18 if overhead else 0.0)
		var start := ball_center - face * ball_radius - handle * (string_center.y + string_offset.y) * RACKET_SCALE
		var wrist := start - motion.palm_offset(1.0, fingers, face)
		for attempt in range(7):
			motion.reach_experimental_arm(1.0, wrist, elbow, fingers, face)
			_grip(racket, motion)
			var measured_face := racket.global_basis.z.normalized()
			var error := ball_center - measured_face * ball_radius - racket.to_global(string_center + string_offset)
			var gap := forehand_string_gap(racket, ball_center, true)
			if absf(gap - ball_radius) < best_gap and _racket_clears_head(racket, motion):
				best_gap = absf(gap - ball_radius)
				best.clear()
				for bone in bones:
					best.append(skeleton.get_bone_pose_rotation(bone))
				best_roll = motion.last_roll.duplicate()
				if overhead and best_gap <= 0.002:
					break
			wrist += error.limit_length(0.20)
		if best_gap <= 0.012:
			break
	var fitted := best_gap <= 0.025
	for i in bones.size():
		skeleton.set_bone_pose_rotation(bones[i], best[i] if fitted else previous[i])
	motion.last_roll = best_roll if fitted else previous_roll
	motion.set_hand_wrap(1.0, GRIP_WRAP if fitted else previous_wrap)
	motion._update_arm_blends(".R")
	_grip(racket, motion)
	if not fitted:
		return false
	for bone in bones:
		_arm_rotations[bone] = skeleton.get_bone_pose_rotation(bone)
	var palm: Vector3 = motion.palm_surface(1.0)[0]
	_palm = Vector3(0.22, 0.88, 0.0) + basis.inverse() * (palm - shoulder) * (0.32 / motion.experimental_arm_length(1.0))
	_handle = basis.inverse() * racket.global_basis.y.normalized()
	_strings = basis.inverse() * racket.global_basis.z.normalized()
	if overhead:
		_smash_contact = [_palm, _handle, _strings]
		return true
	_side = side
	_stroke_from = [_palm, _handle, _strings]
	_forehand_contact = _stroke_from.duplicate()
	_stroke_twist_from = _last_twist
	_stroke_time = STROKE_DURATION * (FOREHAND_CONTACT_PHASE if side > 0.0 else 0.27)
	_last_swing = 0.21
	return true

## Distance from the ball center to the nearest part of the string bed.
static func forehand_string_gap(racket: Node3D, center: Vector3, require_inside := false) -> float:
	var head_center: Vector3 = racket.get_meta("head_center", RACKET.HEAD)
	var outline: Vector2 = racket.get_meta("head_radius", RACKET.RADII)
	var local := racket.to_local(center) - head_center
	var ellipse := Vector2(local.x / (outline.x - 0.012), local.y / (outline.y - 0.012))
	if require_inside and ellipse.length_squared() > 1.0:
		return INF
	var on_strings := ellipse.limit_length(1.0) * (outline - Vector2.ONE * 0.012)
	return center.distance_to(racket.to_global(head_center + Vector3(on_strings.x, on_strings.y, 0.0)))

func _racket_clears_head(racket: Node3D, motion: MOTION) -> bool:
	var skeleton := motion.experimental_skeleton
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var center := head.origin + head.basis.y.normalized() * 0.22
	return forehand_string_gap(racket, center) >= 0.26

func _fit_point(actor: Node3D, motion: MOTION, side: float, point: Vector3) -> Vector3:
	# Match the authored pose to the player's height and build, including
	# the chest's current crouch/twist; never stretch the skinned arms.
	var shoulder := motion.experimental_shoulder(side)
	var rest := Vector3(side * 0.22, 0.88, 0.0)
	var size := motion.experimental_arm_length(side) / 0.32
	return shoulder + actor.global_basis.orthonormalized() * ((point - rest) * size)

func _pose_hand(actor: Node3D, motion: MOTION, side: float, point: Vector3, handle: Vector3, strings: Vector3) -> void:
	var basis := actor.global_basis.orthonormalized()
	var direction := (basis * handle).normalized()
	var normal := basis * strings
	normal = (normal - direction * normal.dot(direction)).normalized()
	var fingers := direction.rotated(normal, -GRIP_TURN)
	var wrist := _fit_point(actor, motion, side, point) - motion.palm_offset(side, fingers, normal)
	motion.reach_experimental_arm(side, wrist, basis * Vector3(_elbow_hint.x * side, _elbow_hint.y, _elbow_hint.z), fingers, normal)

func _grip(racket: Node3D, motion: MOTION) -> void:
	var surface := motion.palm_surface(1.0)
	var facing: Vector3 = surface[1]
	var fingers: Vector3 = surface[2]
	var across := fingers.cross(-facing).normalized()
	var handle := (across * 0.82 + fingers * 0.42).normalized()
	var face := handle.cross(facing).normalized()
	var at: Vector3 = surface[0] + facing * GRIP_DEPTH + fingers * GRIP_SHIFT + across * GRIP_THUMB_SHIFT
	racket.global_transform = Transform3D(Basis(face, handle, face.cross(handle)).scaled(Vector3.ONE * RACKET_SCALE), at)

func _smooth_arm(motion: MOTION, side: float, delta: float, reset: bool) -> void:
	# Keep the forearm's pronation continuous across the solver's +/-PI seam.
	# The wrist stays within its small anatomical bend instead of supplying
	# a ninety-degree turn to satisfy an arbitrary racket orientation.
	var skeleton := motion.experimental_skeleton
	var suffix := ".R" if side > 0.0 else ".L"
	for entry in [["UpperArm", 520.0], ["Forearm", 420.0], ["Hand", 220.0]]:
		var bone := skeleton.find_bone(String(entry[0]) + suffix)
		var target := skeleton.get_bone_pose_rotation(bone).normalized()
		var previous: Quaternion = _arm_rotations.get(bone, target)
		var blend := 1.0
		if not reset:
			var angle := previous.angle_to(target)
			blend = minf(1.0, deg_to_rad(float(entry[1])) * delta / maxf(angle, 0.00001))
		var turned := previous.slerp(target, blend).normalized()
		skeleton.set_bone_pose_rotation(bone, turned)
		_arm_rotations[bone] = turned
	# Interpolating pronation and elbow flexion together can briefly leave
	# the allowed elbow cone even when both authored poses are valid.
	var upper := skeleton.find_bone("UpperArm" + suffix)
	var lower := skeleton.find_bone("Forearm" + suffix)
	var hand := skeleton.find_bone("Hand" + suffix)
	var upper_at := skeleton.get_bone_global_pose(upper).origin
	var elbow_at := skeleton.get_bone_global_pose(lower).origin
	var wrist_at := skeleton.get_bone_global_pose(hand).origin
	var upper_dir := upper_at.direction_to(elbow_at)
	var lower_dir := elbow_at.direction_to(wrist_at)
	var flex := upper_dir.angle_to(lower_dir)
	if flex > deg_to_rad(115.0):
		var axis := upper_dir.cross(lower_dir).normalized()
		var bounded := upper_dir.rotated(axis, deg_to_rad(115.0))
		var forearm := skeleton.get_bone_global_pose(lower)
		forearm.basis = Basis(Quaternion(lower_dir, bounded)) * forearm.basis
		skeleton.set_bone_global_pose(lower, forearm)
		_arm_rotations[lower] = skeleton.get_bone_pose_rotation(lower).normalized()
	motion._update_arm_blends(suffix)

func _clear_head(actor: Node3D, motion: MOTION, racket: Node3D) -> void:
	# The chibi head is large compared with the forearm. During a unit turn
	# or trophy transition, guide the wrist around it while keeping the grip
	# attached to the hand. Never move the prop independently of the skeleton.
	var skeleton := motion.experimental_skeleton
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var center := head.origin + head.basis.y.normalized() * 0.22
	for attempt in range(12):
		var gap := INF
		for index in range(16):
			var angle := TAU * index / 16.0
			var center_local: Vector3 = racket.get_meta("head_center", Vector3(0, 0.48, 0))
			var radii: Vector2 = racket.get_meta("head_radius", Vector2(0.30, 0.30))
			var at := racket.to_global(center_local + Vector3(cos(angle) * (radii.x + 0.012), sin(angle) * (radii.y + 0.012), 0))
			gap = minf(gap, at.distance_to(center) - 0.25)
		if gap >= 0.075:
			return
		var side := -1.0 if _handle.x < -0.15 else 1.0
		var escape := Vector3(side * 0.25, 0.98, 0.10) if _overhead_pose else Vector3(side, -0.25, 0.65)
		_handle = _turn_direction(_handle, escape, 0.35)
		_palm.x += side * 0.012
		_palm.z = maxf(_palm.z, 0.08 if _overhead_pose else 0.20)
		_pose_hand(actor, motion, 1.0, _palm, _handle, _strings)
		_grip(racket, motion)

## Interpolates a pose without changing the authored keys.
static func sample(keys: Array, phase: float) -> Array:
	if phase <= float(keys[0][0]):
		return keys[0].slice(1)
	for index in range(1, keys.size()):
		var next: Array = keys[index]
		if phase <= float(next[0]):
			var previous: Array = keys[index - 1]
			return _blend_key(previous.slice(1), next.slice(1), smoothstep(float(previous[0]), float(next[0]), phase))
	return keys[-1].slice(1)

static func _blend_key(a: Array, b: Array, weight: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], weight),
		_turn_direction(a[1], b[1], weight), _turn_direction(a[2], b[2], weight)]

# Normalize the rotation axis explicitly: Vector3.slerp can produce a
# non-unit axis near opposite directions (serve strings turning over).
static func _turn_direction(from: Vector3, to: Vector3, weight: float) -> Vector3:
	var start := from.normalized()
	var end := to.normalized()
	var dot := clampf(start.dot(end), -1.0, 1.0)
	if dot > 0.9995:
		return start.lerp(end, weight).normalized()
	var axis := start.cross(end)
	if axis.length_squared() < 0.000001:
		axis = start.cross(Vector3.RIGHT if absf(start.x) < 0.9 else Vector3.UP)
	return start.rotated(axis.normalized(), acos(dot) * weight).normalized()
