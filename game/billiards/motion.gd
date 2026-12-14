extends RefCounted
## Own cueing/chalking layer on the existing Recanto skeleton. No arm stretch.
const LOOK := preload("res://game/avatar/avatar_look.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const TABLE := preload("res://game/billiards/table.gd")
const HAND := preload("res://game/tennis/hand_skin.gd")
const GAIT := preload("res://game/basketball/gait.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const P := preload("res://game/billiards/physics.gd")
## The table as solids for the body physics, table space: the body from the
## floor to the cloth (outer edge of the frame) and the four rails on top.
const FRAME_OUT := 0.18
const RAIL_TOP := 0.056
const WALK_TUNING := {"passada_cadencia": [[0.0, 1.55], [0.75, 2.65]],
	"passada_contato": [[0.0, 0.65], [0.75, 0.58]], "passada_meia_largura": 0.076}
const CORNERS := [Vector3(-1.025,0,1.75),Vector3(1.025,0,1.75),Vector3(1.025,0,-1.75),Vector3(-1.025,0,-1.75)]
const PERIMETER := 11.1
const WAITING_LANE := 0.65
var root: Node3D
var animator: MOTION
var cue: Node3D
var chalk_mesh: MeshInstance3D
var track := 0.0
var lane_offset := WAITING_LANE
var move_scale := 1.0
var stance := 0.0
var time := 0.0
var last_grip_error := 0.0
var grip_metrics := {}
var chalk_weight := 0.0
var chalk_phase := 0.0
var walk_weight := 0.0
var _walk_pace := 0.0
var _walk_vel := Vector3.ZERO
var _carry_cue_avoid := 0.0
var _carry_free_avoid := 0.0
var walk_gait := GAIT.new()
var walk_ankle := -1.0
var carry_grip_error := 0.0
var carry_head_clearance := 0.0
## How far the body physics pushed the athlete off the table this frame (m).
var table_push := 0.0
var guard: Node
## The share of LEAN this stance takes (-1 until chosen).
var _lean_share := -1.0
## Index of the current funny third-person aiming pose (cycles per shot).
var _aim_pose_idx := 0
## Optional forced pose index for testing/captures (-1 = automatic cycling).
var _aim_pose_override := -1
## The step out of the table as drawn (figure space), eased.
var _push_shown := Vector3.INF
## The drawn athlete's own turn on root.
var figure_rest_yaw := 0.0
## The shot being lined up (for the step beside the cue's line).
var _aim_white := Vector3.ZERO
var _aim_flat := Vector3.FORWARD
var _aim_weight := 0.0
var _aim_elev := 0.0
## The bridge chosen for the current stance (INF until down in it).
const BRIDGE_VIEW := preload("res://game/billiards/bridge_view.gd")
var skin_tint := Color("#b97950")
var _bridge_clearance := 0.0
var _grip_way := Vector3.ZERO
var _bridge_set := Vector3.INF
var _bridge_back := 0.26
var _bridge_pole_way := Vector3.ZERO
## The bridge elbow's side settled once down in the stance.
var _bridge_settled_way := Vector3.ZERO
## Where the bridge hand is drawn going to its settled spot.
var _bridge_shown := Vector3.INF
## Where the bridge hand rested, while getting up after the shot.
var _bridge_exit := Vector3.INF
## Temporally filtered hand targets so arm IK never snaps or flickers across
## walking corners, carry avoidance, or stance entry/exit transitions.
var _smooth_cue_target := Vector3.INF
var _smooth_free_target := Vector3.INF
var _smooth_cue_pole := Vector3.ZERO
var _smooth_free_pole := Vector3.ZERO
## The drawn athlete (under root) and where it sits on root: the body
## physics shifts the drawing off the table, root stays on its track.
var figure: Node3D
var figure_rest := Vector3.ZERO
const CARRY_TIP := 0.86
const CHALK_HALF := 0.011
## Cueing, the gripping hand holds the cue behind the shoulder, by the hip,
## as a real player does, this share of the arm's length from the shoulder:
## the forearm hangs under the raised elbow, always within reach whatever
## the body's turn and lean.
const GRIP_REACH := 0.8
## The farthest back the hand grips the cue (m from its tip).
const GRIP_MAX := 1.38
## The players' cue (m): full length regardless of avatar scale.
const CUE_LENGTH := 1.45
## Chalking: both hands in front of the chest (athlete space), the chalk this
## far up the cue from the right hand: within reach of both long arms (the
## left hand never reached the old spot, the right one now folded too far).
const CHALK_CENTER := Vector3(0.02, 0.86, 0.26)
const CHALK_TIP := 0.20
## The cue is solid against the table: its samples (cue space, from the butt
## to just behind the tip) stay this far (m) outside the rails and the bed.
const CUE_CLEAR := 0.016
## Most the cue tilts up (butt raised) to pass over the rail, degrees.
const CUE_MAX_PITCH := 34
const BALL_CUE_MAX_PITCH := 65
## Clearance and max pitch for the first-person view cue over the cushion nose,
## wooden rails, and metal pocket castings.
const VIEW_CUE_CLEAR := 0.015
const VIEW_CUE_MAX_PITCH := 38.0
const VIEW_BALL_CUE_MAX_PITCH := 65.0
## The bridge sits this far behind the white ball (m), or moves along the
## cue until the hand is BRIDGE_HEAD_CLEAR outside the big head leaning over
## it (bridge_distance(); the hand used to end up inside the head).
const BRIDGE_BACK := 0.26
## The lean over the table (bone, radians at the full lean) and the shares
## of it tried, deepest first: each stance takes the deepest one that keeps
## the big head over the cue (HEAD_CUE_ROOM), chosen once as it begins and
## kept until the athlete stands up again.
const LEAN := [["Spine", 0.30], ["Chest", 0.26]]
const LEAN_TRIES := [1.0, 0.90, 0.80, 0.70]
const AIM_POSE_BONES := ["Hips", "Spine", "Chest", "Neck", "Head", "Thigh.L", "Thigh.R", "Shin.L", "Shin.R", "Foot.L", "Foot.R"]
## Realistic, anatomically faithful third-person billiards stances.
## Each bone maps to Vector3(pitch, yaw, roll) in radians at full stance (amount = 1.0).
## Note: on this rig the athlete plays RIGHT-handed (CUE_HAND = -1 / .L is the
## character's right arm, FREE_HAND = +1 / .R is the character's left arm),
## so the front (bridge-side) leg is .R and the braced rear (cue-side) leg is .L.
const AIM_POSES := [
	{
		"name": "classica",
		"turn_extra": 0.04,
		"hips_shift": Vector3(0.0, 0.0, -0.04),
		"sway": Vector3(0.005, 0.0, 0.0),
		"bones": {
			"Hips": Vector3(0.26, 0.0, 0.0),
			"Spine": Vector3(0.15, 0.0, 0.0),
			"Chest": Vector3(0.10, 0.0, 0.0),
			"Neck": Vector3(-0.24, 0.0, 0.0),
			"Head": Vector3(-0.18, 0.0, 0.0),
			"Thigh.R": Vector3(-0.34, 0.0, -0.07),
			"Thigh.L": Vector3(-0.24, 0.0, 0.07),
			"Shin.R": Vector3(0.16, 0.0, 0.0),
			"Shin.L": Vector3(0.05, 0.0, 0.0),
			"Foot.R": Vector3(-0.10, 0.0, 0.0),
			"Foot.L": Vector3(-0.04, 0.0, 0.0),
		},
	},
	{
		"name": "precisao",
		"turn_extra": 0.08,
		"hips_shift": Vector3(0.0, 0.0, -0.05),
		"sway": Vector3(0.004, 0.0, 0.0),
		"bones": {
			"Hips": Vector3(0.30, 0.0, 0.0),
			"Spine": Vector3(0.16, 0.0, 0.0),
			"Chest": Vector3(0.10, 0.0, 0.0),
			"Neck": Vector3(-0.26, 0.0, 0.0),
			"Head": Vector3(-0.20, 0.0, 0.0),
			"Thigh.R": Vector3(-0.38, 0.0, -0.09),
			"Thigh.L": Vector3(-0.28, 0.0, 0.09),
			"Shin.R": Vector3(0.20, 0.0, 0.0),
			"Shin.L": Vector3(0.06, 0.0, 0.0),
			"Foot.R": Vector3(-0.12, 0.0, 0.0),
			"Foot.L": Vector3(-0.05, 0.0, 0.0),
		},
	},
]
## How fast the athlete steps out of the table (figure units per second).
const PUSH_EASE_SPEED := 0.8
## The cue passes this far (m) outside the trunk's side so the shaft and butt
## clear the shirt/hip cleanly while keeping the cue shoulder over the cue line.
const CUE_BODY_CLEAR := 0.115
## Share of the way down into the stance by which the athlete is already
## beside the cue (and, getting up, still is): the cue lies across while the
## stance is only partly there.
const CUE_SIDE_BY := 0.25
## How far the athlete turns side-on to the cue in the stance (radians).
const STANCE_TURN := 0.56
## Share of the way the bridge elbow turns toward its corrected side each
## frame while walking into the stance.
const BRIDGE_ELBOW_EASE := 0.2
const BRIDGE_ELBOW_RATE := 13.4
## How fast the bridge hand moves to its settled spot (m/s).
const BRIDGE_SETTLE_SPEED := 0.5
const BRIDGE_MAX := 0.92
## The nearest the bridge comes to the white ball (m).
const BRIDGE_MIN := 0.15
## The bridge hand stays within this share of the arm from its shoulder.
const BRIDGE_REACH := 0.93
const BRIDGE_HEAD_CLEAR := 0.06
static var cue_points := COLLIDER.rod_points(Vector3(0, 0, -CUE_LENGTH), Vector3(0, 0, -0.04), 16)
static var view_cue_points := _build_view_cue_points()

static func _build_view_cue_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	pts.append_array(COLLIDER.rod_points(Vector3(0, 0, -0.52), Vector3(0, 0, -0.015), 42))
	pts.append_array(COLLIDER.rod_points(Vector3(0, 0, -CUE_LENGTH), Vector3(0, 0, -0.56), 14))
	return pts

# A small twist around the cue axis while the working face stays on the tip.
static func chalk_pose(tip: Vector3, axis: Vector3, side: Vector3, elapsed: float) -> Transform3D:
	var turn := sin(elapsed * 25.0) * 0.30
	var basis := Basis.looking_at(axis, side, true).rotated(axis, turn)
	return Transform3D(basis, tip + axis * CHALK_HALF)

func build(parent: Node3D, look: Dictionary, index: int) -> void:
	root = Node3D.new()
	parent.add_child(root)
	skin_tint = look.get("skin",skin_tint)
	var model := LOOK.attach(root,look)
	root.scale = Vector3.ONE * ATHLETE_SCALE
	model.set_meta("physics_scale", ATHLETE_SCALE)
	animator = model.get_meta("motion") as MOTION
	animator.anatomical_wrist = true
	animator.measured_palm = true
	animator.forearm_roll = true
	animator.continuous_forearm_twist = true
	animator.forearm_twist_step = 16.0
	animator.wrist_limit = 42.0
	animator.stretch_limit = 1.0
	HAND.apply(model)
	figure = model
	figure_rest = model.position
	figure_rest_yaw = model.rotation.y
	guard = BODY_GUARD.of(model)
	if guard != null:
		# Billiards solves smooth, temporally filtered arm IK and table clearance
		# directly; disabling the unsmoothed post-frame BodyGuard prevents
		# 1-frame arm snaps and wrist distortions while walking or aiming.
		guard.enabled = false
	track = [1.025,5.55,7.6,9.2][index%4]
	_aim_pose_idx = index % AIM_POSES.size()
	root.position = _lane_position()
	root.rotation.y = atan2(-root.position.x,-root.position.z)
	cue = Node3D.new()
	parent.add_child(cue)
	# Non-overlapping end-to-end cue segments (wrap -> shaft -> ferrule -> tip)
	# so neither the tip nor the butt ever z-fights or flickers.
	TABLE.rod(cue,Vector3(0,0,-CUE_LENGTH),Vector3(0,0,-CUE_LENGTH+0.38),0.0145,Color("#262633"),0.0124)
	TABLE.rod(cue,Vector3(0,0,-CUE_LENGTH+0.38),Vector3(0,0,-0.025),0.0124,Color("#bb8954"),0.0055)
	TABLE.rod(cue,Vector3(0,0,-0.025),Vector3(0,0,-0.006),0.0055,Color("#eee1c4"),0.0054)
	TABLE.rod(cue,Vector3(0,0,-0.006),Vector3.ZERO,0.0054,Color("#468eb5"),0.0050)
	chalk_mesh = TABLE.box(parent,Vector3.ZERO,Vector3(0.022,0.022,0.022),Color("#4da2c2"))
	chalk_mesh.hide()

## The bridge elbow's pole [param way] made square to the arm's line
## [param along] (shoulder to hand) and kept on its [param outward] side: a
## pole near the arm's line flips the elbow to the other side of it.
static func _outer_pole(way: Vector3, along: Vector3, outward: Vector3) -> Vector3:
	var axis := along.normalized()
	var square := way - axis * way.dot(axis)
	var out := outward - axis * outward.dot(axis)
	if square.length_squared() < 0.0001 or square.normalized().dot(out.normalized()) < 0.3:
		square = square.normalized().slerp(out.normalized(), 0.6) if square.length_squared() > 0.0001 else out
	return square.normalized()

## Where the bridge hand rests under the cue at [param under] (world): places
## the open-bridge hand slightly toward the bridge-arm side and just beneath the
## cue shaft so the shaft sits cleanly in the thumb-index V-groove (even when
## elevated over a rail or ball), while never clipping below the cloth/rail.
static func bridge_rest(table: Node3D, under: Vector3, right := Vector3.ZERO) -> Vector3:
	var local := table.to_local(under)
	var clamped_x := clampf(local.x, -P.HALF.x - 0.145, P.HALF.x + 0.145)
	var clamped_z := clampf(local.z, -P.HALF.y - 0.145, P.HALF.y + 0.145)
	var top := BRIDGE_VIEW.surface(Vector3(clamped_x, local.y, clamped_z))
	# Offset slightly below the shaft center and laterally toward the bridge side
	# so the cue rides in the V-groove between thumb and index finger.
	var shaft_y := local.y - 0.022
	var base_world := table.to_global(Vector3(local.x, maxf(top + BRIDGE_LIFT, shaft_y), local.z))
	if right.length_squared() > 0.001:
		base_world -= right.normalized() * 0.020
	return base_world

## True when a head at [param head] ([param radius]) rides over the cue's
## line behind the [param white] ball (along [param direction], flat), as a
## player's chin over the cue.
static func head_over_cue(head: Vector3, radius: float, white: Vector3, direction: Vector3) -> bool:
	var from := white - direction * P.R
	var line := Geometry3D.get_closest_point_to_segment(head, from, from - direction * 1.2)
	return head.distance_to(line) >= radius * HEAD_CUE_ROOM and head.y > line.y

## How far back from the cue's resting [param tip] (along -[param strike]) the
## hand grips it: positioned behind the cue-hand shoulder (by the hip, ~90 deg
## pendulum elbow) and well separated from the bridge hand, while staying
## strictly within comfortable arm reach even on elevated rail shots.
static func grip_distance(tip: Vector3, strike: Vector3, shoulder: Vector3, arm: float, min_s := 0.56) -> float:
	var elev_t := smoothstep(0.12, 0.48, clampf(-strike.y, 0.0, 0.9))
	var shoulder_s := (shoulder - tip).dot(-strike)
	var behind := arm * lerpf(0.32, 0.16, elev_t)
	var max_s := CUE_LENGTH - 0.03
	var ideal := clampf(shoulder_s + behind, min_s, max_s)
	# Strictly respect reach_experimental_arm's minimum_reach (~0.54 * arm) and
	# maximum_reach (~0.90 * arm) so the IK solver never clamps and overshoots
	# the hand off the cue at diagonal/corner angles.
	var max_reach := arm * 0.90
	var min_reach := arm * 0.44
	var best_s := ideal
	var best_score := INF
	var s := min_s
	while s <= max_s + 0.001:
		var pt := tip - strike * s
		var dist := shoulder.distance_to(pt)
		var reach_miss := maxf(0.0, dist - max_reach) + maxf(0.0, min_reach - dist)
		# Strongly prefer gripping behind the shoulder (on the wrap) whenever
		# reachable; only switch to forward reach on extreme corner stretches
		# where the shoulder sits behind the cue butt.
		var front_pen := maxf(0.0, shoulder_s - s) * 4.5
		var score := reach_miss * 25.0 + front_pen + absf(s - ideal) * 0.35
		if score < best_score:
			best_score = score
			best_s = s
		s += 0.015
	return best_s

func _current_aim_pose() -> Dictionary:
	var idx := _aim_pose_override if _aim_pose_override >= 0 else _aim_pose_idx
	return AIM_POSES[posmod(idx, AIM_POSES.size())]

static func _foot_floor_y(sk: Skeleton3D) -> float:
	var low := INF
	for name in ["Foot.L", "Foot.R"]:
		var b := sk.find_bone(name)
		if b >= 0:
			low = minf(low, sk.get_bone_global_pose(b).origin.y)
	return low

## Leans the trunk by [param amount] of the active realistic billiards stance
## (from the poses in [param rest]) and steps the figure out of the [param table].
## On elevated ("jacked-up") shots, the forward lean automatically eases upright
## so the player stands taller over the rail just like in real pool.
func _lean(sk: Skeleton3D, rest: Dictionary, amount: float, table: Array, ease_dt := -1.0) -> void:
	var pose_def := _current_aim_pose()
	var bones_map: Dictionary = pose_def.bones
	var hips_bone := sk.find_bone("Hips")
	var rest_hips_pos: Vector3 = rest.get("_hips_pos", sk.get_bone_pose_position(hips_bone) if hips_bone >= 0 else Vector3.ZERO)
	var rest_foot_y: float = float(rest.get("_foot_y", 0.0))
	# Stand progressively taller when the cue is elevated over a rail or ball.
	var elev_upright := lerpf(1.0, 0.35, smoothstep(0.10, 0.52, _aim_elev))
	var lean_amt := amount * elev_upright
	var sway_vec: Vector3 = pose_def.get("sway", Vector3.ZERO) * (sin(time * 2.0) * lean_amt if ease_dt >= 0.0 else 0.0)
	for bone_name in AIM_POSE_BONES:
		var bone := sk.find_bone(bone_name)
		if bone < 0 or not rest.has(bone):
			continue
		var euler: Vector3 = bones_map.get(bone_name, Vector3.ZERO) * lean_amt
		if bone_name == "Hips":
			euler += sway_vec
		elif bone_name == "Head":
			euler -= sway_vec * 0.5
		var q := Quaternion(Vector3.RIGHT, euler.x) * Quaternion(Vector3.UP, euler.y) * Quaternion(Vector3.FORWARD, euler.z)
		sk.set_bone_pose_rotation(bone, (rest[bone] as Quaternion) * q)
	if hips_bone >= 0:
		var shift: Vector3 = (pose_def.get("hips_shift", Vector3.ZERO) as Vector3) * lean_amt
		sk.set_bone_pose_position(hips_bone, rest_hips_pos + shift)
		# Keep the lowest foot planted on the floor when hips/knees bend.
		if rest_foot_y < INF * 0.5:
			var cur_foot_y := _foot_floor_y(sk)
			if cur_foot_y < INF * 0.5:
				sk.set_bone_pose_position(hips_bone, rest_hips_pos + shift + Vector3(0.0, rest_foot_y - cur_foot_y, 0.0))
	animator._sync_neck_support()
	animator._sync_leg_supports()
	for suffix in [".R",".L"]: animator._place_arm_joints(suffix,1.0)
	# Side-on to the cue, as a real pool player stands: cue-side hip back,
	# bridge-side shoulder forward toward the table.
	var turn := (STANCE_TURN + float(pose_def.get("turn_extra", 0.0))) * (_aim_weight if ease_dt >= 0.0 else 1.0)
	figure.rotation.y = figure_rest_yaw - turn * CUE_SIDE
	var base := figure_rest
	figure.position = base
	var aim_w := _aim_weight if ease_dt >= 0.0 else 1.0
	# First align laterally beside the cue line so the cue runs cleanly past
	# the ribcage/hip under the cue-hand shoulder.
	if aim_w > 0.0:
		var right_flat := _aim_flat.cross(Vector3.UP).normalized() * CUE_SIDE
		var hips_lat := (COLLIDER.bone(animator, "Hips") - _aim_white).dot(right_flat)
		var chest_lat := (COLLIDER.bone(animator, "Chest") - _aim_white).dot(right_flat)
		var lateral := maxf(hips_lat, chest_lat)
		var room := COLLIDER.TORSO_RADIUS * COLLIDER.body_scale(animator) + CUE_BODY_CLEAR + 0.06 * smoothstep(0.15, 0.45, _aim_elev)
		var need := minf(0.0, -room - lateral)
		figure.position += root.global_basis.inverse() * (right_flat * need * smoothstep(0.0, CUE_SIDE_BY, aim_w))
	# Then enforce hard table collision push-out AFTER lateral alignment so the
	# athlete's torso, hips, or legs can NEVER be pushed inside the pool table.
	var pre_push := figure.position
	table_push = COLLIDER.push_out(animator, figure, table, 0.03).length()
	if ease_dt >= 0.0:
		var want := figure.position - base
		# Ease smoothly when stepping back toward the table, but snap outward
		# immediately whenever push-out is needed so the body never lags inside.
		if not _push_shown.is_finite():
			_push_shown = want
		else:
			_push_shown = _push_shown.move_toward(want, ease_dt * PUSH_EASE_SPEED)
		figure.position = base + _push_shown
		# Hard guarantee: if the eased position still penetrates the table,
		# push it cleanly outside right now.
		var extra := COLLIDER.push_out(animator, figure, table, 0.03)
		if extra.length_squared() > 0.000001:
			_push_shown = figure.position - base
			table_push = maxf(table_push, (figure.position - pre_push).length())

## How far behind the white ball (m, along the tilted cue line) the bridge hand
## rests: as near the ball as it comfortably reaches (from BRIDGE_MIN to
## BRIDGE_MAX), clear of the head and strictly within BRIDGE_REACH of the bridge
## arm from [param shoulder].
static func bridge_distance(white: Vector3, back: Vector3, right: Vector3, head: Vector3, radius: float, shoulder: Vector3, arm: float, strike := Vector3.ZERO) -> float:
	var cue_back := -strike.normalized() if strike.length_squared() > 0.001 else back.normalized()
	var tip_base := white + back * TABLE.P.R + Vector3.UP * 0.003
	var best := BRIDGE_BACK
	var best_miss := INF
	var d := BRIDGE_MIN
	while d <= BRIDGE_MAX + 0.001:
		var spot := tip_base + cue_back * d
		var dist_sh := spot.distance_to(shoulder)
		var miss := maxf(0.0, radius + BRIDGE_HEAD_CLEAR - spot.distance_to(head)) \
			+ maxf(0.0, dist_sh - arm * BRIDGE_REACH) * 4.0 \
			+ maxf(0.0, arm * 0.36 - dist_sh) * 4.0
		if miss <= 0.0:
			return d
		if miss < best_miss:
			best_miss = miss
			best = d
		d += 0.02
	return best

## The direction to strike along from [param tip] toward [param direction]
## (flat): tilted down at the tip, butt up, by the least whole degree that
## keeps the cue clear of the [param table]'s solids.
static func cue_aim(tip: Vector3, direction: Vector3, table: Array, ball_solids: Array = []) -> Vector3:
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	var max_pitch := BALL_CUE_MAX_PITCH if not ball_solids.is_empty() else CUE_MAX_PITCH
	for degrees in max_pitch + 1:
		var aim := (flat * cos(deg_to_rad(degrees)) + Vector3.DOWN * sin(deg_to_rad(degrees))).normalized()
		var xf := Transform3D(Basis.looking_at(aim, Vector3.UP, true), tip)
		if cue_gap(xf, table) >= 0.0 and ball_cue_gap(xf, ball_solids, CUE_CLEAR) >= 0.0:
			return aim
	return (flat * cos(deg_to_rad(max_pitch)) + Vector3.DOWN * sin(deg_to_rad(max_pitch))).normalized()

## Solids covering the bed, cushion noses (0.053 m), wooden rails, and metal
## pocket castings (0.060 m) for realistic first-person cue clearance without
## over-elevating when near the inner cushion lip.
static func view_table_shapes(xf: Transform3D) -> Array:
	var out_x := P.HALF.x + 0.186
	var out_z := P.HALF.y + 0.186
	var cush_h := 0.052 * 0.5
	var cush_w := 0.032 * 0.5
	var rail_h := 0.060 * 0.5
	var rail_w := 0.154 * 0.5
	var rail_cx := P.HALF.x + 0.032 + rail_w
	var rail_cz := P.HALF.y + 0.032 + rail_w
	return [
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H * 0.5, 0)), Vector3(out_x, TABLE.H * 0.5, out_z), "mesa"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(P.HALF.x + cush_w, TABLE.H + cush_h, 0)), Vector3(cush_w, cush_h, P.HALF.y + 0.032), "almofada"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(-P.HALF.x - cush_w, TABLE.H + cush_h, 0)), Vector3(cush_w, cush_h, P.HALF.y + 0.032), "almofada"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + cush_h, P.HALF.y + cush_w)), Vector3(P.HALF.x + 0.032, cush_h, cush_w), "almofada"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + cush_h, -P.HALF.y - cush_w)), Vector3(P.HALF.x + 0.032, cush_h, cush_w), "almofada"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(rail_cx, TABLE.H + rail_h, 0)), Vector3(rail_w, rail_h, out_z), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(-rail_cx, TABLE.H + rail_h, 0)), Vector3(rail_w, rail_h, out_z), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + rail_h, rail_cz)), Vector3(out_x, rail_h, rail_w), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + rail_h, -rail_cz)), Vector3(out_x, rail_h, rail_w), "tabela"),
	]

