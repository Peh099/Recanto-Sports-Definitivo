extends RefCounted

const GAIT_MESH := preload("res://game/avatar/athlete_gait_mesh.gd")
const ARM_LENGTHEN := preload("res://game/avatar/arm_lengthen.gd")
const BUILD := preload("res://game/avatar/athlete_build.gd")
const DATA := preload("res://game/avatar/movimentos_recanto.res")
## Football clips authored in code (fut_*), merged into the same library.
const FOOTBALL := preload("res://game/avatar/movimentos_futebol.gd")
const GOLF := preload("res://game/avatar/movimentos_golfe.gd")
const POINTS := 16
const BODY_SCALE := 0.55
const LOOPS := ["idle", "idle_alt", "jog", "sprint", "run_back", "strafe_fwd", "strafe_left", "strafe_right", "charge",
	"fut_comemora_aviao", "fut_comemora_soco"]
const PUMP_CLIPS := ["jog", "sprint", "sprint_start", "run_back", "strafe_fwd", "strafe_left", "strafe_right"]
# Degrees. The source clips fold shins flat against thighs and lock elbows straight.
const KNEE_LIMIT := Vector2(1.5, 146.0)
const ELBOW_LIMIT := Vector2(16.0, 150.0)
const RUN_LEAN_MAX := 0.96 # radians
const LIMB_BONES := [3, 4, 6, 7, 9, 10, 13, 14]

static var _cleaned := {}

var _avatar: Node3D
var experimental_skeleton: Skeleton3D
var _bind := {}
var _clips: Dictionary = _cleaned_clips()
var _rest: PackedVector3Array = DATA.get_meta("rest")
var _pose: PackedVector3Array
var _clip := ""
## Height above the floor the current frame asks for (authored jumps and dives).
var _air := 0.0
var right_ankle_offset := Vector3.ZERO
var right_ankle_pitch := 0.0
var _time := 0.0
var _body := Transform3D.IDENTITY
var _height := 0.0
var stride := Vector2(-1.0, 0.0)
var _stride_direction := Vector2(0.0, 1.0)
var _gait_mesh: GAIT_MESH
var _basketball_stance_weight := 0.0
var _basketball_lead_side := 1.0
var _stance_depth := 1.0
## Extra half width of the stance's feet (avatar units) and how much of the
## usual forward hinge of the trunk it keeps (0 upright .. 1).
var _stance_width := 0.0
var _stance_hinge := 1.0
## Cartoon arm stretch for moves the chibi arm cannot reach (basketball shot):
## the most an arm may lengthen (1 = never) and how bent the elbow stays while
## stretched (reach as a fraction of the stretched arm length). Both are on
## top of the model's own arm length (arm_length_scale()).
var stretch_limit := 1.0
var arm_length_override := -1.0
## While true, reach_experimental_arm keeps each arm's current stretch (the
## body physics re-solves an arm without changing its length).
var freeze_stretch := false
## Head tilt back about the neck (radians, 0 = upright, positive = chin up and
## head back), e.g. under the ball at a jump shot's set point. Eased per pose call.
var head_tilt := 0.0
var _head_tilt_now := 0.0
var _head_tilt_start := 0.0
const HEAD_TILT_EASE := 0.25
const HEAD_TILT_RATE := 17.0
const HEAD_TURN_RATE := 8.5
## Head turn left/right about the neck (radians, + = toward the avatar's +x),
## e.g. to follow the ball. Eased per frame; consumed at the end of _apply().
var head_turn := 0.0
var _head_turn_now := 0.0
var _head_turn_start := 0.0
## Axial kinetic-chain torsion channels (radians, reset at end of _apply()):
## pelvis -> lumbar/thoracic spine -> upper chest (X-factor separation).
var hips_yaw := 0.0
var spine_yaw := 0.0
var chest_yaw := 0.0
var _last_delta := 1.0 / 60.0
## How alive a standing pose is (0..1, reset by animate()): the weight shifts
## slowly from foot to foot (the hips sway over the standing leg) and the
## chest breathes. A real player is never still.
var alive := 0.0
## Knee pump of a dribble in place (0..1, reset by animate()): the athlete
## sinks a little as the hand pushes the ball down.
var dribble_bob := 0.0
## Weight shift and breathing periods (seconds) and sizes (meters, radians).
const SWAY_PERIOD := 3.6
const SWAY_SHIFT := 0.018
const SWAY_LEAN := 0.03
const BREATH_PERIOD := 3.1
const BREATH_RISE := 0.005
const BREATH_CHEST := 0.035
const DRIBBLE_SINK := 0.024
var _life_time := 0.0
var _breath_now := 0.0
## World-space stride from the court (game/basketball/gait.gd), set before
## each animate() and used once: how much it drives the legs (0..1), the
## ankle target and toe pitch per side (> 0 = ".R"), the way the knees point
## (world) and the hips' bounce (meters).
var gait_weight := 0.0
var gait_feet := {}
var gait_knees := Vector3.ZERO
## The athlete's right (world, flat) and how far the knees turn out toward
## their own side (0..1, sliding sideways), so they never meet.
var gait_right := Vector3.ZERO
var gait_knees_out := 0.0
var gait_bounce := 0.0
## Where this frame's pose (before the court's stride) puts each ankle
## (side -> world): the stride steps there to stop and steps off from there.
var pose_ankles := {}
## How much the stride is a defensive slide (0..1, set before animate() with
## the stride): hips low and level, trunk square, arms out and quiet instead
## of pumping.
var gait_slide := 0.0
## Running with the hips turned away from the facing (radians, set before
## animate(), kept): the head turns back by this much to keep eyes on the play.
var hip_look := 0.0
## Defensive slide posture: hips this much lower (avatar units), trunk this
## far forward (radians), upper arms this far out from the sides (radians).
const SLIDE_SINK := 0.075
const SLIDE_LEAN := 0.2
const SLIDE_ARM_SPREAD := 0.55
## Extra forward lean of the trunk (radians, + = forward; set before
## animate(), kept): into a start, back against a stop.
var lean := 0.0
## Stride style (set before animate(), kept; the defaults are the stride the
## other sports use). A sport may ask for a more human trunk:
## [member trunk_twist_scale] scales the shoulders' counter-rotation against
## each step; [member pelvis_swing] (radians) turns the pelvis with the
## swinging leg, opposite the shoulders; [member trunk_roll] (radians) bends
## the trunk over the supporting leg; [member run_lean_extra] (radians) leans
## a full run further forward; [member arm_swing_scale] scales how far the
## arms drive. [member walk_blend] (0..1, for this frame) turns a slow stride
## into a walk: taller hips, upright trunk, nearly straight elbows.
var trunk_twist_scale := 1.0
var pelvis_swing := 0.0
var pelvis_roll := 0.0
var hip_shift := 0.0
var trunk_roll := 0.0
var trunk_bob := 0.0
var run_lean_extra := 0.0
var arm_swing_scale := 1.0
var walk_blend := 0.0
## Smoothly return Hand.L / Hand.R toward neutral when not driven by IK.
var ease_wrists := false
## Pelvis turn, roll and lateral shift of this frame (radians / avatar units).
var _gait_pelvis := 0.0
var _gait_pelvis_roll := 0.0
var _hip_shift_now := 0.0
## Changes of pose (standing to stance, stopping, a defense toggled) ease in
## at this rate (1/s) instead of jumping: the hips' height, the trunk and the
## legs' angles move toward the new pose over about 1/POSE_EASE_RATE s.
const POSE_EASE_RATE := 16.0
## Per eased part (bone name, or "lift"), its value at the end of the last
## frame, the same at the start of this frame, and this frame's ease share.
var _eased := {}
var _eased_from := {}
var _ease := 1.0
## World meters per unit of the avatar space this script poses in.
const AVATAR_TO_WORLD := 0.82
## At gait_knees_out 1, the knees point this much toward their own side.
const KNEES_OUT := 0.8
var stretch_fold := 0.97
## Easing per pose call toward the wanted stretch, so it grows and relaxes smoothly.
const STRETCH_EASE := 0.3
const STRETCH_RATE := 21.0
## Most the hand may turn away from the forearm (degrees); the jump shot opens
## it so the guide hand can face the ball and the shooting wrist can snap.
var wrist_limit := 32.0
## Twist the forearm so the palm faces where the pose asks (jump shot only;
## other moves keep the solver's untwisted forearm).
var forearm_roll := false
var continuous_forearm_twist := false
var forearm_twist_step := INF
const FOREARM_ROLL_MAX := 110.0
## Most a forearm turns about itself (pronation / supination) when the hand
## is oriented by its measured frame (degrees).
const FOREARM_TWIST_MAX := 100.0
## Measured frame of the right hand of atleta_corpo.scn, in the Hand.R bone's
## bind space (identity rest basis, so also skeleton space); the left hand is
## the mirror in x. HAND_FINGERS points from the wrist to the fingertips,
## HAND_ACROSS across the palm toward the thumb, HAND_BACK out of the back of
## the hand (the palm faces -HAND_BACK). tools/adicionar_dedos_atleta.gd uses
## the same frame to place the finger bones.
const HAND_FINGERS := Vector3(0.849097, -0.527861, 0.019911)
const HAND_ACROSS := Vector3(-0.05325, -0.048032, 0.997425)
const HAND_BACK := Vector3(0.525546, 0.847971, 0.068892)
## Middle of the palm surface in the same space (meters, model scale): this
## far along the fingers, across the palm and out of the back of the hand.
const PALM_ALONG := 0.035
const PALM_ACROSS := -0.034
const PALM_DEPTH := -0.002
const HAND_PALM := HAND_FINGERS * PALM_ALONG + HAND_ACROSS * PALM_ACROSS + HAND_BACK * PALM_DEPTH
## Finger bones added by tools/adicionar_dedos_atleta.gd (knuckles, middle
## joints, thumb), children of Hand.<side>.
const FINGER_BONES := ["Fingers1", "Fingers2", "Thumb"]
## Orient the hand by its measured frame (HAND_*): [param fingers] and
## [param palm] given to reach_experimental_arm are then the real finger
## direction and the direction the palm faces. Off by default, because other
## moves were tuned against the older approximate frame.
var measured_palm := false
## Tennis measures the wrist from a straight metacarpal/forearm frame,
## rather than the sculpt's angled bind hand. Opt-in for existing sports.
var anatomical_wrist := false
## Curl per side (> 0 = ".R"): x = fingers (radians, split over the knuckles
## and the middle joints), y = thumb toward the palm. Reset by animate().
var hand_wrap := {1.0: Vector2.ZERO, -1.0: Vector2.ZERO}
## Share of the finger curl taken by the knuckles (the rest by the middle joints).
const KNUCKLE_SHARE := 0.55
## Last forearm roll applied per bone, in degrees (diagnostics).
var last_roll := {}
var _stretch := {}
var _thigh_dirs: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var _gait_pump := false
var _gait_run := 0.45
## Cartoon squash-and-stretch factor on the Hips bone (1 = neutral; >1 stretch,
## <1 squash) and smoothed floor-clearance lift to avoid 1-frame vertical pops.
var _squash_now := 1.0
var _floor_lift_now := 0.0
var _bone_cache := {}
var _bone_cache_rig_id := 0

