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
var root: Node3D
var animator: MOTION
var cue: Node3D
var chalk_mesh: MeshInstance3D
var track := 0.0
var stance := 0.0
var time := 0.0
var last_grip_error := 0.0
var grip_metrics := {}
var chalk_weight := 0.0
var chalk_phase := 0.0
var walk_weight := 0.0
var walk_gait := GAIT.new()
var walk_ankle := -1.0
var carry_grip_error := 0.0
var carry_head_clearance := 0.0
## How far the body physics pushed the athlete off the table this frame (m).
var table_push := 0.0
var guard: Node
## The bridge chosen for the current stance (INF until down in it).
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
const CARRY_TIP := 0.55
const CHALK_HALF := 0.011
## Cueing, the gripping hand sits this share of the arm's length behind the
## shoulder along the cue, by the hip, as a real player holds it (the short
## arm held it 0.20 m ahead of the shoulder): the forearm hangs under the
## raised elbow, and the leaning shoulder, almost on the cue's line, is never
## too close for the arm to reach.
const GRIP_BEHIND := 0.55
## Chalking: both hands in front of the chest (athlete space), the chalk this
## far up the cue from the right hand: within reach of both long arms (the
## left hand never reached the old spot, the right one now folded too far).
const CHALK_CENTER := Vector3(0.02, 0.86, 0.26)
const CHALK_TIP := 0.20
## The cue is solid against the table: its samples (cue space, from the butt
## to just behind the tip) stay this far (m) outside the rails and the bed.
const CUE_CLEAR := 0.016
## Most the cue tilts up (butt raised) to pass over the rail, degrees.
const CUE_MAX_PITCH := 20
## The bridge sits this far behind the white ball (m), or moves along the
## cue until the hand is BRIDGE_HEAD_CLEAR outside the big head leaning over
## it (bridge_distance(); the hand used to end up inside the head).
const BRIDGE_BACK := 0.26
## The lean over the table (bone, radians of the old full lean) and the
## share of it taken. The table comes up to the chibi's chest (its shoulders
## are at 0.77 m whatever the lean, the cue at 0.81 m): at the full lean the
## head (centre 0.91 m, radius 0.22 m) hung over the white ball with the cue
## through its chin and the bridge hand inside it. Nearly upright, the head
## rides just above the cue, well behind the ball, room for the bridge.
const LEAN := [["Spine", 0.36], ["Chest", 0.40]]
const LEAN_SHARE := 0.3
## Share of the way the bridge elbow turns toward its corrected side each
## frame while walking into the stance.
const BRIDGE_ELBOW_EASE := 0.2
## How fast the bridge hand moves to its settled spot (m/s).
const BRIDGE_SETTLE_SPEED := 0.5
const BRIDGE_MAX := 0.5
## The bridge hand stays within this share of the arm from its shoulder.
const BRIDGE_REACH := 0.93
const BRIDGE_HEAD_CLEAR := 0.06
static var cue_points := COLLIDER.rod_points(Vector3(0, 0, -1.30), Vector3(0, 0, -0.04), 16)

# A small twist around the cue axis while the working face stays on the tip.
static func chalk_pose(tip: Vector3, axis: Vector3, side: Vector3, elapsed: float) -> Transform3D:
	var turn := sin(elapsed * 25.0) * 0.30
	var basis := Basis.looking_at(axis, side, true).rotated(axis, turn)
	return Transform3D(basis, tip + axis * CHALK_HALF)

func build(parent: Node3D, look: Dictionary, index: int) -> void:
	root = Node3D.new()
	parent.add_child(root)
	var model := LOOK.attach(root,look)
	animator = model.get_meta("motion") as MOTION
	animator.anatomical_wrist = true
	animator.measured_palm = true
	animator.forearm_roll = true
	animator.continuous_forearm_twist = true
	animator.stretch_limit = 1.0
	HAND.apply(model)
	figure = model
	figure_rest = model.position
	guard = BODY_GUARD.of(model)
	if guard != null:
		guard.set_obstacles("mesa", table_shapes(parent.global_transform))
	track = [1.025,5.55,7.6,9.2][index%4]
	root.position = point(track)
	root.rotation.y = atan2(-root.position.x,-root.position.z)
	cue = Node3D.new()
	parent.add_child(cue)
	TABLE.rod(cue,Vector3(0,0,-1.30),Vector3.ZERO,0.014,Color("#bb8954"),0.005)
	TABLE.rod(cue,Vector3(0,0,-1.30),Vector3(0,0,-0.92),0.0145,Color("#262633"))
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

