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
const HANDS := preload("res://game/billiards/hands_3p.gd")
const ARM_TAPER := preload("res://game/billiards/arm_taper.gd")
## The table as solids for the body physics, table space: the body from the
## floor to the cloth (outer edge of the frame) and the four rails on top.
const FRAME_OUT := 0.18
const RAIL_TOP := 0.056
## A calm walk round the table and through the bar (gait.gd keys). The
## cadence keeps rising up to the free walk's 1.8 m/s so a step stays about
## a leg long (it used to stop at 0.75 m/s: 0.68 m strides, feet over-
## reaching); ~60% of the cycle on each foot (a walk's double support); low
## foot lift (a walk, not a march) and only a whisper of bounce.
const WALK_TUNING := {"passada_cadencia": [[0.0, 1.6], [0.75, 2.5], [1.35, 3.1], [1.8, 3.5]],
	"passada_contato": [[0.0, 0.62], [0.75, 0.50], [1.35, 0.40], [1.8, 0.34]],
	"passada_altura_pe": [[0.0, 0.03], [0.75, 0.045], [1.8, 0.06]],
	"passada_calcanhar": [[0.0, 0.0]],
	"passada_quique": [[0.0, 0.004], [1.8, 0.008]],
	"passada_meia_largura": 0.076}
## The walk's hips and trunk (athlete_motion stride style, softer than the
## basketball run): the pelvis turns with the swinging leg and drops over
## the supporting one, the hips shift onto it, the shoulders counter-rotate.
const WALK_PELVIS_SWING := 0.16
const WALK_PELVIS_ROLL := 0.075
const WALK_HIP_SHIFT := 0.034
const WALK_TRUNK_TWIST := 1.25
const WALK_TRUNK_ROLL := 0.045
const WALK_TRUNK_BOB := 0.02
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
## The sculpted hands drawn on the wrists (hands_3p.gd) and the basis each
## one was given this frame.
var hands: HANDS
var _hand_basis := {-1.0: Basis(), 1.0: Basis()}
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
## The cue's telescopic extension (m) now drawn, and the rest's share (0..1).
var extension := 0.0
var rest_weight := 0.0
## The rest (bridge stick): top-level, under the cue so it hides and frees
## with it. Its head is at its origin, its shaft along -Z (scaled).
var rest: Node3D
var _rest_shaft: Node3D
var _extension_node: Node3D
## The aim (flat) for which the stance on foot was found out of reach (a
## hand off the cue once down): the rest is taken for it until the aim turns
## more than REST_KEEP_COS away or the shooter stands up.
var _rest_forced_aim := Vector3.ZERO
const REST_KEEP_COS := 0.9976
## The cue hand rolls round the cue (radians, at most) so it follows the
## forearm, as a real grip keeps the wrist nearly straight (held square to
## the body the wrist folded at 90° and its skin pinched thin).
const GRIP_ROLL_MAX := 1.3
const GRIP_ROLL_RATE := 12.0
var _grip_roll := 0.0
## Where the cue runs in the cue hand now (hand space): the fist's grip
## centre, or under the palm in the dart grip with the rest.
var cue_hold_local := Vector3.ZERO
## With the rest the cue hand holds the butt in the dart grip of rest play:
## in front of the cue shoulder (this share of the arm; < 0 is in front),
## the forearm in line with the cue, the palm down over it, thumb under and
## fingers over; the butt this far (m) behind the hand.
const LONG_GRIP_BEHIND := -0.55
## Where the cue runs in the dart grip (hand space: under the palm).
const DART_HOLD := Vector3(0.0, -0.005, 0.034)
const DART_CURL := 0.55
## How far (m) the wrist sits behind the cue in the dart grip.
const DART_WRIST_BACK := 0.09
## The arm folds its wrist no nearer its shoulder than this share of it
## (athlete_motion's tightest elbow, with a margin); the dart grip eases out
## over this much more (m).
const DART_FOLD_SHARE := 0.56
const DART_FOLD_EASE := 0.04
## Share of the arm added to the grip's nearest reach in the dart grip.
const DART_REACH_ROOM := 0.12
## Share of the forearm's line along the cue (toward the tip) where the dart
## grip starts and where it is whole.
const DART_FROM := 0.30
const DART_FULL := 0.65
var _dart_w := 0.0
const LONG_GRIP_BUTT := 0.15
## A hand this far (m) off its hold once down, for REACH_MISS_TIME (s) with
## the aim held still, means out of reach (turning the aim the hands trail).
const REACH_MISS := 0.03
const REACH_MISS_TIME := 0.5
var _miss_time := 0.0
var _miss_aim := Vector3.ZERO
## Where the rest touches: [head notch, hand hold] (world), for the checks.
var rest_points := [Vector3.INF, Vector3.INF]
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
## A chair of the bar (bar_life.gd): the spot (world) and yaw of who sits, or
## INF standing; [member seat_exit] is where one stands before and after.
var seat := Vector3.INF
var seat_yaw := 0.0
var seat_exit := Vector3.ZERO
var seat_weight := 0.0
var _seat_spot := Vector3.ZERO
## A short gesture while carrying the cue: "aplaudir" or "taco" (the butt
## knocked on the floor), and how long it has been going.
var gesture := ""
var gesture_time := 0.0
## What the free hand holds (a can, a snack), null for nothing; [member
## sip_time] counts a sip, below 0 when there is none.
var held_item: Node3D
var held_weight := 0.0
var sip_time := -1.0
const SEAT_RATE := 0.9
## Share of the way into the chair spent walking; the rest is sitting down.
const SEAT_WALK := 0.62
const SEAT_HEIGHT := 0.365
const GESTURE_TIME := {"aplaudir": 1.4, "taco": 0.85}
const CLAP_BEAT := 0.19
const KNOCK_BEAT := 0.26
const SIP_TIME := 1.5
var figure_rest := Vector3.ZERO
const CARRY_TIP := 0.86
const CHALK_HALF := 0.011
## Cueing, the gripping hand holds the cue behind the shoulder, by the hip,
## as a real player does, this share of the arm's length from the shoulder:
## the forearm hangs under the raised elbow, always within reach whatever
## the body's turn and lean.
const GRIP_REACH := 0.8
## How far (m) the wrist rides above the cue in the grip (hands_3p.gd).
const GRIP_WRIST_RISE := 0.085
## The farthest back the hand grips the cue (m from its tip).
const GRIP_MAX := 1.38
## The players' cue (m): full length regardless of avatar scale.
const CUE_LENGTH := 1.45
## Long shots: when the point LONG_PROBE (m) behind the white ball on the
## cue's line, where the shoulder would stand, is more than LONG_INSIDE (m)
## inside the table's frame, no stance on foot reaches the cue (the lean over
## the rail covers less), and the shooter takes the rest (bridge stick) and
## the cue's telescopic extension, as at a real table.
const LONG_PROBE := 1.0
const LONG_INSIDE := 0.42
## The extension's butt ends this far (m) behind where the line leaves the
## table (the shooter stands just outside it, the grip by the hip).
const LONG_BUTT_ROOM := 0.62
const EXTENSION_MIN := 0.35
const EXTENSION_MAX := 2.6
## The extension slides out and in at this rate (m/s).
const EXTENSION_RATE := 2.4
## The rest's head sits under the cue this far (m) behind its tip.
const REST_BACK := 0.30
## The cue lies in the rest's top notch: the X's arms (half length, m, at
## 45°) cross this far (m) below the cue's axis, so the shaft (~7 mm) sits
## on both arms of the V.
const REST_ARM := 0.034
const REST_CROSS := 0.018
const REST_RADIUS := 0.0105
## The bridge hand holds the rest's butt this share of its arm from its shoulder.
const REST_HOLD_REACH := 0.80
## The rest's butt runs this far (m) past the holding hand.
const REST_BUTT := 0.14
## The rest's head and the extension come and go at this rate (1/s).
const REST_RATE := 3.0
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
## How far behind the white ball (m, level) the cue-hand shoulder stands in
## the stance: from the nearest to the farthest.
const SHOULDER_BACK := Vector2(0.62, 1.08)
## Share of the way down into the stance by which the athlete is already
## beside the cue (and, getting up, still is): the cue lies across while the
## stance is only partly there.
const CUE_SIDE_BY := 0.25
## Where the table blocks the shooter's spot on the cue's line, the body
## steps back along the line in steps of this (m), at most this many.
const LINE_BACK_STEP := 0.05
const LINE_BACK_TRIES := 16
## How far the athlete turns side-on to the cue in the stance (radians).
const STANCE_TURN := 0.56
## Share of the way the bridge elbow turns toward its corrected side each
## frame while walking into the stance.
const BRIDGE_ELBOW_EASE := 0.2
const BRIDGE_ELBOW_RATE := 13.4
## How fast the bridge hand moves to its settled spot (m/s).
const BRIDGE_SETTLE_SPEED := 0.5
const BRIDGE_MAX := 1.25
## The bridge hand rests at most this far (m) outside the cloth's edge: on
## the rail, never off the table (the table sits at the room's origin).
const BRIDGE_ON_RAIL := 0.15
## The nearest the bridge comes to the white ball (m).
const BRIDGE_MIN := 0.15
## The bridge hand stays within this share of the arm from its shoulder.
const BRIDGE_REACH := 0.96
const BRIDGE_HEAD_CLEAR := 0.05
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
	ARM_TAPER.apply(model, animator.experimental_skeleton)
	hands = HANDS.new()
	hands.build(root, look, skin_tint, model, animator.experimental_skeleton)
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
	_extension_node = Node3D.new()
	_extension_node.name = "Extensao"
	_extension_node.position = Vector3(0, 0, -CUE_LENGTH)
	cue.add_child(_extension_node)
	# One metre of extension (scaled along Z to the length drawn): a thinner
	# brushed tube with a rubber cap.
	TABLE.rod(_extension_node, Vector3(0, 0, 0.02), Vector3(0, 0, -0.96), 0.0128, Color("#8f9399"), 0.0128)
	TABLE.rod(_extension_node, Vector3(0, 0, -0.96), Vector3(0, 0, -1.0), 0.0150, Color("#1c1c22"), 0.0150)
	_extension_node.hide()
	rest = Node3D.new()
	rest.name = "Descanso"
	rest.top_level = true
	cue.add_child(rest)
	var notch := Vector3(0, REST_CROSS, 0)
	for side in [-1.0, 1.0]:
		# The X head: two crossed brass arms, the cue in the top V.
		var arm := Vector3(side * REST_ARM, REST_ARM, 0)
		TABLE.rod(rest, -arm, arm, 0.0055, Color("#b8913f"))
	TABLE.rod(rest, Vector3(0, 0, 0.004), Vector3(0, 0, -0.05), 0.0085, Color("#b8913f"), REST_RADIUS)
	_rest_shaft = Node3D.new()
	rest.add_child(_rest_shaft)
	_rest_shaft.position = Vector3(0, 0, -0.05)
	TABLE.rod(_rest_shaft, Vector3.ZERO, Vector3(0, 0, -1.0), REST_RADIUS, Color("#5b3a22"), REST_RADIUS * 1.25)
	rest.set_meta("notch", notch)
	rest.hide()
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

