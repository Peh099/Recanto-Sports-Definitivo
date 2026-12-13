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
## The step out of the table as drawn (figure space), eased.
var _push_shown := Vector3.INF
## The drawn athlete's own turn on root.
var figure_rest_yaw := 0.0
## The shot being lined up (for the step beside the cue's line).
var _aim_white := Vector3.ZERO
var _aim_flat := Vector3.FORWARD
var _aim_weight := 0.0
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
const LEAN_TRIES := [1.0, 0.85, 0.7, 0.55, 0.4, 0.25, 0.1]
## How fast the athlete steps out of the table (figure units per second).
const PUSH_EASE_SPEED := 0.6
## The cue passes this far (m) outside the trunk's side.
const CUE_BODY_CLEAR := 0.08
## Share of the way down into the stance by which the athlete is already
## beside the cue (and, getting up, still is): the cue lies across while the
## stance is only partly there.
const CUE_SIDE_BY := 0.2
## How far the athlete turns side-on to the cue in the stance (radians).
const STANCE_TURN := 0.55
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
	animator.stretch_limit = 1.0
	HAND.apply(model)
	figure = model
	figure_rest = model.position
	figure_rest_yaw = model.rotation.y
	guard = BODY_GUARD.of(model)
	if guard != null:
		guard.set_obstacles("mesa", view_table_shapes(parent.global_transform))
	track = [1.025,5.55,7.6,9.2][index%4]
	root.position = _lane_position()
	root.rotation.y = atan2(-root.position.x,-root.position.z)
	cue = Node3D.new()
	parent.add_child(cue)
	TABLE.rod(cue,Vector3(0,0,-CUE_LENGTH),Vector3.ZERO,0.014,Color("#bb8954"),0.005)
	TABLE.rod(cue,Vector3(0,0,-CUE_LENGTH),Vector3(0,0,-CUE_LENGTH+0.38),0.0145,Color("#262633"))
	TABLE.rod(cue,Vector3(0,0,-0.025),Vector3(0,0,-0.006),0.0055,Color("#eee1c4"))
	TABLE.rod(cue,Vector3(0,0,-0.006),Vector3.ZERO,0.0054,Color("#468eb5"))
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

## Where the bridge hand rests under the cue at [param under] (world): on
## the cloth, or on the rail when that spot is beyond the cushions.
## [param table] is the table node (the athletes' parent).
static func bridge_rest(table: Node3D, under: Vector3) -> Vector3:
	var local := table.to_local(under)
	local.x = clampf(local.x,-P.HALF.x-0.125,P.HALF.x+0.125)
	local.z = clampf(local.z,-P.HALF.y-0.125,P.HALF.y+0.125)
	var top := BRIDGE_VIEW.surface(local)
	return table.to_global(Vector3(local.x, top + BRIDGE_LIFT, local.z))

## True when a head at [param head] ([param radius]) rides over the cue's
## line behind the [param white] ball (along [param direction], flat), as a
## player's chin over the cue.
static func head_over_cue(head: Vector3, radius: float, white: Vector3, direction: Vector3) -> bool:
	var from := white - direction * P.R
	var line := Geometry3D.get_closest_point_to_segment(head, from, from - direction * 1.2)
	return head.distance_to(line) >= radius * HEAD_CUE_ROOM and head.y > line.y

## How far back from the cue's [param tip] (along -[param strike]) the hand
## grips it: the point behind the [param shoulder]'s place along the cue that
## is GRIP_REACH of the arm ([param arm]) from the shoulder (clamped to the
## cue's handle).
static func grip_distance(tip: Vector3, strike: Vector3, shoulder: Vector3, arm: float) -> float:
	var along := (shoulder - tip).dot(-strike)
	var foot := tip - strike * along
	var aside := shoulder.distance_to(foot)
	var reach := arm * GRIP_REACH
	var behind := sqrt(maxf(reach * reach - aside * aside, 0.0))
	return clampf(along + behind, 0.40, GRIP_MAX)