## Smallest clearance (m) between the first-person cue at [param xf] and
## [param solids] (cushion noses + wooden rails + metal castings).
static func view_cue_gap(xf: Transform3D, solids: Array) -> float:
	var worst := INF
	for local in view_cue_points:
		var sample := xf * local
		for shape in solids:
			if shape.kind == "box":
				var transform: Transform3D = shape.xf
				var delta := (sample - transform.origin) * transform.basis
				var excess := delta.abs() - (shape.half as Vector3)
				var gap := excess.max(Vector3.ZERO).length() + minf(0.0,excess[excess.max_axis_index()])
				worst = minf(worst,gap - VIEW_CUE_CLEAR)
			else:
				worst = minf(worst, float(COLLIDER.gap_to(shape, sample)[0]) - VIEW_CUE_CLEAR)
	return worst

## Elevated strike direction for the first-person view cue aimed from [param white]
## along [param direction]: smoothly raises the butt in 0.5° steps so the cue
## shaft never clips through the cushion edge, wooden rail, or metal castings.
static func view_cue_aim(white: Vector3, direction: Vector3, solids: Array, min_pitch_deg := 2.5, ball_solids: Array = []) -> Vector3:
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	if flat.length_squared() < 0.0001:
		return Vector3.FORWARD
	var tip := white - flat * P.R + Vector3.UP * 0.003
	var max_pitch := VIEW_BALL_CUE_MAX_PITCH if not ball_solids.is_empty() else VIEW_CUE_MAX_PITCH
	var steps := int(ceil((max_pitch - min_pitch_deg) * 2.0))
	# Raising the butt clears the horizontal bed, rails and resting balls.
	var low := 0
	var high := steps
	while low < high:
		var s := 0 if low == 0 else (low + high) >> 1
		var deg := minf(max_pitch, min_pitch_deg + float(s) * 0.5)
		var rad := deg_to_rad(deg)
		var aim := (flat * cos(rad) + Vector3.DOWN * sin(rad)).normalized()
		var xf := Transform3D(Basis.looking_at(aim, Vector3.UP, true), tip)
		if view_cue_gap(xf, solids) >= 0.002 and ball_cue_gap(xf, ball_solids, VIEW_CUE_CLEAR) >= 0.002:
			high = s
		else:
			low = s + 1
	var max_rad := deg_to_rad(minf(max_pitch, min_pitch_deg + low * 0.5))
	return (flat * cos(max_rad) + Vector3.DOWN * sin(max_rad)).normalized()

