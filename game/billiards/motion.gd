extends RefCounted
## Own cueing/chalking layer on the existing Recanto skeleton. No arm stretch.
const LOOK := preload("res://game/avatar/avatar_look.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const TABLE := preload("res://game/billiards/table.gd")
const HAND := preload("res://game/tennis/hand_skin.gd")
const GAIT := preload("res://game/basketball/gait.gd")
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
const CARRY_TIP := 0.55
const CHALK_HALF := 0.011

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
	animator.arm_length_override = 1.0
	animator.anatomical_wrist = true
	animator.measured_palm = true
	animator.forearm_roll = true
	animator.continuous_forearm_twist = true
	animator.stretch_limit = 1.0
	HAND.apply(model)
	track = [1.025,5.55,7.6,9.2][index%4]
	root.position = _lane_position()
	root.rotation.y = atan2(-root.position.x,-root.position.z)
	cue = Node3D.new()
	parent.add_child(cue)
	TABLE.rod(cue,Vector3(0,0,-1.30),Vector3.ZERO,0.014,Color("#bb8954"),0.005)
	TABLE.rod(cue,Vector3(0,0,-1.30),Vector3(0,0,-0.92),0.0145,Color("#262633"))
	TABLE.rod(cue,Vector3(0,0,-0.025),Vector3(0,0,-0.006),0.0055,Color("#eee1c4"))
	TABLE.rod(cue,Vector3(0,0,-0.006),Vector3.ZERO,0.0054,Color("#468eb5"))
	chalk_mesh = TABLE.box(parent,Vector3.ZERO,Vector3(0.022,0.022,0.022),Color("#4da2c2"))
	chalk_mesh.hide()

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

static func cue_retraction(stroke: float, resting: float) -> float:
	if stroke < 0.0 or stroke >= 0.8:
		return resting
	if stroke < STROKE_CONTACT:
		return lerpf(0.20, 0.0, smoothstep(0.0, STROKE_CONTACT, stroke))
	if stroke < 0.36:
		return lerpf(0.0, -0.08, smoothstep(STROKE_CONTACT, 0.36, stroke))
	return lerpf(-0.08, resting, smoothstep(0.36, 0.8, stroke))

func _lane_position() -> Vector3:
	var centerline := point(track)
	return centerline + centerline.normalized() * lane_offset

func update(dt: float, goal: float, facing: Vector3, active: bool, white: Vector3, direction: Vector3, stroke: float, chalking: float, waiting_lane := false) -> void:
	time += dt
	chalk_weight = move_toward(chalk_weight,1.0 if chalking > 0 else 0.0,dt*5)
	if chalking > 0: chalk_phase = chalking
	var difference := wrapf(goal-track,-PERIMETER*0.5,PERIMETER*0.5)
	var lane_goal := WAITING_LANE if waiting_lane else 0.0
	var lane_step := clampf(lane_goal - lane_offset, -0.75 * dt, 0.75 * dt)
	var step := clampf(difference, -0.75 * dt, 0.75 * dt)
	# Share one walking speed budget between following the rail and changing lanes.
	var step_scale := minf(1.0, 0.75 * dt / maxf(Vector2(step, lane_step).length(), 0.000001))
	step *= step_scale
	track = fposmod(track+step,PERIMETER)
	var old := root.position
	lane_offset += lane_step * step_scale
	root.position = _lane_position()
	var moving := root.position.distance_to(old) > dt*0.03
	walk_weight = move_toward(walk_weight,1.0 if moving else 0.0,dt*4)
	var desired := root.position.direction_to(facing)
	if moving: desired = old.direction_to(root.position)
	desired.y = 0
	if desired.length_squared() > 0.0001: root.rotation.y = lerp_angle(root.rotation.y,atan2(desired.x,desired.z),1-exp(-dt*7))
	stance = move_toward(stance,1.0 if active and lane_offset < 0.01 and absf(difference) < 0.08 and chalking <= 0 else 0.0,dt*2.5)
	var stance_weight := smoothstep(0.0, 1.0, stance)
	animator.alive = 0.12
	var sk := animator.experimental_skeleton
	_update_walk(sk, (root.position - old) / maxf(dt, 0.001), dt)
	animator.animate("idle",dt,1.0,true,-1.0,true)
	if sk != null:
		for entry in [["Spine",0.36],["Chest",0.40],["Neck",-0.30]]:
			var bone := sk.find_bone(entry[0])
			if bone >= 0: sk.set_bone_pose_rotation(bone,sk.get_bone_pose_rotation(bone)*Quaternion(Vector3.RIGHT,float(entry[1]) * stance_weight))
		animator._sync_neck_support()
		animator._sync_leg_supports()
		for suffix in [".R",".L"]: animator._place_arm_joints(suffix,1.0)
	_carry()
	var back := -direction
	var right := direction.cross(Vector3.UP)
	var retract := cue_retraction(stroke, 0.04)
	var tip := white+back*(TABLE.P.R+retract)+Vector3.UP*0.003
	if stance_weight > 0.0:
		var shoulder := animator.experimental_shoulder(1)
		var grip_length := clampf((shoulder-tip).dot(back)-0.20,0.40,1.12)
		var carry_tip: Vector3 = cue.position
		var carry := cue.quaternion
		cue.position = carry_tip.lerp(tip,stance_weight)
		cue.quaternion = carry.slerp(Basis.looking_at(direction,Vector3.UP,true).get_rotation_quaternion(),stance_weight)
		var grip := cue.position-cue.basis.z*lerpf(CARRY_TIP,grip_length,stance_weight)
		# The cue slides through the bridge. The supporting hand stays
		# relative to the white ball, independent of the cue's retraction.
		var bridge := white + back * (TABLE.P.R + 0.26) + right * 0.012 - Vector3.UP * 0.012
		bridge = (animator.palm_surface(-1)[0] as Vector3).lerp(bridge,stance_weight)
		var carry_basis := root.global_basis.orthonormalized()
		var carry_fingers := carry_basis * Vector3(0, -0.2, 1).normalized()
		var grip_fingers := carry_fingers.slerp(Vector3.DOWN, stance_weight)
		var grip_normal := (-carry_basis.x).slerp(-right, stance_weight)
		var bridge_fingers := Vector3.DOWN.slerp(direction, stance_weight)
		var bridge_normal := carry_basis.z.slerp(Vector3.DOWN, stance_weight)
		var grip_pole := root.to_global(Vector3(0.44, 0.83, -0.03)).lerp(root.position + right * 0.5 + Vector3.UP * 0.9, stance_weight)
		var bridge_pole := root.to_global(Vector3(-0.40, 0.8, -0.02)).lerp(root.position - right * 0.5 + Vector3.UP * 0.8, stance_weight)
		_reach(1, grip, grip_pole, grip_fingers, grip_normal, Vector2(1.0, 1.05).lerp(Vector2(1.1, 1.05), stance_weight))
		_reach(-1, bridge, bridge_pole, bridge_fingers, bridge_normal, Vector2(0.22, 0.35).lerp(Vector2(0.18, 0.35), stance_weight))
		last_grip_error = animator.palm_surface(1)[0].distance_to(grip)
		grip_metrics = {"target":grip,"shoulder":shoulder,"arm":animator.experimental_arm_length(1),"palm":animator.palm_surface(1)[0],"stance":stance}
	if chalk_weight > 0:
		var basis := root.global_basis.orthonormalized()
		var axis := (Vector3.UP * 0.75 + basis.z * 0.66).normalized()
		var center := root.to_global(Vector3(0.07,0.90,0.17))
		var w := smoothstep(0.0,1.0,chalk_weight)
		var right_goal: Vector3 = (animator.palm_surface(1)[0] as Vector3).lerp(center,w)
		var cue_axis := cue.basis.z.normalized().slerp(axis,w)
		_reach(1,right_goal,root.to_global(Vector3(0.45,0.95,0)),cue_axis,-basis.x,Vector2(1,1))
		cue.position = (animator.palm_surface(1)[0] as Vector3)+cue_axis*lerpf(CARRY_TIP,0.25,w)
		cue.basis = Basis.looking_at(cue_axis,basis.x,true)
		chalk_mesh.transform = chalk_pose(cue.position,cue_axis,basis.x,chalk_phase)
		var left_goal: Vector3 = (animator.palm_surface(-1)[0] as Vector3).lerp(
			chalk_mesh.position - basis.x * 0.025,w)
		_reach(-1,left_goal,root.to_global(Vector3(-0.4,1,0)),cue_axis,basis.x,Vector2(0.65,0.8))
	chalk_mesh.visible = chalk_weight > 0.75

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
	_reach(1,root.to_global(Vector3(0.32,0.84,0.22)),root.to_global(Vector3(0.44,0.83,-0.03)),basis*Vector3(0,-0.2,1).normalized(),-basis.x,Vector2(1.0,1.05))
	_reach(-1,root.to_global(Vector3(-0.16,0.78,0.10)),root.to_global(Vector3(-0.40,0.8,-0.02)),Vector3.DOWN,basis.z,Vector2(0.22,0.35))
	var palm := animator.palm_surface(1)
	var axis := (Vector3.UP+basis.z*0.08*walk_weight).normalized()
	var contact: Vector3 = palm[0]+palm[1]*0.006
	cue.position = contact+axis*CARRY_TIP
	cue.basis = Basis.looking_at(axis,basis.z,true)
	carry_grip_error = (cue.position-axis*CARRY_TIP).distance_to(palm[0])
	var sk := animator.experimental_skeleton
	var head := sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Head"))
	var center := head.origin+head.basis.y.normalized()*0.22
	carry_head_clearance = Geometry3D.get_closest_point_to_segment(center,cue.position,cue.position-axis*1.3).distance_to(center)-0.27

func _reach(side: float, target: Vector3, pole: Vector3, fingers: Vector3, normal: Vector3, wrap: Vector2) -> void:
	animator.set_hand_wrap(side,wrap)
	var sk := animator.experimental_skeleton
	var hand := sk.find_bone("Hand.R" if side > 0 else "Hand.L")
	for i in 8:
		var wrist := sk.to_global(sk.get_bone_global_pose(hand).origin)
		var palm: Vector3 = animator.palm_surface(side)[0]
		animator.reach_experimental_arm(side,target-(palm-wrist),pole,fingers,normal)