## Leans the trunk by [param amount] of the old full lean (from the poses in
## [param rest]) and steps the figure out of the [param table].
## [param ease_dt] >= 0 (the frame's pose): the step out of the table is
## eased at PUSH_EASE_SPEED (near the table's corner the face pushing the
## body can change at once, and the whole athlete jumped 16 cm).
func _lean(sk: Skeleton3D, rest: Dictionary, amount: float, table: Array, ease_dt := -1.0) -> void:
	for entry in LEAN:
		var bone := sk.find_bone(entry[0])
		if bone >= 0: sk.set_bone_pose_rotation(bone, rest[bone] * Quaternion(Vector3.RIGHT, float(entry[1]) * amount))
	animator._sync_neck_support()
	animator._sync_leg_supports()
	for suffix in [".R",".L"]: animator._place_arm_joints(suffix,1.0)
	# Side-on to the cue, as a player stands: the body turns to the right,
	# the left shoulder forward toward the bridge, the right hip back by the
	# cue (square to the cue, the bridge arm crossed the chest).
	var turn := STANCE_TURN * (_aim_weight if ease_dt >= 0.0 else 1.0)
	figure.rotation.y = figure_rest_yaw - turn * CUE_SIDE
	var base := figure_rest
	figure.position = base
	table_push = COLLIDER.push_out(animator, figure, table).length()
	if ease_dt >= 0.0:
		var want := figure.position - base
		_push_shown = want if not _push_shown.is_finite() else _push_shown.move_toward(want, ease_dt * PUSH_EASE_SPEED)
		figure.position = base + _push_shown
		# The cue runs past the right side of the body (by the right hip and
		# under the right shoulder), not through it: the athlete stands to the
		# left of the cue's line by the trunk's half width and a little more.
		# It follows the stance as it goes down (already smooth): eased on
		# top, it lagged and the cue went through the belly as the shot came.
		if _aim_weight > 0.0:
			var right_flat := _aim_flat.cross(Vector3.UP).normalized() * CUE_SIDE
			var lateral := (COLLIDER.bone(animator, "Hips") - _aim_white).dot(right_flat)
			var room := COLLIDER.TORSO_RADIUS * COLLIDER.body_scale(animator) + CUE_BODY_CLEAR
			var need := minf(0.0, -room - lateral)
			figure.position += root.global_basis.inverse() * (right_flat * need * smoothstep(0.0, CUE_SIDE_BY, _aim_weight))

## How far behind the white ball (m) the bridge hand rests: as a player
## does, the arm long, the hand as near the ball as it reaches (from
## BRIDGE_MIN out to BRIDGE_MAX), clear of the head ([param head],
## [param radius]) and within BRIDGE_REACH of the arm from the bridge side's
## [param shoulder] ([param arm] long); with none, the one that misses both
## by the least.
static func bridge_distance(white: Vector3, back: Vector3, right: Vector3, head: Vector3, radius: float, shoulder: Vector3, arm: float) -> float:
	var best := BRIDGE_BACK
	var best_miss := INF
	var d := BRIDGE_MIN
	while d <= BRIDGE_MAX + 0.001:
		var spot := white + back * (TABLE.P.R + d) + right * 0.012
		var miss := maxf(0.0, radius + BRIDGE_HEAD_CLEAR - spot.distance_to(head)) + maxf(0.0, spot.distance_to(shoulder) - arm * BRIDGE_REACH)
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
## At the pool table the athletes play LEFT-handed (only here): the cue in
## the left hand, the bridge and the free hand the right. On this model the
## ".R" bone (side +1) is the left hand. Every pose below is written for the
## cue hand's side through CUE_HAND / CUE_SIDE, so switching the hands back
## is these two constants.
const CUE_HAND := 1.0
const FREE_HAND := -1.0
## The cue hand's side in the athlete's own right/left terms: +1 when the cue
## is on the athlete's right (direction × up), -1 on the left.
const CUE_SIDE := -CUE_HAND
const ATHLETE_SCALE := 1.0
## The bridge: the hand flat on the cloth (or on the rail), the palm down this
## far (m) over it, the fingers spread forward and the thumb up, the cue
## resting in the V between them (an open bridge).
const BRIDGE_LIFT := 0.012
const BRIDGE_WRAP := Vector2(0.25, 0.6)
## The head may come this close to the cue's line (share of its sphere's
## radius: the sphere is wider than the chin that rests over the cue).
const HEAD_CUE_ROOM := 0.75