## The open bridge under the cue's axis at [param under] (world) for a shot
## along [param flat]: the hand's basis, where its thumb-index V-groove goes
## (just under the shaft) and the knuckles' arch. A low cue flattens the hand
## so its wrist stays above the cloth or rail.
static func bridge_hold(table: Node3D, under: Vector3, flat: Vector3) -> Dictionary:
	var local := table.to_local(under)
	var top := BRIDGE_VIEW.surface(Vector3(clampf(local.x, -P.HALF.x - 0.145, P.HALF.x + 0.145), local.y, clampf(local.z, -P.HALF.y - 0.145, P.HALF.y + 0.145)))
	var arch := smoothstep(0.028, 0.070, clampf(local.y - top, 0.014, 0.095))
	var groove := under - Vector3.UP * SHAFT_RADIUS
	var floor_y := table.to_global(Vector3(local.x, top + BRIDGE_WRIST_LIFT, local.z)).y
	var flat_dir := Vector3(flat.x, 0.0, flat.z).normalized()
	var pitch := lerpf(0.18, 0.34, arch)
	var basis := HANDS.bridge_basis(flat_dir, pitch)
	while pitch > -0.30:
		basis = HANDS.bridge_basis(flat_dir, pitch)
		if (groove - HANDS.from_wrist(basis, HANDS.v_groove(FREE_HAND))).y >= floor_y:
			break
		pitch -= 0.04
	var wrist_y := (groove - HANDS.from_wrist(basis, HANDS.v_groove(FREE_HAND))).y
	if wrist_y < floor_y:
		groove.y += floor_y - wrist_y
	return {"anchor": groove, "basis": basis, "arch": arch}

## True when a head at [param head] ([param radius]) rides over the cue's
## line behind the [param white] ball (along [param direction], flat), as a
## player's chin over the cue.
static func head_over_cue(head: Vector3, radius: float, white: Vector3, direction: Vector3) -> bool:
	var from := white - direction * P.R
	var line := Geometry3D.get_closest_point_to_segment(head, from, from - direction * 1.2)
	return head.distance_to(line) >= radius * HEAD_CUE_ROOM and head.y > line.y