## Check the full shaft continuously, including its backward stroke.
static func ball_cue_gap(xf: Transform3D, ball_solids: Array, clearance: float) -> float:
	var worst := INF
	var start := xf.origin
	var end := xf * Vector3(0, 0, -CUE_LENGTH - 0.3)
	for ball in ball_solids:
		var center: Vector3 = ball.c
		var closest := Geometry3D.get_closest_point_to_segment(center, start, end)
		worst = minf(worst, closest.distance_to(center) - float(ball.r) - clearance)
	return worst

## Smallest gap (m) between a cue placed at [param xf] and the [param table]
## (below 0 it goes into the rail or the bed).
static func cue_gap(xf: Transform3D, table: Array) -> float:
	var worst := INF
	for local in cue_points:
		for shape in table:
			worst = minf(worst, float(COLLIDER.gap_to(shape, xf * local)[0]) - CUE_CLEAR)
	return worst

## Where a cue at [param xf] must move (world) to leave the [param table]'s
## solids by the shortest way: out of the side when it stands by the table,
## up when it lies over a rail.
static func cue_push(xf: Transform3D, table: Array) -> Vector3:
	var total := Vector3.ZERO
	for step in 8:
		var deepest := 0.0
		var normal := Vector3.UP
		for local in cue_points:
			var point := xf.origin + total + xf.basis * local
			for shape in table:
				var hit := COLLIDER.gap_to(shape, point)
				var gap := float(hit[0]) - CUE_CLEAR
				if gap < deepest:
					deepest = gap
					normal = hit[1]
		if deepest >= 0.0:
			break
		total += normal * -deepest
	return total