func _bone(bone_name: String) -> int:
	if experimental_skeleton == null:
		return -1
	var rid := experimental_skeleton.get_instance_id()
	if rid != _bone_cache_rig_id:
		_bone_cache.clear()
		_bone_cache_rig_id = rid
	if _bone_cache.has(bone_name):
		return int(_bone_cache[bone_name])
	var idx := experimental_skeleton.find_bone(bone_name)
	_bone_cache[bone_name] = idx
	return idx

static func _cleaned_clips() -> Dictionary:
	if _cleaned.is_empty():
		var source: Dictionary = DATA.get_meta("clips")
		for name in source:
			var clip: Dictionary = source[name]
			_cleaned[name] = {"length": clip.length, "frames": _drop_stray_start(clip.frames)}
		_cleaned.merge(FOOTBALL.clips(DATA.get_meta("rest")))
		_cleaned.merge(GOLF.clips(DATA.get_meta("rest")))
	return _cleaned

# The first keys of many clips are a bind pose that snaps to the real motion within a few frames.
static func _drop_stray_start(frames: PackedVector3Array) -> PackedVector3Array:
	var count := frames.size() / POINTS
	var result := frames.duplicate()
	var peak := 0.0
	for last in range(0, mini(6, count - 3)):
		var jump := _limb_step(result, last)
		if peak >= 55.0 and jump < 25.0 and jump <= peak * 0.3:
			for frame in last:
				for point in POINTS:
					result[frame * POINTS + point] = result[last * POINTS + point]
			break
		peak = maxf(peak, jump)
	return result

static func _limb_step(frames: PackedVector3Array, frame: int) -> float:
	var turned := 0.0
	for bone: int in LIMB_BONES:
		var before: int = frame * POINTS + bone
		var after: int = (frame + 1) * POINTS + bone
		turned = maxf(turned, rad_to_deg((frames[before] - frames[before - 1]).angle_to(frames[after] - frames[after - 1])))
	return turned

func _init(avatar: Node3D) -> void:
	_avatar = avatar

## Size of the athlete's head relative to the sculpted model (project setting
## recanto/avatar/escala_cabeca). Scaling the Head bone shrinks the head and
## everything bound to it together: face (drawn on the head skin), hair cuts,
## hats, glasses and earrings.
static func head_scale() -> float:
	return float(ProjectSettings.get_setting("recanto/avatar/escala_cabeca", 0.65))

## The head scales about the base of the neck, so a smaller head would sink
## its chin into the collar: it rides this much higher (skeleton units, along
## the neck), NECK_LIFT at NECK_LIFT_FROM scale plus NECK_LIFT_PER_SHRINK for
## each unit of scale below that. The weighted neck stretches along.
const NECK_LIFT := 0.014
## Extra neck of the athletic build (athlete_build.gd).
const NECK_ATHLETIC := 0.014
const NECK_LIFT_FROM := 0.75
const NECK_LIFT_PER_SHRINK := 0.08
## Skeleton units to world meters (avatar 0.82 x model 1.72).
const SKELETON_TO_WORLD := 0.82 * 1.72

## How far the head rides up the neck at the current head scale (skeleton units).
static func neck_lift() -> float:
	return NECK_LIFT + NECK_ATHLETIC * BUILD.amount() + NECK_LIFT_PER_SHRINK * maxf(0.0, NECK_LIFT_FROM - head_scale())

## Length of the athlete's arms relative to the sculpted model (project
## setting recanto/avatar/comprimento_braco). The sculpted chibi arm is short
## (shoulder to wrist 0.22 skeleton units against 0.30 for the leg), so every
## reach had to stretch it; a longer resting arm keeps the stretch for the
## cartoon moments only.
static func arm_length_scale() -> float:
	return maxf(1.0, float(ProjectSettings.get_setting("recanto/avatar/comprimento_braco", 1.0)))

## Arm length (relative to the sculpt) every sport's reaches were tuned with.
const REACH_TUNED := 1.45
## Share of that extra reach allowed now (0: the arm keeps its resting length,
## e.g. a hand that only hangs by the side).
var reach_keep := 1.0

## How much the resting arm may lengthen to keep that reach: the athletic
## build's arm is shorter at rest, and only a target past it draws it out.
func kept_reach() -> float:
	return lerpf(1.0, maxf(1.0, REACH_TUNED / (arm_length_scale() * current_arm_length_scale())), reach_keep)

## The imported body's weighted neck stretches with the head offset. Headwear
## and facial features still follow the same Head bone. The arms take their
## length (arm_length_scale()).
## The model's arms are baked to arm_length_scale() at attach
## (arm_lengthen.gd), so this is what is left to apply with the joints: 1
## on a baked athlete, the whole factor on one that was not baked.
func current_arm_length_scale() -> float:
	var total := arm_length_override if arm_length_override > 0.0 else arm_length_scale()
	return total / ARM_LENGTHEN.baked(experimental_skeleton)

func apply_head_proportions() -> void:
	if experimental_skeleton == null:
		return
	_stretch.clear()
	for suffix in [".R", ".L"]:
		_place_arm_joints(suffix, 1.0)
	var bone := experimental_skeleton.find_bone("Head")
	if bone >= 0:
		experimental_skeleton.set_bone_pose_scale(bone, Vector3.ONE * head_scale())
		if _avatar.has_meta("reference_model"):
			var parent := experimental_skeleton.get_bone_parent(bone)
			if parent >= 0:
				var rig_up := experimental_skeleton.global_basis.orthonormalized().inverse() * _avatar.global_basis.y.normalized()
				var parent_up := experimental_skeleton.get_bone_global_rest(parent).basis.inverse() * rig_up
				var rest := experimental_skeleton.get_bone_rest(bone).origin
				experimental_skeleton.set_bone_pose_position(bone, rest + parent_up.normalized() * neck_lift())
				_sync_neck_support()

static func names() -> PackedStringArray:
	var result := PackedStringArray(_cleaned_clips().keys())
	result.sort()
	return result

func set_gait_appearance(skin: Color, shorts: Color) -> void:
	if _gait_mesh == null:
		_gait_mesh = GAIT_MESH.new(_avatar)
	_gait_mesh.recolor(skin, shorts)

func reset_bind() -> void:
	for part in _bind:
		if is_instance_valid(part):
			part.transform = _bind[part]
	_bind.clear()
	_eased.clear()
	_eased_from.clear()
	_squash_now = 1.0
	_floor_lift_now = 0.0
	if experimental_skeleton != null:
		experimental_skeleton.reset_bone_poses()
		apply_head_proportions()
	_body = Transform3D.IDENTITY
	_avatar.set_meta("motion_body", _body)

func bind(height: float) -> void:
	_height = height
	if experimental_skeleton != null:
		return
	# Only move full subtrees. Head features and equipment retain their local fit.
	var source: Node3D
	for child in _avatar.get_children():
		if child is Node3D and String(child.name).begins_with("Atleta"):
			source = child
			break
	if source == null:
		source = _avatar
	for part in source.get_children():
		if part is Node3D and (_gait_mesh == null or not _gait_mesh.owns(part)):
			_bind[part] = part.transform
	var gear := _avatar.get_node_or_null("Acessorios") as Node3D
	if gear != null:
		_bind[gear] = gear.transform

## Authored length (seconds) of [param clip], 0 when the library lacks it.
func clip_length(clip: String) -> float:
	return float(_clips[clip].length) if _clips.has(clip) else 0.0

func loop_phase(clip: String) -> float:
	var length := clip_length(clip)
	return fposmod(_time / length, 1.0) if _clip == clip and length > 0.0 else -1.0

## Play a grounded action from the sport's clock. Blend into the clip at
## the start, then sample its authored phase directly at and after contact.
func animate_action(clip: String, delta: float, phase: float, contact: float) -> void:
	var lock := smoothstep(0.0, contact, phase) if contact > 0.0 else 0.0
	animate(clip, delta, 1.0, false, phase, true, Vector2(-1.0, 0.0), false, Vector2(0.0, 1.0), lock)

func animate(clip: String, delta: float, pace := 1.0, repeat := false, phase := -1.0, grounded := false, cycle := Vector2(-1.0, 0.0), contact_gait := false, stride_direction := Vector2(0.0, 1.0), phase_lock := 0.0) -> void:
	_basketball_stance_weight = 0.0
	_life_time += delta
	_last_delta = delta
	_head_tilt_start = _head_tilt_now
	_head_turn_start = _head_turn_now
	_eased_from.assign(_eased)
	_ease = 1.0 - exp(-POSE_EASE_RATE * delta) if delta > 0.0 else 1.0
	# The court's stride sets the legs and the bounce itself (gait_weight is set
	# before animate()): easing would only blunt the steps.
	_ease = lerpf(_ease, 1.0, clampf(gait_weight, 0.0, 1.0))
	_ease = lerpf(_ease, 1.0, phase_lock)
	hand_wrap = {1.0: Vector2.ZERO, -1.0: Vector2.ZERO}
	if experimental_skeleton != null:
		_apply_hand_wrap(1.0)
		_apply_hand_wrap(-1.0)
	if not _clips.has(clip):
		clip = "idle"
	var changed := clip != _clip
	if changed:
		_clip = clip
		_time = 0.0
	var source: Dictionary = _clips[clip]
	var length: float = source.length
	_time += delta * pace
	var progress := phase if phase >= 0.0 else _time / length
	progress = fposmod(progress, 1.0) if repeat or clip in LOOPS else clampf(progress, 0.0, 1.0)
	var frames: PackedVector3Array = source.frames
	var frame := progress * (float(frames.size()) / POINTS - 1.0)
	var first := floori(frame) * POINTS
	var last := mini(first + POINTS, frames.size() - POINTS)
	var blend := 1.0 - exp(-18.0 * delta) if delta > 0.0 else 1.0
	blend = lerpf(blend, 1.0, phase_lock)
	if _pose.is_empty():
		_pose = _rest.duplicate()
		blend = 1.0
	for i in POINTS:
		_pose[i] = _pose[i].lerp(frames[first + i].lerp(frames[last + i], frame - floorf(frame)), blend)
	var air: PackedFloat32Array = source.get("air", PackedFloat32Array())
	var target_air := 0.0
	if not air.is_empty():
		var at := progress * float(air.size() - 1)
		target_air = lerpf(air[floori(at)], air[mini(floori(at) + 1, air.size() - 1)], at - floorf(at))
	_air = lerpf(_air, target_air, blend)
	_stride_direction = _stride_direction.lerp(stride_direction, blend) if contact_gait else stride_direction
	stride = cycle if contact_gait else Vector2(-1.0, 0.0)
	_apply(grounded, cycle, contact_gait)

