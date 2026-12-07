extends RefCounted
## Volleyball athlete animation on the new avatar model
## (design/gdd/volei-mecanicas.md §9 "Animações"): picks the clip the base
## game would play for the athlete's state, plays one-shot clips over their
## authored length, drives the basketball stride (planted feet, braking,
## starts and cuts, game/basketball/gait.gd), leans into starts and curves,
## turns the head to the ball and reaches the arms to the block and to sets
## and forearm passes. Presentation only: it reads seats, never changes them.

const GAIT := preload("res://game/basketball/gait.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const TOUCH := preload("res://game/avatar/volley_touch.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
## After a touch the hands stay on the ball's contact point this long (s).
const CONTACT_HOLD := 0.16
const PASS_RECOVERY_END := 0.36
const PASS_TRACKING_END := 0.54
## Arms reaching for the ball may stretch this much (cartoon, on top of the
## model's arm length, athlete_motion.arm_length_scale()): the game plays a
## touch with the ball up to toque.alcance from the chest, farther than the
## arm; the body lunges toward it (LUNGE_*) so the arm needs less. Overhead
## poses stretch less. With the 1.45 arm baked into the model the totals stay
## about where they were (1.52 / 1.45 of the sculpted arm; were 1.52 / 1.33
## on the 1.25 arm): the longer arm reaches more of the ball by itself.
const REACH_STRETCH := 1.05
const POSE_STRETCH := 1.0
## Hands go to the ball once it is this much past the playing reach.
const REACH_AHEAD := 0.4
## Reaching for the ball, the drawn body also leans out toward it (at most
## this far flat / up, m) and comes back after the touch (LUNGE_RATE 1/s).
const LUNGE_FLAT := 0.25
const LUNGE_UP := 0.35
const LUNGE_RATE := 10.0
## A setter on the floor may step this far (m) to get under the ball.
const SET_LUNGE := 0.30
## Modo Caos super attack swing (seat.power_swing): the arm stays cocked
## behind the head until SWING_WHIP of the wind-up, then whips to the ball;
## after the contact it follows through across the body to the far hip
## over SWING_FOLLOW s. The body arches back to SWING_ARCH (radians) and
## jackknifes forward to SWING_CRUNCH on the hit.
const SWING_WHIP := 0.55
const SWING_FOLLOW := 0.32
const SWING_ARCH := -0.24
const SWING_CRUNCH := 0.32
## Hands get ready for a ball coming within this distance of the chest (m).
const READY_RANGE := 2.2
const BALL_RADIUS := 0.26
const DRIBBLE_PATH := preload("res://game/basketball/dribble_path.gd")
## Clips played once from the touch that started them (base _ONE_SHOT_CLIPS
## plus the volleyball extras of the motion library).
const ONE_SHOTS := ["spike", "spike_light", "set", "set_air", "backset", "backset_air", "recieve",
	"recieve_l", "recieve_r", "recieve_back", "kick_r", "kick_l", "serve", "block_hit", "dive",
	"dive_l", "dive_r", "land", "getup_front", "getup_back", "sprint_start"]
## Clips whose legs the stride drives.
const STRIDE_CLIPS := ["jog", "sprint", "approach"]
## A touch clip is held at least this long (base _MIN_ACTION_HOLD).
const MIN_HOLD := 0.34
## Base game feel: run-up clip while charging the jump faster than this
## (m/s) in the first approach_time seconds; "stop" while sliding to a halt
## faster than stop_speed; "land" after a landing slower than land_still.
const APPROACH_MIN_SPEED := 2.5
const APPROACH_TIME := 0.35
const STOP_SPEED := 2.2
const LAND_STILL := 2.6
const LAND_MOVING_HOLD := 0.12
const SPRINT_START := 0.13
## Head follows the ball (radians): turn and tilt limits.
const HEAD_TURN_MAX := 0.55
const HEAD_TILT_MAX := 0.45
## Trunk lean from acceleration and into curves (basketball values).
const ACCEL_LEAN := 0.008
const LEAN_LIMIT := Vector2(-0.10, 0.16)
const CORNER_LEAN := 0.008
const CORNER_LEAN_MAX := 0.16
const PIVOT_FROM := 1.2
const PIVOT_FULL := 1.8
const STOP_STEPS_MAX := 0.7
const MOVE_EASE := 15.0
const RUN_SPEED := 6.1
## Stride style on the court (athlete_motion's stride knobs): shoulders'
## counter-rotation ×TRUNK_TWIST, pelvis turn/obliquity/shift and trunk
## side-bend/bob (radians / avatar units), extra forward lean at a full run,
## arm drive ×ARM_SWING. Below WALK_SPEED.x (m/s) the stride is a walk.
const TRUNK_TWIST := 2.25
const PELVIS_SWING := 0.20
const PELVIS_ROLL := 0.085
const HIP_SHIFT := 0.042
const TRUNK_ROLL := 0.08
const TRUNK_BOB := 0.045
const RUN_LEAN_EXTRA := 0.13
const ARM_SWING := 1.28
const WALK_SPEED := Vector2(1.4, 2.7)
const SPIKE_FOLLOW_END := 0.42
const ARM_SMOOTH_RATE := 14.0
const READY_EXIT_RANGE := 2.65
## Running off the ball faster than a sideways step (court_stride
## quadril_virar_de → quadril_virar_ate, m/s) the drawn hips and trunk turn
## the way the athlete runs (basketball _turn_hips); the game's facing stays.
## A turn past HIP_BACK_HOLD keeps the side it turned through; it eases at
## HIP_TURN_RATE (1/s).
const HIP_BACK_HOLD := deg_to_rad(165.0)
const HIP_TURN_RATE := 9.0
## Blocking, the body leans this much toward the block's lane.
const BLOCK_LANE_LEAN := 0.10
## Forearm pass ready: wrists together in front of the hips (athlete space).
const BUMP_HANDS := Vector3(0.05, 0.72, 0.3)
## Hitting arm (spike, serve, dump) in the model's side convention: +1 is the
## ".R" bone, which on this athlete model is the LEFT hand; -1 = right-handed.
const HIT_SIDE := -1.0

## A point written for the +1 hitting arm, mirrored onto HIT_SIDE.
static func hit_x(v: Vector3) -> Vector3:
	return Vector3(v.x * HIT_SIDE, v.y, v.z)

## Per athlete id: {gait, share, settle, last_flat, brake_speed, lean,
## last_yaw, turn_rate, ankle, sprint_for, was_sprinting}.
var _state := {}
var _court_stride: Dictionary = {}

## Volleyball uses lower, wider recovery steps with less vertical bounce.
## Keep a private copy so basketball and tennis retain their own gait.
func court_stride() -> Dictionary:
	if _court_stride.is_empty():
		_court_stride = DRIBBLE_PATH.tuning().duplicate(true)
		# Steps short enough for the athlete's leg: the hip joint is 0.46 m off
		# the floor and the leg 0.44 m long, so a planted foot reaches about
		# 0.25 m ahead of or behind the hip. Longer steps (the basketball
		# cadence gave 1.3 m at 4.7 m/s) left both feet out in front of the
		# hips, the legs straight, the athlete running seated. Cadence
		# (steps/s) keeps each step about 0.5 m; contact (s) keeps the stance's
		# travel about 0.4 m.
		_court_stride.passada_cadencia = [[0.0, 1.8], [1.5, 3.0], [3.0, 5.6], [4.8, 8.6], [6.1, 10.6]]
		_court_stride.passada_contato = [[0.0, 0.4], [1.5, 0.26], [3.0, 0.135], [4.8, 0.085], [6.1, 0.068]]
		_court_stride.passada_altura_pe = [[0.0, 0.035], [1.5, 0.045], [3.8, 0.08], [6.1, 0.12]]
		_court_stride.passada_quique = [[0.0, 0.004], [1.5, 0.008], [3.8, 0.015], [6.1, 0.025]]
		_court_stride.passada_meia_largura = 0.11
	return _court_stride

func _seat_state(id: int) -> Dictionary:
	if not _state.has(id):
		_state[id] = {"gait": GAIT.new(), "share": 0.0, "settle": 0.0, "last_flat": Vector3.ZERO,
			"brake_speed": 0.0, "lean": 0.0, "last_yaw": 0.0, "turn_rate": 0.0, "ankle": -1.0,
			"sprint_for": 0.0, "down_total": 0.0, "lunge": Vector3.ZERO, "reaching": Vector3.INF}
	return _state[id]

## The clip and phase for seat [param s] now: [clip, phase (−1 = by time),
## grounded]. One-shot clips run over their authored length from the touch;
## a dive over the dive and getting up over the time on the floor.
func pose(s) -> Array:
	var b = s.body
	var motion = s.motion
	var st := _seat_state(s.id)
	var grounded: bool = not b.airborne and b.position.y <= 0.01
	var clip := _clip(s, motion)
	var phase := -1.0
	if b.down > 0.0:
		st.down_total = maxf(float(st.down_total), b.down)
		phase = clampf(1.0 - b.down / maxf(float(st.down_total), 0.05), 0.0, 1.0)
		# Thrown through the air (wave, tornado, broken block): laid out, the
		# getting up starts on the floor.
		if b.airborne or b.position.y > 0.05:
			phase = 0.0
	else:
		st.down_total = 0.0
		if b.diving > 0.0:
			phase = clampf(1.0 - b.diving / float(TUNING.get_section("mergulho").duracao), 0.0, 1.0)
		elif clip in ONE_SHOTS:
			var length: float = motion.clip_length(clip) if motion != null else 0.6
			phase = clampf(s.action_time / maxf(length, 0.05), 0.0, 1.0)
	return [clip, phase, grounded]

static func _clip(s, motion) -> String:
	var b = s.body
	var speed := Vector2(b.velocity.x, b.velocity.z).length()
	# Modo Caos: falling into the hole with the arms up; caught by the
	# spikes, crouched and pulling at the feet.
	if b.chaos_out > 0.0:
		return "jump_fall"
	if b.chaos_trapped > 0.0:
		return "charge"
	if b.down > 0.0:
		return "getup_back" if b.on_back else "getup_front"
	if b.diving > 0.0:
		return ["dive", "dive_r", "dive_l"][clampi(b.dive_side, 0, 2)]
	if b.airborne and b.blocking:
		return "block"
	if s.action != "" and s.action in ONE_SHOTS:
		var length: float = motion.clip_length(s.action) if motion != null else 0.6
		var hold := maxf(MIN_HOLD, length)
		# The spike pose stays while in the air (base spike_air_hold).
		if s.action.begins_with("spike") and b.airborne:
			hold = maxf(hold, s.action_time + 0.01)
		if s.action == "land" and speed > LAND_STILL:
			# Absorb the impact before handing the feet back to the court stride.
			hold = minf(hold, LAND_MOVING_HOLD)
		if s.action_time < hold:
			return s.action
	if b.airborne:
		return "jump_rise" if b.velocity.y > 0.0 else "jump_fall"
	var meter: Dictionary = b.jump_meter()
	if meter.charging:
		var held := float(meter.charge) * float(TUNING.get_section("atleta").pulo_carga)
		if speed > APPROACH_MIN_SPEED and held < APPROACH_TIME:
			return "approach"
		return "charge"
	if speed > b.max_speed() * 1.05:
		return "sprint"
	if speed > 0.4:
		if s.intent.move.length() < 0.2 and speed > STOP_SPEED:
			return "stop"
		return "jog"
	return "idle_alt"

## Poses seat [param s]'s avatar this frame: clip, stride, lean, head and
## arm reaches. [param ball] is the ball's world position.
## [param env]: Modo Caos weather for the bodies ({"wind": −1/0/+1}).
func animate(s, dt: float, ball: Vector3, clock := 0.0, ball_velocity := Vector3.ZERO, env := {}) -> void:
	var motion = s.motion
	var node: Node3D = s.node
	var b = s.body
	var st := _seat_state(s.id)
	var flat := Vector3(b.velocity.x, 0.0, b.velocity.z)
	var speed := flat.length()
	var grounded: bool = not b.airborne and b.position.y <= 0.01
	var pose_now := pose(s)
	var clip: String = pose_now[0]
	var phase: float = pose_now[1]
	# The drawn body: the game's facing, turned toward the run off the ball.
	var face: Vector3 = b.facing.rotated(Vector3.UP, _hip_turn(s, st, flat, clip, grounded, dt))
	var yaw := atan2(face.x, face.z)
	var turned := wrapf(yaw - float(st.last_yaw), -PI, PI)
	st.last_yaw = yaw
	st.turn_rate = lerpf(float(st.turn_rate), absf(turned) / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt))
	# Sprint start: the first steps of a sprint use the push-off clip.
	if clip == "sprint":
		st.sprint_for = float(st.sprint_for) + dt
		if float(st.sprint_for) < SPRINT_START:
			clip = "sprint_start"
			phase = clampf(float(st.sprint_for) / SPRINT_START, 0.0, 1.0)
	else:
		st.sprint_for = 0.0
	var corner := _transitions(st, flat, grounded, dt)
	var weight := 1.0 - exp(-16.0 * dt)
	node.position = b.position + st.lunge
	# A tornado spins the body it throws.
	if b.down > 0.0 and b.airborne and b.spin != 0.0:
		st.spin_angle = float(st.get("spin_angle", 0.0)) + b.spin * dt
	else:
		st.spin_angle = lerp_angle(float(st.get("spin_angle", 0.0)), 0.0, 1.0 - exp(-10.0 * dt))
	var air_pitch := clampf(-b.velocity.y * 0.016, -0.14, 0.14)
	var swing_pitch := _swing_pitch(s, clock)
	if swing_pitch != INF:
		st.pitch = lerpf(float(st.get("pitch", 0.0)), swing_pitch, 1.0 - exp(-30.0 * dt))
	else:
		# A spike arches the trunk back while the arm is cocked and folds it
		# forward through the strike (st.arch, set by _reach_arms last frame).
		var arch := float(st.get("arch", 0.0)) if not grounded else 0.0
		st.pitch = lerpf(float(st.get("pitch", 0.0)), 0.0 if grounded else air_pitch + arch, weight)
	var tilt := -clampf(corner * CORNER_LEAN, -CORNER_LEAN_MAX, CORNER_LEAN_MAX) if grounded else 0.0
	if b.airborne and b.blocking:
		tilt = -float(b.block_lane) * BLOCK_LANE_LEAN * _team_right_sign(b, face)
	st.time = float(st.get("time", 0.0)) + dt
	if b.chaos_trapped > 0.0:
		# Struggling to pull the feet free.
		tilt = sin(float(st.time) * 19.0) * 0.08
	elif b.on_ice and grounded:
		# Balancing on the ice.
		tilt += sin(float(st.time) * 5.5) * 0.1
	st.roll = lerpf(float(st.get("roll", 0.0)), tilt, weight)
	# The drawn body: facing (+ tornado spin), pitch and roll from this
	# animator's own state, never read back from the node (no build-up).
	node.rotation = Vector3(float(st.pitch), yaw + float(st.spin_angle), float(st.roll))
	var wind := float(env.get("wind", 0.0))
	if wind != 0.0 and grounded and b.down <= 0.0:
		# Leaning into the wind (it blows toward +x × wind).
		st.wind_lean = lerpf(float(st.get("wind_lean", 0.0)), wind * 0.13, 1.0 - exp(-3.0 * dt))
	else:
		st.wind_lean = lerpf(float(st.get("wind_lean", 0.0)), 0.0, 1.0 - exp(-3.0 * dt))
	if absf(float(st.wind_lean)) > 0.001:
		node.global_basis = Basis(Vector3.BACK, float(st.wind_lean)) * node.global_basis
	if motion == null:
		return
	var gait: GAIT = st.gait
	var tuning := court_stride()
	var moving := clip in STRIDE_CLIPS and grounded
	gait.advance(tuning, dt, maxf(speed, gait.brake * float(st.brake_speed)))
	var pivoting := not moving and grounded and float(st.turn_rate) > PIVOT_FROM and clip in ["idle", "idle_alt", "stop"]
	_drive_stride(st, motion, gait, node, grounded and clip not in ONE_SHOTS and clip != "charge", moving or pivoting, flat, face, dt)
	# Lean into starts and back against stops.
	var forward_speed := flat.dot(face)
	var accel := (forward_speed - float(st.get("forward", forward_speed))) / maxf(dt, 0.001)
	st.forward = forward_speed
	st.lean = lerpf(float(st.lean), clampf(accel * ACCEL_LEAN, LEAN_LIMIT.x, LEAN_LIMIT.y), 1.0 - exp(-6.0 * dt))
	motion.lean = float(st.lean) if grounded else 0.0
	var run_intensity := smoothstep(2.0, RUN_SPEED * 0.92, speed)
	# A human stride: the pelvis turns, tilts and shifts laterally over each
	# supporting foot while the shoulders counter-rotate and the trunk breathes
	# with every step; slow steps are a tall, relaxed walk.
	motion.trunk_twist_scale = TRUNK_TWIST
	motion.pelvis_swing = PELVIS_SWING
	motion.pelvis_roll = PELVIS_ROLL
	motion.hip_shift = HIP_SHIFT
	motion.trunk_roll = TRUNK_ROLL
	motion.trunk_bob = TRUNK_BOB
	motion.run_lean_extra = RUN_LEAN_EXTRA
	motion.arm_swing_scale = ARM_SWING
	motion.walk_blend = 1.0 - smoothstep(WALK_SPEED.x, WALK_SPEED.y, speed) if moving else 0.0
	motion.ease_wrists = true
	motion.continuous_forearm_twist = true
	motion.forearm_twist_step = deg_to_rad(540.0) * maxf(dt, 0.001)
	var stride := Vector2(gait.phase, run_intensity) if moving else Vector2(-1.0, 0.0)
	var pace := lerpf(0.78, 1.04, run_intensity) if moving else 1.0
	var local_motion := node.global_basis.inverse() * flat
	var stride_direction := Vector2(local_motion.x, local_motion.z).normalized()
	# Head on the ball, from the chest: turn toward it, tilt up when it is high.
	var to_ball := node.to_local(ball)
	var flat_distance := Vector2(to_ball.x, to_ball.z).length()
	motion.head_tilt = clampf(atan2(to_ball.y - 1.2, maxf(flat_distance, 0.5)), 0.0, HEAD_TILT_MAX) \
		if _gaze_allowed(s, clip) else 0.0
	if _gaze_allowed(s, clip) and flat_distance > 0.5 and to_ball.z > -0.5:
		motion.head_turn = clampf(atan2(to_ball.x, to_ball.z), -HEAD_TURN_MAX, HEAD_TURN_MAX)
	if grounded and clip in ["idle", "idle_alt", "stop"]:
		motion.alive = 1.0
	# Natural relaxed finger curl while running or resting (contact poses override if needed).
	motion.hand_wrap = {1.0: Vector2(0.32, 0.18), -1.0: Vector2(0.32, 0.18)}
	# Kinetic-chain hip-shoulder whip on volleyball spike/dump:
	# open the hitting shoulder before contact (st.spike_windup) and whip
	# forward through the strike and follow-through right at contact.
	var contact_since := clock - float(s.contact.get("clock", -INF))
	var contact_attack := int(s.contact.get("kind", -1)) in [KIND.SPIKE, KIND.DUMP] and not bool(s.contact.get("serve", false))
	if contact_attack and contact_since >= 0.0 and contact_since < SPIKE_FOLLOW_END:
		var strike_t := smoothstep(0.0, CONTACT_HOLD, contact_since)
		var settle_t := smoothstep(CONTACT_HOLD, SPIKE_FOLLOW_END, contact_since)
		var open_w := 1.0 - strike_t
		var whip_w := strike_t * (1.0 - settle_t)
		motion.hips_yaw = (open_w * 0.18 - whip_w * 0.24) * HIT_SIDE
		motion.chest_yaw = (open_w * 0.34 - whip_w * 0.38) * HIT_SIDE
	elif b.airborne and not b.blocking and float(st.get("spike_windup", 0.0)) > 0.01:
		var windup := float(st.get("spike_windup", 0.0))
		motion.hips_yaw = windup * 0.18 * HIT_SIDE
		motion.chest_yaw = windup * 0.34 * HIT_SIDE
	motion.animate(clip, dt, pace, phase < 0.0 and not clip in ONE_SHOTS, phase, grounded, stride, moving, stride_direction)
	if clip == "land" and grounded:
		plant_landing_feet(motion, node, b.position, face, landing_support(phase, speed))
	if motion.experimental_skeleton != null:
		motion.measured_palm = true
		motion.wrist_limit = 65.0
		st.reaching = Vector3.INF
		st.dive_recovery = b.diving > 0.0 or (b.down > 0.0 and not b.on_back and bool(st.get("dive_recovery", false)))
		_reach_arms(s, motion, node, clip, phase, ball, ball_velocity, clock, float(env.get("serve_toss", -1.0)), dt)
		_lunge(s, st, motion, dt)