## Leans the trunk by [param amount] of the old full lean (from the poses in
## [param rest]) and steps the figure out of the [param table].
func _lean(sk: Skeleton3D, rest: Dictionary, amount: float, table: Array) -> void:
	for entry in LEAN:
		var bone := sk.find_bone(entry[0])
		if bone >= 0: sk.set_bone_pose_rotation(bone, rest[bone] * Quaternion(Vector3.RIGHT, float(entry[1]) * amount))
	animator._sync_neck_support()
	animator._sync_leg_supports()
	for suffix in [".R",".L"]: animator._place_arm_joints(suffix,1.0)
	figure.position = figure_rest
	table_push = COLLIDER.push_out(animator, figure, table).length()

## How far behind the white ball (m) the bridge hand rests: the spot nearest
## BRIDGE_BACK (from 0.12 m up to BRIDGE_MAX) that is clear of the head
## ([param head], [param radius]) and within BRIDGE_REACH of the arm from the
## bridge side's [param shoulder] ([param arm] long); with none, the one that
## misses both by the least.
static func bridge_distance(white: Vector3, back: Vector3, right: Vector3, head: Vector3, radius: float, shoulder: Vector3, arm: float) -> float:
	var best := BRIDGE_BACK
	var best_miss := INF
	var d := 0.12
	while d <= BRIDGE_MAX + 0.001:
		var spot := white + back * (TABLE.P.R + d) + right * 0.012
		var miss := maxf(0.0, radius + BRIDGE_HEAD_CLEAR - spot.distance_to(head)) + maxf(0.0, spot.distance_to(shoulder) - arm * BRIDGE_REACH)
		# Ties (both clear) go to the spot nearest the usual one.
		var score := miss * 10.0 + absf(d - BRIDGE_BACK) * 0.01
		if score < best_miss:
			best_miss = score
			best = d
		d += 0.02
	return best

## The direction to strike along from [param tip] toward [param direction]
## (flat): tilted down at the tip, butt up, by the least whole degree that
## keeps the cue clear of the [param table]'s solids.
static func cue_aim(tip: Vector3, direction: Vector3, table: Array) -> Vector3:
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	for degrees in CUE_MAX_PITCH + 1:
		var aim := (flat * cos(deg_to_rad(degrees)) + Vector3.DOWN * sin(deg_to_rad(degrees))).normalized()
		if cue_gap(Transform3D(Basis.looking_at(aim, Vector3.UP, true), tip), table) >= 0.0:
			return aim
	return (flat * cos(deg_to_rad(CUE_MAX_PITCH)) + Vector3.DOWN * sin(deg_to_rad(CUE_MAX_PITCH))).normalized()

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
	for step in 4:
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
## The athlete is right-handed. On this model the ".L" bone (side -1) is
## the RIGHT hand: it holds the cue; the left hand (side +1) is the bridge
## and the free hand. (The cue used to be in the left hand, the bridge in
## the right, which reached across the body.)
const CUE_HAND := -1.0
const FREE_HAND := 1.0
## The bridge hand closes round the cue: the palm against the cue's side
## this far (m) from its line, the fingers curled over it, so the cue slides
## through the hand.
const BRIDGE_PALM_GAP := 0.022
const BRIDGE_WRAP := Vector2(1.15, 0.95)

static func cue_retraction(stroke: float, resting: float) -> float:
	if stroke < 0.0 or stroke >= 0.8:
		return resting
	if stroke < STROKE_CONTACT:
		return lerpf(0.20, 0.0, smoothstep(0.0, STROKE_CONTACT, stroke))
	if stroke < 0.36:
		return lerpf(0.0, -0.08, smoothstep(STROKE_CONTACT, 0.36, stroke))
	return lerpf(-0.08, resting, smoothstep(0.36, 0.8, stroke))