## The table's solids (world, from the table's [param xf]).
static func table_shapes(xf: Transform3D) -> Array:
	var out_x := P.HALF.x + FRAME_OUT
	var out_z := P.HALF.y + FRAME_OUT
	var rail := (RAIL_TOP * 0.5)
	return [
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H * 0.5, 0)), Vector3(out_x, TABLE.H * 0.5, out_z), "mesa"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(P.HALF.x + 0.105, TABLE.H + rail, 0)), Vector3(0.075, rail, out_z), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(-P.HALF.x - 0.105, TABLE.H + rail, 0)), Vector3(0.075, rail, out_z), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + rail, P.HALF.y + 0.105)), Vector3(out_x, rail, 0.075), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + rail, -P.HALF.y - 0.105)), Vector3(out_x, rail, 0.075), "tabela"),
	]

static func point(s: float) -> Vector3:
	s = fposmod(s,PERIMETER)
	for i in 4:
		var a: Vector3 = CORNERS[i]
		var b: Vector3 = CORNERS[(i+1)%4]
		var length := a.distance_to(b)
		if s <= length: return a.lerp(b,s/length)
		s -= length
	return CORNERS[0]

static func nearest(p: Vector3) -> float:
	var result := 0.0
	var best := INF
	var distance := 0.0
	for i in 4:
		var a: Vector3 = CORNERS[i]
		var b: Vector3 = CORNERS[(i+1)%4]
		var q := Geometry3D.get_closest_point_to_segment(p,a,b)
		if p.distance_squared_to(q) < best:
			best = p.distance_squared_to(q)
			result = distance+a.distance_to(q)
		distance += a.distance_to(b)
	return result