## How far (radians, about UP) seat [param s]'s drawn body turns from the
## game's facing this frame: toward [param flat] (its velocity) while it runs
## on the floor ([param clip] jog or sprint, not "Andar de lado") faster than
## a sideways step, back to the facing otherwise.
func _hip_turn(s, st: Dictionary, flat: Vector3, clip: String, grounded: bool, dt: float) -> float:
	var tuning := court_stride()
	var speed := flat.length()
	var wanted := 0.0
	var was := float(st.get("hip", 0.0))
	if grounded and clip in ["jog", "sprint"] and not s.intent.strafe and speed > 0.3:
		wanted = hip_angle(s.body.facing, flat, was) * smoothstep(float(tuning.get("quadril_virar_de", 2.75)),
			float(tuning.get("quadril_virar_ate", 3.25)), speed)
	# Plain lerp (not lerp_angle): the turn goes back the way it came.
	st.hip = lerpf(was, wanted, 1.0 - exp(-HIP_TURN_RATE * dt))
	return float(st.hip)

## Signed angle (radians, about UP) from [param facing] to [param flat],
## keeping the side of [param was] when the run is almost straight back.
static func hip_angle(facing: Vector3, flat: Vector3, was: float) -> float:
	var angle := Vector3(facing.x, 0.0, facing.z).signed_angle_to(Vector3(flat.x, 0.0, flat.z), Vector3.UP)
	if absf(angle) > HIP_BACK_HOLD and absf(was) > PI * 0.5 and signf(angle) != signf(was):
		angle = signf(was) * (TAU - absf(angle))
	return angle