## How far (m) inside the table's frame (at [param table_xf]) the point
## LONG_PROBE behind [param white] along [param flat] is (< 0 outside it).
static func reach_inside(table_xf: Transform3D, white: Vector3, flat: Vector3) -> float:
	var local := table_xf.affine_inverse() * white
	var back := -(table_xf.basis.inverse() * flat)
	var probe := local + Vector3(back.x, 0.0, back.z).normalized() * LONG_PROBE
	var edge := P.HALF + Vector2.ONE * FRAME_OUT
	return minf(edge.x - absf(probe.x), edge.y - absf(probe.z))

## How far (m) behind [param white] (world) the cue's line along [param flat]
## leaves the table at [param table_xf] (outside its frame, FRAME_OUT).
static func line_exit(table_xf: Transform3D, white: Vector3, flat: Vector3) -> float:
	var local := table_xf.affine_inverse() * white
	var back := -(table_xf.basis.inverse() * flat)
	var edge := P.HALF + Vector2.ONE * FRAME_OUT
	var out := INF
	if absf(back.x) > 0.0001:
		out = minf(out, ((edge.x if back.x > 0.0 else -edge.x) - local.x) / back.x)
	if absf(back.z) > 0.0001:
		out = minf(out, ((edge.y if back.z > 0.0 else -edge.y) - local.z) / back.z)
	return maxf(out, 0.0)

## The cue's extension (m) for a shot from [param white] along [param flat]
## on the table at [param table_xf]: none within reach on foot, else enough
## to reach where the line leaves the table.
static func extension_for(table_xf: Transform3D, white: Vector3, flat: Vector3) -> float:
	if reach_inside(table_xf, white, flat) <= LONG_INSIDE:
		return 0.0
	return clampf(line_exit(table_xf, white, flat) + LONG_BUTT_ROOM - CUE_LENGTH, EXTENSION_MIN, EXTENSION_MAX)

## The dart grip's hand basis on a cue along [param axis] (toward its tip)
## for a forearm along [param fore]: fingers (+Y) in line with the forearm,
## the palm (+Z) down over the cue, which lies in the palm's plane.
static func dart_basis(axis: Vector3, fore: Vector3) -> Basis:
	var y := fore.normalized()
	if y.dot(axis) < 0.0:
		y = (y - axis * 2.0 * y.dot(axis)).normalized()
	var z := axis.cross(y)
	if z.length_squared() < 0.0004:
		z = Vector3.DOWN - axis * Vector3.DOWN.dot(axis)
		y = axis
	z = z.normalized()
	if z.dot(Vector3.DOWN) < 0.0:
		z = -z
	# Square the fingers to the palm (the cue stays in the palm's plane).
	y = (y - z * y.dot(z)).normalized()
	return Basis(y.cross(z), y, z).orthonormalized()

## Where a two-bone arm from [param shoulder] to [param wrist] (bones
## [param upper] and [param fore] long) bends its elbow, toward [param pole].
static func elbow_point(shoulder: Vector3, wrist: Vector3, upper: float, fore: float, pole: Vector3) -> Vector3:
	var span := wrist - shoulder
	var d := clampf(span.length(), absf(upper - fore) + 0.001, upper + fore - 0.001)
	var u := span.normalized() if span.length_squared() > 0.000001 else Vector3.DOWN
	var x := (upper * upper - fore * fore + d * d) / (2.0 * d)
	var h := sqrt(maxf(upper * upper - x * x, 0.0))
	var q := pole - u * pole.dot(u)
	q = q.normalized() if q.length_squared() > 0.000001 else u.cross(Vector3.RIGHT).normalized()
	return shoulder + u * x + q * h

## Where the bridge hand holds the rest whose head is at [param head]: on the
## line from the head toward the hand's [param shoulder] (flat), within
## [param reach] of it, lying just over the rail top [param rail_y] (world).
static func rest_hold(head: Vector3, shoulder: Vector3, reach: float, rail_y: float) -> Vector3:
	var flat := Vector3(shoulder.x - head.x, 0.0, shoulder.z - head.z)
	var length := flat.length()
	if length < 0.001:
		return head
	var way := flat / length
	var hold := head
	var s := 0.0
	# The farthest point toward the head the hand still reaches.
	while s < length:
		hold = head + way * s
		hold.y = maxf(rail_y, head.y)
		if hold.distance_to(shoulder) <= reach:
			break
		s += 0.02
	return hold