const STROKE_CONTACT := 0.22
## At the pool table the athletes play RIGHT-handed: the cue in the right hand
## (".L" bone, side -1 on this rig) and the bridge in the left hand (".R" bone,
## side +1). Every pose below is parameterized through CUE_HAND / FREE_HAND / CUE_SIDE.
const CUE_HAND := -1.0
const FREE_HAND := 1.0
## The cue hand's side in the athlete's own right/left terms: +1 when the cue
## is on the athlete's right (direction × up), -1 on the left.
const CUE_SIDE := -CUE_HAND
const ATHLETE_SCALE := 1.32
## Uniform hand bone scale so third-person hands match the sleeker first-person
## bridge hand proportions (bridge_view.gd HAND_SCALE = 0.78) instead of looking
## oversized at ATHLETE_SCALE = 1.32.
const HAND_VISUAL_SCALE := 0.68
## The bridge: open-bridge arch over the cloth/rail — fingers curled gently
## downward to plant on the felt while the thumb opens slightly to form the
## V-channel cradling the cue shaft.
const BRIDGE_LIFT := 0.016
const BRIDGE_WRAP := Vector2(1.05, -0.35)
## The head may come this close to the cue's line (share of its sphere's
## radius: the sphere is wider than the chin that rests over the cue).
const HEAD_CUE_ROOM := 0.75

static func cue_retraction(stroke: float, resting: float) -> float:
	if stroke < 0.0 or stroke >= 0.8:
		return resting
	if stroke < STROKE_CONTACT:
		return lerpf(0.14, 0.0, smoothstep(0.0, STROKE_CONTACT, stroke))
	if stroke < 0.36:
		return lerpf(0.0, -0.06, smoothstep(STROKE_CONTACT, 0.36, stroke))
	return lerpf(-0.06, resting, smoothstep(0.36, 0.8, stroke))

# Keep both knees outside the nearest face of the apron, including diagonal shots.
func _clear_knees() -> void:
	var edge := P.HALF + Vector2.ONE * FRAME_OUT
	var clearance := COLLIDER.THIGH_RADIUS * COLLIDER.body_scale(animator) + 0.015
	var outward := Vector3(signf(root.position.x),0,0) if absf(root.position.x)-edge.x > absf(root.position.z)-edge.y else Vector3(0,0,signf(root.position.z))
	var limit := (edge.x if outward.x != 0 else edge.y) + clearance
	var shift := 0.0
	for suffix in [".L", ".R"]:
		var knee := root.get_parent_node_3d().to_local(COLLIDER.bone(animator,"Shin"+suffix))
		shift = maxf(shift, limit - knee.dot(outward))
	figure.position += root.basis.inverse() * outward * shift * smoothstep(0.0,0.25,stance)

func _lane_position() -> Vector3:
	var centerline := point(track)
	return centerline + centerline.normalized() * lane_offset