static func landing_support(phase: float, speed: float) -> float:
	return (1.0 - smoothstep(0.15, 0.65, speed)) * (1.0 - smoothstep(0.62, 0.98, phase))

static func plant_landing_feet(motion, node: Node3D, body: Vector3, face: Vector3, weight: float) -> void:
	var rig: Skeleton3D = motion.experimental_skeleton
	if rig == null or weight <= 0.0:
		return
	var forward := Vector3(face.x, 0.0, face.z).normalized()
	var right := forward.cross(Vector3.UP)
	var level := Basis(Vector3.UP, atan2(forward.x, forward.z))
	var feet := {}
	for side in [-1.0, 1.0]:
		var bone := rig.find_bone("Foot.R" if side > 0.0 else "Foot.L")
		if bone < 0:
			continue
		var rest := node.to_local(rig.to_global(rig.get_bone_global_rest(bone).origin))
		var target := body + level * (rest * node.global_basis.get_scale())
		feet[side] = {"ankle": target - right * float(side) * 0.04, "pitch": 0.0}
	motion.gait_feet = feet
	motion.gait_knees = forward
	motion.gait_right = right
	motion.gait_knees_out = 0.0
	motion.gait_weight = weight
	motion._apply_gait_legs()
	motion._sync_leg_supports()
	motion.gait_weight = 0.0

## +1 when the team's right is the avatar's local −x side (its facing's right).
static func _team_right_sign(b, face: Vector3) -> float:
	var net_dir := -1.0 if b.team == 0 else 1.0
	var team_right := Vector3(-net_dir, 0.0, 0.0)
	return signf(team_right.dot(face.cross(Vector3.UP))) if face.length() > 0.1 else 1.0

## Base gaze rules: not while down, diving, blocking, sprinting or spiking.
static func _gaze_allowed(s, clip: String) -> bool:
	var b = s.body
	if b.down > 0.0 or b.diving > 0.0 or b.blocking:
		return false
	return clip not in ["sprint", "sprint_start", "spike", "spike_light", "block_hit", "serve", "charge"]

