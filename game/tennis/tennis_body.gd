extends RefCounted
## One skeletal body solve for tennis. Authored short recovery steps, lateral
## shuffles, ready/load/serve poses, measured from this model's own rest bones.
## No source sport clips, no limb scaling and no translated knees or ankles.

const TUNING_PATH := "res://game/tennis/motion_tuning.json"
var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
var phase := 0.0
var moving_weight := 0.0
var knee_angles := {}
var ankle_angles := {}
var feet := {}
var _bones := {}
var _rests := {}
var _rotations := {}
var _skeleton_id := 0
var _hip_drop := 0.0
var _clock := 0.0
var _direction := Vector3.BACK
var _flexions := {}
var _floor_raise := 0.0
var _speed := 0.0
var _was_moving := false
var _pelvis_offset := 0.0
var gait := "idle"
var support_share := 1.0

## Height, extra knee compression and toe-off pitch. A short flight follows
## loading/push-off, rather than translating an otherwise rigid idle pose.
static func ready_hop(time: float, settings: Dictionary) -> Vector3:
	var p := fposmod(time / float(settings.get("ready_hop_period", 2.0 / 3.0)), 1.0)
	var height := 0.0
	var compression := 0.0
	var pitch := 0.0
	if p < 0.40:
		compression = 0.008 * sin(p / 0.40 * PI * 0.5)
	elif p < 0.58:
		var t := smoothstep(0.40, 0.58, p)
		compression = lerpf(0.008, -0.006, t)
		pitch = deg_to_rad(7.0) * t
	elif p < 0.76:
		var t := (p - 0.58) / 0.18
		height = float(settings.get("ready_hop_height", 0.018)) * 4.0 * t * (1.0 - t)
		compression = lerpf(-0.006, 0.008, t)
		pitch = deg_to_rad(7.0) * (1.0 - t)
	else:
		compression = 0.008 * (1.0 - smoothstep(0.76, 1.0, p))
	return Vector3(height, compression, pitch)