func update(dt: float, goal: float, facing: Vector3, active: bool, white: Vector3, direction: Vector3, stroke: float, chalking: float) -> void:
	time += dt
	chalk_weight = move_toward(chalk_weight,1.0 if chalking > 0 else 0.0,dt*5)
	if chalking > 0: chalk_phase = chalking
	var difference := wrapf(goal-track,-PERIMETER*0.5,PERIMETER*0.5)
	var step := clampf(difference,-0.75*dt,0.75*dt)
	track = fposmod(track+step,PERIMETER)
	var old := root.position
	root.position = point(track)
	var moving := root.position.distance_to(old) > dt*0.03
	walk_weight = move_toward(walk_weight,1.0 if moving else 0.0,dt*4)
	var desired := root.position.direction_to(facing)
	if moving: desired = old.direction_to(root.position)
	desired.y = 0
	if desired.length_squared() > 0.0001: root.rotation.y = lerp_angle(root.rotation.y,atan2(desired.x,desired.z),1-exp(-dt*7))
	stance = move_toward(stance,1.0 if active and absf(difference) < 0.08 and chalking <= 0 else 0.0,dt*2.5)
	var stance_weight := smoothstep(0.0, 1.0, stance)
	animator.alive = 0.12
	var sk := animator.experimental_skeleton
	_update_walk(sk, (root.position - old) / maxf(dt, 0.001), dt)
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
		var table := table_shapes(root.get_parent().global_transform)
		_lean(sk, spine_rest, stance_weight * LEAN_SHARE, table)
	_carry()
	var back := -direction
	var right := direction.cross(Vector3.UP)
	var retract := cue_retraction(stroke, 0.04)
	var table := table_shapes(root.get_parent().global_transform)
	# Lined up on the white ball the cue tilts up just enough to clear the rail
	# (as a player raises the butt), and slides along its own line, so the
	# bridge under it stays put through the stroke.
	var strike := cue_aim(white + back * TABLE.P.R + Vector3.UP * 0.003, direction, table)
	var tip := white + back * TABLE.P.R + Vector3.UP * 0.003 - strike * retract
	if stance_weight <= 0.0:
		_bridge_pole_way = Vector3.ZERO
		_bridge_exit = Vector3.INF
	if stance_weight > 0.0:
		# Where the free elbow is in the carry pose: the stance starts from it.
		if _bridge_pole_way == Vector3.ZERO:
			_bridge_pole_way = COLLIDER.bone(animator, "Forearm.R") - animator.experimental_shoulder(FREE_HAND)
		# The free hand in the carry pose this frame (_carry() ran above): the
		# bridge hand comes from it and goes back to it.
		var carry_palm: Vector3 = animator.palm_surface(FREE_HAND)[0]
		var shoulder := animator.experimental_shoulder(CUE_HAND)
		var grip_length := clampf((shoulder-tip).dot(back)+animator.experimental_arm_length(CUE_HAND)*GRIP_BEHIND,0.40,1.12)
		var carry_tip: Vector3 = cue.position
		var carry := cue.quaternion
		cue.position = carry_tip.lerp(tip,stance_weight)
		cue.quaternion = carry.slerp(Basis.looking_at(strike,Vector3.UP,true).get_rotation_quaternion(),stance_weight)
		# Between the carry and the stance the cue swings over the table, not
		# through its rail or its side.
		cue.position += cue_push(cue.global_transform, table)
		var grip := cue.position-cue.basis.z*lerpf(CARRY_TIP,grip_length,stance_weight)
		# The cue slides through the bridge. The supporting hand stays
		# relative to the white ball, independent of the cue's retraction.
		# Where the bridge rests is chosen once the athlete is down in the
		# stance and kept through the stroke (the head breathes and moves).
		if stance_weight < 0.999 or not _bridge_set.is_finite():
			_bridge_back = bridge_distance(white, back, right, COLLIDER.head_center(animator), COLLIDER.head_radius(), animator.experimental_shoulder(FREE_HAND), animator.experimental_arm_length(FREE_HAND))
		var bridge_back := _bridge_back
		# On the tilted cue's line there, the palm against the cue's left side.
		var line_at := white + back * TABLE.P.R + Vector3.UP * 0.003 - strike * (bridge_back / maxf(-strike.dot(back), 0.5))
		var bridge := line_at - right * BRIDGE_PALM_GAP
		bridge = carry_palm.lerp(bridge,stance_weight)
		var carry_basis := root.global_basis.orthonormalized()
		var carry_fingers := carry_basis * Vector3(0, -0.2, 1).normalized()
		var grip_fingers := carry_fingers.slerp(Vector3.DOWN, stance_weight)
		var grip_normal := carry_basis.x.slerp(-right, stance_weight)
		# The bridge hand wraps the cue: the palm faces it from the left, the
		# fingers go up and over it and curl round.
		var bridge_fingers := Vector3.DOWN.slerp((Vector3.UP * 0.85 + direction * 0.3).normalized(), stance_weight)
		var bridge_normal := (-carry_basis.x).slerp(right, stance_weight)
		var bridge_wrap := Vector2(0.22, 0.35).lerp(BRIDGE_WRAP, stance_weight)
		# Elbows out to their sides and up, clear of the chest the arms reach
		# past (poles are points, measured from the shoulders in _reach).
		var grip_pole := root.to_global(Vector3(-0.44, 0.83, -0.03)).lerp(animator.experimental_shoulder(CUE_HAND) + right * 1.0 + Vector3.UP * 0.6 + back * 0.3, stance_weight)
		var bridge_pole := root.to_global(Vector3(0.40, 0.8, -0.02)).lerp(animator.experimental_shoulder(FREE_HAND) - right * 1.2 + Vector3.UP * 0.3 + back * 0.1, stance_weight)
		_reach(CUE_HAND, grip, grip_pole, grip_fingers, grip_normal, Vector2(1.0, 1.05).lerp(Vector2(1.1, 1.05), stance_weight))
		_reach(FREE_HAND, bridge, bridge_pole, bridge_fingers, bridge_normal, bridge_wrap)
		# The body physics leaves the pinned bridge arm to the sport: an arm
		# against the body or the rail turns its elbow further out (the hand
		# stays round the cue). Settled once down in the stance, then kept (the
		# bridge never slides through the stroke).
		var shoulder_l := animator.experimental_shoulder(FREE_HAND)
		var settled := stance_weight >= 0.999
		if settled and not _bridge_set.is_finite():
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
			bridge = _bridge_shown
			_bridge_exit = bridge
		elif _bridge_exit.is_finite():
			# Getting up after the shot: from where the hand rested back to the
			# carry pose.
			bridge = carry_palm.lerp(_bridge_exit, stance_weight)
			_bridge_shown = bridge
		else:
			_bridge_shown = bridge
		# The elbow never jumps: it eases from where it was toward its side
		# (walking in) or the side settled in the stance (it flicked when each
		# frame solved it afresh).
		var goal_way := _bridge_settled_way if settled or _bridge_exit.is_finite() else _outer_pole(bridge_pole - shoulder_l, bridge - shoulder_l, -right)
		var way := goal_way
		if _bridge_pole_way != Vector3.ZERO:
			way = _bridge_pole_way.normalized().slerp(goal_way.normalized(), BRIDGE_ELBOW_EASE)
		_bridge_pole_way = way
		_reach(FREE_HAND, bridge, shoulder_l + way, bridge_fingers, bridge_normal, bridge_wrap)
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
		_reach(CUE_HAND,right_goal,root.to_global(Vector3(-0.45,0.95,0)),cue_axis,basis.x,Vector2(1,1))
		cue.position = (animator.palm_surface(CUE_HAND)[0] as Vector3)+cue_axis*lerpf(CARRY_TIP,CHALK_TIP,w)
		cue.basis = Basis.looking_at(cue_axis,basis.x,true)
		chalk_mesh.transform = chalk_pose(cue.position,cue_axis,basis.x,chalk_phase)
		var left_goal: Vector3 = (animator.palm_surface(FREE_HAND)[0] as Vector3).lerp(
			chalk_mesh.position + basis.x * 0.025,w)
		_reach(FREE_HAND,left_goal,root.to_global(Vector3(0.4,1,0)),cue_axis,-basis.x,Vector2(0.65,0.8))
	chalk_mesh.visible = chalk_weight > 0.75
	# Carried or chalked, the cue rides on the hand and stays out of the body;
	# lined up on the white ball it must not move, so the body physics leaves it.
	if guard != null:
		# The bridge hand rests on the cloth while the cue slides through it.
		guard.anchor("ponte", [FREE_HAND] if stance_weight > 0.0 else [])
		if stance_weight < 0.5:
			guard.hold("taco", COLLIDER.held(cue, [CUE_HAND], COLLIDER.rod_points(Vector3(0,0,-1.30), Vector3.ZERO, 9), 0.015, "taco"))
		else:
			guard.release("taco")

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