static func cue_retraction(stroke: float, resting: float) -> float:
	if stroke < 0.0 or stroke >= 0.8:
		return resting
	if stroke < STROKE_CONTACT:
		return lerpf(0.20, 0.0, smoothstep(0.0, STROKE_CONTACT, stroke))
	if stroke < 0.36:
		return lerpf(0.0, -0.08, smoothstep(STROKE_CONTACT, 0.36, stroke))
	return lerpf(-0.08, resting, smoothstep(0.36, 0.8, stroke))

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
	# Keep a clean walking clearance off the table frame while traveling around the rail,
	# then glide smoothly into lane_offset=0 at the shot.
	var walk_clearance := 0.0 if waiting_lane else smoothstep(0.12, 0.55, absf(difference)) * 0.26
	var lane_goal := (WAITING_LANE if waiting_lane else walk_clearance) + maxf(extra_lane, 0.0)
	var dist_to_goal := Vector2(difference, lane_goal - lane_offset).length()
	var target_pace := lerpf(0.32, 0.80, smoothstep(0.02, 0.22, dist_to_goal)) * move_scale if dist_to_goal > 0.002 else 0.0
	_walk_pace = move_toward(_walk_pace, target_pace, dt * 4.5 * move_scale)
	var max_move := maxf(_walk_pace, 0.14) * dt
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
		root.position = root.position.move_toward(_lane_position(), maxf(max_move, dt * 1.1))
	var raw_vel := (root.position - old) / maxf(dt, 0.001)
	_walk_vel = _walk_vel.lerp(raw_vel, 1.0 - exp(-12.0 * dt))
	var moving := raw_vel.length() > 0.03
	walk_weight = move_toward(walk_weight,1.0 if moving else 0.0,dt*4.0)
	var desired := root.position.direction_to(facing)
	if moving and _walk_vel.length() > 0.05:
		desired = _walk_vel
	desired.y = 0
	if desired.length_squared() > 0.0001: root.rotation.y = lerp_angle(root.rotation.y,atan2(desired.x,desired.z),1-exp(-dt*7))
	stance = move_toward(stance,1.0 if active and not free_target.is_finite() and root.position.distance_to(_lane_position()) < 0.08 and lane_offset < 0.015 and absf(difference) < 0.08 and chalking <= 0 else 0.0,dt*2.5*move_scale)
	var stance_weight := smoothstep(0.0, 1.0, stance)
	animator.alive = 0.12
	var sk := animator.experimental_skeleton
	_update_walk(sk, raw_vel, dt)
	animator.animate("idle",dt,1.0,true,-1.0,true)
	if sk != null:
		# Over the table the athlete leans as far as the big head allows: it
		# stays above and behind the cue with room for the bridge hand in front
		# of it (full lean put the head over the white ball, the bridge hand
		# inside the head). Leaning, the chest and hips stay outside the table:
		# the athlete steps back as much as the body physics asks (before the
		# arms reach for the cue, so the grip is solved from where he stands).
		var spine_rest := {}
		for entry in LEAN:
			var bone := sk.find_bone(entry[0])
			if bone >= 0: spine_rest[bone] = sk.get_bone_pose_rotation(bone)
		var table := view_table_shapes(root.get_parent().global_transform)
		if stance_weight <= 0.0:
			_lean_share = -1.0
		elif _lean_share < 0.0:
			var flat := Vector3(direction.x, 0.0, direction.z).normalized()
			for share in LEAN_TRIES:
				_lean(sk, spine_rest, float(share), table)
				_lean_share = float(share)
				if head_over_cue(COLLIDER.head_center(animator), COLLIDER.head_radius(animator), white, flat):
					break
		_aim_white = white
		_aim_flat = Vector3(direction.x, 0.0, direction.z).normalized()
		_aim_weight = stance_weight
		_lean(sk, spine_rest, stance_weight * maxf(_lean_share, 0.0), table, dt)
		if stance > 0.0:
			_clear_knees()
	_carry(dt)
	var back := -direction
	# Toward the cue hand's side (the athlete's left here, CUE_SIDE).
	var right := direction.cross(Vector3.UP) * CUE_SIDE
	var retract := cue_retraction(stroke, resting_pull)
	var table := view_table_shapes(root.get_parent().global_transform)
	# Lined up on the white ball the cue tilts up just enough to clear the rail
	# (as a player raises the butt), and slides along its own line, so the
	# bridge under it stays put through the stroke.
	var strike := view_cue_aim(white, direction, table, 2.5, ball_solids) if stance_weight > 0.0 else direction
	var tip := white + back * TABLE.P.R + Vector3.UP * 0.003 - strike * retract
	if stance_weight <= 0.0:
		_grip_way = Vector3.ZERO
		_bridge_clearance = 0.0
		_bridge_pole_way = Vector3.ZERO
		_bridge_exit = Vector3.INF
	if stance_weight > 0.0:
		# Where the free elbow is in the carry pose: the stance starts from it.
		if _bridge_pole_way == Vector3.ZERO:
			_bridge_pole_way = COLLIDER.bone(animator, "Forearm" + (".R" if FREE_HAND > 0.0 else ".L")) - animator.experimental_shoulder(FREE_HAND)
		# The free hand in the carry pose this frame (_carry() ran above): the
		# bridge hand comes from it and goes back to it.
		var carry_palm: Vector3 = animator.palm_surface(FREE_HAND)[0]
		var shoulder := animator.experimental_shoulder(CUE_HAND)
		var grip_length := grip_distance(tip, strike, shoulder, animator.experimental_arm_length(CUE_HAND))
		# The cue turns about the hand that holds it, as a player brings it
		# down from upright to the shot: the grip goes from the carry hold to
		# the shot's grip and the cue turns in the upright plane beside the
		# body (turned about its tip, its butt swept through the body). Lined
		# up, the tip is exactly on the white ball.
		var carry := cue.quaternion
		var carry_grip: Vector3 = cue.position - cue.basis.z * CARRY_TIP
		var hold := lerpf(CARRY_TIP, grip_length, stance_weight)
		var shot_grip := tip - strike * grip_length
		cue.quaternion = carry.slerp(Basis.looking_at(strike,Vector3.UP,true).get_rotation_quaternion(),stance_weight)
		cue.position = carry_grip.lerp(shot_grip, stance_weight) + cue.basis.z * hold
		# Between the carry and the stance the cue swings over the table, not
		# through its rail or its side, and past the body, not through it (lined
		# up, the athlete already stands beside it and the cue stays on the ball).
		var solids := table.duplicate()
		if stance_weight < 0.999:
			solids.append_array(COLLIDER.body_shapes(animator))
		cue.position += cue_push(cue.global_transform, solids)
		var grip := cue.position-cue.basis.z*lerpf(CARRY_TIP,grip_length,stance_weight)
		# The cue slides through the bridge. The supporting hand stays
		# relative to the white ball, independent of the cue's retraction.
		# Where the bridge rests is chosen once the athlete is down in the
		# stance and kept through the stroke (the head breathes and moves).
		if stance_weight < 0.999 or not _bridge_set.is_finite():
			_bridge_back = bridge_distance(white, back, right, COLLIDER.head_center(animator), COLLIDER.head_radius(animator), animator.experimental_shoulder(FREE_HAND), animator.experimental_arm_length(FREE_HAND))
		var bridge_back := _bridge_back
		# Under the tilted cue's line there, the hand on the cloth (or the rail).
		var line_at := white + back * TABLE.P.R + Vector3.UP * 0.003 - strike * (bridge_back / maxf(-strike.dot(back), 0.5))
		var bridge := bridge_rest(root.get_parent(), line_at)
		var arc := Vector3.UP * (0.085 * sin(PI * stance_weight))
		bridge = carry_palm.lerp(bridge,stance_weight) + arc
		var carry_basis := root.global_basis.orthonormalized()
		var carry_fingers := carry_basis * Vector3(0, -0.2, 1).normalized()
		var grip_fingers := carry_fingers.slerp(Vector3.DOWN, stance_weight)
		var grip_normal := (-carry_basis.x * CUE_HAND).slerp(-right, stance_weight)
		# The bridge hand flat, the palm down, the fingers forward along the cue.
		var flat_ahead := Vector3(direction.x, 0.0, direction.z).normalized()
		var bridge_fingers := Vector3.DOWN.slerp(flat_ahead, stance_weight)
		var bridge_normal := (-carry_basis.x * FREE_HAND).slerp(Vector3.DOWN, stance_weight)
		var bridge_wrap := Vector2(0.22, 0.35).lerp(BRIDGE_WRAP, stance_weight)
		# The cue arm's elbow high and back, the forearm hanging to the grip;
		# the bridge arm long, its elbow out and a little down (poles are
		# points, measured from the shoulders in _reach).
		var grip_pole := root.to_global(Vector3(0.44 * CUE_HAND, 0.83, -0.03)).lerp(animator.experimental_shoulder(CUE_HAND) + Vector3.UP * 1.0 + back * 0.5 + right * 0.35, stance_weight)
		var grip_way := (grip_pole - shoulder).normalized()
		if _grip_way != Vector3.ZERO:
			grip_way = _grip_way.slerp(grip_way,1.0-exp(-dt*16.0)).normalized()
		_grip_way = grip_way
		grip_pole = shoulder + grip_way
		var bridge_pole := root.to_global(Vector3(0.40 * FREE_HAND, 0.8, -0.02)).lerp(animator.experimental_shoulder(FREE_HAND) - right * 1.0 + Vector3.DOWN * 0.3, stance_weight)
		_reach(CUE_HAND, grip, grip_pole, grip_fingers, grip_normal, Vector2(1.0, 1.05).lerp(Vector2(1.1, 1.05), stance_weight))
		_reach(FREE_HAND, bridge, bridge_pole, bridge_fingers, bridge_normal, bridge_wrap)
		# The body physics leaves the pinned bridge arm to the sport: an arm
		# against the body or the rail turns its elbow further out (the hand
		# stays on the cloth). Settled once down in the stance, then kept (the
		# bridge never slides through the stroke).
		var shoulder_l := animator.experimental_shoulder(FREE_HAND)
		var settled := stance_weight >= 0.999
		if settled and (not _bridge_set.is_finite() or (stroke < 0.0 and bridge.distance_to(_bridge_set) > 0.003)):
			# Down in the stance, once; the result is kept for the stroke.
			for attempt in 14:
				var arm_hit := COLLIDER.arm_gap(animator, FREE_HAND, COLLIDER.body_shapes(animator), table)
				if float(arm_hit[0]) >= -0.002:
					break
				bridge_pole += (arm_hit[1] as Vector3) * 0.5
				_reach(FREE_HAND, bridge, bridge_pole, bridge_fingers, bridge_normal, BRIDGE_WRAP)
			_bridge_set = bridge
			_bridge_settled_way = _outer_pole(bridge_pole - shoulder_l, bridge - shoulder_l, -right)
		# The hand moves there, it does not jump.
		if settled:
			_bridge_shown = _bridge_shown.move_toward(_bridge_set, dt * BRIDGE_SETTLE_SPEED) if _bridge_shown.is_finite() else _bridge_set
			_bridge_shown.y = maxf(_bridge_shown.y, BRIDGE_VIEW.surface(_bridge_shown) + BRIDGE_LIFT)
			bridge = _bridge_shown
			_bridge_exit = bridge
		elif _bridge_exit.is_finite():
			# Getting up after the shot: from where the hand rested back to the
			# carry pose.
			bridge = carry_palm.lerp(_bridge_exit, stance_weight) + arc
			_bridge_shown = bridge
		else:
			_bridge_shown = bridge
		# The elbow never jumps: it eases from where it was toward its side
		# (walking in) or the side settled in the stance (it flicked when each
		# frame solved it afresh).
		var goal_way := _bridge_settled_way if settled or _bridge_exit.is_finite() else _outer_pole(bridge_pole - shoulder_l, bridge - shoulder_l, -right)
		var way := goal_way
		if _bridge_pole_way != Vector3.ZERO:
			var elbow_a := 1.0 - exp(-BRIDGE_ELBOW_RATE * dt) if dt > 0.0 else 1.0
			way = _bridge_pole_way.normalized().slerp(goal_way.normalized(), elbow_a)
		# Square to the arm as it is now and on its outer side: eased toward a
		# side set for another arm line, it could lie along the arm and flip
		# the elbow for a frame.
		way = _outer_pole(way, bridge - shoulder_l, -right)
		_bridge_pole_way = way
		_reach(FREE_HAND, bridge, shoulder_l + way, bridge_fingers, bridge_normal, bridge_wrap)
		# The anchored side bypasses BodyGuard. Test the final IK pose too,
		# including the sweep across the rail during entry and recovery.
		var correction := _table_lift(FREE_HAND)
		if correction > 0.001:
			# Rotate the elbow above the cushion before lifting the palm.
			way = (way + Vector3.UP * minf(1.65,correction * 22.0)).normalized()
			_reach(FREE_HAND, bridge, shoulder_l + way, bridge_fingers, bridge_normal, bridge_wrap)
			correction = _table_lift(FREE_HAND)
		_bridge_clearance = maxf(correction,move_toward(_bridge_clearance,0.0,dt*0.36))
		for pass_index in 3:
			if _bridge_clearance <= 0.0: break
			var raised_pole := way + Vector3.UP * (_bridge_clearance * 7.0)
			_reach(FREE_HAND, bridge + Vector3.UP * _bridge_clearance, shoulder_l + raised_pole, bridge_fingers, bridge_normal, bridge_wrap)
			var residual := _table_lift(FREE_HAND)
			if residual < 0.001 or _bridge_clearance >= 0.18: break
			_bridge_clearance = minf(0.18,_bridge_clearance + residual)
		if not settled:
			_bridge_set = Vector3.INF
		last_grip_error = animator.palm_surface(CUE_HAND)[0].distance_to(grip)
		grip_metrics = {"target":grip,"shoulder":shoulder,"arm":animator.experimental_arm_length(CUE_HAND),"palm":animator.palm_surface(CUE_HAND)[0],"stance":stance}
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
		# The bridge hand rests on the cloth while the cue slides through it.
		guard.anchor("ponte", [FREE_HAND] if stance_weight > 0.0 else [])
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