func update(dt: float, goal: float, facing: Vector3, active: bool, white: Vector3, direction: Vector3, stroke: float, chalking: float, waiting_lane := false, extra_lane := 0.0, ball_solids: Array = [], free_target := Vector3.INF, resting_pull := 0.04) -> void:
	time += dt
	chalk_weight = move_toward(chalk_weight,1.0 if chalking > 0 else 0.0,dt*5)
	if chalking > 0: chalk_phase = chalking
	var difference := wrapf(goal-track,-PERIMETER*0.5,PERIMETER*0.5)
	# Keep a generous walking clearance off the table frame while traveling around
	# the rail so swinging arms and the carried cue never scrape the cushion and
	# trigger BodyGuard snaps, then glide smoothly into lane_offset=0 at the shot.
	var walk_clearance := 0.0 if waiting_lane else smoothstep(0.06, 0.35, absf(difference)) * 0.38
	var lane_goal := (WAITING_LANE if waiting_lane else walk_clearance) + maxf(extra_lane, 0.0)
	var dist_to_goal := Vector2(difference, lane_goal - lane_offset).length()
	var max_pace := 1.35 if active and not waiting_lane else 0.85
	var min_pace := 0.45 if active and not waiting_lane else 0.32
	var target_pace := lerpf(min_pace, max_pace, smoothstep(0.02, 0.24, dist_to_goal)) * move_scale if dist_to_goal > 0.002 else 0.0
	_walk_pace = move_toward(_walk_pace, target_pace, dt * 5.0 * move_scale)
	var max_move := maxf(_walk_pace, 0.16) * dt
	var lane_step := clampf(lane_goal - lane_offset, -max_move, max_move)
	var step := clampf(difference, -max_move, max_move)
	# Share one walking speed budget between following the rail and changing lanes.
	var step_scale := minf(1.0, max_move / maxf(Vector2(step, lane_step).length(), 0.000001))
	step *= step_scale
	track = fposmod(track+step,PERIMETER)
	var old := root.position
	lane_offset += lane_step * step_scale
	if free_target.is_finite():
		root.position = root.position.move_toward(free_target, dt * 1.8 * move_scale)
		track = nearest(root.position)
	else:
		root.position = root.position.move_toward(_lane_position(), maxf(max_move, dt * 1.35))
	var raw_vel := (root.position - old) / maxf(dt, 0.001)
	_walk_vel = _walk_vel.lerp(raw_vel, 1.0 - exp(-12.0 * dt))
	var moving := raw_vel.length() > 0.03
	walk_weight = move_toward(walk_weight,1.0 if moving else 0.0,dt*4.0)
	var desired := root.position.direction_to(facing)
	if active and stance > 0.05 and not free_target.is_finite():
		# In aiming stance, always face along the actual cue aim direction
		# (not _walk_vel or a corner-skewed vector to the white ball) so the
		# torso never twists across the cue at diagonal/corner angles.
		desired = direction
	elif moving and _walk_vel.length() > 0.05:
		desired = _walk_vel
	desired.y = 0
	var yaw_rate := 12.0 if (active and stance > 0.05 and not free_target.is_finite()) else 7.0
	if desired.length_squared() > 0.0001: root.rotation.y = lerp_angle(root.rotation.y,atan2(desired.x,desired.z),1-exp(-dt*yaw_rate))
	var stance_dist := 0.32 if stance > 0.5 else 0.10
	var stance_lane := 0.08 if stance > 0.5 else 0.02
	stance = move_toward(stance,1.0 if active and not free_target.is_finite() and root.position.distance_to(_lane_position()) < 0.12 and lane_offset < stance_lane and absf(difference) < stance_dist and chalking <= 0 else 0.0,dt*2.8*move_scale)
	var stance_weight := smoothstep(0.0, 1.0, stance)
	animator.alive = 0.12
	var sk := animator.experimental_skeleton
	_update_walk(sk, raw_vel, dt)
	animator.animate("idle",dt,1.0,true,-1.0,true)
	var table := view_table_shapes(root.get_parent().global_transform)
	var strike := view_cue_aim(white, direction, table, 2.5, ball_solids) if stance_weight > 0.0 else direction
	_aim_elev = clampf(-strike.y, 0.0, 0.9) if stance_weight > 0.0 else 0.0
	if sk != null:
		# Over the table the athlete leans as far as the big head allows: it
		# stays above and behind the cue with room for the bridge hand in front
		# of it (full lean put the head over the white ball, the bridge hand
		# inside the head). Leaning, the chest and hips stay outside the table:
		# the athlete steps back as much as the body physics asks (before the
		# arms reach for the cue, so the grip is solved from where he stands).
		var spine_rest := {}
		for bone_name in AIM_POSE_BONES:
			var bone := sk.find_bone(bone_name)
			if bone >= 0: spine_rest[bone] = sk.get_bone_pose_rotation(bone)
		var hips_bone := sk.find_bone("Hips")
		if hips_bone >= 0:
			spine_rest["_hips_pos"] = sk.get_bone_pose_position(hips_bone)
		spine_rest["_foot_y"] = _foot_floor_y(sk)
		_aim_white = white
		_aim_flat = Vector3(direction.x, 0.0, direction.z).normalized()
		if stance_weight <= 0.0:
			if _lean_share >= 0.0:
				_aim_pose_idx = (_aim_pose_idx + 1) % AIM_POSES.size()
			_lean_share = -1.0
		elif _lean_share < 0.0:
			for share in LEAN_TRIES:
				_lean(sk, spine_rest, float(share), table)
				_lean_share = float(share)
				if head_over_cue(COLLIDER.head_center(animator), COLLIDER.head_radius(animator), white, _aim_flat):
					break
		_aim_weight = stance_weight
		_lean(sk, spine_rest, stance_weight * maxf(_lean_share, 0.0), table, dt)
		if stance > 0.0:
			_clear_knees()
			# Final hard clamp against the table frame after knee clearance so
			# no bone (legs, hips, torso, or head) can ever enter the table.
			COLLIDER.push_out(animator, figure, table, 0.03)
		for suffix in [".L", ".R"]:
			var hb := sk.find_bone("Hand" + suffix)
			if hb >= 0:
				sk.set_bone_pose_scale(hb, Vector3.ONE * HAND_VISUAL_SCALE)
	var carry_data := _carry(dt, stance_weight <= 0.0)
	var back := -direction
	# Toward the cue hand's side (the athlete's left here, CUE_SIDE).
	var right := direction.cross(Vector3.UP) * CUE_SIDE
	var retract := cue_retraction(stroke, resting_pull)
	# Lined up on the white ball the cue tilts up just enough to clear the rail
	# (as a player raises the butt), and slides along its own line, so the
	# bridge under it stays put through the stroke.
	var base_tip := white + back * TABLE.P.R + Vector3.UP * 0.003
	var tip := base_tip - strike * retract
	if stance_weight <= 0.0:
		_grip_way = Vector3.ZERO
		_bridge_clearance = 0.0
		_bridge_pole_way = Vector3.ZERO
		_bridge_set = Vector3.INF
		_bridge_shown = Vector3.INF
		_bridge_exit = Vector3.INF
	if stance_weight > 0.0:
		var shoulder := animator.experimental_shoulder(CUE_HAND)
		var arm_cue := animator.experimental_arm_length(CUE_HAND)
		var shoulder_l := animator.experimental_shoulder(FREE_HAND)
		var arm_free := animator.experimental_arm_length(FREE_HAND)
		# Choose the bridge distance along the 3D tilted cue shaft so it is
		# reachable by the bridge arm and clear of the head.
		var settled := stance_weight >= 0.999
		if not settled or not _bridge_set.is_finite() or stroke < 0.0:
			_bridge_back = bridge_distance(white, back, right, COLLIDER.head_center(animator), COLLIDER.head_radius(animator), shoulder_l, arm_free, strike)
		var bridge_back := _bridge_back
		# Measure grip_length from base_tip along the 3D tilted cue shaft,
		# staying well behind the bridge (real pool hand separation) and
		# strictly within pendulum arm reach of the cue-hand shoulder.
		var min_grip := maxf(bridge_back + 0.40, 0.56)
		var grip_length := grip_distance(base_tip, strike, shoulder, arm_cue, min_grip)
		# Place the cue smoothly from carry hold into the shot line, arcing
		# gently outward on the cue-hand side during entry/exit so the butt
		# never sweeps through the torso or snaps via body collision push-out.
		var carry_quat: Quaternion = carry_data.cue_quat
		var carry_grip: Vector3 = carry_data.cue_target
		var hold := lerpf(CARRY_TIP, grip_length, stance_weight)
		var shot_grip := tip - strike * grip_length
		var cue_arc := right * (0.10 * sin(PI * stance_weight))
		cue.quaternion = carry_quat.slerp(Basis.looking_at(strike, Vector3.UP, true).get_rotation_quaternion(), stance_weight)
		cue.position = carry_grip.lerp(shot_grip, stance_weight) + cue_arc + cue.basis.z * hold
		var push_vec := cue_push(cue.global_transform, table)
		cue.position += push_vec
		var cue_axis := cue.basis.z.normalized()
		# Final grip point directly on the cue shaft; re-clamp along the shaft
		# if retract/backswing leaves the comfortable [min_reach, max_reach] band.
		var grip := cue.position - cue_axis * hold
		var grip_dist_sh := shoulder.distance_to(grip)
		if settled and (grip_dist_sh > arm_cue * 0.90 or grip_dist_sh < arm_cue * 0.44):
			var clamped_hold := grip_distance(cue.position, cue_axis, shoulder, arm_cue, min_grip)
			grip = cue.position - cue_axis * clamped_hold
		# Bridge point directly under the tilted cue shaft, offset slightly
		# toward the bridge-arm side so the shaft sits in the thumb-index V-groove.
		var line_at := (base_tip + push_vec) - strike * bridge_back
		var bridge_target := bridge_rest(root.get_parent(), line_at, right)
		var carry_palm: Vector3 = carry_data.free_target
		var arc := Vector3.UP * (0.065 * sin(PI * stance_weight))
		var bridge: Vector3
		if settled:
			_bridge_set = bridge_target
			_bridge_shown = _bridge_shown.lerp(_bridge_set, 1.0 - exp(-24.0 * dt)) if (_bridge_shown.is_finite() and dt > 0.0) else _bridge_set
			bridge = _bridge_shown
			_bridge_exit = bridge
		elif _bridge_exit.is_finite():
			bridge = carry_palm.lerp(_bridge_exit, stance_weight) + arc
			_bridge_shown = bridge
		else:
			bridge = carry_palm.lerp(bridge_target, stance_weight) + arc
			_bridge_shown = bridge
		# Clean, continuous elbow poles (never whipped by multi-pass collision loops):
		# - Cue arm: real billiards pendulum — elbow UP, slightly BACK and OUTWARD.
		# - Bridge arm: elbow OUTWARD and gently UP over the rail so the forearm
		#   clears the table and torso naturally without detaching the hand.
		var carry_basis := root.global_basis.orthonormalized()
		var carry_fingers := carry_basis * Vector3(0, -0.2, 1).normalized()
		var elev_blend := smoothstep(0.10, 0.45, _aim_elev)
		# When the grip hand is behind the shoulder (normal shot), hold the
		# elbow high for a classic vertical pendulum. When reaching forward on
		# a long diagonal/corner shot, lower the elbow smoothly outward so the
		# arm never folds up over the head.
		var forward_reach := smoothstep(0.04, -0.22, (grip - shoulder).dot(-strike))
		var high_t := maxf(elev_blend, forward_reach)
		var grip_elbow_dir := (Vector3.UP * lerpf(0.95, 0.12, high_t) + back * lerpf(0.20, 0.32, high_t) + right * lerpf(0.45, 0.95, high_t)).normalized()
		var carry_cue_pole_dir: Vector3 = ((carry_data.cue_pole as Vector3) - shoulder).normalized()
		var grip_way := carry_cue_pole_dir.slerp(grip_elbow_dir, stance_weight)
		grip_way = _outer_pole(grip_way, grip - shoulder, right)
		grip_way.y = maxf(grip_way.y, lerpf(0.50, 0.06, high_t))
		grip_way = grip_way.normalized()
		if _grip_way != Vector3.ZERO and dt > 0.0:
			grip_way = _grip_way.slerp(grip_way, 1.0 - exp(-14.0 * dt)).normalized()
		_grip_way = grip_way
		var bridge_elbow_dir := (-right * 0.90 + Vector3.UP * lerpf(0.28, 0.52, elev_blend) + back * 0.16).normalized()
		var carry_free_pole_dir: Vector3 = ((carry_data.free_pole as Vector3) - shoulder_l).normalized()
		var bridge_way := carry_free_pole_dir.slerp(bridge_elbow_dir, stance_weight)
		bridge_way = _outer_pole(bridge_way, bridge - shoulder_l, -right)
		bridge_way.y = maxf(bridge_way.y, 0.12)
		bridge_way = bridge_way.normalized()
		if _bridge_pole_way != Vector3.ZERO and dt > 0.0:
			bridge_way = _bridge_pole_way.slerp(bridge_way, 1.0 - exp(-14.0 * dt)).normalized()
		_bridge_pole_way = bridge_way
		# Natural hand orientations:
		# - Cue hand: hanging pendulum fist wrapping the cue shaft.
		# - Bridge hand: palm down/tilted with the shaft, fingers along the cue.
		var natural_down := (Vector3.DOWN + strike * 0.18).normalized()
		var grip_fingers := carry_fingers.slerp(natural_down, stance_weight)
		var grip_normal := (-carry_basis.x * CUE_HAND).slerp(-right, stance_weight)
		var grip_wrap := Vector2(2.35, 1.35).lerp(Vector2(2.60, 1.45), stance_weight)
		var bridge_ahead := strike.normalized() if strike.length_squared() > 0.001 else Vector3(direction.x, 0.0, direction.z).normalized()
		# Ergonomic open-bridge orientation (matching bridge_view.gd): slight
		# inward yaw toward the cue line and gentle roll so the pinky side rests
		# on the felt while the thumb-index V-groove rises to cradle the shaft.
		var bridge_dir := (bridge_ahead + right * 0.22 - Vector3.UP * 0.14).normalized()
		var bridge_down := (Vector3.DOWN - right * 0.12 - bridge_dir * (Vector3.DOWN - right * 0.12).dot(bridge_dir)).normalized()
		var bridge_fingers := Vector3.DOWN.slerp(bridge_dir, stance_weight)
		var bridge_normal := (-carry_basis.x * FREE_HAND).slerp(bridge_down, stance_weight)
		var bridge_wrap := Vector2(0.22, 0.35).lerp(BRIDGE_WRAP, stance_weight)
		# Solve each arm ONCE with exact target (no _carry double-filtering).
		_reach(CUE_HAND, grip, shoulder + _grip_way, grip_fingers, grip_normal, grip_wrap, 0.0)
		_reach(FREE_HAND, bridge, shoulder_l + _bridge_pole_way, bridge_fingers, bridge_normal, bridge_wrap, 0.0)
		last_grip_error = animator.palm_surface(CUE_HAND)[0].distance_to(grip)
		grip_metrics = {"target":grip,"shoulder":shoulder,"arm":arm_cue,"palm":animator.palm_surface(CUE_HAND)[0],"stance":stance}
	if chalk_weight > 0:
		var basis := root.global_basis.orthonormalized()
		var axis := (Vector3.UP * 0.75 + basis.z * 0.66).normalized()
		var center := root.to_global(CHALK_CENTER)
		var w := smoothstep(0.0,1.0,chalk_weight)
		var right_goal: Vector3 = (animator.palm_surface(CUE_HAND)[0] as Vector3).lerp(center,w)
		var cue_axis := cue.basis.z.normalized().slerp(axis,w)
		_reach(CUE_HAND,right_goal,root.to_global(Vector3(0.45 * CUE_HAND,0.95,0)),cue_axis,-basis.x * CUE_HAND,Vector2(1,1))
		cue.position = (animator.palm_surface(CUE_HAND)[0] as Vector3)+cue_axis*lerpf(CARRY_TIP,CHALK_TIP,w)
		cue.basis = Basis.looking_at(cue_axis,basis.x,true)
		chalk_mesh.transform = chalk_pose(cue.position,cue_axis,basis.x,chalk_phase)
		var left_goal: Vector3 = (animator.palm_surface(FREE_HAND)[0] as Vector3).lerp(
			chalk_mesh.position + basis.x * 0.025 * FREE_HAND,w)
		_reach(FREE_HAND,left_goal,root.to_global(Vector3(0.4 * FREE_HAND,1,0)),cue_axis,-basis.x * FREE_HAND,Vector2(0.65,0.8))
	chalk_mesh.visible = chalk_weight > 0.75
	# Carried or chalked, the cue rides on the hand and stays out of the body;
	# lined up on the white ball it must not move, so the body physics leaves it.
	if guard != null:
		# Anchor the bridge hand (and the cue grip hand once down in stance) so
		# BodyGuard only turns elbows and never yanks either hand off the cue.
		var anchored_hands: Array = []
		if stance_weight > 0.0:
			anchored_hands.append(FREE_HAND)
		if stance_weight > 0.5:
			anchored_hands.append(CUE_HAND)
		guard.anchor("ponte", anchored_hands)
		if stance_weight < 0.5:
			guard.hold("taco", COLLIDER.held(cue, [CUE_HAND], COLLIDER.rod_points(Vector3(0,0,-CUE_LENGTH), Vector3.ZERO, 9), 0.015, "taco"))
		else:
			guard.release("taco")