## Athletic ready stance: knees bent, hips back, weight forward.
## [param lead_side] picks the foot in front (±1); 0 keeps both feet level
## (tennis ready position). [param depth] scales how low the athlete sits,
## [param width] widens the feet (avatar units, each side) and [param hinge]
## scales the trunk's forward hinge (a defender stays upright: 0.4).
func apply_basketball_stance(weight: float, lead_side := 1.0, depth := 1.0, width := 0.0, hinge := 1.0) -> void:
	_stance_width = maxf(width, 0.0)
	_stance_hinge = clampf(hinge, 0.0, 1.0)
	_basketball_stance_weight = clampf(weight, 0.0, 1.0)
	_basketball_lead_side = 0.0 if lead_side == 0.0 else (-1.0 if lead_side < 0.0 else 1.0)
	_stance_depth = clampf(depth, 0.5, 2.5)
	_apply(true, Vector2(-1.0, 0.0), false)

func _apply(grounded: bool, stride: Vector2, contact_gait: bool) -> void:
	_gait_pump = contact_gait or (_clip in PUMP_CLIPS and _basketball_stance_weight <= 0.0)
	_gait_run = stride.y if contact_gait else (1.0 if _clip.begins_with("sprint") else 0.45)
	var spine_delta := (_pose[0] - _rest[0]) * BODY_SCALE
	var hip := Vector3(0, 0.77 + _height * 0.14, 0)
	var torso_axis := (_pose[1] - _pose[0]).normalized()
	var clip_lean := torso_axis.angle_to(Vector3.UP)
	# A runner never folds the trunk flat; the start crouch otherwise drives the head into the floor.
	if _clip in PUMP_CLIPS and clip_lean > RUN_LEAN_MAX:
		torso_axis = Vector3.UP.slerp(torso_axis, RUN_LEAN_MAX / clip_lean)
	var torso := Basis(Quaternion(Vector3.UP, torso_axis))
	var lateral := smoothstep(0.28, 0.90, absf(_stride_direction.x)) if contact_gait else 0.0
	_breath_now = 0.0
	_gait_pelvis = 0.0
	_gait_pelvis_roll = 0.0
	_hip_shift_now = 0.0
	if contact_gait:
		var run := stride.y
		var walk := clampf(walk_blend, 0.0, 1.0) * (1.0 - run)
		var cycle := stride.x * TAU
		var load := (1.0 - cos(cycle * 2.0)) * 0.5
		spine_delta = Vector3(-cos(cycle) * lerpf(0.020, 0.014, run),
			lerpf(-0.070, -0.105, run) + load * lerpf(0.030, 0.048, run), 0)
		if gait_weight > 0.0:
			# The court's stride sets the bounce (low at mid-stance, high in the flight).
			spine_delta.y = lerpf(spine_delta.y, lerpf(-0.060, -0.085, run) + gait_bounce / AVATAR_TO_WORLD, gait_weight)
		# A walk carries the hips tall over nearly straight legs.
		spine_delta.y = lerpf(spine_delta.y, -0.022 + load * 0.012, walk)
		# Lean into the run while the shoulders counter-rotate against each stride;
		# sliding, the trunk stays square and leans forward over low, level hips.
		var slide := clampf(gait_slide, 0.0, 1.0) * gait_weight
		var square := (1.0 - slide) * (1.0 - lateral)
		var forward := lerpf(lerpf(0.045, 0.155, run) + run_lean_extra * run * run, 0.03, walk)
		var bob_pitch := cos(cycle * 2.0) * trunk_bob * lerpf(0.65, 1.0, run) * square
		torso = Basis(Vector3.UP, -cos(cycle) * lerpf(0.075, 0.135, run) * trunk_twist_scale * (1.0 - slide)) \
			* Basis(Vector3.RIGHT, lerpf(forward + bob_pitch, SLIDE_LEAN, slide))
		# The trunk rides over the supporting leg (side 0, +x, carries the
		# weight while sin(cycle) > 0) and the pelvis turns and tilts with the stride.
		torso = Basis(Vector3.BACK, -sin(cycle) * trunk_roll * lerpf(1.0, 0.65, run) * square) * torso
		_gait_pelvis = cos(cycle) * pelvis_swing * lerpf(0.80, 1.0, run) * square
		_gait_pelvis_roll = sin(cycle) * pelvis_roll * lerpf(1.0, 0.80, run) * square
		_hip_shift_now = sin(cycle) * hip_shift * lerpf(1.0, 0.65, run) * square
		spine_delta.x += _stride_direction.x * lateral * 0.02 * (1.0 - slide)
		spine_delta.y -= lateral * 0.042 * (1.0 - slide) + SLIDE_SINK * slide
		torso = Basis(Vector3.RIGHT, clip_lean + lean) * torso
	elif _basketball_stance_weight > 0.0:
		var stance := _basketball_stance_weight
		spine_delta = Vector3(0.0, -0.045 * stance * _stance_depth, 0.0)
		# Triple-threat posture: soft hip hinge, upright spine, relaxed shoulders.
		torso = Basis(Vector3.UP, 0.025 * stance) * Basis(Vector3.RIGHT, 0.12 * stance * minf(_stance_depth, 1.6) * _stance_hinge)
		# Never still: the hips sway over one foot then the other, the chest
		# rises with each breath, and a dribble in place pumps the knees.
		var sway := sin(_life_time * TAU / SWAY_PERIOD) * alive
		_breath_now = (1.0 - cos(_life_time * TAU / BREATH_PERIOD)) * 0.5 * alive
		spine_delta += Vector3(sway * SWAY_SHIFT, _breath_now * BREATH_RISE - dribble_bob * DRIBBLE_SINK, 0.0)
		torso = Basis(Vector3.BACK, -sway * SWAY_LEAN) * torso
		torso = Basis(Vector3.RIGHT, clip_lean + lean) * torso
	elif alive > 0.0:
		var sway := sin(_life_time * TAU / SWAY_PERIOD) * alive
		_breath_now = (1.0 - cos(_life_time * TAU / BREATH_PERIOD)) * 0.5 * alive
		spine_delta += Vector3(sway * SWAY_SHIFT * 0.6, _breath_now * BREATH_RISE, 0.0)
		torso = Basis(Vector3.BACK, -sway * SWAY_LEAN * 0.6) * torso
		if hip_shift > 0.0:
			_hip_shift_now = sway * hip_shift * 0.65
		if pelvis_roll > 0.0:
			_gait_pelvis_roll = sway * pelvis_roll * 0.42
			torso = Basis(Vector3.UP, sin(_life_time * TAU / (SWAY_PERIOD * 1.45)) * 0.032 * alive) * torso
	_body = _around(hip, torso, spine_delta)
	var thighs: Array[Transform3D] = []
	var shins: Array[Transform3D] = []
	var shoes: Array[Transform3D] = []
	var lowest := INF
	var gait_joints: Array[Vector3] = []
	for side in range(2):
		var index := 8 + side * 4
		var sign_side := 1.0 if side == 0 else -1.0
		var top := hip + Vector3(sign_side * 0.112, 0.0, 0.0)
		var knee := Vector3(sign_side * 0.133, (0.53 if contact_gait else 0.63) + _height * 0.10, 0)
		var ankle := Vector3(sign_side * 0.149, 0.18, 0)
		var top_pose := top + spine_delta + (_pose[index] - _rest[index] - (_pose[0] - _rest[0])) * BODY_SCALE
		var thigh_axis := (_pose[index + 1] - _pose[index]).normalized()
		var shin_axis := (_pose[index + 2] - _pose[index + 1]).normalized()
		var gait_foot := Basis.IDENTITY
		if contact_gait:
			top_pose = top + spine_delta
		elif _basketball_stance_weight > 0.0:
			var stance := _basketball_stance_weight
			var lead := sign_side == _basketball_lead_side
			top_pose = top + spine_delta
			var foot_forward := 0.155 if lead else -0.085
			if _basketball_lead_side == 0.0:
				foot_forward = 0.03
			var stance_target := Vector3(ankle.x + sign_side * (0.045 * _stance_depth + _stance_width) * stance, ankle.y, foot_forward * stance)
			var stance_chain := _leg_chain(top_pose, stance_target, top.distance_to(knee), knee.distance_to(ankle))
			thigh_axis = top_pose.direction_to(stance_chain[0])
			shin_axis = stance_chain[0].direction_to(stance_chain[1])
			gait_foot = Basis(Vector3.RIGHT, deg_to_rad(-4.0 if lead else 3.0) * stance)
		if stride.x >= 0.0:
			var phase := fposmod(stride.x + side * 0.5, 1.0)
			var swing := phase >= 0.55
			var progress := (phase - 0.55) / 0.45 if swing else phase / 0.55
			var reach := lerpf(-0.44, 0.44, smoothstep(0.0, 1.0, progress)) if swing else lerpf(0.44, -0.44, progress)
			var lift := sin(progress * PI) * 0.28 if swing else 0.0
			var upper := top.distance_to(knee)
			var lower := knee.distance_to(ankle)
			var total := upper + lower
			var target := ankle + Vector3(0, lift, reach) * total * stride.y
			if contact_gait:
				var step := _step_cycle(phase, stride.y, ankle)
				target = step.ankle
				gait_foot = step.rotation
				if lateral > 0.0:
					var lead := sign_side * _stride_direction.x > 0.0
					var swing_start := 0.60
					var t := clampf((phase - swing_start) / (1.0 - swing_start), 0.0, 1.0)
					var swing_lift := pow(sin(t * PI), 1.7) * (0.112 if lead else 0.086)
					var sweep := (target.z - ankle.z) * signf(_stride_direction.x) * 0.67
					var width := sign_side * 0.076
					var stagger := sign_side * 0.035
					var shuffle := ankle + Vector3(width + sweep, swing_lift, stagger + (target.z - ankle.z) * _stride_direction.y * 0.46)
					target = target.lerp(shuffle, lateral)
					var turned_foot := Basis(Vector3.UP, sign_side * 0.16 + _stride_direction.x * 0.11)
					gait_foot = gait_foot.slerp(turned_foot, lateral)
			var chain := _leg_chain(top_pose, target, upper, lower)
			if contact_gait:
				var maximum := top_pose.y - 0.105
				var closest := target.y
				var lowest_target := minf(closest, ankle.y + 0.026)
				if chain[0].y > maximum and closest > lowest_target:
					for iteration in 10:
						target.y = (lowest_target + closest) * 0.5
						var sample := _leg_chain(top_pose, target, upper, lower)
						if sample[0].y > maximum:
							closest = target.y
						else:
							lowest_target = target.y
					target.y = lowest_target
					chain = _leg_chain(top_pose, target, upper, lower)
			thigh_axis = top_pose.direction_to(chain[0])
			shin_axis = chain[0].direction_to(chain[1])
		if side == 0 and not right_ankle_offset.is_zero_approx():
			var target := top_pose + thigh_axis * top.distance_to(knee) + shin_axis * knee.distance_to(ankle)
			var chain := _leg_chain(top_pose, target + right_ankle_offset, top.distance_to(knee), knee.distance_to(ankle))
			thigh_axis = top_pose.direction_to(chain[0])
			shin_axis = chain[0].direction_to(chain[1])
		var hinge := Vector3.RIGHT
		if not contact_gait and _basketball_stance_weight <= 0.0 and not (_pose[8] - _pose[12]).is_zero_approx():
			hinge = (_pose[8] - _pose[12]).normalized()
		shin_axis = _limit_knee(thigh_axis, shin_axis, hinge)
		_thigh_dirs[side] = thigh_axis
		var thigh := Basis(Quaternion((knee - top).normalized(), thigh_axis))
		var shin := Basis(Quaternion((ankle - knee).normalized(), shin_axis))
		var knee_pose := top_pose + thigh * (knee - top)
		var ankle_pose := knee_pose + shin * (ankle - knee)
		if contact_gait or _basketball_stance_weight > 0.0:
			gait_joints.append_array([top_pose, knee_pose, ankle_pose])
		var foot_rest := (_rest[index + 3] - _rest[index + 2]).normalized()
		var foot_axis := (_pose[index + 3] - _pose[index + 2]).normalized()
		thighs.append(_around(top, thigh, top_pose - top))
		shins.append(_around(knee, shin, knee_pose - knee))
		var foot_rotation := gait_foot if contact_gait or _basketball_stance_weight > 0.0 else Basis(Quaternion(foot_rest, foot_axis))
		if side == 0 and not is_zero_approx(right_ankle_pitch):
			foot_rotation = Basis(Vector3.RIGHT, right_ankle_pitch) * foot_rotation
		var shoe := _around(ankle, foot_rotation, ankle_pose - ankle)
		shoes.append(shoe)
		lowest = minf(lowest, minf((shoe * Vector3(ankle.x, 0.017, 0.22)).y,
			(shoe * Vector3(ankle.x, 0.017, -0.07)).y))
	# A dive can put the oversized head below the source athlete's contact plane.
	var head_bottom := (_body * Vector3(0, 1.65 + _height * 0.21, 0)).y - 0.47
	lowest = minf(lowest, head_bottom)
	var correction := clampf(0.017 + _air - lowest, -0.22, 0.72 + _air) if grounded and not contact_gait else 0.0
	_body.origin.y += correction
	_avatar.set_meta("motion_body", _body)
	if experimental_skeleton != null:
		_pose_experimental(torso, thighs, shins, shoes, spine_delta.y + correction)
		if grounded and not contact_gait:
			_keep_rig_above_floor()
		alive = 0.0
		dribble_bob = 0.0
		head_turn = 0.0
		hips_yaw = 0.0
		spine_yaw = 0.0
		chest_yaw = 0.0
		return
	if _gait_mesh != null:
		_gait_mesh.display(gait_joints)
	for part in _bind:
		if not is_instance_valid(part):
			continue
		var name := String(part.name).to_lower()
		var side := 0 if "_d" in name else 1
		var movement := _body
		if name.begins_with("perna_short"):
			movement = thighs[side]
		elif name.begins_with("perna") or name.begins_with("meia"):
			movement = shins[side]
		elif name.begins_with("tênis") or name.begins_with("tenis") or name.begins_with("sola") or name.begins_with("cadar"):
			movement = shoes[side]
		if movement != _body:
			movement.origin.y += correction
		part.transform = movement * _bind[part]
	alive = 0.0
	dribble_bob = 0.0
	head_turn = 0.0

