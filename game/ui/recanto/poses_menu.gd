extends RefCounted
## Movements shared by the athlete of the menus: the loading screen
## (sports_showcase.gd) and the sport pages (atleta_no_fundo.gd).
##
## Keepy-uppy: the kicking foot rises to meet the ball on its instep and drops
## back to the floor while the ball flies up and falls onto it again; the ball
## never sinks into the shoe (it rests on the instep measured on the bones).
##
## Racket: the hand turns to hold the handle the way the tennis game does
## (game/tennis/athlete_visual.gd), the fingers close round it, and the racket
## is then put in that real hand, so it is always between the fingers.
## Actor space throughout: the athlete faces +Z.

## One touch every JUGGLE_PERIOD s; the ball rises JUGGLE_RISE m over the
## instep, which comes up JUGGLE_LIFT m and JUGGLE_AHEAD m forward to meet
## it, staying up for JUGGLE_WINDOW of the cycle around the touch.
const JUGGLE_PERIOD := 0.52
const JUGGLE_RISE := 0.24
const JUGGLE_LIFT := 0.15
const JUGGLE_AHEAD := 0.12
const JUGGLE_WINDOW := 0.45
## Toes a little up as the foot meets the ball (radians; gait pitch: + is down).
const JUGGLE_TOES_UP := -0.22
## The instep (the laces) from the ankle, along the foot and up, in metres.
const INSTEP_AHEAD := 0.085
const INSTEP_UP := 0.035
## The grip of the tennis game (athlete_visual.gd): finger wrap, the turn from
## the handle to the fingers, the palm's offsets to the handle's axis.
const GRIP_WRAP := Vector2(1.62, 0.90)
const GRIP_TURN := PI * 0.5 - atan(0.42 / 0.82)
const GRIP_DEPTH := 0.019
const GRIP_SHIFT := 0.010
const GRIP_THUMB_SHIFT := 0.007

## Phase of the keepy-uppy at [param time] (s): 0 is the touch.
static func juggle_phase(time: float) -> float:
	return fposmod(time / JUGGLE_PERIOD, 1.0)

## How far up the foot is (0 on the floor, 1 meeting the ball) at [param u].
static func foot_raise(u: float) -> float:
	var from_touch := minf(u, 1.0 - u)
	return 0.5 + 0.5 * cos(PI * clampf(from_touch / (JUGGLE_WINDOW * 0.5), 0.0, 1.0))

## How high the ball's bottom is over the instep at its touch height, at [param u].
static func ball_rise(u: float) -> float:
	return 4.0 * JUGGLE_RISE * u * (1.0 - u)

## The motion side (palm_surface / pose_ankles key) whose ankle is on the
## athlete's [param actor_side] (actor space x sign).
static func motion_side(actor: Node3D, motion, actor_side: float) -> float:
	for side in [1.0, -1.0]:
		if motion.pose_ankles.has(side) and signf(actor.to_local(motion.pose_ankles[side]).x) == signf(actor_side):
			return side
	return actor_side

## Lifts the kicking foot (on the athlete's [param actor_side]) for the
## keepy-uppy at [param time]. Call before motion.animate (it bends the leg).
static func juggle_leg(actor: Node3D, motion, actor_side: float, time: float) -> void:
	motion.gait_feet = {}
	motion.gait_weight = 0.0
	if motion.experimental_skeleton == null or motion.pose_ankles.is_empty():
		return
	var side := motion_side(actor, motion, actor_side)
	var forward := actor.global_basis.z.normalized()
	var raise := foot_raise(juggle_phase(time))
	var rest: Vector3 = motion.pose_ankles[side]
	var ankle := rest + Vector3.UP * JUGGLE_LIFT * raise + forward * JUGGLE_AHEAD * raise
	motion.gait_feet = {side: {"ankle": ankle, "pitch": JUGGLE_TOES_UP * raise}}
	motion.gait_knees = forward
	motion.gait_right = forward.cross(Vector3.UP)
	motion.gait_knees_out = 0.0
	motion.gait_bounce = 0.0
	motion.gait_weight = 1.0

## The instep of the foot on [param side] (motion side), world, from its bones.
static func instep(motion, side: float) -> Vector3:
	var rig: Skeleton3D = motion.experimental_skeleton
	var suffix := ".R" if side > 0.0 else ".L"
	var foot := rig.find_bone("Foot" + suffix)
	var toes := rig.find_bone("Toes" + suffix)
	var ankle := rig.to_global(rig.get_bone_global_pose(foot).origin)
	var along := (rig.to_global(rig.get_bone_global_pose(toes).origin) - ankle) if toes >= 0 else Vector3.ZERO
	along.y = 0.0
	along = along.normalized() if along.length() > 0.001 else Vector3.ZERO
	return ankle + along * INSTEP_AHEAD + Vector3.UP * INSTEP_UP