## Pose the body directly once per visual update. The actor's transform and
## gameplay movement are read-only; all translations stay on the pelvis root.
func pose(skeleton: Skeleton3D, actor: Node3D, velocity: Vector3, state: Dictionary, twist: float, ball: Vector3, delta: float, reset: bool) -> void:
	if _skeleton_id != skeleton.get_instance_id():
		_bind(skeleton)
		reset = true
	if reset:
		feet.clear()
		_pelvis_offset = 0.0
	var basis := actor.global_basis.orthonormalized()
	var upper_length: float = (skeleton.global_basis * _rests["Shin.R"].origin).length()
	var lower_length: float = (skeleton.global_basis * _rests["Foot.R"].origin).length()
	var anatomy := clampf((upper_length + lower_length) / 0.418, 0.6, 1.5)
	var local_velocity := basis.inverse() * velocity
	local_velocity.y = 0.0
	var grounded := bool(state.get("grounded", actor.global_position.y < 0.04))
	var serve_stance := bool(state.get("serve_stance", false)) and grounded
	var speed := local_velocity.length() if grounded and not bool(state.serving) and not bool(state.trick) else 0.0
	var blend := 1.0 if reset else 1.0 - exp(-14.0 * delta)
	_speed = lerpf(_speed, speed, blend)
	moving_weight = lerpf(moving_weight, smoothstep(0.06, 0.60, speed), blend)
	if speed > 0.06:
		var heading := lerp_angle(atan2(_direction.x, _direction.z), atan2(local_velocity.x, local_velocity.z), blend)
		_direction = Vector3(sin(heading), 0, cos(heading))
	var lateral := absf(_direction.x)
	var walk_limit := float(tuning.walk_max_speed)
	var walking := _speed <= walk_limit
	var walk_weight := 1.0 - smoothstep(walk_limit, float(tuning.walk_transition_speed), _speed)
	var run := smoothstep(walk_limit, float(tuning.speed_for_full_cycle), _speed)
	gait = "idle" if moving_weight < 0.03 else ("shuffle" if lateral > 0.75 else ("walk" if walking else "run"))
	var hz := lerpf(float(tuning.cycle_hz_slow), float(tuning.cycle_hz_fast), run)
	_clock += delta
	# Derive the contact duration from the available leg reach. A stance
	# target then travels back at root speed, instead of skating with it.
	var reach_limit := float(tuning.step_reach) * anatomy * lerpf(1.0, 0.82, lateral)
	var contact := clampf(2.0 * reach_limit * hz / maxf(_speed, 0.01), 0.14, float(tuning.stance_share))
	var walk_contact := float(tuning.walk_stance_share)
	var walk_hz := maxf(lerpf(0.80, float(tuning.walk_cycle_hz), smoothstep(0.0, walk_limit, _speed)),
		_speed * walk_contact / maxf(2.0 * reach_limit, 0.001))
	contact = lerpf(contact, walk_contact, walk_weight)
	hz = lerpf(hz, walk_hz, walk_weight)
	if lateral > 0.75:
		contact = 0.60
		hz = maxf(hz, minf(4.5, _speed * contact / (0.28 * anatomy)))
	support_share = contact
	if moving_weight > 0.03 and not _was_moving:
		# Begin with a short first step, rather than asking the initially
		# planted foot to stay down for an entire stride behind the actor.
		phase = 0.80 if local_velocity.x > absf(local_velocity.z) * 1.3 else 0.30
	_was_moving = moving_weight > 0.03
	phase = fposmod(phase + delta * hz * moving_weight, 1.0)
	var reach := minf(reach_limit, _speed * contact / (2.0 * hz)) * moving_weight
	var move_depth := lerpf(float(tuning.moving_hip_drop), float(tuning.lateral_hip_drop), lateral)
	move_depth = lerpf(move_depth, float(tuning.walk_hip_drop), walk_weight)
	var depth := lerpf(float(tuning.ready_hip_drop), move_depth, moving_weight)
	var tuck := float(state.get("roll_tuck", 0.0))
	var stroke_phase := float(state.get("stroke_phase", -1.0))
	var stroke_side := float(state.get("stroke_side", 1.0))
	var stroke_drive := smoothstep(0.12, 0.72, stroke_phase) if stroke_phase >= 0.0 else 0.0
	if bool(state.trick):
		depth = lerpf(depth, 0.095, tuck)
	depth += float(state.get("ready_compression", 0.0))
	if bool(state.charging):
		depth = maxf(depth, float(tuning.charge_hip_drop))
	if stroke_phase >= 0.0:
		depth = maxf(depth, lerpf(0.045, 0.014, stroke_drive))
	var serve_load := clampf(float(state.toss) / 0.6, 0.0, 1.0) if bool(state.serving) else 0.0
	var overhead := 1.0 - clampf(float(state.overhead) / 0.38, 0.0, 1.0)
	if bool(state.serving):
		# Load through the toss, then extend only as the ball descends toward
		# contact. The previous sine straightened the legs at the toss apex.
		var serve_extend := smoothstep(0.48, 0.78, float(state.toss))
		depth = lerpf(0.025 + 0.035 * smoothstep(0.0, 0.42, serve_load), 0.012, serve_extend)
	# Reach with the legs as well as the racket arm. Fade the extension
	# while moving so it cannot override the running support cycle.
	var smash_extension := float(state.get("smash_extension", 0.0)) * (1.0 - moving_weight)
	var smash_target: Vector3 = state.get("smash_target_local", Vector3(0.32, 1.68, 0.30))
	var short_reach := float(state.get("smash_short_reach", 0.0))
	var high_reach := short_reach * smoothstep(1.68, 1.78, smash_target.y)
	var forward_reach := smoothstep(0.30, 0.44, smash_target.z)
	var arm_limited := float(state.get("smash_arm_limited", 0.0))
	var rise := clampf((smash_target.y - 1.68) * 0.95 + short_reach * 0.07, 0.0, 0.095)
	depth = lerpf(depth, 0.008 - rise, smash_extension)
	depth *= anatomy
	if not grounded:
		depth = 0.0
	_hip_drop = lerpf(_hip_drop, depth, blend)
	var hip: int = _bones.Hips
	var rest: Transform3D = _rests.Hips
	var breath := sin(_clock * 2.2) * 0.002 * anatomy * (1.0 - moving_weight)
	var bounce := -cos(phase * TAU * 2.0) * lerpf(lerpf(0.006, 0.019, run), 0.004, walk_weight) * anatomy * moving_weight
	# Mid-stance is after touchdown. Shift over the supporting hip before
	# handing the load to the opposite foot during the next double support.
	var transfer := sin((phase - (walk_contact * 0.5 - 0.25) * walk_weight) * TAU)
	var shift := (transfer * lerpf(0.018, float(tuning.walk_weight_shift), walk_weight) * moving_weight
		+ sin(_clock * 1.8) * 0.005 * (1.0 - moving_weight)) * anatomy
	# Move the pelvis toward the hitting shoulder while the feet stay planted.
	shift += clampf(0.055 + (smash_target.x - 0.32) * 0.69, 0.02, 0.14) * anatomy * smash_extension
	var stroke_forward := clampf((smash_target.z - 0.30) * 0.90, -0.025, 0.126) * anatomy * smash_extension
	shift += 0.04 * smoothstep(0.32, 0.46, smash_target.x) * short_reach * anatomy * smash_extension
	stroke_forward += (0.007 * short_reach - 0.025 * arm_limited) * forward_reach * anatomy * smash_extension
	if grounded and stroke_phase >= 0.0:
		# Let the planted stance receive the weight after contact, then
		# return the pelvis to center before handing control back to gait.
		var transfer_weight := smoothstep(0.29, 0.56, stroke_phase)
		transfer_weight *= 1.0 - smoothstep(0.65, 1.0, stroke_phase)
		transfer_weight *= anatomy * (1.0 - moving_weight)
		shift -= stroke_side * 0.035 * transfer_weight
		stroke_forward = 0.025 * transfer_weight
	var displacement := basis * Vector3(shift, -_hip_drop + breath + bounce, stroke_forward)
	skeleton.set_bone_pose_position(hip, rest.origin + skeleton.global_basis.inverse() * displacement)
	var drive := _direction * moving_weight
	var hips_yaw := twist * 0.28 + sin(phase * TAU) * lerpf(0.07, 0.14, run) * moving_weight
	if stroke_phase >= 0.0:
		hips_yaw += stroke_side * lerpf(-0.06, 0.12, stroke_drive)
	if serve_stance:
		hips_yaw -= 0.12 * (1.0 - moving_weight)
	var lean := Basis(Vector3.FORWARD, -drive.x * 0.10) * Basis(Vector3.RIGHT, 0.055 + drive.z * lerpf(0.04, 0.16, run))
	if bool(state.serving):
		lean = Basis(Vector3.RIGHT, -0.16 * serve_load)
	elif float(state.overhead) > 0.0:
		# Carry the forward lean through the swing and recover to the
		# movement posture before the overhead timer expires.
		var follow_through := lerpf(-0.16 if serve_stance else 0.055, 0.18, smoothstep(0.0, 0.52, overhead))
		var recovery := smoothstep(0.55, 1.0, overhead)
		lean = Basis(Vector3.RIGHT, follow_through + high_reach * smash_extension * 0.18).slerp(lean, recovery)
	if bool(state.trick):
		lean = Basis(Vector3.RIGHT, 0.55 * tuck)
	_rotate(skeleton, hip, (Basis(Vector3.RIGHT, 0.75 * tuck) * Basis(Vector3.UP, hips_yaw)).get_rotation_quaternion(), delta, reset, 420.0)
	_rotate(skeleton, _bones.Spine, (Basis(Vector3.UP, twist * 0.36) * lean).get_rotation_quaternion(), delta, reset, 540.0)
	var chest_yaw := twist * 0.36 - sin(phase * TAU) * lerpf(0.10, 0.20, run) * moving_weight
	if stroke_phase >= 0.0:
		chest_yaw += stroke_side * lerpf(-0.08, 0.18, stroke_drive)
	var shoulder_lift := Basis(Vector3.BACK, float(state.get("smash_chest_roll", 0.16)) * smash_extension)
	var chest_pose := shoulder_lift * Basis(Vector3.RIGHT, 0.35 * tuck) * Basis(Vector3.UP, chest_yaw)
	_rotate(skeleton, _bones.Chest, chest_pose.get_rotation_quaternion(), delta, reset, 540.0)
	var to_ball := actor.to_local(ball)
	var gaze := clampf(atan2(to_ball.x, maxf(0.3, to_ball.z)), -0.40, 0.40) if to_ball.z > 0.0 else 0.0
	# Lift the gaze just after release, then settle it before the swing.
	var gaze_pitch := 0.70 * tuck
	if bool(state.serving):
		var toss_time := float(state.toss)
		var look_up := smoothstep(0.04, 0.20, toss_time) * (1.0 - smoothstep(0.25, 0.42, toss_time))
		gaze_pitch -= 0.12 * look_up
	_rotate(skeleton, _bones.Head, (Basis(Vector3.RIGHT, gaze_pitch) * Basis(Vector3.UP, (gaze - twist * 0.7) * (1.0 - tuck))).get_rotation_quaternion(), delta, reset, 280.0)
	var plans: Array = []
	for side in [1.0, -1.0]:
		var suffix := ".R" if side > 0.0 else ".L"
		var ankle_rest: Vector3 = skeleton.get_bone_global_rest(_bones["Foot" + suffix]).origin
		var home := actor.to_local(skeleton.global_transform * ankle_rest)
		home.x += side * anatomy * (float(tuning.get("ready_extra_width", 0.045)) * lerpf(1.0, 0.35, moving_weight) + float(tuning.lateral_extra_width) * lateral * moving_weight)
		# A staggered service base plants the front foot toward the net: the
		# foot opposite the racket hand. The pose is computed for the racket
		# in the ".R" bone and mirrored for the right-handed athlete
		# (athlete_visual.gd RIGHT_HANDED), so the ".L" foot leads here and the
		# left foot leads on court. Reposition only the anchored idle feet;
		# gameplay roots stay fixed.
		home.z += (-0.065 if side > 0.0 else 0.065) * anatomy if serve_stance else 0.0
		var p := fposmod(phase + (0.0 if side > 0.0 else 0.5), 1.0)
		var height := 0.0
		var pitch := float(state.get("ready_pitch", 0.0))
		var planted := p < contact or moving_weight < 0.02
		var heel_pitch := lerpf(-8.0, -6.0, walk_weight)
		var toe_pitch := lerpf(18.0, 12.0, walk_weight)
		if moving_weight > 0.001 and grounded and p < contact:
			var support := p / contact
			pitch = deg_to_rad(heel_pitch * (1.0 - smoothstep(0.0, 0.22, support)) + toe_pitch * smoothstep(0.68, 1.0, support)) * moving_weight * (1.0 - lateral)
		var goal := actor.to_global(home)
		# Ground contact is an actual world-space anchor. The old root-relative
		# curve only cancelled actor movement at a constant forward speed;
		# acceleration, braking and shuffles dragged both shoes with the hips.
		var old: Dictionary = feet.get(side, {})
		var anchor: Vector3 = old.get("anchor", actor.to_global(home))
		var takeoff: Vector3 = old.get("takeoff", anchor)
		var lift_phase: float = old.get("lift_phase", contact)
		var was_planted: bool = old.get("planted", true)
		if bool(state.get("ready_airborne", false)) and moving_weight < 0.03:
			goal = anchor.lerp(actor.to_global(home), 1.0 - exp(-20.0 * delta))
			anchor = goal
		elif planted:
			if not was_planted:
				anchor = old.get("landing", old.get("base", goal)) if walking else old.get("base", goal)
			if moving_weight < 0.03:
				anchor = anchor.lerp(goal, 1.0 if reset else 1.0 - exp(-8.0 * delta))
			goal = anchor
		else:
			if was_planted:
				takeoff = anchor
				lift_phase = p
			var progress := clampf((p - lift_phase) / maxf(1.0 - lift_phase, 0.001), 0.0, 1.0)
			var remaining := (1.0 - p) / maxf(hz * moving_weight, 0.1)
			var landing := actor.to_global(home + _direction * reach) + velocity * remaining
			goal = takeoff.lerp(landing, smoothstep(0.0, 1.0, progress))
			var lift := lerpf(lerpf(float(tuning.step_lift), float(tuning.run_step_lift), run), float(tuning.walk_step_lift), walk_weight)
			height = sin(progress * PI) * lerpf(lift, float(tuning.lateral_step_lift), lateral) * anatomy * moving_weight
			pitch = deg_to_rad(lerpf(toe_pitch, heel_pitch, smoothstep(0.0, 1.0, progress))) * moving_weight * (1.0 - lateral)
			old["landing"] = landing
		# Lateral recovery stays outside the other shin rather than crossing it.
		if bool(state.trick):
			goal = actor.to_global(home.lerp(Vector3(side * 0.09 * anatomy, home.y, 0.035 * anatomy), tuck))
			height = 0.10 * anatomy * tuck
			pitch = 0.0
			planted = tuck < 0.05
		var sc_w := smoothstep(0.65, 0.85, lateral)
		if sc_w > 0.001 and moving_weight > 0.03:
			# Smooth crossfade into step-close lateral shuffle (no pop at lateral = 0.75).
			var stride := minf(0.14 * anatomy, _speed * contact / (2.0 * hz))
			var across := 0.0
			var sc_height := 0.0
			if p < contact:
				across = stride * (1.0 - 2.0 * p / contact)
			else:
				var t := (p - contact) / (1.0 - contact)
				var tangent := -_speed * (1.0 - contact) / hz
				across = _hermite(-stride, stride, tangent, tangent, t)
				sc_height = sin(t * PI) * float(tuning.lateral_step_lift) * anatomy * moving_weight
			var sc_goal := actor.to_global(Vector3(side * 0.16 * anatomy + _direction.x * across, home.y, home.z))
			goal = goal.lerp(sc_goal, sc_w)
			height = lerpf(height, sc_height, sc_w)
			pitch = lerpf(pitch, 0.0, sc_w)
		# On high smashes, push through the toes as the pelvis rises.
		if grounded:
			pitch += rise * 5.0 * smash_extension
		var relative := actor.to_local(goal)
		var min_x := lerpf(0.065, 0.02, sc_w) * anatomy
		relative.x = side * maxf(side * relative.x, min_x)
		if sc_w > 0.01:
			# A step-close recovery has a bounded base, never a sideways split.
			var clamped_x: float = side * clampf(side * relative.x, 0.02 * anatomy, 0.30 * anatomy)
			relative.x = lerpf(relative.x, clamped_x, sc_w)
		goal = actor.to_global(relative)
		var base := goal
		var foot_basis := basis * Basis(Vector3.UP, side * deg_to_rad(float(tuning.toe_out_degrees))) * Basis(Vector3.RIGHT, pitch)
		var sole_min := INF
		for point: Vector3 in sole_points(side):
			sole_min = minf(sole_min, (foot_basis * (point * skeleton.global_basis.get_scale())).y)
		# Roll about the heel/toe in contact, not about the floating ankle.
		var pivot := Vector3(0, float(tuning.sole_y), float(tuning.sole_max_z) if pitch >= 0.0 else float(tuning.sole_min_z)) * skeleton.global_basis.get_scale()
		var neutral_foot := basis * Basis(Vector3.UP, side * deg_to_rad(float(tuning.toe_out_degrees)))
		var roll_offset := neutral_foot * pivot - foot_basis * pivot
		goal.x += roll_offset.x
		goal.z += roll_offset.z
		goal.y = actor.global_position.y - sole_min + height + 0.001
		plans.append({"side": side, "goal": goal, "pitch": pitch, "planted": planted and grounded and not bool(state.get("ready_airborne", false)),
			"anchor": anchor, "takeoff": takeoff, "lift_phase": lift_phase, "base": base,
			"landing": old.get("landing", base), "swing_height": height,
			"landing_load": (1.0 - smoothstep(0.55, 0.75, lateral)) * walk_weight * smoothstep(0.79, 1.0, p)})
	if lateral > 0.75 and moving_weight > 0.03:
		var right := actor.to_local(plans[0].goal)
		var left := actor.to_local(plans[1].goal)
		var extra := maxf(0.0, 0.26 * anatomy - (right.x - left.x)) * 0.5
		right.x += extra
		left.x -= extra
		plans[0].goal = actor.to_global(right)
		plans[1].goal = actor.to_global(left)
	# Let the pelvis ride over the supporting leg in both gaits; a fixed
	# crouch makes the runner cycle both knees underneath a hovering torso.
	if grounded and moving_weight > 0.03 and not bool(state.trick):
		var available := INF
		var incoming_clearance := INF
		var incoming_load := 0.0
		for plan in plans:
			if not plan.planted and float(plan.landing_load) <= 0.0:
				continue
			var suffix := ".R" if float(plan.side) > 0 else ".L"
			var thigh_at := skeleton.to_global(skeleton.get_bone_global_pose(_bones["Thigh" + suffix]).origin)
			var a: float = (skeleton.global_basis * _rests["Shin" + suffix].origin).length()
			var b: float = (skeleton.global_basis * _rests["Foot" + suffix].origin).length()
			var support_flex := lerpf(lerpf(24.0, float(tuning.walk_support_flex_degrees), walk_weight), 34.0, lateral)
			var span := sqrt(a*a + b*b + 2.0*a*b*cos(deg_to_rad(support_flex)))
			var horizontal := Vector2(plan.goal.x - thigh_at.x, plan.goal.z - thigh_at.z).length()
			var vertical := sqrt(maxf(0.001, span*span - horizontal*horizontal))
			var clearance := float(plan.goal.y) + vertical - thigh_at.y
			if plan.planted:
				available = minf(available, clearance)
			else:
				incoming_clearance = clearance - float(plan.swing_height)
				incoming_load = float(plan.landing_load)
		if is_finite(available):
			# Make room for the arriving leg before heel strike. Adding its
			# reach constraint all at once jolts the pelvis and drags the
			# other shoe even though its contact anchor has not moved.
			if incoming_load > 0.0:
				available = lerpf(available, minf(available, incoming_clearance), incoming_load)
			var reachable := clampf(available, -0.12 * anatomy, 0.04 * anatomy) * moving_weight
			# The rear foot leaving the floor removes a reach constraint.
			# Rising immediately would pull both soles up on that frame.
			_pelvis_offset = minf(reachable, _pelvis_offset + lerpf(100.0, float(tuning.walk_pelvis_rise_speed) * anatomy, walk_weight) * delta)
		else:
			_pelvis_offset = lerpf(_pelvis_offset, 0.0, blend)
		skeleton.set_bone_pose_position(hip, skeleton.get_bone_pose_position(hip) + skeleton.global_basis.inverse() * Vector3.UP * _pelvis_offset)
	for plan in plans:
		var side: float = plan.side
		var suffix := ".R" if side > 0.0 else ".L"
		var goal: Vector3 = plan.goal
		var hip_at := skeleton.to_global(skeleton.get_bone_global_pose(_bones["Thigh" + suffix]).origin)
		var a: float = (skeleton.global_basis * _rests["Shin" + suffix].origin).length()
		var b: float = (skeleton.global_basis * _rests["Foot" + suffix].origin).length()
		var shortest := sqrt(a*a + b*b + 2.0*a*b*cos(deg_to_rad(float(tuning.knee_max_degrees))))
		var horizontal := Vector2(goal.x - hip_at.x, goal.z - hip_at.z).length()
		goal.y = minf(goal.y, hip_at.y - sqrt(maxf(0.0, shortest*shortest - horizontal*horizontal)))
		feet[side] = {"at": goal, "lift": goal, "planted": plan.planted, "anchor": plan.anchor,
			"takeoff": plan.takeoff, "lift_phase": plan.lift_phase, "base": plan.base, "landing": plan.landing}
		_solve_leg(skeleton, actor, side, goal, float(plan.pitch), delta, reset)
	var lowest := minf(sole_height(skeleton, actor, 1.0), sole_height(skeleton, actor, -1.0))
	var settle := 0.025 * forward_reach * smash_extension if moving_weight < 0.1 else 0.0
	_floor_raise = maxf(-settle, 0.001 - lowest) if grounded else 0.0
	skeleton.set_bone_pose_position(hip, skeleton.get_bone_pose_position(hip) + skeleton.global_basis.inverse() * Vector3.UP * _floor_raise)