func _table_lift(side: float) -> float:
	var lift := 0.0
	var scale := COLLIDER.body_scale(animator)
	for sample in COLLIDER.arm_samples(animator,side):
		var point: Vector3 = root.get_parent().to_local(sample[0])
		var radius := float(COLLIDER.PART_RADII[sample[1]]) * scale
		var edge := BRIDGE_VIEW.clearance(point)
		if edge < -0.186 - radius: continue
		var top := TABLE.H + (0.060 if edge < radius else 0.0)
		lift = maxf(lift,top + radius + 0.002 - point.y)
	return minf(lift,0.12)

func _update_walk(sk: Skeleton3D, velocity: Vector3, dt: float) -> void:
	animator.gait_weight = walk_weight if sk != null else 0.0
	if animator.gait_weight <= 0.0:
		walk_gait.release()
		return
	if walk_ankle < 0.0:
		var rest := sk.get_bone_global_rest(sk.find_bone("Foot.R")).origin
		walk_ankle = sk.to_global(rest).y - root.global_position.y
	var forward := root.global_basis.z.normalized()
	var right := forward.cross(Vector3.UP)
	walk_gait.rest_feet = animator.pose_ankles
	walk_gait.settle = 1.0 - smoothstep(0.02, 0.30, velocity.length())
	walk_gait.advance(WALK_TUNING, dt, velocity.length())
	var feet := walk_gait.feet(WALK_TUNING, root.global_position, right, velocity, walk_ankle)
	animator.gait_bounce = float(feet.bounce)
	feet.erase("bounce")
	animator.gait_feet = feet
	animator.gait_right = right
	animator.gait_knees = forward