## Joints that must stay above the floor on a grounded clip, with their
## clearance as a share of the standing ankle height (the joint's own
## thickness): the knees of a kneel, the ankles and toes of a crouch.
const FLOOR_JOINTS := {"Shin.L": 0.45, "Shin.R": 0.45, "Foot.L": 0.4, "Foot.R": 0.4, "Toes.L": 0.12, "Toes.R": 0.12}

## The floor correction above measures the legacy leg chain; the imported
## rig folds a kneel differently and its knees could sink through the
## floor (the knee-slide celebration). Lifts the hips just enough that no
## knee, ankle or toe of the rig is below its clearance over the floor.
func _keep_rig_above_floor() -> void:
	var rig := experimental_skeleton
	var hips := rig.find_bone("Hips")
	var ankle := rig.find_bone("Foot.L")
	if hips < 0 or ankle < 0:
		return
	var floor_y := _avatar.global_position.y
	var standing := (rig.global_transform * rig.get_bone_global_rest(ankle).origin).y - floor_y
	var deficit := 0.0
	for joint: String in FLOOR_JOINTS:
		var bone := rig.find_bone(joint)
		if bone < 0:
			continue
		var height := (rig.global_transform * rig.get_bone_global_pose(bone).origin).y - floor_y
		deficit = maxf(deficit, standing * float(FLOOR_JOINTS[joint]) - height)
	if deficit > 0.001:
		_floor_lift_now = maxf(_floor_lift_now, deficit)
	elif _floor_lift_now > 0.0005:
		var drop_a := 1.0 - exp(-14.0 * _last_delta) if _last_delta > 0.0 else 1.0
		_floor_lift_now = lerpf(_floor_lift_now, 0.0, drop_a)
	else:
		_floor_lift_now = 0.0
	if _floor_lift_now > 0.001:
		var up := rig.global_basis.inverse() * Vector3(0.0, _floor_lift_now, 0.0)
		rig.set_bone_pose_position(hips, rig.get_bone_pose_position(hips) + up)

func _leg_chain(hip: Vector3, target: Vector3, upper: float, lower: float) -> PackedVector3Array:
	var axis := hip.direction_to(target)
	var distance := clampf(hip.distance_to(target), absf(upper - lower) + 0.002, upper + lower - 0.002)
	var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var bend := (Vector3.BACK - axis * axis.z).normalized()
	var knee := hip + axis * along + bend * sqrt(maxf(0.0, upper * upper - along * along))
	return PackedVector3Array([knee, hip + axis * distance])

func _step_cycle(phase: float, running: float, ankle: Vector3) -> Dictionary:
	var support := lerpf(0.62, 0.45, running)
	var reach := lerpf(0.165, 0.223, running)
	var heel_angle := deg_to_rad(-13.0)
	var toe_angle := deg_to_rad(24.0)
	var travel := 0.0
	var lift := 0.0
	var pitch := 0.0
	if phase < support:
		var t := phase / support
		travel = lerpf(reach, -reach, t)
		pitch = heel_angle * (1.0 - smoothstep(0.0, 0.24, t)) + toe_angle * smoothstep(0.62, 1.0, t)
	else:
		var t := (phase - support) / (1.0 - support)
		# Match the support speed at lift-off and touchdown before reversing the foot.
		var t2 := t * t
		var t3 := t2 * t
		var edge_speed := -2.0 * reach * (1.0 - support) / support
		travel = (2.0 * t3 - 3.0 * t2 + 1.0) * -reach + (t3 - 2.0 * t2 + t) * edge_speed
		travel += (-2.0 * t3 + 3.0 * t2) * reach + (t3 - t2) * edge_speed
		lift = pow(sin(PI * t), 1.65) * lerpf(0.12, 0.245, running)
		pitch = lerpf(toe_angle, heel_angle, smoothstep(0.05, 0.88, t))
	var foot_basis := Basis(Vector3.RIGHT, pitch)
	var heel := Vector3(0, 0.017 - ankle.y, -0.071)
	var toe := Vector3(0, 0.017 - ankle.y, 0.23)
	var sole := minf((foot_basis * heel).y, (foot_basis * toe).y)
	return {"ankle": Vector3(ankle.x, 0.017 - sole + lift, ankle.z + travel), "rotation": foot_basis}

func arm_target(side: float) -> Vector3:
	var index := 2 if side > 0.0 else 5
	return (_pose[index + 2] - _pose[index]) * BODY_SCALE if not _pose.is_empty() else Vector3(side * 0.14, -0.45, 0.06)

func arm_bend(side: float) -> Vector3:
	var index := 2 if side > 0.0 else 5
	return (_pose[index + 1] - _pose[index]).normalized() if not _pose.is_empty() else Vector3(side * 0.25, -1, -0.4)

static func from_rig(rig: Node3D) -> RefCounted:
	var avatar := rig.get_node_or_null("SportsAvatar")
	return avatar.get_meta("motion") if avatar != null else null

static func _around(pivot: Vector3, rotation: Basis, offset: Vector3) -> Transform3D:
	return Transform3D(rotation, pivot + offset - rotation * pivot)