## Arms (presentation only): up on a block; on a touch, for CONTACT_HOLD
## the hands go to where the ball was met (the hitting hand on a spike, both
## over the forehead on a set, the forearms together on a pass, both up on a
## block); before a touch they get ready for a ball coming close. Then no
## arm is left inside the head or the trunk (volley_touch.keep_arms_out).
func _reach_arms(s, motion, node: Node3D, clip: String, phase: float, ball: Vector3, ball_velocity: Vector3, clock: float, toss_time: float, dt := 1.0 / 60.0) -> void:
	var b = s.body
	var basis := node.global_basis.orthonormalized()
	var contact: Dictionary = s.contact
	var since := clock - float(contact.get("clock", -INF))
	motion.stretch_limit = POSE_STRETCH
	var state := _seat_state(s.id)
	# Set again below by the branch that poses this frame's arms.
	state.arch = 0.0
	state.reach_kind = -1
	state.spike_windup = 0.0
	var arms_posed := false
	var instant_arms := false
	if bool(state.dive_recovery) and not b.airborne and since > CONTACT_HOLD:
		var from_contact: Dictionary = state.get("dive_palms", {}) if since < CONTACT_HOLD + 0.12 else {}
		_floor_support(motion, basis, node.global_position, phase, b.diving > 0.0,
			from_contact, smoothstep(CONTACT_HOLD, CONTACT_HOLD + 0.12, since))
		TOUCH.keep_arms_out(motion, basis)
		_smooth_arms(motion.experimental_skeleton, state, dt, true)
		return
	if not bool(state.dive_recovery):
		state.erase("dive_palms")
	if (b.down > 0.0 or b.diving > 0.0) and since > CONTACT_HOLD:
		# Keep the support arms beside the body during floor recovery.
		motion.stretch_limit = REACH_STRETCH
		for side in [-1.0, 1.0]:
			var way := (basis * Vector3(side * 0.65, -0.65, 0.5)).normalized()
			var wrist := TOUCH.reach_point(motion, side, way, 0.92)
			motion.reach_experimental_arm(side, wrist, basis * Vector3(side, -0.2, 0.0), basis.z, Vector3.DOWN)
		TOUCH.keep_arms_out(motion, basis)
		_smooth_arms(motion.experimental_skeleton, state, dt, false)
		return
	var swing: Dictionary = s.power_swing
	if not swing.is_empty() and clock < float(swing.hit) + SWING_FOLLOW:
		_swing_arms(s, motion, basis, swing, clock)
		TOUCH.keep_arms_out(motion, basis)
		_smooth_arms(motion.experimental_skeleton, state, dt, true)
		return
	if b.airborne and b.blocking and since >= CONTACT_HOLD:
		# A block forms a wall above the net: never chase a low ball down.
		_hands_at(motion, basis, Vector3.INF, KIND.BLOCK)
		arms_posed = true
	elif b.on_ice and not b.airborne and since > CONTACT_HOLD:
		# Arms out to the sides for balance on the ice.
		for side in [-1.0, 1.0]:
			var way := (basis * Vector3(side * 0.95, 0.2, 0.15)).normalized()
			motion.reach_experimental_arm(side, TOUCH.reach_point(motion, side, way, 0.95), basis * Vector3(0, -1, -0.2), way, Vector3.DOWN)
		arms_posed = true
	elif since >= 0.0 and since < CONTACT_HOLD:
		motion.stretch_limit = REACH_STRETCH
		var contact_at: Vector3 = contact.at
		var attack := int(contact.kind) == KIND.SPIKE or int(contact.kind) == KIND.DUMP
		var strike_u := smoothstep(0.0, CONTACT_HOLD, since)
		var travel := ATTACK_PALM_TRAVEL * smoothstep(0.02, CONTACT_HOLD, since)
		if attack and not bool(contact.get("serve", false)):
			# The right palm comes down on top of the ball and whips through it
			# while the left support arm pulls down beside the left hip.
			var way := attack_direction(basis)
			var fingers := basis.z.slerp(way, strike_u * 0.65).normalized()
			var hit_pole := hit_x(Vector3(0.85, 0.35, -0.35)).lerp(hit_x(Vector3(0.95, -0.05, -0.25)), strike_u)
			_pose_palm(motion, basis, HIT_SIDE, attack_palm(motion, basis, contact_at) + way * travel, way, fingers, hit_pole)
			_spike_support_arm(motion, basis, contact_at, 1.0)
			state.arch = lerpf(SPIKE_ARCH, SPIKE_CRUNCH, strike_u)
		else:
			if attack:
				contact_at += attack_direction(basis) * travel
			_contact_hands(motion, basis, contact_at, contact)
		_seat_state(s.id).reaching = contact.at
		_seat_state(s.id).reach_kind = int(contact.kind)
		arms_posed = true
		instant_arms = true
	elif since >= CONTACT_HOLD and since < 0.30 and int(contact.get("kind", -1)) == KIND.BLOCK:
		var recovery := smoothstep(CONTACT_HOLD, 0.30, since)
		var at: Vector3 = TOUCH.clear_ball(motion, contact.at, BALL_RADIUS, basis.z)
		_block_palms(motion, basis, at, recovery)
		arms_posed = true
	elif since >= CONTACT_HOLD and since < SPIKE_FOLLOW_END and int(contact.get("kind", -1)) in [KIND.SPIKE, KIND.DUMP]:
		# Complete curved follow-through for the right arm across the chest to
		# the opposite hip; the left support arm stays tucked beside the left waist.
		var u := smoothstep(CONTACT_HOLD, SPIKE_FOLLOW_END, since)
		var e := 1.0 - pow(1.0 - u, 2.0)
		var mid := node.global_position + basis * hit_x(Vector3(0.24, 1.00, 0.56))
		var finish := node.global_position + basis * hit_x(Vector3(-0.26, 0.66, 0.44))
		var way := attack_direction(basis)
		var start: Vector3 = attack_palm(motion, basis, contact.at) + way * ATTACK_PALM_TRAVEL
		state.arch = lerpf(SPIKE_CRUNCH, 0.0, e)
		if bool(contact.get("serve", false)):
			state.arch = 0.0
			var safe := TOUCH.clear_ball(motion, contact.at + way * ATTACK_PALM_TRAVEL, BALL_RADIUS, basis.z)
			way = _serve_direction(motion, basis, safe)
			start = safe - way * (BALL_RADIUS + TOUCH.SKIN)
		var arc := start.lerp(mid, e).lerp(mid.lerp(finish, e), e)
		var follow_dir := (finish - mid).normalized()
		var follow_pole := hit_x(Vector3(0.95, -0.05, -0.25)).lerp(hit_x(Vector3(0.75, -0.55, 0.05)), e)
		motion.stretch_limit = lerpf(REACH_STRETCH, POSE_STRETCH, e)
		_pose_palm(motion, basis, HIT_SIDE, arc, way.slerp(basis * hit_x(Vector3(-0.6, -0.4, 0.5)), e).normalized(),
			basis.z.slerp(follow_dir, e).normalized(), follow_pole)
		_spike_support_arm(motion, basis, contact.at, 1.0)
		arms_posed = true
	elif toss_time >= 0.0:
		_toss_arms(motion, basis, node.global_position, ball, ball_velocity, toss_time)
		arms_posed = true
	elif since >= CONTACT_HOLD and since < PASS_RECOVERY_END and int(contact.get("kind", -1)) in [KIND.SET, KIND.BUMP]:
		if state.get("pass_ready_clock") != contact.clock:
			if not b.airborne:
				_ready_platform(motion, basis, node.global_position, float(state.get("time", 0.0)) + float(s.id) * 1.37, false)
			TOUCH.keep_arms_out(motion, basis)
		_recover_pass(motion, basis, state, contact, smoothstep(CONTACT_HOLD, PASS_RECOVERY_END, since))
		arms_posed = true
	else:
		var ready_posed := _ready_hands(s, motion, basis, ball, ball_velocity)
		if ready_posed:
			arms_posed = true
		elif not b.airborne and b.diving <= 0.0 and b.down <= 0.0 and clip in ["idle", "idle_alt", "stop", "charge", "set", "backset"]:
			_ready_platform(motion, basis, node.global_position, float(state.get("time", 0.0)) + float(s.id) * 1.37, clip == "charge")
			arms_posed = true
	if arms_posed:
		TOUCH.keep_arms_out(motion, basis)
	if since >= PASS_RECOVERY_END and since < PASS_TRACKING_END and state.get("pass_ready_clock") == contact.get("clock") and state.has("pass_ready"):
		var rig: Skeleton3D = motion.experimental_skeleton
		var tracking := smoothstep(PASS_RECOVERY_END, PASS_TRACKING_END, since)
		_blend_pass_arms(rig, state.pass_ready, _pass_arm_pose(rig), tracking)
	if since >= 0.0 and since < CONTACT_HOLD and int(contact.get("kind", -1)) in [KIND.SET, KIND.BUMP]:
		state.pass_clock = contact.clock
		state.pass_arms = _pass_arm_pose(motion.experimental_skeleton)
	_smooth_arms(motion.experimental_skeleton, state, dt, instant_arms)
	if b.diving > 0.0 and since >= 0.0 and since < CONTACT_HOLD and int(contact.kind) == KIND.BUMP:
		var palms := {}
		for side: float in [-1.0, 1.0]:
			var surface: Array = motion.palm_surface(side)
			palms[side] = [node.to_local(surface[0]), basis.inverse() * surface[1], basis.inverse() * surface[2]]
		state.dive_palms = palms