## How far back from the cue's resting [param tip] (along -[param strike]) the
## hand grips it: positioned behind the cue-hand shoulder (by the hip, ~90 deg
## pendulum elbow) and well separated from the bridge hand, while staying
## strictly within comfortable arm reach even on elevated rail shots.
static func grip_distance(tip: Vector3, strike: Vector3, shoulder: Vector3, arm: float, min_s := 0.56, length := CUE_LENGTH, behind_share := -1.0, dart := 0.0) -> float:
	var elev_t := smoothstep(0.12, 0.48, clampf(-strike.y, 0.0, 0.9))
	var shoulder_s := (shoulder - tip).dot(-strike)
	var behind := arm * (lerpf(0.32, 0.16, elev_t) if behind_share == -1.0 else behind_share)
	var front_ok := behind < 0.0
	var max_s := length - 0.03
	var ideal := clampf(shoulder_s + behind, min_s, max_s)
	# Strictly respect reach_experimental_arm's minimum_reach (~0.54 * arm) and
	# maximum_reach (~0.90 * arm) so the IK solver never clamps and overshoots
	# the hand off the cue at diagonal/corner angles.
	var max_reach := arm * 0.88
	# The dart grip's wrist comes nearer the shoulder than the hand: more room.
	var min_reach := arm * (0.58 + DART_REACH_ROOM * dart)
	var best_s := ideal
	var best_score := INF
	var s := min_s
	while s <= max_s + 0.001:
		# The arm reaches the wrist, which rides above the cue in the grip.
		# In the dart grip the wrist is behind the hand, toward the shoulder.
		var pt := tip - strike * s + Vector3.UP * GRIP_WRIST_RISE * (1.0 - dart)
		pt = pt.move_toward(shoulder, DART_WRIST_BACK * dart)
		var dist := shoulder.distance_to(pt)
		var reach_miss := maxf(0.0, dist - max_reach) + maxf(0.0, min_reach - dist)
		# Strongly prefer gripping behind the shoulder (on the wrap) whenever
		# reachable; only switch to forward reach on extreme corner stretches
		# where the shoulder sits behind the cue butt.
		var front_pen := 0.0 if front_ok else maxf(0.0, shoulder_s - s) * 4.5
		var score := reach_miss * 80.0 + front_pen + absf(s - ideal) * 0.35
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
	for bone_name in AIM_POSE_BONES:
		var bone := sk.find_bone(bone_name)
		if bone < 0 or not rest.has(bone):
			continue
		# No idle sway in the stance: with both hands held on the cue and the
		# table, any body motion makes the arms pump (the shooter keeps still).
		var euler: Vector3 = bones_map.get(bone_name, Vector3.ZERO) * lean_amt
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
		# Both ways: a body already off to the side steps back beside the line.
		var need := -room - lateral
		figure.position += root.global_basis.inverse() * (right_flat * need * smoothstep(0.0, CUE_SIDE_BY, aim_w))
		# Then along the cue: the cue-hand shoulder stands where the arm grips
		# the cue behind it (SHOULDER_BACK from the white ball), not beyond
		# the butt (the hand then reached forward off the cue) nor over the
		# bridge (the arm folded behind the body). The table pushes back below.
		var shoulder_back := (animator.experimental_shoulder(CUE_HAND) - _aim_white).dot(-_aim_flat)
		var along := clampf(shoulder_back, SHOULDER_BACK.x, SHOULDER_BACK.y) - shoulder_back
		var lined := figure.position
		var back_step := root.global_basis.inverse() * (-_aim_flat * smoothstep(0.0, CUE_SIDE_BY, aim_w))
		# Forward over the table only as far as the body stays out of it, and
		# where the table is in the way (a corner) further back along the line:
		# the table would push it out sideways, off the cue's line, the cue
		# then crossing the body and the hands missing it.
		var tries: Array = [along] if along >= 0.0 else [along, along * 0.75, along * 0.5, along * 0.25, 0.0]
		for extra in range(1, LINE_BACK_TRIES + 1):
			tries.append(maxf(along, 0.0) + LINE_BACK_STEP * extra)
		for back_by: float in tries:
			figure.position = lined + back_step * back_by
			if _body_clear(table) and _knees_clear():
				break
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
		# push it cleanly outside right now. Only what is drawn: the easing
		# keeps going to the spot it wants (kept, a corner of the table would
		# hold the body behind it for good, off the cue's line).
		var extra := COLLIDER.push_out(animator, figure, table, 0.03)
		if extra.length_squared() > 0.000001:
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
			+ maxf(0.0, arm * 0.36 - dist_sh) * 4.0 \
			+ maxf(0.0, -BRIDGE_ON_RAIL - BRIDGE_VIEW.clearance(spot)) * 4.0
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
	# The body down to the apron's lower edge; below it, open but for the legs
	# (the shins and knees of a shooter leaning in go under it, as at a real table).
	var body_h := (TABLE.H - APRON_BOTTOM) * 0.5
	var shapes := [
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, APRON_BOTTOM + body_h, 0)), Vector3(out_x, body_h, out_z), "mesa"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(P.HALF.x + cush_w, TABLE.H + cush_h, 0)), Vector3(cush_w, cush_h, P.HALF.y + 0.032), "almofada"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(-P.HALF.x - cush_w, TABLE.H + cush_h, 0)), Vector3(cush_w, cush_h, P.HALF.y + 0.032), "almofada"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + cush_h, P.HALF.y + cush_w)), Vector3(P.HALF.x + 0.032, cush_h, cush_w), "almofada"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + cush_h, -P.HALF.y - cush_w)), Vector3(P.HALF.x + 0.032, cush_h, cush_w), "almofada"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(rail_cx, TABLE.H + rail_h, 0)), Vector3(rail_w, rail_h, out_z), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(-rail_cx, TABLE.H + rail_h, 0)), Vector3(rail_w, rail_h, out_z), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + rail_h, rail_cz)), Vector3(out_x, rail_h, rail_w), "tabela"),
		COLLIDER.box(xf * Transform3D(Basis(), Vector3(0, TABLE.H + rail_h, -rail_cz)), Vector3(out_x, rail_h, rail_w), "tabela"),
	]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			shapes.append(COLLIDER.box(xf * Transform3D(Basis(), Vector3(sx * TABLE_LEG_AT.x, APRON_BOTTOM * 0.5, sz * TABLE_LEG_AT.y)),
				Vector3(TABLE_LEG_HALF, APRON_BOTTOM * 0.5, TABLE_LEG_HALF), "pé da mesa"))
	return shapes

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
## The bridge hand's wrist stays this far (m) above the cloth or rail.
const BRIDGE_WRIST_LIFT := 0.012
## Radius of the cue's shaft where the bridge holds it (m).
const SHAFT_RADIUS := 0.0075
## The free hand's fingers: relaxed hanging, and holding the chalk.
const FREE_CURL := 0.32
const CHALK_CURL := 0.72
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

## The table's apron (its wooden skirt) hangs to this height (m): below it the
## table is open between its corner legs, so shins and knees may go under it
## (as at a real table); the hips and thighs above it stay outside.
const APRON_BOTTOM := TABLE.H - 0.241
## The corner legs: centres (table units, mirrored) and half width (m).
const TABLE_LEG_AT := Vector2(0.804, 1.478)
const TABLE_LEG_HALF := 0.066

## Points of the legs that must stay outside the apron (table space): each
## hip joint, and where the thigh passes the apron's lower edge.
func _apron_points() -> Array:
	var space := root.get_parent_node_3d()
	var points := []
	for suffix in [".L", ".R"]:
		var hip := space.to_local(COLLIDER.bone(animator, "Thigh" + suffix))
		var knee := space.to_local(COLLIDER.bone(animator, "Shin" + suffix))
		points.append(hip)
		if knee.y < APRON_BOTTOM and hip.y > APRON_BOTTOM:
			points.append(hip.lerp(knee, (hip.y - APRON_BOTTOM) / (hip.y - knee.y)))
	return points

func _leg_clearance() -> float:
	return COLLIDER.THIGH_RADIUS * COLLIDER.body_scale(animator) + 0.015

# Keep the hips and thighs outside the nearest face of the apron, including
# diagonal shots (the knees may go under it, see APRON_BOTTOM).
func _clear_knees() -> void:
	var edge := P.HALF + Vector2.ONE * FRAME_OUT
	var clearance := _leg_clearance()
	var outward := Vector3(signf(root.position.x),0,0) if absf(root.position.x)-edge.x > absf(root.position.z)-edge.y else Vector3(0,0,signf(root.position.z))
	var limit := (edge.x if outward.x != 0 else edge.y) + clearance
	var shift := 0.0
	for point: Vector3 in _apron_points():
		if absf(point.x) < edge.x + clearance and absf(point.z) < edge.y + clearance:
			shift = maxf(shift, limit - point.dot(outward))
	figure.position += root.basis.inverse() * outward * shift * smoothstep(0.0,0.25,stance)

## True when no sample of the body is in [param table]'s solids (push_out's
## total is no test: inside a solid whose nearest face is its top it pushes
## nothing sideways and returns zero).
func _body_clear(table: Array) -> bool:
	for sample in COLLIDER.body_samples(animator):
		for shape in table:
			if float(COLLIDER.gap_to(shape, sample[0])[0]) - float(sample[1]) - 0.03 < -0.002:
				return false
	return true