func _pose_experimental(torso: Basis, thighs: Array[Transform3D], shins: Array[Transform3D], shoes: Array[Transform3D], lift: float) -> void:
	var rig := experimental_skeleton
	var axis := rig.global_basis.orthonormalized().inverse() * _avatar.global_basis.orthonormalized()
	var hip := rig.find_bone("Hips")
	# Crouches and bounces are set for the sculpt's legs: longer legs bending
	# the same angles bring the hips down further (a jump's height is not scaled).
	lift = _air + (lift - _air) * BUILD.leg_scale()
	lift = _eased_value("lift", lift)
	var hip_x := _eased_value("hip_x", _hip_shift_now)
	rig.set_bone_pose_position(hip, rig.get_bone_rest(hip).origin + axis * Vector3(hip_x, lift, 0.0) / 1.72)
	# The stride's pelvis turn (pelvis_swing) and pelvic obliquity (pelvis_roll):
	# the hips turn and tilt with the step while the spine counter-balances so
	# the shoulders keep their own twist and the head stays steady.
	var pelvis := hips_yaw + _gait_pelvis
	if not is_zero_approx(_gait_pelvis):
		torso = Basis(Vector3.UP, -_gait_pelvis) * torso
	if not is_zero_approx(_gait_pelvis_roll):
		torso = Basis(Vector3.BACK, -_gait_pelvis_roll * 0.65) * torso
	var pelvis_basis := Basis(Vector3.UP, pelvis) * Basis(Vector3.BACK, _gait_pelvis_roll)
	_set_model_rotation("Hips", axis, _eased_rotation("Hips", pelvis_basis))
	# Volume-preserving cartoon squash-and-stretch on Hips for lively game feel:
	# stretches on airborne leaps, squashes gently on crouches/landings/dribbles.
	var target_squash := 1.0
	if _last_delta > 0.0:
		if _air > 0.06 or _clip.begins_with("jump_rise") or _clip == "jump_fall" or _clip.begins_with("spike") or _clip == "set_air":
			target_squash = 1.055
		elif _clip in ["land", "charge", "sprint_start", "stop", "set_low"] or _clip.begins_with("recieve") or dribble_bob > 0.25:
			target_squash = 0.935
		elif _clip.begins_with("fut_comemora") or _clip in ["golfe_comemora", "nice1"]:
			target_squash = 1.0 + sin(_time * 12.0) * 0.045
	var sq_a := 1.0 - exp(-16.0 * _last_delta) if _last_delta > 0.0 else 1.0
	_squash_now = lerpf(_squash_now, target_squash, sq_a)
	if absf(_squash_now - 1.0) > 0.001:
		var inv_xz := 1.0 / sqrt(_squash_now)
		rig.set_bone_pose_scale(hip, Vector3(inv_xz, _squash_now, inv_xz))
	else:
		rig.set_bone_pose_scale(hip, Vector3.ONE)
	var spine_basis := _eased_rotation("Spine", torso)
	var upper_spine := rig.find_bone("UpperSpine")
	if upper_spine >= 0:
		var spine_q := spine_basis.get_rotation_quaternion()
		var lower_q := Quaternion.IDENTITY.slerp(spine_q, 0.55) * Quaternion(Vector3.UP, spine_yaw * 0.5)
		var upper_q := Quaternion.IDENTITY.slerp(spine_q, 0.45) * Quaternion(Vector3.UP, spine_yaw * 0.5)
		_set_model_rotation("Spine", axis, Basis(lower_q))
		_set_model_rotation("UpperSpine", axis, Basis(upper_q))
	else:
		_set_model_rotation("Spine", axis, spine_basis * Basis(Vector3.UP, spine_yaw))
	# Breathing lifts and opens the chest; chest_yaw adds upper-torso X-factor.
	var chest_basis := Basis(Vector3.UP, chest_yaw) * Basis(Vector3.RIGHT, -_breath_now * BREATH_CHEST)
	_set_model_rotation("Chest", axis, chest_basis)
	# The avatar faces +Z, so a negative turn about X takes the top of the head back.
	var head_a := 1.0 - exp(-HEAD_TILT_RATE * _last_delta) if _last_delta > 0.0 else 1.0
	var turn_a := 1.0 - exp(-HEAD_TURN_RATE * _last_delta) if _last_delta > 0.0 else 1.0
	_head_tilt_now = lerpf(_head_tilt_start, head_tilt, head_a)
	_head_turn_now = lerpf(_head_turn_start, clampf(head_turn + hip_look, -0.9, 0.9), turn_a)
	# Playful cartoon head secondary motion (gentle nod & tilt during idle, sprint and celebrations).
	var head_roll := 0.0
	var head_nod := 0.0
	if _last_delta > 0.0:
		if _gait_pump:
			var run_w := clampf(_gait_run, 0.0, 1.0)
			var cyc := stride.x * TAU if stride.x >= 0.0 else _time * 8.5
			head_roll = sin(cyc) * lerpf(0.032, 0.062, run_w)
			head_nod = cos(cyc * 2.0) * lerpf(0.020, 0.042, run_w)
		elif _clip.begins_with("fut_comemora") or _clip in ["golfe_comemora", "nice1"]:
			head_roll = sin(_time * 9.0) * 0.09
			head_nod = sin(_time * 18.0) * 0.055
		elif alive > 0.0 and (_clip.is_empty() or _clip in ["idle", "idle_alt", "stand"]):
			head_roll = sin(_life_time * 1.45) * 0.048 * alive
			head_nod = sin(_life_time * 2.15) * 0.024 * alive
	var neck := rig.find_bone("Neck")
	var total_pitch := -_head_tilt_now + head_nod
	if neck >= 0:
		_set_model_rotation("Neck", axis, Basis(Vector3.UP, _head_turn_now * 0.35) * Basis(Vector3.RIGHT, total_pitch * 0.35) * Basis(Vector3.BACK, head_roll * 0.35))
		_set_model_rotation("Head", axis, Basis(Vector3.UP, _head_turn_now * 0.65) * Basis(Vector3.RIGHT, total_pitch * 0.65) * Basis(Vector3.BACK, head_roll * 0.65))
	else:
		_set_model_rotation("Head", axis, Basis(Vector3.UP, _head_turn_now) * Basis(Vector3.RIGHT, total_pitch) * Basis(Vector3.BACK, head_roll))
	_sync_neck_support()
	for side in 2:
		var suffix := ".R" if side == 0 else ".L"
		_set_model_rotation("Thigh" + suffix, axis, _eased_rotation("Thigh" + suffix, thighs[side].basis))
		_set_model_rotation("Shin" + suffix, axis, _eased_rotation("Shin" + suffix, thighs[side].basis.inverse() * shins[side].basis))
		_set_model_rotation("Foot" + suffix, axis, _eased_rotation("Foot" + suffix, shins[side].basis.inverse() * shoes[side].basis))
		var sign_side := 1.0 if side == 0 else -1.0
		var index := 2 if side == 0 else 5
		var upper_rest := Vector3(sign_side * 0.085, -0.06, 0.016).normalized()
		var lower_rest := Vector3(sign_side * 0.054, -0.04, 0.017).normalized()
		var upper_dir := (_pose[index + 1] - _pose[index]).normalized()
		var lower_dir := (_pose[index + 2] - _pose[index + 1]).normalized()
		if _gait_pump:
			var pump := _pump_arm(sign_side, _thigh_dirs[side])
			upper_dir = pump[0]
			lower_dir = pump[1]
		lower_dir = _limit_elbow(upper_dir, lower_dir)
		var upper := Basis(Quaternion(upper_rest, upper_dir))
		var lower := Basis(Quaternion(lower_rest, lower_dir))
		var clav_basis := _apply_clavicle_rhythm(suffix, axis, upper_dir)
		var chest_chain := pelvis_basis * spine_basis * Basis(Vector3.UP, spine_yaw) * chest_basis * clav_basis
		# Ease arm transitions between clips so arms never snap/teleport in 1 frame.
		var upper_local := _eased_rotation("UpperArm" + suffix, chest_chain.inverse() * upper)
		var lower_local := _eased_rotation("Forearm" + suffix, upper.inverse() * lower)
		_set_model_rotation("UpperArm" + suffix, axis, upper_local)
		_set_model_rotation("Forearm" + suffix, axis, lower_local)
		if ease_wrists:
			var hand_idx := _bone("Hand" + suffix)
			if hand_idx >= 0:
				var hand_now := rig.get_bone_pose_rotation(hand_idx)
				rig.set_bone_pose_rotation(hand_idx, hand_now.slerp(wrist_neutral(sign_side), _ease))
			_apply_hand_wrap(sign_side)

		_update_arm_blends(suffix)
	_read_pose_ankles()
	if gait_weight > 0.0:
		_apply_gait_legs()
	_sync_leg_supports()

func _read_pose_ankles() -> void:
	var rig := experimental_skeleton
	if rig == null:
		return
	for side in [1.0, -1.0]:
		var foot := rig.find_bone("Foot" + (".R" if side > 0.0 else ".L"))
		if foot >= 0:
			pose_ankles[side] = rig.to_global(rig.get_bone_global_pose(foot).origin)