## Smooth temporal blend for arm bones across transitions (locomotion, idle,
## ready poses) so hands never snap or flick in 1 frame; skipped on active contact.
func _smooth_arms(rig: Skeleton3D, state: Dictionary, dt: float, instant: bool) -> void:
	if rig == null:
		return
	var current := _pass_arm_pose(rig)
	if not instant and state.has("prev_arm_pose") and dt > 0.0:
		var prev: Dictionary = state.prev_arm_pose
		var alpha := 1.0 - exp(-ARM_SMOOTH_RATE * dt)
		var blended := {}
		for bone in current:
			if prev.has(bone):
				var p: Transform3D = prev[bone]
				var c: Transform3D = current[bone]
				var q := p.basis.get_rotation_quaternion().slerp(c.basis.get_rotation_quaternion(), alpha)
				var out := Transform3D(Basis(q), p.origin.lerp(c.origin, alpha))
				rig.set_bone_pose(bone, out)
				blended[bone] = out
			else:
				blended[bone] = current[bone]
		state.prev_arm_pose = blended
	else:
		state.prev_arm_pose = current

## Body pitch of the super attack swing at [param clock] (+ = forward), or
## INF when there is none: arched back through the wind-up, jackknifing
## forward on the hit and easing back over the follow-through.
func _swing_pitch(s, clock: float) -> float:
	var swing: Dictionary = s.power_swing
	if swing.is_empty():
		return INF
	var from := float(swing.from)
	var hit := float(swing.hit)
	if clock < hit:
		return SWING_ARCH * smoothstep(0.0, 0.6, (clock - from) / maxf(hit - from, 0.01))
	var after := (clock - hit) / SWING_FOLLOW
	if after >= 1.0:
		return INF
	return lerpf(SWING_CRUNCH, 0.0, smoothstep(0.35, 1.0, after)) * smoothstep(0.0, 0.25, after) \
		+ SWING_ARCH * (1.0 - smoothstep(0.0, 0.25, after))

## Arms of the super attack swing: the hitting arm (+x side, as in
## _hands_at) cocked behind the head with the elbow high, whipping to the
## ball and through to the far hip; the other arm points at the ball, then
## pulls down to the waist.
func _swing_arms(s, motion, basis: Basis, swing: Dictionary, clock: float) -> void:
	var at: Vector3 = swing.at
	var from := float(swing.from)
	var hit := float(swing.hit)
	var feet: Vector3 = s.node.global_position
	var shoulder: Vector3 = motion.experimental_shoulder(HIT_SIDE)
	var way := (at - shoulder).normalized()
	var contact := at - way * (BALL_RADIUS + 0.06)
	var cocked: Vector3 = TOUCH.around_head(motion, basis * hit_x(Vector3(0.95, 0.55, -0.7)), 0.12)
	var follow := node_point(basis, feet, Vector3(-0.22, 0.62, 0.32), HIT_SIDE)
	var front := node_point(basis, feet, Vector3(0.18, 1.05, 0.55), HIT_SIDE)
	var wrist: Vector3
	var pole: Vector3
	var fingers: Vector3
	var off_pull := 0.0
	motion.stretch_limit = REACH_STRETCH
	if clock < hit:
		var u := clampf((clock - from) / maxf(hit - from, 0.01), 0.0, 1.0)
		var whip := pow(smoothstep(SWING_WHIP, 1.0, u), 2.0)
		wrist = cocked.lerp(contact, whip)
		pole = (basis * hit_x(Vector3(1.0, 0.7, -0.6))).lerp(basis * hit_x(Vector3(1.0, -0.1, -0.3)), whip)
		fingers = (basis * hit_x(Vector3(0.2, 0.9, -0.5))).normalized().lerp(way, whip)
		off_pull = smoothstep(SWING_WHIP * 0.75, 1.0, u)
	else:
		var t := clampf((clock - hit) / SWING_FOLLOW, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - t, 2.0)
		# Contact → in front of the chest → across to the far hip.
		wrist = contact.lerp(front, e).lerp(front.lerp(follow, e), e)
		pole = (basis * hit_x(Vector3(1.0, -0.1, -0.3))).lerp(basis * hit_x(Vector3(0.85, -0.6, 0.0)), e)
		fingers = way.lerp((follow - front).normalized(), e)
		off_pull = 1.0
	motion.reach_experimental_arm(HIT_SIDE, wrist, pole, fingers, way)
	_spike_support_arm(motion, basis, at, off_pull)
	_seat_state(s.id).reaching = Vector3.INF

## The drawn body leans out toward the ball the hands are reaching for
## (st.reaching), so they get to it; back to the body when not reaching.
func _lunge(s, st: Dictionary, motion, dt: float) -> void:
	var want := Vector3.ZERO
	var target: Vector3 = st.reaching
	if target != Vector3.INF and s.body.down <= 0.0 and s.body.diving <= 0.0:
		var kind := int(st.get("reach_kind", -1))
		if kind < 0:
			kind = int(s.contact.get("kind", KIND.SET))
		var palms: Vector3 = TOUCH.palms(motion, touch_sides(kind))
		var away := (target - TOUCH.head_center(motion)).normalized()
		var gap := target - away * (BALL_RADIUS + TOUCH.SKIN) - palms
		# The palms already carry the current lean: add what is still missing.
		want = (st.lunge as Vector3) + gap
		var flat_cap := LUNGE_FLAT if s.body.airborne else LUNGE_FLAT * 0.45
		if kind == KIND.SET and not s.body.airborne:
			# A setter steps under the ball so the hands stay over the forehead.
			flat_cap = SET_LUNGE
		want = Vector3(want.x, 0.0, want.z).limit_length(flat_cap) \
			+ Vector3.UP * clampf(want.y, 0.0 if not s.body.airborne else -LUNGE_UP, LUNGE_UP)
	st.lunge = (st.lunge as Vector3).lerp(want, 1.0 - exp(-LUNGE_RATE * dt))

## Hands on a ball centred at [param at] for a touch of [param kind]
## (INF: the block's hands up over the head, waiting).
func _contact_hands(motion, basis: Basis, at: Vector3, contact: Dictionary) -> void:
	if not bool(contact.get("serve", false)):
		_hands_at(motion, basis, at, int(contact.kind))
		return
	var safe := TOUCH.clear_ball(motion, at, BALL_RADIUS, basis.z)
	var way := _serve_direction(motion, basis, safe)
	motion.stretch_limit = REACH_STRETCH
	_pose_palm(motion, basis, HIT_SIDE, safe - way * (BALL_RADIUS + TOUCH.SKIN), way, basis.z)

func _pass_arm_pose(rig: Skeleton3D) -> Dictionary:
	var pose := {}
	for side in [".L", ".R"]:
		for name in ["UpperArm", "UpperArmTwist", "Forearm", "ForearmTwist", "Hand"]:
			var bone := rig.find_bone(name + side)
			if bone >= 0:
				pose[bone] = rig.get_bone_pose(bone)
	return pose

## Blend local joints so the elbow and wrist keep the same arc through release.
func _recover_pass(motion, basis: Basis, state: Dictionary, contact: Dictionary, progress: float) -> void:
	var rig: Skeleton3D = motion.experimental_skeleton
	if state.get("pass_ready_clock") != contact.clock:
		state.pass_ready = _pass_arm_pose(rig)
		state.pass_ready_clock = contact.clock
	var ready: Dictionary = state.pass_ready
	var from: Dictionary = state.get("pass_arms", {}) if state.get("pass_clock") == contact.clock else {}
	if from.is_empty():
		_contact_hands(motion, basis, contact.at, contact)
		from = _pass_arm_pose(rig)
	_blend_pass_arms(rig, from, ready, progress)