## True when the hips and thighs are outside the table's apron (any face,
## corners too) and the knees clear of its corner legs.
func _knees_clear() -> bool:
	var edge := P.HALF + Vector2.ONE * FRAME_OUT
	var clearance := _leg_clearance()
	for point: Vector3 in _apron_points():
		if absf(point.x) < edge.x + clearance and absf(point.z) < edge.y + clearance:
			return false
	var space := root.get_parent_node_3d()
	for suffix in [".L", ".R"]:
		var knee := space.to_local(COLLIDER.bone(animator, "Shin" + suffix))
		var to_leg := Vector2(absf(knee.x), absf(knee.z)) - TABLE_LEG_AT
		if absf(to_leg.x) < TABLE_LEG_HALF + clearance and absf(to_leg.y) < TABLE_LEG_HALF + clearance:
			return false
	return true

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
	if gesture != "":
		gesture_time += dt
		if gesture_time >= float(GESTURE_TIME.get(gesture, 0.0)): gesture = ""
	if sip_time >= 0.0:
		sip_time += dt
		if sip_time >= SIP_TIME: sip_time = -1.0
	var sitting := seat.is_finite() and free_target.is_finite()
	if sitting: _seat_spot = seat
	if seat_weight > 0.0 or (sitting and root.position.distance_to(seat_exit) < 0.06):
		seat_weight = move_toward(seat_weight, 1.0 if sitting else 0.0, dt * SEAT_RATE)
		root.position = seat_exit.lerp(_seat_spot, smoothstep(0.0, SEAT_WALK, seat_weight))
		track = nearest(root.position)
	elif free_target.is_finite():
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
	elif seat_weight > SEAT_WALK * 0.7 and sitting:
		desired = Vector3(sin(seat_yaw), 0.0, cos(seat_yaw))
	elif moving and _walk_vel.length() > 0.05:
		desired = _walk_vel
	elif free_target.is_finite():
		# Strolling, it keeps looking where it walked to (not back at the table).
		desired = Vector3.ZERO
	desired.y = 0
	var yaw_rate := 12.0 if (active and stance > 0.05 and not free_target.is_finite()) else 7.0
	if desired.length_squared() > 0.0001: root.rotation.y = lerp_angle(root.rotation.y,atan2(desired.x,desired.z),1-exp(-dt*yaw_rate))
	var stance_dist := 0.32 if stance > 0.5 else 0.10
	var stance_lane := 0.08 if stance > 0.5 else 0.02
	stance = move_toward(stance,1.0 if active and not free_target.is_finite() and root.position.distance_to(_lane_position()) < 0.12 and lane_offset < stance_lane and absf(difference) < stance_dist and chalking <= 0 else 0.0,dt*2.8*move_scale)
	var stance_weight := smoothstep(0.0, 1.0, stance)
	# Standing alive (weight shift, breath) only out of the stance: down on
	# the cue the body keeps still so the held arms do not pump.
	animator.alive = 0.12 * (1.0 - stance_weight)
	var sk := animator.experimental_skeleton
	_update_walk(sk, raw_vel, dt)
	# Walking, the stride's cycle drives the hips and trunk too (not only the
	# feet): faded in with the walk, out in the stance and sitting down.
	var stroll := walk_weight * (1.0 - stance_weight) * (1.0 - smoothstep(0.0, SEAT_WALK, seat_weight))
	var striding := sk != null and stroll > 0.02
	animator.pelvis_swing = WALK_PELVIS_SWING * stroll
	animator.pelvis_roll = WALK_PELVIS_ROLL * stroll
	animator.hip_shift = WALK_HIP_SHIFT * stroll
	animator.trunk_twist_scale = WALK_TRUNK_TWIST * stroll
	animator.trunk_roll = WALK_TRUNK_ROLL * stroll
	animator.trunk_bob = WALK_TRUNK_BOB * stroll
	animator.walk_blend = 1.0
	var local_vel := root.global_basis.inverse() * raw_vel
	var stride_way := Vector2(local_vel.x, local_vel.z).normalized() if raw_vel.length() > 0.05 else Vector2(0.0, 1.0)
	# The idle clip holds its frame in the stance (it would bob the hips).
	animator.animate("idle",dt,1.0 - stance_weight,true,-1.0,true,
		Vector2(walk_gait.phase, 0.0) if striding else Vector2(-1.0, 0.0), striding, stride_way)
	_update_seat(sk)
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
		_rest_forced_aim = Vector3.ZERO
		rest.visible = false
		rest_points = [Vector3.INF, Vector3.INF]
		_extension_node.visible = false
		extension = 0.0
		rest_weight = 0.0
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
		var min_grip := maxf(bridge_back + 0.30, 0.56)
		# Out of reach on foot: the rest and the telescopic extension.
		var table_xf := (root.get_parent() as Node3D).global_transform
		var want := extension_for(table_xf, white, _aim_flat)
		if _rest_forced_aim != Vector3.ZERO and _rest_forced_aim.dot(_aim_flat) < REST_KEEP_COS:
			_rest_forced_aim = Vector3.ZERO
		if want <= 0.0 and _rest_forced_aim != Vector3.ZERO:
			want = EXTENSION_MIN
		if want > 0.0:
			# Long enough that the hand grips behind the shoulder, as in the
			# usual pendulum (gripping in front of it the forearm lay along the
			# cue and the wrist folded square).
			var shoulder_back := (shoulder - base_tip).dot(-strike)
			want = clampf(shoulder_back + arm_cue * LONG_GRIP_BEHIND + LONG_GRIP_BUTT - CUE_LENGTH, EXTENSION_MIN, EXTENSION_MAX)
		rest_weight = move_toward(rest_weight, 1.0 if want > 0.0 else 0.0, dt * REST_RATE) if dt > 0.0 else (1.0 if want > 0.0 else 0.0)
		var want_shown := want if want > 0.0 else 0.0
		extension = move_toward(extension, want_shown, dt * EXTENSION_RATE) if dt > 0.0 else want_shown
		var long_w := rest_weight * stance_weight
		var cue_length := CUE_LENGTH + extension * stance_weight
		if long_w > 0.0:
			min_grip = lerpf(min_grip, REST_BACK + 0.45, long_w)
		var behind_share := LONG_GRIP_BEHIND if long_w > 0.5 else -1.0
		var grip_length := grip_distance(base_tip, strike, shoulder, arm_cue, min_grip, cue_length, behind_share, _dart_w)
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
		var grip_dist_sh := shoulder.distance_to((grip + Vector3.UP * GRIP_WRIST_RISE * (1.0 - _dart_w)).move_toward(shoulder, DART_WRIST_BACK * _dart_w))
		if settled and (grip_dist_sh > arm_cue * 0.90 or grip_dist_sh < arm_cue * (0.55 + DART_REACH_ROOM * _dart_w)):
			var clamped_hold := grip_distance(cue.position, cue_axis, shoulder, arm_cue, min_grip, cue_length, behind_share, _dart_w)
			grip = cue.position - cue_axis * clamped_hold
		# The open bridge under the tilted cue shaft: its thumb-index V-groove
		# cradles the shaft (bridge_hold), the hand flattened for a low cue.
		var line_at := (base_tip + push_vec) - strike * bridge_back
		var held := bridge_hold(root.get_parent(), line_at, strike)
		var bridge_target: Vector3 = held.anchor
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
		var elev_blend := smoothstep(0.10, 0.45, _aim_elev)
		# When the grip hand is behind the shoulder (normal shot), hold the
		# elbow high for a classic vertical pendulum. When reaching forward on
		# a long diagonal/corner shot, lower the elbow smoothly outward so the
		# arm never folds up over the head.
		var forward_reach := smoothstep(0.04, -0.22, (grip - shoulder).dot(-strike))
		var high_t := maxf(elev_blend, forward_reach)
		var grip_elbow_dir := (Vector3.UP * lerpf(0.95, 0.12, high_t) + back * lerpf(0.20, 0.32, high_t) + right * lerpf(0.45, 0.95, high_t)).normalized()
		# With the rest the butt rides at shoulder height: the elbow opens out
		# to the side and the forearm lies across the cue, as rest players do.
		grip_elbow_dir = grip_elbow_dir.slerp((right * 0.70 + back * 0.35 - Vector3.UP * 0.60).normalized(), long_w)
		var carry_cue_pole_dir: Vector3 = ((carry_data.cue_pole as Vector3) - shoulder).normalized()
		var grip_way := carry_cue_pole_dir.slerp(grip_elbow_dir, stance_weight)
		grip_way = _outer_pole(grip_way, grip - shoulder, right)
		grip_way.y = maxf(grip_way.y, lerpf(lerpf(0.50, 0.06, high_t), -0.7, long_w))
		grip_way = grip_way.normalized()
		if _grip_way != Vector3.ZERO and dt > 0.0:
			grip_way = _grip_way.slerp(grip_way, 1.0 - exp(-14.0 * dt)).normalized()
		_grip_way = grip_way
		# Out and a little forward: pointing back, it sank into the chest.
		var bridge_elbow_dir := (-right * 0.90 + Vector3.UP * lerpf(0.28, 0.52, elev_blend) - back * 0.20).normalized()
		var carry_free_pole_dir: Vector3 = ((carry_data.free_pole as Vector3) - shoulder_l).normalized()
		var bridge_way := carry_free_pole_dir.slerp(bridge_elbow_dir, stance_weight)
		bridge_way = _outer_pole(bridge_way, bridge - shoulder_l, -right)
		bridge_way.y = maxf(bridge_way.y, 0.12)
		bridge_way = bridge_way.normalized()
		if _bridge_pole_way != Vector3.ZERO and dt > 0.0:
			bridge_way = _bridge_pole_way.slerp(bridge_way, 1.0 - exp(-14.0 * dt)).normalized()
		_bridge_pole_way = bridge_way
		# The cue hand holds the cue in a real grip (fingers and thumb around
		# it, palm toward the body); the bridge hand opens from hanging by the
		# side into the open bridge.
		var grip_basis := HANDS.grip_basis(CUE_HAND, cue_axis, (-carry_basis.x * CUE_HAND).slerp(-right, stance_weight))
		# Roll the hand round the cue toward the forearm's line: the wrist stays
		# nearly straight, as in a real grip. The elbow is solved where the arm
		# will put it for that roll (the roll moves the wrist, so a few passes).
		var roll := 0.0
		var fore_along := 0.0
		var suffix := ".L" if CUE_HAND < 0.0 else ".R"
		var upper_len := COLLIDER.bone(animator, "UpperArm" + suffix).distance_to(COLLIDER.bone(animator, "Forearm" + suffix))
		var fore_len := COLLIDER.bone(animator, "Forearm" + suffix).distance_to(COLLIDER.bone(animator, "Hand" + suffix))
		if is_finite(upper_len) and is_finite(fore_len) and upper_len > 0.01 and fore_len > 0.01:
			for i in 3:
				var rolled := Basis(cue_axis, roll) * grip_basis
				var wrist := grip - HANDS.from_wrist(rolled, hands.grip_center())
				var elbow_at := elbow_point(shoulder, wrist, upper_len, fore_len, _grip_way)
				var fore := wrist - elbow_at
				fore_along = fore.normalized().dot(cue_axis)
				var square := fore - cue_axis * fore.dot(cue_axis)
				if square.length() < 0.02:
					break
				roll = clampf(grip_basis.y.signed_angle_to(square.normalized(), cue_axis), -GRIP_ROLL_MAX, GRIP_ROLL_MAX)
		roll *= stance_weight
		_grip_roll = lerp_angle(_grip_roll, roll, 1.0 - exp(-GRIP_ROLL_RATE * dt)) if dt > 0.0 else roll
		grip_basis = Basis(cue_axis, _grip_roll) * grip_basis
		var grip_local := hands.grip_center()
		# The forearm reaching along the cue toward its tip (the grip in front
		# of the shoulder): the dart grip keeps the wrist straight there too.
		# The dart grip: the hand in line with the forearm, palm down on the
		# cue, which runs under it (diagonally when the forearm comes at it
		# askew). The elbow is solved for it as above.
		var dart := dart_basis(cue_axis, cue_axis)
		if is_finite(upper_len) and upper_len > 0.01 and fore_len > 0.01:
			for i in 3:
				var wrist := grip - HANDS.from_wrist(dart, DART_HOLD)
				var fore := wrist - elbow_point(shoulder, wrist, upper_len, fore_len, _grip_way)
				if fore.length_squared() < 0.0001:
					break
				dart = dart_basis(cue_axis, fore.normalized())
		# Only where the arm reaches its wrist (it lies nearer the shoulder than
		# the fist's): else the fist, rolled toward the forearm.
		var dart_wrist := grip - HANDS.from_wrist(dart, DART_HOLD)
		var fold := arm_cue * DART_FOLD_SHARE
		var reachable := smoothstep(fold, fold + DART_FOLD_EASE, dart_wrist.distance_to(shoulder))
		var dart_target := maxf(long_w, smoothstep(DART_FROM, DART_FULL, fore_along) * stance_weight * reachable)
		_dart_w = move_toward(_dart_w, dart_target, dt * 3.0) if dt > 0.0 else dart_target
		var dart_w := _dart_w
		if dart_w > 0.0:
			grip_basis = grip_basis.slerp(dart, dart_w)
			grip_local = grip_local.lerp(DART_HOLD, dart_w)
		var bridge_basis := _free_basis(carry_basis).slerp(held.basis, stance_weight)
		var bridge_local := HANDS.PALM.lerp(HANDS.v_groove(FREE_HAND), stance_weight)
		hands.arm(FREE_HAND).pose_fingers(FREE_CURL, 0.25)
		hands.arm(FREE_HAND).pose_billiards_bridge(float(held.arch), 0.0, stance_weight)
		if long_w > 0.0:
			# The rest's head under the cue REST_BACK behind its tip (the cue in
			# its top notch), its shaft back to the bridge hand on the rail.
			var head := (base_tip + push_vec) - strike * REST_BACK - Vector3.UP * REST_CROSS
			var rail_y: Vector3 = (root.get_parent() as Node3D).global_transform * Vector3(0, TABLE.H + 0.06 + REST_RADIUS + 0.03, 0)
			var rest_hand := rest_hold(head, shoulder_l, arm_free * REST_HOLD_REACH, rail_y.y)
			var along := (rest_hand - head)
			var shaft := maxf(along.length(), 0.1)
			rest.global_transform = Transform3D(Basis.looking_at(-along / shaft, Vector3.UP, true).orthonormalized(), head)
			_rest_shaft.scale = Vector3(1, 1, maxf(shaft - 0.05 + REST_BUTT, 0.05))
			rest.visible = long_w > 0.5
			rest_points = [head + Vector3.UP * REST_CROSS, rest_hand]
			# The hand closes round the rest's butt, palm down on it.
			var rest_basis := HANDS.grip_basis(FREE_HAND, -along / shaft, Vector3.DOWN)
			bridge = bridge.lerp(rest_hand, long_w)
			bridge_basis = bridge_basis.slerp(rest_basis, long_w)
			bridge_local = bridge_local.lerp(hands.grip_center(), long_w)
			hands.arm(FREE_HAND).pose_billiards_grip(long_w)
		else:
			rest.visible = false
			rest_points = [Vector3.INF, Vector3.INF]
		_extension_node.scale = Vector3(1, 1, maxf(extension * stance_weight, 0.001))
		_extension_node.visible = extension * stance_weight > 0.01
		# Solve each arm ONCE with exact target (no _carry double-filtering).
		hands.arm(CUE_HAND).pose_billiards_grip(1.0)
		if dart_w > 0.0:
			hands.arm(CUE_HAND).pose_fingers(DART_CURL, 0.1)
			hands.arm(CUE_HAND).pose_billiards_grip(1.0 - dart_w)
		cue_hold_local = grip_local
		_reach(CUE_HAND, grip, shoulder + _grip_way, grip_basis, grip_local, 0.0)
		_reach(FREE_HAND, bridge, shoulder_l + _bridge_pole_way, bridge_basis, bridge_local, 0.0)
		last_grip_error = hand_point(CUE_HAND, grip_local).distance_to(grip)
		# Down on the cue and still a hand off it: out of reach on foot.
		# Off the cue's axis (sliding along it is no miss).
		var cue_end := cue.position - cue_axis * cue_length
		var grip_off := hand_point(CUE_HAND, grip_local).distance_to(Geometry3D.get_closest_point_to_segment(hand_point(CUE_HAND, grip_local), cue.position, cue_end))
		var bridge_off := hand_point(FREE_HAND, bridge_local).distance_to(bridge)
		var missing := settled and rest_weight <= 0.0 and (grip_off > REACH_MISS or bridge_off > REACH_MISS)
		_miss_time = _miss_time + dt if missing and _miss_aim.dot(_aim_flat) > 0.99999 else 0.0
		_miss_aim = _aim_flat
		if _miss_time >= REACH_MISS_TIME:
			_rest_forced_aim = _aim_flat
		grip_metrics = {"target":grip,"shoulder":shoulder,"arm":arm_cue,"palm":hand_point(CUE_HAND, hands.grip_center()),"stance":stance}
	if chalk_weight > 0:
		var basis := root.global_basis.orthonormalized()
		var axis := (Vector3.UP * 0.75 + basis.z * 0.66).normalized()
		var center := root.to_global(CHALK_CENTER)
		var w := smoothstep(0.0,1.0,chalk_weight)
		var right_goal: Vector3 = hand_point(CUE_HAND, hands.grip_center()).lerp(center,w)
		var cue_axis := cue.basis.z.normalized().slerp(axis,w)
		_reach(CUE_HAND,right_goal,root.to_global(Vector3(0.45 * CUE_HAND,0.95,0)),HANDS.grip_basis(CUE_HAND, cue_axis, -basis.x * CUE_HAND),hands.grip_center())
		cue.position = hand_point(CUE_HAND, hands.grip_center())+cue_axis*lerpf(CARRY_TIP,CHALK_TIP,w)
		cue.basis = Basis.looking_at(cue_axis,basis.x,true)
		chalk_mesh.transform = chalk_pose(cue.position,cue_axis,basis.x,chalk_phase)
		# The free hand's fingertips hold the chalk on the cue's tip.
		var chalk_basis := _free_basis(basis).slerp(HANDS.open_basis(cue_axis, -basis.x * FREE_HAND), w)
		hands.arm(FREE_HAND).pose_fingers(lerpf(FREE_CURL, CHALK_CURL, w), 0.1)
		var left_goal: Vector3 = hand_point(FREE_HAND, HANDS.PALM).lerp(
			chalk_mesh.position + basis.x * 0.025 * FREE_HAND,w)
		_reach(FREE_HAND,left_goal,root.to_global(Vector3(0.4 * FREE_HAND,1,0)),chalk_basis,HANDS.PALM)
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
	_draw_hands()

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