func _carry(dt := 0.0, apply_arms := true) -> Dictionary:
	var basis := root.global_basis.orthonormalized()
	# Smoothly tuck/lift whichever arm is on the table-facing side when walking
	# close to the rail, just as a real player clears the table edge, so BodyGuard
	# never has to snap the hands or cue frame-to-frame.
	var to_table := Vector3(-root.position.x, 0.0, -root.position.z)
	if to_table.length_squared() > 0.0001:
		to_table = to_table.normalized()
	var edge_dist := maxf(absf(root.position.x) - (P.HALF.x + FRAME_OUT), absf(root.position.z) - (P.HALF.y + FRAME_OUT))
	var near_table := 1.0 - smoothstep(0.32, 0.78, edge_dist)
	var cue_side_toward := clampf((basis.x * CUE_HAND).dot(to_table) + 0.35, 0.0, 1.0) * near_table
	var free_side_toward := clampf((basis.x * FREE_HAND).dot(to_table) + 0.25, 0.0, 1.0) * near_table
	var ease := 1.0 - exp(-5.0 * dt) if dt > 0.0 else 1.0
	_carry_cue_avoid = lerpf(_carry_cue_avoid, cue_side_toward * maxf(walk_weight, 1.0 - smoothstep(0.0, 0.15, stance)), ease)
	_carry_free_avoid = lerpf(_carry_free_avoid, free_side_toward * walk_weight, ease)
	var stride := -sin(walk_gait.phase * TAU)
	var breath := sin(time * 1.9 + track * 0.25) * (1.0 - walk_weight)
	var free_swing := (stride * 0.12 * walk_weight + breath * 0.025) * (1.0 - _carry_free_avoid * 0.85)
	var cue_bob := sin(walk_gait.phase * TAU) * 0.012 * walk_weight
	# Keep the cue carried comfortably upright (tilted only slightly forward)
	# and lift both hands cleanly above the 0.84 m rail when walking near the
	# table so BodyGuard never snaps or flickers the arms.
	var cue_local := Vector3(
		lerpf(0.35, 0.31, _carry_cue_avoid) * CUE_HAND,
		lerpf(0.70, 0.86, _carry_cue_avoid) + cue_bob,
		lerpf(0.08, 0.16, _carry_cue_avoid))
	var cue_pole := Vector3(
		0.45 * CUE_HAND,
		lerpf(0.84, 0.94, _carry_cue_avoid),
		lerpf(-0.08, -0.12, _carry_cue_avoid))
	# Free hand: cleanly clear of the hip/pelvis capsule with gentle walking swing
	# and raised smoothly above the rail when walking on the table-facing side.
	var free_local := Vector3(
		lerpf(0.28, 0.29, _carry_free_avoid) * FREE_HAND,
		lerpf(0.50, 0.78, _carry_free_avoid) + 0.012 * breath + free_swing * free_swing * 1.5,
		lerpf(0.06, 0.14, _carry_free_avoid) + free_swing)
	var free_pole := Vector3(0.36 * FREE_HAND, lerpf(0.62, 0.82, _carry_free_avoid), -0.16 + free_swing * 0.40)
	var cue_world := root.to_global(cue_local)
	var cue_pole_world := root.to_global(cue_pole)
	var free_world := root.to_global(free_local)
	var free_pole_world := root.to_global(free_pole)
	var axis := (Vector3.UP * lerpf(1.0, 0.96, _carry_cue_avoid) + basis.z * lerpf(0.06 * walk_weight, 0.26, _carry_cue_avoid)).normalized()
	var cue_basis := Basis.looking_at(axis, basis.z, true)
	if apply_arms:
		_reach(CUE_HAND, cue_world, cue_pole_world, basis * Vector3(0, -0.2, 1).normalized(), -basis.x * CUE_HAND, Vector2(2.45, 1.35), dt)
		_reach(FREE_HAND, free_world, free_pole_world, Vector3.DOWN, -basis.x * FREE_HAND, Vector2(0.22, 0.35), dt)
		var palm := animator.palm_surface(CUE_HAND)
		var contact: Vector3 = palm[0] + palm[1] * 0.006
		cue.position = contact + axis * CARRY_TIP
		cue.basis = cue_basis
		carry_grip_error = (cue.position - axis * CARRY_TIP).distance_to(palm[0])
		var sk := animator.experimental_skeleton
		var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))
		var center := head.origin + head.basis.y.normalized() * 0.22
		carry_head_clearance = Geometry3D.get_closest_point_to_segment(center, cue.position, cue.position - axis * CUE_LENGTH).distance_to(center) - 0.27
	return {
		"cue_target": cue_world,
		"cue_pole": cue_pole_world,
		"free_target": free_world,
		"free_pole": free_pole_world,
		"cue_quat": cue_basis.get_rotation_quaternion(),
	}

## [param pole] is a point the elbow bends toward (world); the arm solver
## takes a direction, so it is measured from the shoulder. When [param dt] > 0,
## target and pole are smoothly filtered to eliminate any frame-to-frame flicker.
func _reach(side: float, target: Vector3, pole: Vector3, fingers: Vector3, normal: Vector3, wrap: Vector2, dt := 0.0) -> void:
	animator.set_hand_wrap(side, wrap)
	var shoulder := animator.experimental_shoulder(side)
	var pole_dir := (pole - shoulder)
	if pole_dir.length_squared() > 0.00001:
		pole_dir = pole_dir.normalized()
	else:
		pole_dir = Vector3.DOWN
	if dt > 0.0:
		var a := 1.0 - exp(-22.0 * dt)
		if side == CUE_HAND:
			_smooth_cue_target = target if not _smooth_cue_target.is_finite() else _smooth_cue_target.lerp(target, a)
			_smooth_cue_pole = pole_dir if _smooth_cue_pole == Vector3.ZERO else _smooth_cue_pole.slerp(pole_dir, a).normalized()
			target = _smooth_cue_target
			pole_dir = _smooth_cue_pole
		else:
			_smooth_free_target = target if not _smooth_free_target.is_finite() else _smooth_free_target.lerp(target, a)
			_smooth_free_pole = pole_dir if _smooth_free_pole == Vector3.ZERO else _smooth_free_pole.slerp(pole_dir, a).normalized()
			target = _smooth_free_target
			pole_dir = _smooth_free_pole
	else:
		if side == CUE_HAND:
			_smooth_cue_target = target
			_smooth_cue_pole = pole_dir
		else:
			_smooth_free_target = target
			_smooth_free_pole = pole_dir
	var sk := animator.experimental_skeleton
	var hand := sk.find_bone("Hand.R" if side > 0 else "Hand.L")
	for i in 5:
		var wrist := sk.to_global(sk.get_bone_global_pose(hand).origin)
		var palm: Vector3 = animator.palm_surface(side)[0]
		animator.reach_experimental_arm(side, target - (palm - wrist), pole_dir, fingers, normal)