func _blend_pass_arms(rig: Skeleton3D, from: Dictionary, ready: Dictionary, progress: float) -> void:
	for bone in from:
		var start: Transform3D = from[bone]
		rig.set_bone_pose(bone, start.interpolate_with(ready[bone], progress))

func _serve_direction(motion, basis: Basis, ball: Vector3) -> Vector3:
	var shoulder: Vector3 = motion.experimental_shoulder(HIT_SIDE)
	var near := shoulder.direction_to(ball)
	# Come around the hitting shoulder so the wrist clears the ear as it winds up.
	return (attack_direction(basis).slerp(near, 0.70) - basis.x * HIT_SIDE * 0.56).normalized()

func _hands_at(motion, basis: Basis, at: Vector3, kind: int) -> void:
	var head := TOUCH.head_center(motion)
	if at != Vector3.INF:
		at = TOUCH.clear_ball(motion, at, BALL_RADIUS, basis.z)
	if at == Vector3.INF:
		motion.stretch_limit = REACH_STRETCH
		for side in [-1.0, 1.0]:
			var wrist := head + Vector3.UP * (TOUCH.head_radius() + 0.12) + basis * Vector3(side * 0.17, 0, 0.22)
			_pose_palm(motion, basis, side, wrist, basis.z, Vector3.UP)
		return
	match kind:
		KIND.BLOCK:
			_block_palms(motion, basis, at, 0.0)
		KIND.SPIKE, KIND.DUMP:
			motion.stretch_limit = REACH_STRETCH
			# Right palm on top of the ball, facing down and forward through the
			# strike; left support arm tucked down beside the left hip.
			var way := attack_direction(basis)
			_pose_palm(motion, basis, HIT_SIDE, attack_palm(motion, basis, at), way, basis.z, hit_x(Vector3(0.85, 0.35, -0.35)))
			_spike_support_arm(motion, basis, at, 1.0)
		KIND.BUMP, KIND.CAROM:
			var chest := head + Vector3.DOWN * 0.45
			var way := (at - chest).normalized()
			var skeleton: Skeleton3D = motion.experimental_skeleton
			for side in [-1.0, 1.0]:
				var suffix := ".R" if side > 0.0 else ".L"
				var elbow_bone := skeleton.find_bone("Forearm" + suffix)
				var hand_bone := skeleton.find_bone("Hand" + suffix)
				var platform: Vector3 = at - Vector3.UP * (BALL_RADIUS + 0.025) + basis.x * side * 0.05
				var wrist := platform + way * 0.08
				for attempt in 3:
					motion.reach_experimental_arm(side, wrist, basis * Vector3(side, -0.3, -0.2), way, basis * Vector3(-side, 0.4, 0.0))
					if elbow_bone < 0 or hand_bone < 0:
						break
					var elbow := skeleton.to_global(skeleton.get_bone_global_pose(elbow_bone).origin)
					var hand := skeleton.to_global(skeleton.get_bone_global_pose(hand_bone).origin)
					wrist += (platform - elbow.lerp(hand, 0.68)).limit_length(0.06)
		_:
			# Both hands on the ball's near side, a hand's width apart, always
			# above and in front of the forehead (never reaching back over
			# the head: the body steps under the ball instead, _lunge).
			at = TOUCH.clear_ball(motion, set_point(motion, basis, at), BALL_RADIUS, basis.z)
			var way := (at - head).normalized()
			for side in [-1.0, 1.0]:
				var apart := 0.10
				var depth := sqrt(pow(BALL_RADIUS + TOUCH.SKIN, 2.0) - apart * apart)
				var palm := at - way * depth + basis * Vector3(side * apart, 0.0, 0.0)
				_pose_palm(motion, basis, side, palm, way, Vector3.UP)

func _floor_support(motion, basis: Basis, feet: Vector3, phase: float, sliding: bool, from_contact: Dictionary, blend: float) -> void:
	var weight := smoothstep(0.10, 0.48, phase) if sliding else 1.0 - smoothstep(0.22, 0.78, phase)
	for side: float in [-1.0, 1.0]:
		var palm: Array = motion.palm_surface(side)
		var shoulder: Vector3 = motion.experimental_shoulder(side)
		var support := feet + basis * Vector3(side * 0.36, 0.0, 0.68 if sliding else 0.42)
		support.y = feet.y + 0.045
		var reach: float = motion.experimental_arm_length(side) * 0.95
		support = shoulder + (support - shoulder).limit_length(reach)
		var target: Vector3 = palm[0].lerp(support, weight)
		target.y = maxf(target.y, feet.y + 0.045)
		var normal: Vector3 = palm[1].slerp(Vector3.DOWN, weight)
		var fingers: Vector3 = palm[2].slerp(basis.z, weight)
		if from_contact.has(side):
			var previous: Array = from_contact[side]
			target = (feet + basis * (previous[0] as Vector3)).lerp(target, blend)
			target.y = maxf(target.y, feet.y + 0.045)
			normal = (basis * (previous[1] as Vector3)).slerp(normal, blend)
			fingers = (basis * (previous[2] as Vector3)).slerp(fingers, blend)
		_pose_palm(motion, basis, side, target, normal, fingers)

func _block_palms(motion, basis: Basis, at: Vector3, recovery: float) -> void:
	var head := TOUCH.head_center(motion)
	var normal := block_direction(basis)
	var apart := 0.14
	var depth := sqrt(pow(BALL_RADIUS + TOUCH.SKIN, 2.0) - apart * apart)
	motion.stretch_limit = lerpf(REACH_STRETCH, POSE_STRETCH, recovery)
	for side: float in [-1.0, 1.0]:
		var contact := at - normal * depth + basis.x * side * apart
		var ready := head + basis * Vector3(side * 0.31, -0.35, 0.28)
		_pose_palm(motion, basis, side, contact.lerp(ready, recovery), normal, Vector3.UP)

static func block_direction(basis: Basis) -> Vector3:
	return (basis.z + Vector3.DOWN * 0.15).normalized()

## Relaxed ready hands that breathe and sway smoothly with the resting body.
func _ready_platform(motion, basis: Basis, feet: Vector3, t := 0.0, charging := false) -> void:
	var breath := (1.0 - cos(t * TAU / 3.1)) * 0.5
	var sway := sin(t * TAU / 3.6)
	motion.hand_wrap = {1.0: Vector2(0.38, 0.22), -1.0: Vector2(0.38, 0.22)}
	for side: float in [-1.0, 1.0]:
		var x := side * (0.19 + breath * 0.012) + sway * 0.022
		var y := (0.72 if charging else 0.80) + breath * 0.026 + sin(t * 1.1 + side * 0.4) * 0.006
		var z := (0.25 if charging else 0.34) + cos(t * TAU / 3.1) * 0.012
		var palm := feet + basis * Vector3(x, y, z)
		var normal := (Vector3.UP * 0.72 + basis.z * 0.48 - basis.x * side * 0.42).normalized()
		var fingers := (basis.z + Vector3.UP * (0.12 + breath * 0.05) - basis.x * side * 0.14).normalized()
		_pose_palm(motion, basis, side, palm, normal, fingers, Vector3(side * 1.0, -0.45, -0.35))

const ATTACK_PALM_TRAVEL := 0.28
## The set window: the ball's centre at least SET_WINDOW.z ahead of and
## SET_WINDOW.y above the head's centre, within SET_WINDOW.x to a side
## (athlete space, m). A ball outside it moves toward it by at most
## WINDOW_SHIFT (the drawn ball sits on the palms at the touch anyway).
const SET_WINDOW := Vector3(0.30, 0.26, 0.22)
const WINDOW_SHIFT := 0.24
## The set window's top (m above the head's centre): a ball still higher is
## waited for with the hands there, in front of the forehead, not straight up.
const SET_TOP := 0.50
## The hitting palm at the strike: this far from the hitting shoulder, as a
## share of the arm, along ATTACK_REACH (athlete space, +x = hitting side):
## high and a little in front, so the hand comes down onto the ball's top.
const ATTACK_REACH := Vector3(0.10, 0.86, 0.42)
const ATTACK_ARM_SHARE := 0.93
## Before the strike the palm waits above the ball (ATTACK_RAISE m up and
## ATTACK_BACK m back) and comes down onto it as the ball arrives.
const ATTACK_RAISE := 0.34
const ATTACK_BACK := 0.16
## Trunk pitch of a spike (radians, + = forward): arched back while the arm
## is cocked, folding forward through the strike.
const SPIKE_ARCH := -0.16
const SPIKE_CRUNCH := 0.24