static func _hermite(a: float, b: float, ta: float, tb: float, t: float) -> float:
	return (2*t*t*t - 3*t*t + 1)*a + (t*t*t - 2*t*t + t)*ta + (-2*t*t*t + 3*t*t)*b + (t*t*t - t*t)*tb

func _bind(skeleton: Skeleton3D) -> void:
	_skeleton_id = skeleton.get_instance_id()
	_bones.clear()
	_rests.clear()
	_rotations.clear()
	feet.clear()
	_flexions.clear()
	_floor_raise = 0.0
	for name in ["Hips", "Spine", "Chest", "Head", "Thigh.R", "Shin.R", "Foot.R", "Thigh.L", "Shin.L", "Foot.L"]:
		var bone := skeleton.find_bone(name)
		_bones[name] = bone
		_rests[name] = skeleton.get_bone_rest(bone)
	phase = 0.0
	moving_weight = 0.0
	_hip_drop = 0.0
	_speed = 0.0
	_was_moving = false
	_pelvis_offset = 0.0
	_clock = 0.0
	_direction = Vector3.BACK

func _solve_leg(skeleton: Skeleton3D, actor: Node3D, side: float, world_target: Vector3, pitch: float, delta: float, reset: bool) -> void:
	var suffix := ".R" if side > 0.0 else ".L"
	var thigh: int = _bones["Thigh" + suffix]
	var shin: int = _bones["Shin" + suffix]
	var ankle: int = _bones["Foot" + suffix]
	var upper_rest: Transform3D = _rests["Shin" + suffix]
	var lower_rest: Transform3D = _rests["Foot" + suffix]
	var upper := upper_rest.origin.length()
	var lower := lower_rest.origin.length()
	var start := skeleton.get_bone_global_pose(thigh).origin
	var target := skeleton.to_local(world_target)
	var axis := start.direction_to(target)
	if axis.is_zero_approx():
		axis = Vector3.DOWN
	var min_flex := deg_to_rad(float(tuning.knee_min_degrees))
	var max_flex := deg_to_rad(float(tuning.knee_max_degrees))
	var longest := sqrt(upper * upper + lower * lower + 2.0 * upper * lower * cos(min_flex))
	var shortest := sqrt(upper * upper + lower * lower + 2.0 * upper * lower * cos(max_flex))
	var distance := clampf(start.distance_to(target), shortest, longest)
	var forward := actor.global_basis.z.normalized()
	var outward := actor.global_basis.x.normalized() * side
	var hint := skeleton.global_basis.inverse() * (forward + outward * 0.16)
	var pole := hint - axis * hint.dot(axis)
	if pole.length_squared() < 0.00001:
		pole = Vector3.BACK
	pole = pole.normalized()
	var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var knee := start + axis * along + pole * sqrt(maxf(0.0, upper * upper - along * along))
	var end := start + axis * distance
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(thigh)).basis.orthonormalized()
	# A stable bend-plane frame prevents a 180-degree axial flip when a
	# recovering thigh rises through horizontal. Direction-only quaternions
	# leave that roll undefined and made the knees twist between frames.
	var bend_axis := pole.cross(axis).normalized()
	var up := -start.direction_to(knee)
	var across := (bend_axis - up * bend_axis.dot(up)).normalized()
	var desired := Basis(across, up, across.cross(up))
	var rest_up := -upper_rest.origin.normalized()
	var rest_across := (Vector3.RIGHT - rest_up * rest_up.x).normalized()
	var rest_frame := Basis(rest_across, rest_up, rest_across.cross(rest_up))
	var thigh_goal := parent.inverse() * desired * rest_frame.inverse()
	# The trajectory is continuous; lagging a planted leg with a second
	# angular filter was the cause of the stiff skating gait.
	_leg_rotate(skeleton, thigh, thigh_goal.get_rotation_quaternion(), delta, reset)
	var thigh_basis := skeleton.get_bone_global_pose(thigh).basis.orthonormalized()
	var actual_knee := skeleton.get_bone_global_pose(shin).origin
	var actual_upper := start.direction_to(actual_knee)
	var hinge := bend_axis
	var flex_goal := clampf(actual_upper.angle_to(actual_knee.direction_to(end)), min_flex, max_flex)
	var flex := flex_goal
	_flexions[side] = flex
	# One positive hinge angle, not a 3D quaternion blend through a straight
	# or backwards knee. The femur can turn without reversing the joint.
	var lower_direction := actual_upper.rotated(hinge, flex)
	var shin_goal := Quaternion(lower_rest.origin.normalized(), thigh_basis.inverse() * lower_direction).normalized()
	_leg_rotate(skeleton, shin, shin_goal, delta, reset)
	var shin_basis := skeleton.get_bone_global_pose(shin).basis.orthonormalized()
	var world_level := actor.global_basis.orthonormalized() * Basis(Vector3.UP, side * deg_to_rad(float(tuning.toe_out_degrees))) * Basis(Vector3.RIGHT, pitch)
	var level := skeleton.global_basis.orthonormalized().inverse() * world_level
	var foot_goal := (shin_basis.inverse() * level).get_rotation_quaternion().normalized()
	var ankle_limit := deg_to_rad(float(tuning.ankle_max_degrees))
	var foot_angle := Quaternion.IDENTITY.angle_to(foot_goal)
	if foot_angle > ankle_limit:
		foot_goal = Quaternion.IDENTITY.slerp(foot_goal, ankle_limit / foot_angle)
	_leg_rotate(skeleton, ankle, foot_goal, delta, reset)
	# Diagnostics use the final pose (after angular easing), not just IK targets.
	var hip_at := skeleton.get_bone_global_pose(thigh).origin
	var knee_at := skeleton.get_bone_global_pose(shin).origin
	var ankle_at := skeleton.get_bone_global_pose(ankle).origin
	knee_angles[side] = rad_to_deg(hip_at.direction_to(knee_at).angle_to(knee_at.direction_to(ankle_at)))
	ankle_angles[side] = rad_to_deg(skeleton.get_bone_pose_rotation(ankle).get_angle())