## Bends each leg (real bone lengths) so its ankle reaches the court stride's
## target (gait_feet), the knee pointing along gait_knees, and pitches the
## foot; blended over the pose by gait_weight.
func _apply_gait_legs() -> void:
	var rig := experimental_skeleton
	var inverse := rig.global_basis.inverse()
	for side in [1.0, -1.0]:
		if not gait_feet.has(side):
			continue
		var suffix := ".R" if side > 0.0 else ".L"
		var thigh := rig.find_bone("Thigh" + suffix)
		var shin := rig.find_bone("Shin" + suffix)
		var foot := rig.find_bone("Foot" + suffix)
		if mini(thigh, mini(shin, foot)) < 0:
			continue
		var start := rig.get_bone_global_pose(thigh).origin
		var target := rig.to_local(gait_feet[side].ankle)
		var a := rig.get_bone_rest(shin).origin.length()
		var b := rig.get_bone_rest(foot).origin.length()
		var axis := start.direction_to(target)
		if axis.is_zero_approx():
			continue
		var distance := clampf(start.distance_to(target), absf(a - b) + 0.002, (a + b) * 0.995)
		# ".R" bones are on the athlete's -x side (the rig is turned half a turn).
		var outward: Vector3 = gait_right * -side
		var pole := inverse * (gait_knees + outward * gait_knees_out * KNEES_OUT)
		pole = pole - axis * pole.dot(axis)
		if pole.length_squared() < 0.00001:
			continue
		pole = pole.normalized()
		var along := (a * a - b * b + distance * distance) / (2.0 * distance)
		var knee := start + axis * along + pole * sqrt(maxf(0.0, a * a - along * along))
		var ankle := start + axis * distance
		for segment in [[thigh, shin, knee - start], [shin, foot, ankle - knee]]:
			var index: int = segment[0]
			var child: int = segment[1]
			var pose := rig.get_bone_global_pose(index)
			var rest := rig.get_bone_rest(child).origin.normalized()
			var parent_basis := rig.get_bone_global_pose(rig.get_bone_parent(index)).basis.orthonormalized()
			var bind := parent_basis * rig.get_bone_rest(index).basis
			var solved := Basis(Quaternion((bind * rest).normalized(), (segment[2] as Vector3).normalized())) * bind
			pose.basis = Basis(pose.basis.orthonormalized().get_rotation_quaternion().slerp(solved.get_rotation_quaternion(), gait_weight))
			rig.set_bone_global_pose(index, pose)
		# The foot: level as at rest (facing the body's way), pitched about the
		# body's left-right axis (heel strike, push off, toes down in the swing).
		var foot_pose := rig.get_bone_global_pose(foot)
		var level := rig.get_bone_global_rest(foot).basis.orthonormalized()
		var across := (inverse * gait_knees).cross(inverse * Vector3.UP).normalized()
		var wanted := Basis(across, float(gait_feet[side].pitch)) * level
		foot_pose.basis = Basis(foot_pose.basis.orthonormalized().get_rotation_quaternion().slerp(wanted.get_rotation_quaternion(), gait_weight))
		rig.set_bone_global_pose(foot, foot_pose)

# Positive when the shin folds back behind the thigh about the hip axis.
func _limit_knee(thigh: Vector3, shin: Vector3, hinge: Vector3) -> Vector3:
	var bend := atan2(thigh.cross(shin).dot(hinge), thigh.dot(shin))
	var wanted := clampf(bend, deg_to_rad(KNEE_LIMIT.x), deg_to_rad(KNEE_LIMIT.y))
	return shin if is_equal_approx(bend, wanted) else shin.rotated(hinge, wanted - bend)

# An elbow only closes; keep it off the straight stop and short of folding the forearm flat.
func _limit_elbow(upper: Vector3, lower: Vector3) -> Vector3:
	var bend := upper.angle_to(lower)
	var wanted := clampf(bend, deg_to_rad(ELBOW_LIMIT.x), deg_to_rad(ELBOW_LIMIT.y))
	if is_equal_approx(bend, wanted):
		return lower
	var plane := upper.cross(lower)
	if plane.length_squared() < 0.0004:
		plane = upper.cross(Vector3.BACK)
		if plane.length_squared() < 0.0004:
			plane = upper.cross(Vector3.UP)
	return upper.rotated(plane.normalized(), wanted)

# Arms drive against the same-side leg, elbows bent, so running reads as a human stride.
func _pump_arm(sign_side: float, thigh: Vector3) -> Array[Vector3]:
	# Drive left/right arms cleanly 180° out of phase with the stride cycle
	# (opposite the same-side leg) whenever contact_gait is active; fall back to
	# the thigh direction when invoked standalone without a stride phase.
	var swing := -cos(stride.x * TAU + (0.0 if sign_side > 0.0 else PI)) if stride.x >= 0.0 \
		else clampf(-atan2(thigh.z, -thigh.y) / 0.6, -1.0, 1.0)
	var run := clampf(_gait_run, 0.0, 1.0)
	var angle := swing * lerpf(0.48, 0.72, run) * arm_swing_scale + 0.04
	var flex := lerpf(1.12, 1.48, run) + maxf(swing, 0.0) * 0.22
	var spread := deg_to_rad(lerpf(7.0, 11.0, run))
	# Walking: the arms hang and swing from the shoulder, the elbows soft,
	# bending a little more as the hand comes forward.
	var walk := clampf(walk_blend, 0.0, 1.0) * (1.0 - run)
	angle = lerpf(angle, swing * 0.36 + 0.03, walk)
	flex = lerpf(flex, 0.28 + maxf(swing, 0.0) * 0.32, walk)
	spread = lerpf(spread, deg_to_rad(6.0), walk)
	# Sliding: arms out from the sides, elbows bent, hands active and quiet.
	var slide := clampf(gait_slide, 0.0, 1.0) * gait_weight
	angle = lerpf(angle, 0.3, slide)
	flex = lerpf(flex, 1.2, slide)
	spread = lerpf(spread, SLIDE_ARM_SPREAD, slide)
	var outward := Vector3(sign_side, 0.0, 0.0)
	var upper := (outward * sin(spread) + (Vector3.DOWN * cos(angle) + Vector3.BACK * sin(angle)) * cos(spread)).normalized()
	var lower_angle := angle + flex
	var lower := (outward * 0.05 + Vector3.DOWN * cos(lower_angle) + Vector3.BACK * sin(lower_angle)).normalized()
	return [upper, lower]


## [param rotation] eased from where part [param key] was at the end of the
## last frame (see POSE_EASE_RATE).
func _eased_rotation(key: String, rotation: Basis) -> Basis:
	var turn := rotation.orthonormalized().get_rotation_quaternion()
	if _eased_from.has(key):
		turn = (_eased_from[key] as Quaternion).slerp(turn, _ease)
	_eased[key] = turn
	return Basis(turn)

## [param value] eased like _eased_rotation.
func _eased_value(key: String, value: float) -> float:
	if _eased_from.has(key):
		value = lerpf(float(_eased_from[key]), value, _ease)
	_eased[key] = value
	return value

func _set_model_rotation(bone: String, axis: Basis, rotation: Basis) -> void:
	var index := _bone(bone)
	if index >= 0:
		experimental_skeleton.set_bone_pose_rotation(index, (axis * rotation * axis.inverse()).get_rotation_quaternion())

func follow_experimental_arm(side: float, upper_direction: Vector3, lower_direction: Vector3) -> void:
	var rig := experimental_skeleton
	var suffix := ".R" if side > 0.0 else ".L"
	var upper := rig.find_bone("UpperArm" + suffix)
	var lower := rig.find_bone("Forearm" + suffix)
	var hand := rig.find_bone("Hand" + suffix)
	if mini(upper, mini(lower, hand)) < 0 or upper_direction.is_zero_approx() or lower_direction.is_zero_approx():
		return
	var stretch_a := 1.0 - exp(-STRETCH_RATE * _last_delta) if _last_delta > 0.0 else 1.0
	_set_arm_stretch(suffix, lerpf(float(_stretch.get(suffix, 1.0)), 1.0, stretch_a))
	var world_to_rig := rig.global_basis.orthonormalized().inverse()
	var upper_rest := rig.get_bone_rest(lower).origin.normalized()
	var lower_rest := rig.get_bone_rest(hand).origin.normalized()
	var upper_axis := (world_to_rig * upper_direction).normalized()
	var lower_axis := (world_to_rig * lower_direction).normalized()
	# Start from the chest each frame, then bend the forearm relative to the upper arm.
	# This keeps the rig from carrying wrist roll over from a shot or dribble.
	var chest := rig.get_bone_parent(upper)
	var bind_basis := rig.get_bone_global_pose(chest).basis.orthonormalized() * rig.get_bone_rest(upper).basis
	var upper_basis := Basis(Quaternion((bind_basis * upper_rest).normalized(), upper_axis)) * bind_basis
	var upper_pose := rig.get_bone_global_pose(upper)
	upper_pose.basis = upper_basis
	rig.set_bone_global_pose(upper, upper_pose)
	var forearm_basis := upper_basis * rig.get_bone_rest(lower).basis
	var lower_pose := rig.get_bone_global_pose(lower)
	lower_pose.basis = Basis(Quaternion((forearm_basis * lower_rest).normalized(), lower_axis)) * forearm_basis
	rig.set_bone_global_pose(lower, lower_pose)
	rig.set_bone_pose_rotation(hand, Quaternion.IDENTITY)
	_update_arm_blends(suffix)