## Where a set plays ball [param at] (world): moved toward the set window
## above and in front of the forehead, by at most [param max_shift] m.
static func set_point(motion, basis: Basis, at: Vector3, max_shift := WINDOW_SHIFT) -> Vector3:
	var head := TOUCH.head_center(motion)
	var local := basis.inverse() * (at - head)
	var wanted := Vector3(clampf(local.x, -SET_WINDOW.x, SET_WINDOW.x),
		clampf(local.y, SET_WINDOW.y, SET_TOP), maxf(local.z, SET_WINDOW.z))
	return at + (basis * (wanted - local)).limit_length(max_shift)

## The hitting palm on ball [param at] for a spike or a dump: on the ball's
## top, the ball moved toward the strike point (high, in front of the
## hitting shoulder) by at most WINDOW_SHIFT.
static func attack_palm(motion, basis: Basis, at: Vector3) -> Vector3:
	var way := attack_direction(basis)
	var shoulder: Vector3 = motion.experimental_shoulder(HIT_SIDE)
	var reach: float = motion.experimental_arm_length(HIT_SIDE) * ATTACK_ARM_SHARE
	var strike := shoulder + (basis * hit_x(ATTACK_REACH)).normalized() * reach
	var ball := strike + way * (BALL_RADIUS + TOUCH.SKIN)
	ball = at + (ball - at).limit_length(WINDOW_SHIFT)
	ball = TOUCH.clear_ball(motion, ball, BALL_RADIUS, basis.z)
	return ball - way * (BALL_RADIUS + TOUCH.SKIN)

## Downward attack direction also used when placing the ball against the palm.
static func attack_direction(basis: Basis) -> Vector3:
	return (Vector3.DOWN * 0.9 + basis.z * 0.35).normalized()

## Solve the palm surface, rather than the wrist, onto the contact point.
func _pose_palm(motion, basis: Basis, side: float, at: Vector3, normal: Vector3, fingers: Vector3, pole_local := Vector3.ZERO) -> void:
	motion.measured_palm = true
	motion.wrist_limit = 75.0
	var pole := basis * (pole_local if not pole_local.is_zero_approx() else Vector3(side, -0.15, -0.35))
	var wrist: Vector3 = at - motion.palm_offset(side, fingers, normal)
	for i in 4:
		motion.reach_experimental_arm(side, wrist, pole, fingers, normal)
		var palm: Vector3 = motion.palm_surface(side)[0]
		wrist += at - palm

## Serve preparation: the supporting hand cradles the bottom of the ball.
func hold_serve(motion, basis: Basis, ball: Vector3) -> void:
	motion.stretch_limit = POSE_STRETCH
	_pose_palm(motion, basis, -HIT_SIDE, ball + Vector3.DOWN * (BALL_RADIUS + TOUCH.SKIN), Vector3.UP, basis.z)
	TOUCH.keep_arms_out(motion, basis)

## The hand that held the ball follows the first part of the lift and then
## lowers for balance. The hitting arm winds up independently.
func _toss_arms(motion, basis: Basis, feet: Vector3, ball: Vector3, velocity: Vector3, time: float) -> void:
	var handoff := smoothstep(0.0, 0.13, time)
	var launch_height := clampf(ball.y - feet.y, 0.96, 1.34)
	var lift := feet + basis * Vector3(0.0, launch_height - BALL_RADIUS - TOUCH.SKIN, 0.53)
	var support := feet + basis * Vector3(-0.32, 0.83, 0.37)
	_pose_palm(motion, basis, -HIT_SIDE, lift.lerp(support, handoff), Vector3.UP, basis.z)
	var cocked := TOUCH.around_head(motion, basis * Vector3(HIT_SIDE * 0.95, 0.65, -0.35), 0.10)
	var hand := (feet + basis * Vector3(HIT_SIDE * 0.28, 0.79, 0.34)).lerp(cocked, smoothstep(0.0, 0.26, time))
	var aim := 0.0
	var way := attack_direction(basis)
	if velocity.y < 0.0:
		var safe := TOUCH.clear_ball(motion, ball, BALL_RADIUS, basis.z)
		var shoulder := TOUCH.head_center(motion) + basis * Vector3(HIT_SIDE * 0.22, -0.28, 0.0)
		aim = 1.0 - smoothstep(0.40, 0.90, shoulder.distance_to(safe))
		way = _serve_direction(motion, basis, safe)
		hand = hand.lerp(safe - way * (BALL_RADIUS + TOUCH.SKIN), aim)
		motion.stretch_limit = lerpf(POSE_STRETCH, REACH_STRETCH, aim)
	_pose_palm(motion, basis, HIT_SIDE, hand, basis.z.slerp(way, aim), Vector3.UP.lerp(basis.z, aim))

## Ready for a ball coming close: forearm platform for a low ball, hands up
## for a high one on the ground, the right hitting arm cocked in the air with
## the left support arm clearly out of the ball's line. Returns true when this
## function posed the arms.
func _ready_hands(s, motion, basis: Basis, ball: Vector3, ball_velocity: Vector3) -> bool:
	var b = s.body
	var state := _seat_state(s.id)
	var head := TOUCH.head_center(motion)
	var to_ball := ball - head
	var own_side: bool = signf(ball.z) == (1.0 if b.team == 0 else -1.0)
	var coming := ball_velocity.dot(-to_ball) > 0.0
	if not own_side or not coming:
		state.ready_mode = "none"
		return false
	# Within the playing reach: the hands go to the ball itself, the way the
	# touch will be played, so they are already on it at the contact.
	var t: Dictionary = TUNING.get_section("toque")
	var reach := float(t.alcance) * float(b.reach_scale) + (float(t.ataque_extra) if b.airborne else 0.0)
	var chest: Vector3 = b.chest()
	var prev_mode := String(state.get("ready_mode", "none"))
	if ball.distance_to(chest) <= reach + REACH_AHEAD:
		motion.stretch_limit = REACH_STRETCH
		var kind := KIND.BUMP
		if b.airborne:
			kind = KIND.SPIKE if ball.y - b.position.y >= float(t.ataque_altura) else KIND.DUMP
		elif s.get("holding_set") == true or (to_ball.y > (-0.08 if prev_mode == "set" else 0.06)):
			kind = KIND.SET
		state.reaching = ball
		state.reach_kind = kind
		if kind == KIND.SPIKE or kind == KIND.DUMP:
			state.ready_mode = "spike"
			# Bow-and-arrow cock high behind the right shoulder, then whip over
			# the top onto the ball as it arrives; the left support arm stays
			# off to the left for balance and pulls down to the waist before impact.
			var arrive := 1.0 - smoothstep(reach * 0.72, reach + REACH_AHEAD, ball.distance_to(chest))
			var whip := pow(arrive, 1.8)
			var cocked := TOUCH.around_head(motion, basis * hit_x(Vector3(0.82, 0.72, -0.52)), 0.14)
			var strike := attack_palm(motion, basis, ball)
			var way := attack_direction(basis)
			var palm_at := cocked.lerp(strike, whip)
			var normal := (basis * hit_x(Vector3(0.25, 0.15, 0.9))).normalized().slerp(way, whip)
			var fingers := (basis * hit_x(Vector3(0.25, 0.92, -0.25))).normalized().slerp(basis.z, whip).normalized()
			var pole := hit_x(Vector3(1.0, 0.55, -0.55)).lerp(hit_x(Vector3(0.85, 0.35, -0.35)), whip)
			_pose_palm(motion, basis, HIT_SIDE, palm_at, normal, fingers, pole)
			_spike_support_arm(motion, basis, ball, smoothstep(0.42, 0.96, arrive))
			state.arch = SPIKE_ARCH * (1.0 - whip * 0.35)
			state.spike_windup = 1.0 - whip * 0.45
			return true
		if kind == KIND.SET:
			state.ready_mode = "set"
			# Waiting for the ball: the hands in the set window, whatever its
			# height; the touch itself snaps the drawn ball onto them.
			_hands_at(motion, basis, set_point(motion, basis, ball, INF), kind)
			return true
		state.ready_mode = "bump"
		_hands_at(motion, basis, ball, kind)
		return true
	var limit := READY_EXIT_RANGE if prev_mode != "none" else READY_RANGE
	if to_ball.length() > limit:
		state.ready_mode = "none"
		return false
	if b.airborne:
		state.ready_mode = "spike"
		# Bow and arrow: the right elbow high and back, the hand cocked behind
		# the head; the left support arm balances out to the left side.
		var cocked := TOUCH.around_head(motion, basis * hit_x(Vector3(0.82, 0.72, -0.52)), 0.14)
		motion.reach_experimental_arm(HIT_SIDE, cocked, basis * hit_x(Vector3(1.0, 0.55, -0.55)),
			basis * hit_x(Vector3(0.25, 0.92, -0.25)), basis * hit_x(Vector3(0.25, 0.15, 0.9)))
		_spike_support_arm(motion, basis, ball, 0.0)
		state.arch = SPIKE_ARCH
		state.spike_windup = 1.0
		return true
	# Hysteresis around head height so hands never snap up/down when the ball
	# crosses eye level.
	var want_set: bool = s.get("holding_set") == true or (to_ball.y > (-0.10 if prev_mode == "set" else 0.08))
	if want_set:
		state.ready_mode = "set"
		for side in [-1.0, 1.0]:
			# Hands up in front of the forehead (not straight overhead).
			var wrist := TOUCH.overhead_wrist(motion, basis, side, 0.1, 0.0, 1.6)
			motion.reach_experimental_arm(side, wrist, basis * Vector3(side, -0.1, 0.5), Vector3.UP, basis * Vector3(0, 1.0, 1.1))
		return true
	state.ready_mode = "bump"
	for side in [-1.0, 1.0]:
		var wrist := node_point(basis, b.position, BUMP_HANDS, side)
		motion.reach_experimental_arm(side, wrist, basis * Vector3(side, -0.3, -0.2), basis * Vector3(0, -0.3, 1).normalized(), basis * Vector3(-side, 0.4, 0.0))
	return true