## Sitting down: the hips lower onto the chair and the feet rest flat in front
## of it, over the walk's legs.
func _update_seat(sk: Skeleton3D) -> void:
	var down := smoothstep(SEAT_WALK, 1.0, seat_weight)
	if sk == null or down <= 0.0:
		return
	var forward := root.global_basis.z.normalized()
	var right := forward.cross(Vector3.UP)
	var hip := sk.to_global(sk.get_bone_global_rest(sk.find_bone("Thigh.R")).origin).y - root.global_position.y
	var ankle := sk.to_global(sk.get_bone_global_rest(sk.find_bone("Foot.R")).origin).y - root.global_position.y
	var thigh: float = COLLIDER.bone(animator, "Thigh.R").distance_to(COLLIDER.bone(animator, "Shin.R"))
	var drop := minf(0.0, SEAT_HEIGHT + COLLIDER.THIGH_RADIUS * COLLIDER.body_scale(animator) - hip) * down
	var hips := sk.find_bone("Hips")
	sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) + sk.global_basis.inverse() * Vector3(0.0, drop, 0.0))
	var feet := {}
	for side in [1.0, -1.0]:
		# ".R" bones (side 1) are on the athlete's -x side.
		var rested: Vector3 = root.global_position + forward * thigh * 0.95 - right * side * 0.12 + Vector3.UP * ankle
		var from: Vector3 = animator.pose_ankles.get(side, rested)
		feet[side] = {"ankle": from.lerp(rested, down), "pitch": 0.0}
	animator.gait_feet = feet
	animator.gait_right = right
	animator.gait_knees = forward
	animator.gait_weight = maxf(animator.gait_weight, down)
	animator._apply_gait_legs()
	animator._sync_leg_supports()