func _carry() -> void:
	var basis := root.global_basis.orthonormalized()
	# The cue upright in the right hand beside the hip (in front of the belly
	# it stood inside the table the athlete waits by); the free arm hangs
	# relaxed beside the thigh (the long arm no longer folds up to the chest).
	# Athlete space: +X is the athlete's left, the cue hand's side is -X.
	_reach(CUE_HAND,root.to_global(Vector3(-0.40,0.66,0.06)),root.to_global(Vector3(-0.44,0.83,-0.03)),basis*Vector3(0,-0.2,1).normalized(),basis.x,Vector2(1.0,1.05))
	_reach(FREE_HAND,root.to_global(Vector3(0.22,0.48,0.06)),root.to_global(Vector3(0.40,0.8,-0.10)),Vector3.DOWN,-basis.x,Vector2(0.22,0.35))
	var palm := animator.palm_surface(CUE_HAND)
	var axis := (Vector3.UP+basis.z*0.08*walk_weight).normalized()
	var contact: Vector3 = palm[0]+palm[1]*0.006
	cue.position = contact+axis*CARRY_TIP
	cue.basis = Basis.looking_at(axis,basis.z,true)
	carry_grip_error = (cue.position-axis*CARRY_TIP).distance_to(palm[0])
	var sk := animator.experimental_skeleton
	var head := sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Head"))
	var center := head.origin+head.basis.y.normalized()*0.22
	carry_head_clearance = Geometry3D.get_closest_point_to_segment(center,cue.position,cue.position-axis*1.3).distance_to(center)-0.27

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