## Left support arm (-HIT_SIDE) during a right-handed spike:
## [param pull] = 0 holds it out to the left side and slightly up for aim and
## balance (never blocking the ball); [param pull] = 1 pulls it down beside the
## left rib/hip to drive torso torque and keep the ball completely clear for
## the right hand's strike.
func _spike_support_arm(motion, basis: Basis, ball: Vector3, pull: float) -> void:
	var shoulder: Vector3 = motion.experimental_shoulder(-HIT_SIDE)
	var arm_len: float = motion.experimental_arm_length(-HIT_SIDE)
	var to_ball := shoulder.direction_to(ball)
	var guide_dir := (to_ball * 0.45 + basis * hit_x(Vector3(-0.75, 0.42, 0.55))).normalized()
	guide_dir.y = clampf(guide_dir.y, 0.12, 0.55)
	var guide := shoulder + guide_dir.normalized() * (arm_len * 0.68)
	var tucked := shoulder + basis * hit_x(Vector3(-0.18, -0.34, 0.14)) * (arm_len / 0.55)
	var wrist := guide.lerp(tucked, pull)
	var pole := basis * hit_x(Vector3(-1.0, -0.45, -0.30))
	var fingers := guide_dir.slerp((basis * hit_x(Vector3(-0.2, -0.5, 0.85))).normalized(), pull).normalized()
	var palm := (basis * hit_x(Vector3(0.6, -0.3, 0.6))).normalized()
	motion.reach_experimental_arm(-HIT_SIDE, wrist, pole, fingers, palm)

static func node_point(basis: Basis, origin: Vector3, local: Vector3, side: float) -> Vector3:
	return origin + basis * Vector3(side * local.x, local.y, local.z)

## Palms that meet the ball on a touch of [param kind] (> 0 = ".R").
static func touch_sides(kind: int) -> Array:
	return [HIT_SIDE] if kind == KIND.SPIKE or kind == KIND.DUMP else [-1.0, 1.0]

## Stride transitions (basketball _transitions): a hard stop plants a
## braking step, a start from standing pushes off at once, a sharp turn at
## speed plants the outside foot. Returns the curving acceleration (+ left).
func _transitions(st: Dictionary, flat: Vector3, grounded: bool, dt: float) -> float:
	var tuning := court_stride()
	var gait: GAIT = st.gait
	var speed := flat.length()
	var before: Vector3 = st.last_flat
	st.last_flat = flat
	var speed_before := before.length()
	var step := maxf(dt, 0.001)
	if grounded and speed_before > float(tuning.get("frenagem_de", 1.8)) \
			and (speed_before - speed) / step > float(tuning.get("frenagem_desaceleracao", 8.0)) and speed < speed_before * 0.85:
		if gait.brake < 0.5:
			st.brake_speed = speed_before
			gait.brake_dir = before / speed_before
		gait.brake = 1.0
	else:
		gait.brake = maxf(0.0, gait.brake - dt / float(tuning.get("frenagem_tempo", 0.3)))
	gait.brake_reach = speed / MOVE_EASE
	if speed_before < 0.3 and speed >= 0.3 and float(st.share) < 0.1:
		gait.start = 1.0
		gait.phase = GAIT.stance_share(tuning, speed)
	else:
		gait.start = maxf(0.0, gait.start - dt / float(tuning.get("arranque_tempo", 0.35)))
	var corner := 0.0
	if speed > 0.5 and speed_before > 0.5:
		var rate := wrapf(atan2(-flat.x, -flat.z) - atan2(-before.x, -before.z), -PI, PI) / step
		corner = speed * rate
		if grounded and speed > float(tuning.get("corte_de", 2.0)) and absf(rate) > float(tuning.get("corte_giro", 5.0)):
			gait.cut = signf(rate)
	gait.cut = move_toward(gait.cut, 0.0, dt / float(tuning.get("corte_tempo", 0.25)))
	return corner

## Hands the stride to the avatar while stepping (basketball _drive_stride).
func _drive_stride(st: Dictionary, motion, gait: GAIT, node: Node3D, on_floor: bool, stepping: bool, flat: Vector3, face: Vector3, dt: float) -> void:
	var tuning := court_stride()
	var pivot := smoothstep(PIVOT_FROM * 0.8, PIVOT_FULL, float(st.turn_rate))
	var wanted := maxf(maxf(GAIT.weight(tuning, flat.length()), pivot) if stepping else 0.0, gait.brake)
	gait.rest_feet = motion.pose_ankles
	var stopping := pivot <= 0.0
	gait.settle = (1.0 - smoothstep(0.3, 1.2, flat.length())) * (1.0 - gait.brake) if stopping else 0.0
	var settling := float(st.settle)
	settling = settling + dt if stopping and wanted < 1.0 and not gait.settled and float(st.share) > 0.0 else 0.0
	st.settle = settling
	if settling > 0.0 and settling < STOP_STEPS_MAX:
		wanted = 1.0
	var was := float(st.share)
	var rate := float(tuning.get("passada_entrar", 30.0)) if wanted > was else float(tuning.get("passada_sair", 10.0))
	var share := lerpf(was, wanted, 1.0 - exp(-rate * dt)) if on_floor else 0.0
	if share < 0.02 and wanted <= 0.0:
		share = 0.0
	st.share = share
	if share <= 0.0 or motion.experimental_skeleton == null:
		gait.release()
		motion.gait_weight = 0.0
		motion.gait_slide = 0.0
		return
	if float(st.ankle) < 0.0:
		var skeleton: Skeleton3D = motion.experimental_skeleton
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone("Foot.R")).origin
		st.ankle = (skeleton.global_transform * rest).y - node.global_position.y
	var forward := Vector3(face.x, 0.0, face.z).normalized()
	var right := forward.cross(Vector3.UP)
	var feet: Dictionary = gait.feet(tuning, node.global_position, right, flat, float(st.ankle))
	motion.gait_bounce = float(feet.bounce)
	feet.erase("bounce")
	motion.gait_feet = feet
	motion.gait_knees = forward
	motion.gait_right = right
	motion.gait_slide = maxf(gait.slide_weight, gait.backpedal_weight)
	motion.gait_knees_out = gait.slide_weight * 0.6
	motion.gait_weight = share