## Conservative corners measured on the default model's shoe sole, in the
## ankle bone's rest frame. Mirrored for the left shoe.
func sole_points(side: float) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for x: float in [float(tuning.sole_min_x), float(tuning.sole_max_x)]:
		for z: float in [float(tuning.sole_min_z), float(tuning.sole_max_z)]:
			result.append(Vector3(x * side, float(tuning.sole_y), z))
	return result

## Lowest sole corner of the posed shoe, relative to the actor's floor.
func sole_height(skeleton: Skeleton3D, actor: Node3D, side: float) -> float:
	var ankle: int = _bones["Foot.R" if side > 0.0 else "Foot.L"]
	var world := skeleton.global_transform * skeleton.get_bone_global_pose(ankle)
	var lowest := INF
	for point: Vector3 in sole_points(side):
		lowest = minf(lowest, (world * point).y - actor.global_position.y)
	return lowest

func _rotate(skeleton: Skeleton3D, bone: int, wanted: Quaternion, delta: float, reset: bool, degrees_per_second: float) -> void:
	var goal := wanted.normalized()
	var old: Quaternion = _rotations.get(bone, goal)
	var amount := 1.0
	if not reset:
		var angle := old.angle_to(goal)
		amount = minf(1.0 - exp(-22.0 * delta), deg_to_rad(degrees_per_second) * delta / maxf(angle, 0.00001))
	var turned := old.slerp(goal, amount).normalized()
	skeleton.set_bone_pose_rotation(bone, turned)
	_rotations[bone] = turned

func _leg_rotate(skeleton: Skeleton3D, bone: int, wanted: Quaternion, delta: float, reset: bool) -> void:
	var goal := wanted.normalized()
	var previous: Quaternion = _rotations.get(bone, goal)
	var angle := previous.angle_to(goal)
	# Cap genuine discontinuities without an exponential lag on every step.
	var amount := 1.0 if reset else minf(1.0, deg_to_rad(1080.0) * delta / maxf(angle, 0.00001))
	var turned := previous.slerp(goal, amount).normalized()
	skeleton.set_bone_pose_rotation(bone, turned)
	_rotations[bone] = turned