# Solve against the imported skeleton's own lengths, not the old avatar's limbs.
func reach_experimental_arm(side: float, world_target: Vector3, world_pole: Vector3, fingers: Vector3, palm: Vector3) -> void:
	var rig := experimental_skeleton
	var suffix := ".R" if side > 0.0 else ".L"
	var upper := rig.find_bone("UpperArm" + suffix)
	var lower := rig.find_bone("Forearm" + suffix)
	var hand := rig.find_bone("Hand" + suffix)
	if mini(upper, mini(lower, hand)) < 0:
		return
	var clav := rig.find_bone("Clavicle" + suffix)
	if clav >= 0 and not freeze_stretch:
		var chest_b := rig.get_bone_parent(clav)
		if chest_b >= 0:
			var clav_start := rig.get_bone_global_pose(upper).origin
			var to_t := (rig.to_local(world_target) - clav_start).normalized()
			var local_dir := rig.get_bone_global_pose(chest_b).basis.orthonormalized().inverse() * to_t
			var axis_inv := rig.global_basis.orthonormalized().inverse() * _avatar.global_basis.orthonormalized()
			_apply_clavicle_rhythm(suffix, axis_inv, axis_inv.inverse() * local_dir)
	var start := rig.get_bone_global_pose(upper).origin
	var target := rig.to_local(world_target)
	var a := rig.get_bone_rest(lower).origin.length() * current_arm_length_scale()
	var b := rig.get_bone_rest(hand).origin.length() * current_arm_length_scale()
	var axis := start.direction_to(target)
	if axis.is_zero_approx():
		return
	# Rubber-hose stretch (only when stretch_limit > 1): the arm lengthens just
	# enough to reach the target with the elbow bent by stretch_fold.
	var wanted := 1.0
	var kept := kept_reach()
	if stretch_limit > 1.0:
		wanted = clampf(start.distance_to(target) / ((a + b) * stretch_fold), 1.0, stretch_limit * kept)
	elif kept > 1.0:
		wanted = clampf(start.distance_to(target) / ((a + b) * 0.98), 1.0, kept)
	var stretch_a := 1.0 - exp(-STRETCH_RATE * _last_delta) if _last_delta > 0.0 else 1.0
	var stretch := float(_stretch.get(suffix, 1.0)) if freeze_stretch\
	else _set_arm_stretch(suffix, lerpf(float(_stretch.get(suffix, 1.0)), wanted, stretch_a))
	a *= stretch
	b *= stretch
	# Bound the elbow flexion so a wrist target close to the shoulder cannot fold the mesh back on itself.
	var minimum_reach := sqrt(a * a + b * b + 2.0 * a * b * cos(deg_to_rad(115.0)))
	var distance := clampf(start.distance_to(target), minimum_reach, (a + b) * 0.98)
	var pole := rig.global_basis.inverse() * world_pole
	pole = pole - axis * pole.dot(axis)
	if pole.length_squared() < 0.00001:
		pole = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP)
	pole = pole.normalized()
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var elbow := start + axis * along + pole * sqrt(maxf(0.0, a * a - along * along))
	var wrist := start + axis * distance
	for segment in [[upper, lower, elbow - start], [lower, hand, wrist - elbow]]:
		var index: int = segment[0]
		var child: int = segment[1]
		var direction: Vector3 = segment[2]
		var pose := rig.get_bone_global_pose(index)
		var rest := rig.get_bone_rest(child).origin.normalized()
		var parent_basis := rig.get_bone_global_pose(rig.get_bone_parent(index)).basis.orthonormalized()
		var bind := parent_basis * rig.get_bone_rest(index).basis
		pose.basis = Basis(Quaternion((bind * rest).normalized(), direction.normalized())) * bind
		rig.set_bone_global_pose(index, pose)

	rig.set_bone_pose_rotation(hand, Quaternion.IDENTITY)
	var measured := measured_palm and has_finger_bones(side)
	if forearm_roll and not measured and palm.length_squared() > 0.001:
		_roll_forearm(lower, wrist - elbow, rig.global_basis.inverse() * palm, side)
	# The imported fingers point out, down and back in the bind pose; the palm
	# faces back. Both are written in avatar space and turned into the rig's
	# own space, so this works whatever orientation the imported skeleton has
	# (atleta_experimental.glb sits under a node turned 90° about X;
	# atleta_referencia.scn has none).
	if fingers.length_squared() > 0.001 and palm.length_squared() > 0.001:
		var rig_from_avatar := rig.global_basis.orthonormalized().inverse() * _avatar.global_basis.orthonormalized()
		var rest_fingers := (rig_from_avatar * Vector3(side * 0.80, -0.48, -0.37)).normalized()
		var rest_normal := rig_from_avatar * Vector3(0, 0, -1)
		if measured_palm and has_finger_bones(side):
			# The real hand: fingers along HAND_FINGERS, palm facing -HAND_BACK.
			rest_fingers = _hand_axis(HAND_FINGERS, side)
			rest_normal = -_hand_axis(HAND_BACK, side)
		var rest_side := rest_fingers.cross(rest_normal).normalized()
		var inverse := rig.global_basis.inverse()
		var finger_axis := (inverse * fingers).normalized()
		var palm_side := finger_axis.cross(inverse * palm).normalized()
		if not palm_side.is_zero_approx() and measured:
			var rest_basis := Basis(rest_side, rest_fingers, rest_side.cross(rest_fingers))
			_twist_and_bend(lower, hand, Basis(palm_side, finger_axis, palm_side.cross(finger_axis)) * rest_basis.inverse(), wrist - elbow)
		elif not palm_side.is_zero_approx():
			var pose := rig.get_bone_global_pose(hand)
			var rest_basis := Basis(rest_side, rest_fingers, rest_side.cross(rest_fingers))
			var desired := Basis(palm_side, finger_axis, palm_side.cross(finger_axis)) * rest_basis.inverse()
			var neutral := rig.get_bone_global_pose(lower).basis.orthonormalized().get_rotation_quaternion()
			var goal := desired.get_rotation_quaternion()
			var angle := neutral.angle_to(goal)
			pose.basis = Basis(neutral.slerp(goal, minf(1.0, deg_to_rad(wrist_limit) / maxf(angle, 0.001))))
			rig.set_bone_global_pose(hand, pose)
	_apply_hand_wrap(side)
	_update_arm_blends(suffix)

## Turns the hand to [param goal] (rig space) like a real forearm and wrist:
## the part of the turn about the forearm (pronation / supination) twists the
## forearm, up to FOREARM_TWIST_MAX; what is left bends the wrist, up to
## wrist_limit. [param along] is the forearm direction (elbow to wrist).
func _twist_and_bend(lower: int, hand: int, goal: Basis, along: Vector3) -> void:
	var rig := experimental_skeleton
	var forearm := rig.get_bone_global_pose(lower)
	var forearm_basis := forearm.basis.orthonormalized()
	var side := 1.0 if String(rig.get_bone_name(hand)).ends_with(".R") else -1.0
	var neutral := wrist_neutral(side)
	var relative := ((forearm_basis.inverse() * goal.orthonormalized()).get_rotation_quaternion() * neutral.inverse()).normalized()
	if relative.w < 0.0:
		relative = -relative
	var axis := (forearm_basis.inverse() * along).normalized()
	if axis.is_zero_approx():
		return
	# Swing-twist split: the twist is the rotation's part about the forearm axis.
	var twist_angle := 2.0 * atan2(Vector3(relative.x, relative.y, relative.z).dot(axis), relative.w)
	twist_angle = wrapf(twist_angle, -PI, PI)
	if continuous_forearm_twist and last_roll.has(lower):
		var previous := deg_to_rad(float(last_roll[lower]))
		# Equivalent rotations on either side of +/-PI must keep the same
		# pronation branch. Otherwise a nearly constant carry pose flips the
		# racket from +100 to -100 degrees as the chest counter-rotates.
		twist_angle = previous + wrapf(twist_angle - previous, -PI, PI)
		twist_angle = clampf(twist_angle, previous - forearm_twist_step, previous + forearm_twist_step)
	twist_angle = clampf(twist_angle, -deg_to_rad(FOREARM_TWIST_MAX), deg_to_rad(FOREARM_TWIST_MAX))
	last_roll[lower] = rad_to_deg(twist_angle)
	var twist := Quaternion(axis, twist_angle)
	forearm.basis = forearm.basis * Basis(twist)
	rig.set_bone_global_pose(lower, forearm)
	var bend := (twist.inverse() * relative).normalized()
	if bend.w < 0.0:
		bend = -bend
	var limit := deg_to_rad(wrist_limit)
	if bend.get_angle() > limit:
		bend = Quaternion.IDENTITY.slerp(bend, limit / bend.get_angle())
	var pose := rig.get_bone_global_pose(hand)
	pose.basis = forearm_basis * Basis(twist * bend * neutral)
	rig.set_bone_global_pose(hand, pose)

## Straight hand: the measured wrist-to-fingertips axis continues the
## forearm-to-wrist axis. The source mesh itself is angled in its bind pose.
func wrist_neutral(side: float) -> Quaternion:
	if not anatomical_wrist or not has_finger_bones(side):
		return Quaternion.IDENTITY
	var hand := experimental_skeleton.find_bone("Hand.R" if side > 0.0 else "Hand.L")
	var rest := experimental_skeleton.get_bone_rest(hand)
	var fingers := (rest.basis * _hand_axis(HAND_FINGERS, side)).normalized()
	return (Quaternion(fingers, rest.origin.normalized()) * rest.basis.get_rotation_quaternion()).normalized()

func wrist_bend(side: float) -> float:
	var hand := experimental_skeleton.find_bone("Hand.R" if side > 0.0 else "Hand.L")
	return rad_to_deg((experimental_skeleton.get_bone_pose_rotation(hand) * wrist_neutral(side).inverse()).normalized().get_angle())

## Curls the fingers of [param side] by [param wrap] (see hand_wrap) now; it
## lasts until the next animate(), and reach_experimental_arm keeps it.
func set_hand_wrap(side: float, wrap: Vector2) -> void:
	hand_wrap[side] = wrap
	_apply_hand_wrap(side)

## True when the skeleton has the finger bones of tools/adicionar_dedos_atleta.gd.
func has_finger_bones(side: float) -> bool:
	return experimental_skeleton != null and experimental_skeleton.find_bone("Fingers1" + (".R" if side > 0.0 else ".L")) >= 0

## [param axis] of the measured right-hand frame, mirrored for the left hand
## ([param side] < 0), in skeleton space.
static func _hand_axis(axis: Vector3, side: float) -> Vector3:
	return Vector3(axis.x * (1.0 if side > 0.0 else -1.0), axis.y, axis.z)

## Bends the finger bones by hand_wrap[side]: the fingers turn toward the palm
## (knuckles, then middle joints), the thumb turns toward the palm. Without
## the finger bones this does nothing.
func _apply_hand_wrap(side: float) -> void:
	if not has_finger_bones(side):
		return
	var rig := experimental_skeleton
	var suffix := ".R" if side > 0.0 else ".L"
	var wrap: Vector2 = hand_wrap.get(side, Vector2.ZERO)
	var fingers := _hand_axis(HAND_FINGERS, side)
	var palm := -_hand_axis(HAND_BACK, side)
	var across := _hand_axis(HAND_ACROSS, side)
	# These axes turn the finger direction (or the thumb's across direction) toward the palm.
	var finger_turn := fingers.cross(palm).normalized()
	var thumb_turn := across.cross(palm).normalized()
	rig.set_bone_pose_rotation(rig.find_bone("Fingers1" + suffix), Quaternion(finger_turn, wrap.x * KNUCKLE_SHARE))
	rig.set_bone_pose_rotation(rig.find_bone("Fingers2" + suffix), Quaternion(finger_turn, wrap.x * (1.0 - KNUCKLE_SHARE)))
	rig.set_bone_pose_rotation(rig.find_bone("Thumb" + suffix), Quaternion(thumb_turn, wrap.y))

## Middle of the palm surface and the direction the palm faces, in world
## space, from the measured hand frame (atleta_corpo.scn with finger bones).
## Falls back to experimental_palm's estimate on other models.
func palm_surface(side: float) -> Array:
	if not has_finger_bones(side):
		var estimate := experimental_palm(side)
		return [estimate.origin, -estimate.basis.z, estimate.basis.y]
	var rig := experimental_skeleton
	var hand := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Hand" + (".R" if side > 0.0 else ".L")))
	return [hand * _hand_axis(HAND_PALM, side), (hand.basis * -_hand_axis(HAND_BACK, side)).normalized(),
		(hand.basis * _hand_axis(HAND_FINGERS, side)).normalized()]