func _carry(dt := 0.0) -> void:
	var basis := root.global_basis.orthonormalized()
	# Smoothly tuck/lift whichever arm is on the table-facing side when walking
	# close to the rail, just as a real player clears the table edge, so BodyGuard
	# never has to snap the hands or cue frame-to-frame.
	var to_table := Vector3(-root.position.x, 0.0, -root.position.z)
	if to_table.length_squared() > 0.0001:
		to_table = to_table.normalized()
	var edge_dist := maxf(absf(root.position.x) - (P.HALF.x + FRAME_OUT), absf(root.position.z) - (P.HALF.y + FRAME_OUT))
	var near_table := 1.0 - smoothstep(0.35, 0.72, edge_dist)
	var cue_side_toward := clampf((basis.x * CUE_HAND).dot(to_table) + 0.35, 0.0, 1.0) * near_table
	var free_side_toward := clampf((basis.x * FREE_HAND).dot(to_table) + 0.20, 0.0, 1.0) * near_table
	var ease := 1.0 - exp(-10.0 * dt) if dt > 0.0 else 1.0
	_carry_cue_avoid = lerpf(_carry_cue_avoid, cue_side_toward * maxf(walk_weight, 1.0 - smoothstep(0.0, 0.15, stance)), ease)
	_carry_free_avoid = lerpf(_carry_free_avoid, free_side_toward * walk_weight, ease)
	var stride := -sin(walk_gait.phase * TAU)
	var breath := sin(time * 1.9 + track * 0.25) * (1.0 - walk_weight)
	var free_swing := (stride * 0.15 * walk_weight + breath * 0.028) * (1.0 - _carry_free_avoid * 0.75)
	var cue_bob := sin(walk_gait.phase * TAU) * 0.015 * walk_weight
	# Cue hand: upright when standing/on outer side; when walking along the table
	# on the cue side, smoothly carry the cue level at waist height (~1.16 m, well
	# above the 0.856 m rail) so it clears the table and head with zero jitter.
	var cue_local := Vector3(
		lerpf(0.36, 0.34, _carry_cue_avoid) * CUE_HAND,
		lerpf(0.67, 0.78, _carry_cue_avoid) + cue_bob,
		lerpf(0.07, 0.14, _carry_cue_avoid))
	var cue_pole := Vector3(
		0.45 * CUE_HAND,
		lerpf(0.84, 0.90, _carry_cue_avoid),
		lerpf(-0.06, -0.10, _carry_cue_avoid))
	# Free hand: cleanly clear of the hip/pelvis capsule with gentle walking swing
	# and elbow pole aligned with the stance entry pole for a seamless transition.
	var free_local := Vector3(
		lerpf(0.265,0.31,_carry_free_avoid) * FREE_HAND,
		lerpf(0.46, 0.66, _carry_free_avoid) + 0.012 * breath + free_swing * free_swing * 2.0,
		lerpf(0.055, 0.13, _carry_free_avoid) + free_swing)
	var free_pole := Vector3(0.34 * FREE_HAND, 0.59, -0.16 + free_swing * 0.45)
	_reach(CUE_HAND, root.to_global(cue_local), root.to_global(cue_pole), basis * Vector3(0, -0.2, 1).normalized(), -basis.x * CUE_HAND, Vector2(1.0, 1.05))
	_reach(FREE_HAND, root.to_global(free_local), root.to_global(free_pole), Vector3.DOWN, -basis.x * FREE_HAND, Vector2(0.22, 0.35))
	var palm := animator.palm_surface(CUE_HAND)
	var axis := (Vector3.UP * lerpf(1.0, 0.04, _carry_cue_avoid) + basis.z * lerpf(0.06 * walk_weight, 0.998, _carry_cue_avoid)).normalized()
	var contact: Vector3 = palm[0] + palm[1] * 0.006
	cue.position = contact + axis * CARRY_TIP
	cue.basis = Basis.looking_at(axis, basis.z, true)
	carry_grip_error = (cue.position - axis * CARRY_TIP).distance_to(palm[0])
	var sk := animator.experimental_skeleton
	var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))
	var center := head.origin + head.basis.y.normalized() * 0.22
	carry_head_clearance = Geometry3D.get_closest_point_to_segment(center, cue.position, cue.position - axis * CUE_LENGTH).distance_to(center) - 0.27

## [param pole] is a point the elbow bends toward (world); the arm solver
## takes a direction, so it is measured from the shoulder (it used to be
## passed as is, and the elbow changed with where the athlete stood).
func _reach(side: float, target: Vector3, pole: Vector3, fingers: Vector3, normal: Vector3, wrap: Vector2) -> void:
	animator.set_hand_wrap(side,wrap)
	pole -= animator.experimental_shoulder(side)
	var sk := animator.experimental_skeleton
	var hand := sk.find_bone("Hand.R" if side > 0 else "Hand.L")
	for i in 8:
		var wrist := sk.to_global(sk.get_bone_global_pose(hand).origin)
		var palm: Vector3 = animator.palm_surface(side)[0]
		animator.reach_experimental_arm(side,target-(palm-wrist),pole,fingers,normal)