## Starts [param kind] (GESTURE_TIME); one gesture at a time.
func start_gesture(kind: String) -> void:
	if GESTURE_TIME.has(kind):
		gesture = kind
		gesture_time = 0.0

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
	var act_w := 0.0
	if gesture != "":
		var total := float(GESTURE_TIME[gesture])
		act_w = smoothstep(0.0, 0.12, gesture_time) * (1.0 - smoothstep(total - 0.15, total, gesture_time))
	if gesture == "taco":
		# The butt knocks on the floor at each beat (bar_taco.wav).
		cue_local.y += (-0.235 + 0.09 * absf(sin(PI * (gesture_time - 0.02) / KNOCK_BEAT))) * act_w
	elif gesture == "aplaudir":
		# The cue hand comes to the front to meet the free palm.
		cue_local = cue_local.lerp(Vector3(0.10 * CUE_HAND, 0.74, 0.27), act_w)
	var cue_world := root.to_global(cue_local)
	var cue_pole_world := root.to_global(cue_pole)
	var free_world := root.to_global(free_local)
	var free_pole_world := root.to_global(free_pole)
	var free_basis := _free_basis(basis)
	held_weight = move_toward(held_weight, 1.0 if held_item != null else 0.0, dt * 3.0)
	if held_weight > 0.0:
		var held := smoothstep(0.0, 1.0, held_weight)
		var sip := smoothstep(0.0, 0.35, sip_time) * (1.0 - smoothstep(SIP_TIME - 0.4, SIP_TIME, sip_time)) if sip_time >= 0.0 else 0.0
		var rest_at := root.to_global(Vector3(0.25 * FREE_HAND, 0.68 + cue_bob, 0.33))
		var mouth := COLLIDER.head_center(animator) + basis.z * (COLLIDER.head_radius(animator) * 0.82) - Vector3.UP * COLLIDER.head_radius(animator) * 0.55 + basis.x * 0.05 * FREE_HAND
		free_world = free_world.lerp(rest_at.lerp(mouth, sip), held)
		free_pole_world = free_pole_world.lerp(root.to_global(Vector3(0.40 * FREE_HAND, 0.25, -0.20)), held)
		var up := (Vector3.UP - basis.z * 0.75 * sip).normalized()
		free_basis = free_basis.slerp(HANDS.grip_basis(FREE_HAND, up, -basis.x * FREE_HAND), held)
	if gesture == "aplaudir":
		# The free palm slaps the hand that holds the cue (bar_palmas.wav).
		var gap := 0.055 + 0.13 * absf(sin(PI * (gesture_time - 0.02) / CLAP_BEAT))
		free_world = free_world.lerp(cue_world + basis.x * FREE_HAND * gap + basis.z * 0.03, act_w)
		free_pole_world = free_pole_world.lerp(root.to_global(Vector3(0.6 * FREE_HAND, 0.55, 0.0)), act_w)
		free_basis = free_basis.slerp(HANDS.open_basis(Vector3.UP * 0.6 + basis.z * 0.8, -basis.x * FREE_HAND), act_w)
	var axis := (Vector3.UP * lerpf(1.0, 0.96, _carry_cue_avoid) + basis.z * lerpf(0.06 * walk_weight, 0.26, _carry_cue_avoid)).normalized()
	var cue_basis := Basis.looking_at(axis, basis.z, true)
	if apply_arms:
		_reach(CUE_HAND, cue_world, cue_pole_world, HANDS.grip_basis(CUE_HAND, axis, -basis.x * CUE_HAND), hands.grip_center(), dt)
		hands.arm(FREE_HAND).pose_fingers(lerpf(FREE_CURL, 0.62, held_weight), 0.25 * (1.0 - held_weight))
		# A clap is quicker than the filter that steadies the carrying arm.
		if gesture == "aplaudir": _smooth_free_target = Vector3.INF
		_reach(FREE_HAND, free_world, free_pole_world, free_basis, HANDS.PALM, dt)
		if held_item != null:
			var palm := _hand_basis[FREE_HAND] as Basis
			var up := palm.x * HANDS.fp_side(FREE_HAND)
			held_item.global_transform = Transform3D(Basis(up.cross(palm.z), up, palm.z).orthonormalized(),
				hand_point(FREE_HAND, HANDS.PALM) + palm.z * 0.034 - up * 0.055)
		var contact := hand_point(CUE_HAND, hands.grip_center())
		cue.position = contact + axis * CARRY_TIP
		cue.basis = cue_basis
		carry_grip_error = (cue.position - axis * CARRY_TIP).distance_to(contact)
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