## From the wrist to the middle of the palm surface, for a hand whose fingers
## point along [param fingers] and whose palm faces [param palm] (any frame
## that is only rotated from the world, e.g. the athlete's). Lets a pose put
## the palm, not the fingertips, on a surface. Zero without the measured hand.
func palm_offset(side: float, fingers: Vector3, palm: Vector3) -> Vector3:
	if not has_finger_bones(side):
		return Vector3.ZERO
	var along := fingers.normalized()
	var back := -palm
	back = (back - along * back.dot(along)).normalized()
	# The right hand's across axis is fingers × back; the mirrored left hand's is its opposite.
	var across := along.cross(back) * (1.0 if side > 0.0 else -1.0)
	var scale := experimental_skeleton.global_basis.get_scale().x
	return (along * PALM_ALONG + across * PALM_ACROSS + back * PALM_DEPTH) * scale

## Shoulder joint of the imported skeleton, in world space. [param side] uses
## the same convention as reach_experimental_arm (> 0 = ".R" bones).
func experimental_shoulder(side: float) -> Vector3:
	var rig := experimental_skeleton
	var bone := rig.find_bone("UpperArm" + (".R" if side > 0.0 else ".L"))
	return rig.to_global(rig.get_bone_global_pose(bone).origin) if bone >= 0 else rig.global_position

## Shoulder-to-wrist length of the imported skeleton, in world units.
func experimental_arm_length(side: float) -> float:
	var rig := experimental_skeleton
	var suffix := ".R" if side > 0.0 else ".L"
	var lower := rig.find_bone("Forearm" + suffix)
	var hand := rig.find_bone("Hand" + suffix)
	if lower < 0 or hand < 0:
		return 0.3
	var scale := rig.global_basis.get_scale().x * current_arm_length_scale()
	return (rig.get_bone_rest(lower).origin.length() + rig.get_bone_rest(hand).origin.length()) * scale

## Middle of the palm and the forearm direction (wrist → fingers), world space.
## Props held in the hand (racket) attach here.
func experimental_palm(side: float) -> Transform3D:
	var rig := experimental_skeleton
	var suffix := ".R" if side > 0.0 else ".L"
	var lower := rig.find_bone("Forearm" + suffix)
	var hand := rig.find_bone("Hand" + suffix)
	if lower < 0 or hand < 0:
		return Transform3D(Basis(), rig.global_position)
	var elbow := rig.to_global(rig.get_bone_global_pose(lower).origin)
	var wrist := rig.to_global(rig.get_bone_global_pose(hand).origin)
	var along := elbow.direction_to(wrist)
	var side_axis := along.cross(Vector3.UP)
	if side_axis.length_squared() < 0.0001:
		side_axis = Vector3.RIGHT
	side_axis = side_axis.normalized()
	var scale := rig.global_basis.get_scale().x
	return Transform3D(Basis(side_axis, along, side_axis.cross(along)), wrist + along * 0.062 * scale)

## Turns the forearm about its own axis (pronation/supination, up to
## FOREARM_ROLL_MAX) so the palm faces [param desired] (rig space). The arm
## solver aims the bones but never twists them, so on its own a raised hand
## keeps its palm facing back.
func _roll_forearm(lower: int, along: Vector3, desired: Vector3, side := 1.0) -> void:
	var rig := experimental_skeleton
	var axis := along.normalized()
	if axis.is_zero_approx():
		return
	var pose := rig.get_bone_global_pose(lower)
	var rig_from_avatar := rig.global_basis.orthonormalized().inverse() * _avatar.global_basis.orthonormalized()
	# With rest rotations at identity the hand's basis equals the forearm's.
	var rest_palm := rig_from_avatar * Vector3(0, 0, -1)
	if measured_palm and has_finger_bones(side):
		rest_palm = -_hand_axis(HAND_BACK, side)
	var current := pose.basis.orthonormalized() * rest_palm
	var from := current - axis * current.dot(axis)
	var to := desired - axis * desired.dot(axis)
	if from.length_squared() < 0.0001 or to.length_squared() < 0.0001:
		return
	var angle := from.signed_angle_to(to, axis)
	angle = clampf(angle, -deg_to_rad(FOREARM_ROLL_MAX), deg_to_rad(FOREARM_ROLL_MAX))
	last_roll[lower] = rad_to_deg(angle)
	pose.basis = Basis(axis, angle) * pose.basis
	rig.set_bone_global_pose(lower, pose)

## Moves the elbow and wrist joints (and their blend helpers) out along the
## arm by [param factor]: the skinned arm stretches like a rubber hose, keeping
## its thickness and the hand's size. [param factor] is on top of the model's
## arm length (arm_length_scale()). Returns the factor applied.
func _set_arm_stretch(suffix: String, factor: float) -> float:
	factor = maxf(factor, 1.0)
	if absf(factor - 1.0) < 0.002:
		factor = 1.0
	if is_equal_approx(float(_stretch.get(suffix, 1.0)), factor) and factor == 1.0:
		return 1.0
	_stretch[suffix] = factor
	_place_arm_joints(suffix, factor)
	return factor

func _place_arm_joints(suffix: String, factor: float) -> void:
	var rig := experimental_skeleton
	for name in ["Forearm", "ElbowBlend", "Hand", "WristBlend", "ForearmTwist"]:
		var bone := rig.find_bone(name + suffix)
		if bone >= 0:
			rig.set_bone_pose_position(bone, rig.get_bone_rest(bone).origin * factor * current_arm_length_scale())

## Current stretch of one arm (1 = normal length).
func arm_stretch(side: float) -> float:
	return float(_stretch.get(".R" if side > 0.0 else ".L", 1.0))

func _apply_clavicle_rhythm(suffix: String, axis: Basis, upper_dir: Vector3) -> Basis:
	var clav := _bone("Clavicle" + suffix)
	if clav < 0:
		return Basis.IDENTITY
	var sgn := 1.0 if suffix == ".R" else -1.0
	# Scapulohumeral rhythm: elevating the arm above horizontal lifts the clavicle up to ~20 deg,
	# and reaching forward protracts it smoothly up to ~10 deg.
	var elev := clampf((upper_dir.y - 0.12) / 0.88, 0.0, 1.0) * 0.34
	var protract := clampf(upper_dir.z, -0.6, 0.85) * 0.16
	var rot := Basis(Vector3.UP, -sgn * protract) * Basis(Vector3.BACK, sgn * elev)
	_set_model_rotation("Clavicle" + suffix, axis, rot)
	return rot

func _update_arm_blends(suffix: String) -> void:
	var rig := experimental_skeleton
	var shoulder := _bone("ShoulderSupport" + suffix)
	var upper := _bone("UpperArm" + suffix)
	if shoulder >= 0 and upper >= 0:
		rig.set_bone_pose_rotation(shoulder, Quaternion.IDENTITY.slerp(rig.get_bone_pose_rotation(upper), 0.35))
	_sync_twist_support("UpperArmTwist" + suffix, "UpperArm" + suffix, "Forearm" + suffix)
	_sync_twist_support("ForearmTwist" + suffix, "Forearm" + suffix, "Hand" + suffix)
	for names in [["ElbowBlend", "Forearm"], ["WristBlend", "Hand"]]:
		var helper := _bone(names[0] + suffix)
		var joint := _bone(names[1] + suffix)
		if helper >= 0 and joint >= 0:
			rig.set_bone_pose_rotation(helper, Quaternion.IDENTITY.slerp(rig.get_bone_pose_rotation(joint), 0.5))


## The support follows the swing while carrying half the axial twist.
## Original joint transforms still locate the wrists and held sports equipment.
func _sync_twist_support(helper_name: String, source_name: String, next_name: String) -> void:
	var rig := experimental_skeleton
	var helper := _bone(helper_name)
	var source := _bone(source_name)
	var next := _bone(next_name)
	if helper < 0 or source < 0 or next < 0:
		return
	var axis := rig.get_bone_rest(next).origin.normalized()
	var rotation := rig.get_bone_pose_rotation(source).normalized()
	var projected := axis * Vector3(rotation.x, rotation.y, rotation.z).dot(axis)
	var twist := Quaternion(projected.x, projected.y, projected.z, rotation.w)
	if twist.length_squared() < 0.000001:
		twist = Quaternion.IDENTITY
	else:
		twist = twist.normalized()
	var swing := rotation * twist.inverse()
	rig.set_bone_pose_rotation(helper, (swing * Quaternion.IDENTITY.slerp(twist, 0.5)).normalized())


func _sync_neck_support() -> void:
	var rig := experimental_skeleton
	var support := _bone("NeckSupport")
	var head := _bone("Head")
	if support < 0 or head < 0:
		return
	var offset := rig.get_bone_pose_position(head) - rig.get_bone_rest(head).origin
	rig.set_bone_pose_position(support, rig.get_bone_rest(support).origin + offset * 0.35)
	rig.set_bone_pose_rotation(support, Quaternion.IDENTITY.slerp(rig.get_bone_pose_rotation(head), 0.35))
	rig.set_bone_pose_scale(support, Vector3.ONE.lerp(rig.get_bone_pose_scale(head), 0.25))


func _sync_leg_supports() -> void:
	var rig := experimental_skeleton
	for suffix in [".L", ".R"]:
		var knee := _bone("KneeSupport" + suffix)
		var shin := _bone("Shin" + suffix)
		if knee >= 0 and shin >= 0:
			rig.set_bone_pose_rotation(knee, Quaternion.IDENTITY.slerp(rig.get_bone_pose_rotation(shin), 0.5))
		var toe := _bone("Toes" + suffix)
		var foot := _bone("Foot" + suffix)
		if toe >= 0 and foot >= 0:
			# Real heel-strike -> mid-stance -> toe-off hinge: when the foot pitches down
			# into push-off, the toes dorsiflex cleanly so the forefoot stays planted on the floor.
			var foot_pitch := rig.get_bone_pose_rotation(foot).get_euler().x
			var bend := clampf(-foot_pitch * 0.55, -0.14, 0.42)
			var w := maxf(gait_weight, 0.35 if _gait_pump else 0.0)
			rig.set_bone_pose_rotation(toe, Quaternion(Vector3.RIGHT, bend * w))