## Puts [param ball] (radius [param radius]) on its keepy-uppy flight over
## the kicking foot at [param time], never inside the shoe. Call after
## motion.animate.
static func juggle_ball(actor: Node3D, motion, actor_side: float, ball: Node3D, radius: float, time: float) -> void:
	var u := juggle_phase(time)
	var forward := actor.global_basis.z.normalized()
	var lowered := 1.0 - foot_raise(u)
	if motion.experimental_skeleton == null or motion.pose_ankles.is_empty():
		ball.global_position = actor.to_global(Vector3(0.16 * actor_side, radius + ball_rise(u), 0.42))
		return
	var side := motion_side(actor, motion, actor_side)
	var now := instep(motion, side)
	# Where the instep is at the touch: up and ahead of where it is now.
	var touch := now + (Vector3.UP * JUGGLE_LIFT + forward * JUGGLE_AHEAD) * lowered
	var at := touch + Vector3.UP * (radius + ball_rise(u))
	at.y = maxf(at.y, now.y + radius)
	ball.global_position = at

## Hand orientation (actor space) that holds a racket whose handle points
## along [param handle] (grip to head) with its strings facing
## [param strings], for the hand on [param motion_side]: [fingers, palm].
static func racket_hand(handle: Vector3, strings: Vector3, motion_side: float) -> Array:
	var along := handle.normalized()
	var face := (strings - along * strings.dot(along)).normalized()
	return [along.rotated(face, -GRIP_TURN * signf(motion_side)), face]

## Closes the hand on [param side] (motion side) round a handle and puts
## [param racket] (sports_props.tennis_racket: handle along +Y from its
## origin, strings facing +Z, scale [param scale]) in it.
static func grip_racket(racket: Node3D, motion, side: float, scale: float) -> void:
	if motion.experimental_skeleton == null:
		return
	motion.set_hand_wrap(side, GRIP_WRAP)
	var surface: Array = motion.palm_surface(side)
	var facing: Vector3 = surface[1]
	var fingers: Vector3 = surface[2]
	var across := fingers.cross(-facing).normalized() * signf(side)
	var handle := (across * 0.82 + fingers * 0.42).normalized()
	var face := handle.cross(facing).normalized()
	var at: Vector3 = surface[0] + facing * GRIP_DEPTH + fingers * GRIP_SHIFT + across * GRIP_THUMB_SHIFT
	racket.global_transform = Transform3D(Basis(face, handle, face.cross(handle)).scaled(Vector3.ONE * scale), at)

## Centre of the strings of a sports_props tennis racket (racket space).
const STRINGS_CENTRE := Vector3(0.0, 0.48, 0.0)
## A ball's arc under gravity (m/s²; cartoon, slower than the real 9.8).
const BALL_GRAVITY := 6.0

## Where a ball of [param radius] sits on the strings of [param racket] at a
## hit, and the way the hit sends it (the strings' face toward the athlete's
## front), both in [param actor]'s space: [centre, direction].
static func strings_hit(racket: Node3D, actor: Node3D, radius: float) -> Array:
	var normal := racket.global_basis.z.normalized()
	if normal.dot(actor.global_basis.z) < 0.0:
		normal = -normal
	var centre := racket.to_global(STRINGS_CENTRE) + normal * radius
	return [actor.to_local(centre), (actor.global_basis.inverse() * normal).normalized()]

## A ball thrown from [param from] at time [param from_t] (s) to land exactly
## on [param to] at [param to_t], falling under BALL_GRAVITY: its place at
## [param t] (clamped to the throw).
static func arc(from: Vector3, to: Vector3, from_t: float, to_t: float, t: float) -> Vector3:
	var span := maxf(to_t - from_t, 0.001)
	var s := clampf(t - from_t, 0.0, span)
	var start := (to - from) / span + Vector3.UP * 0.5 * BALL_GRAVITY * span
	return from + start * s - Vector3.UP * 0.5 * BALL_GRAVITY * s * s

## Keyframes [[phase, palm, handle, strings], ...] (phase 0..1, ascending)
## sampled at [param phase]: [palm, handle, strings], eased between keys.
static func sample_stroke(keys: Array, phase: float) -> Array:
	if phase <= float(keys[0][0]):
		return [keys[0][1], keys[0][2], keys[0][3]]
	for i in range(1, keys.size()):
		if phase <= float(keys[i][0]):
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			var w := smoothstep(float(a[0]), float(b[0]), phase)
			return [(a[1] as Vector3).lerp(b[1], w), (a[2] as Vector3).lerp(b[2], w).normalized(),
				(a[3] as Vector3).lerp(b[3], w).normalized()]
	var last: Array = keys[-1]
	return [last[1], last[2], last[3]]