## The free hand hanging by the side, palm toward the leg ([param basis] is
## the athlete's).
func _free_basis(basis: Basis) -> Basis:
	return HANDS.open_basis(Vector3.DOWN + basis.z * 0.12, -basis.x * FREE_HAND)

## A point of the [param side] hand drawn now ([param local], hand-node space
## of hands_3p.gd), world space.
func hand_point(side: float, local := HANDS.PALM) -> Vector3:
	return _wrist(side) + HANDS.from_wrist(_hand_basis[side], local)

func _wrist(side: float) -> Vector3:
	var sk := animator.experimental_skeleton
	return sk.to_global(sk.get_bone_global_pose(sk.find_bone("Hand.R" if side > 0.0 else "Hand.L")).origin)

## Draws the sculpted hands on the wrists (the avatar's own hands were cut
## out of its mesh by arm_taper.gd).
func _draw_hands() -> void:
	var sk := animator.experimental_skeleton
	if sk == null or hands == null:
		return
	for side in [-1.0, 1.0]:
		var elbow := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Forearm.R" if side > 0.0 else "Forearm.L")).origin)
		hands.place(side, _wrist(side), elbow, _hand_basis[side])

## Moves the [param side] hand, turned to [param basis], so its point
## [param local] (hand-node space of hands_3p.gd) reaches [param anchor]
## (world): the arm solver places the wrist. [param pole] is a point the elbow
## bends toward (world); the arm solver takes a direction, so it is measured
## from the shoulder. When [param dt] > 0, target and pole are smoothly
## filtered to eliminate any frame-to-frame flicker.
func _reach(side: float, anchor: Vector3, pole: Vector3, basis: Basis, local: Vector3, dt := 0.0) -> void:
	var target := anchor - HANDS.from_wrist(basis, local)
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
	_hand_basis[side] = basis
	# Upright, the free hand only hangs or holds the chalk: no extra reach.
	animator.reach_keep = clampf(stance, 0.0, 1.0) if side == FREE_HAND else 1.0
	animator.reach_experimental_arm(side, target, pole_dir, basis.y, basis.z)
	animator.reach_keep = 1.0
