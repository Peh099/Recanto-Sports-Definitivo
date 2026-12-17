extends RefCounted
## Procedural physics of the athlete's body: the posed skeleton is read as
## simple solids every frame (head sphere, trunk elliptic cylinder, pelvis,
## thighs and shins as capsules) and the arms as sample points along the upper
## arm, the forearm, the wrist and the palm. Objects are solids too: static
## obstacles (a billiards table as boxes) and things held in the hands (a
## racket, a club, a cue) as sample points fixed to their node.
##
## solve() is the last pass over a pose: an arm inside the body or inside an
## obstacle, or a held object inside the body, is solved again (same hand
## orientation) with the elbow turned out first, then the hand moved just
## outside, the held objects carried along with the hand. push_out() keeps the
## whole body out of obstacles by moving the athlete's root.
##
## Pure functions over athlete_motion.gd, no state: body_guard.gd calls them
## every frame after the sports have posed the athlete.

const MOTION := preload("res://game/avatar/athlete_motion.gd")

## Head sphere (centre up the Head bone, radius) measured at HEAD_SIZES_AT head
## scale, and the trunk as an elliptic cylinder from the hips to the neck,
## world m (the same shapes as volley_touch.gd).
const HEAD_RISE := 0.22
const HEAD_RADIUS := 0.25
const HEAD_SIZES_AT := 0.75
const TORSO_RADIUS := 0.14
const TORSO_DEPTH := 0.1
## Limb radii measured on atleta_corpo (median skin distance to the bone, m).
const PELVIS_RADIUS := 0.09
const THIGH_RADIUS := 0.068
const SHIN_RADIUS := 0.046
## Radius of each arm sample (ARM_PARTS order) against the legs and the
## obstacles: the limb's own thickness, 0 for the palm (its point is already
## on the skin, so a palm may rest on a table). The trunk and the head shapes
## are already generous, so the arm points are tested bare against them.
const PART_RADII := [0.045, 0.04, 0.035, 0.025, 0.0]
## Thin forearms against each other (crossing arms is fine, merging is not).
const FOREARM_CROSS_RADIUS := 0.03
## Palms closer than this hold something together (a club's grip, a ball):
## the wrists then meet the other forearm on purpose.
const HANDS_TOGETHER := 0.16
## An arm or object counts as inside below -TOLERANCE (no fix for a graze) and
## is put MARGIN outside when fixed.
const TOLERANCE := 0.004
const MARGIN := 0.012
const MAX_STEPS := 8
const SIDES := [-1.0, 1.0]
const ARM_PARTS := ["braço", "cotovelo", "antebraço", "punho", "palma"]
## Bones of one arm (with the suffix) whose local poses a fix may change.
const ARM_BONES := ["Clavicle", "UpperArm", "Forearm", "Hand", "WristBlend", "ElbowBlend", "ShoulderSupport",
	"UpperArmTwist", "ForearmTwist", "Fingers1", "Fingers2", "Thumb"]

# --- Shapes ----------------------------------------------------------------

## How much bigger than usual [param motion]'s athlete is drawn (its avatar's
## "physics_scale" meta, 1 when unset): every body solid scales with it. Only
## a sport that resizes its athletes sets it (billiards).
static func body_scale(motion: MOTION) -> float:
	if motion == null or motion._avatar == null:
		return 1.0
	return float(motion._avatar.get_meta("physics_scale", 1.0))

## Head sphere radius (m) for the current head scale (and [param motion]'s
## body_scale(), when given).
static func head_radius(motion: MOTION = null) -> float:
	return HEAD_RADIUS * MOTION.head_scale() / HEAD_SIZES_AT * body_scale(motion)

## World position of [param bone] (name), or INF when the rig lacks it.
static func bone(motion: MOTION, name: String) -> Vector3:
	var rig := motion.experimental_skeleton
	var index := rig.find_bone(name)
	if index < 0:
		return Vector3.INF
	return rig.to_global(rig.get_bone_global_pose(index).origin)

## Centre of the head sphere (world).
static func head_center(motion: MOTION) -> Vector3:
	var rig := motion.experimental_skeleton
	var head := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Head"))
	return head.origin + head.basis.y.normalized() * HEAD_RISE * MOTION.head_scale() / HEAD_SIZES_AT * body_scale(motion)

## A sphere shape (world).
static func sphere(center: Vector3, radius: float, name := "") -> Dictionary:
	return {"kind": "sphere", "c": center, "r": radius, "name": name}

## A capsule shape (world) from [param a] to [param b].
static func capsule(a: Vector3, b: Vector3, radius: float, name := "") -> Dictionary:
	return {"kind": "capsule", "a": a, "b": b, "r": radius, "name": name}

## An oriented box shape: [param xf] places its centre and axes (any scale in
## the basis is taken out and applied to [param half]).
static func box(xf: Transform3D, half: Vector3, name := "") -> Dictionary:
	var scale := xf.basis.get_scale()
	return {"kind": "box", "xf": Transform3D(xf.basis.orthonormalized(), xf.origin), "half": half * scale, "name": name}

## The body's solids, world space: head (only above the neck), trunk,
## pelvis, thighs and shins.
static func body_shapes(motion: MOTION) -> Array:
	var rig := motion.experimental_skeleton
	var hips := bone(motion, "Hips")
	var neck := bone(motion, "Head")
	var k := body_scale(motion)
	var shapes: Array = [
		{"kind": "head", "c": head_center(motion), "r": head_radius(motion), "neck_y": neck.y, "name": "cabeça"},
		{"kind": "trunk", "a": hips, "b": neck, "basis": rig.global_basis.orthonormalized(), "rx": TORSO_RADIUS * k, "rz": TORSO_DEPTH * k, "name": "barriga/tronco"},
	]
	var thigh_l := bone(motion, "Thigh.L")
	var thigh_r := bone(motion, "Thigh.R")
	if thigh_l.is_finite() and thigh_r.is_finite():
		shapes.append(capsule(thigh_l, thigh_r, PELVIS_RADIUS * k, "quadril"))
	for suffix in [".L", ".R"]:
		var thigh := bone(motion, "Thigh" + suffix)
		var shin := bone(motion, "Shin" + suffix)
		var foot := bone(motion, "Foot" + suffix)
		if thigh.is_finite() and shin.is_finite():
			shapes.append(capsule(thigh, shin, THIGH_RADIUS * k, "coxa" + suffix))
		if shin.is_finite() and foot.is_finite():
			shapes.append(capsule(shin, foot, SHIN_RADIUS * k, "canela" + suffix))
	return shapes

## Signed gap from [param point] to [param shape] (below 0 = inside) and the
## direction out of it: [gap, normal].
static func gap_to(shape: Dictionary, point: Vector3) -> Array:
	match String(shape.kind):
		"sphere":
			var away: Vector3 = point - shape.c
			return [away.length() - float(shape.r), _dir(away)]
		"head":
			if point.y < float(shape.neck_y) + 0.04:
				return [INF, Vector3.UP]
			var away: Vector3 = point - shape.c
			return [away.length() - float(shape.r), _dir(away)]
		"capsule":
			var core := Geometry3D.get_closest_point_to_segment(point, shape.a, shape.b)
			var away := point - core
			return [away.length() - float(shape.r), _dir(away, (shape.b - shape.a).cross(Vector3.UP))]
		"trunk":
			var core := Geometry3D.get_closest_point_to_segment(point, shape.a, shape.b)
			var off := point - core
			var basis: Basis = shape.basis
			var across := off.dot(basis.x)
			var depth := off.dot(basis.z)
			var rx: float = shape.get("rx", TORSO_RADIUS)
			var rz: float = shape.get("rz", TORSO_DEPTH)
			var scaled := Vector2(absf(across) / rx, absf(depth) / rz).length()
			var gap := (scaled - 1.0) * (rz if absf(depth) > absf(across) else rx) if scaled > 0.0 else -rz
			# Out of an ellipse: the gradient of (x/a)² + (z/b)².
			var normal := basis.x * across / (rx * rx) + basis.z * depth / (rz * rz)
			return [gap, _dir(normal, basis.z)]
		"box":
			var xf: Transform3D = shape.xf
			var half: Vector3 = shape.half
			var local := xf.affine_inverse() * point
			var q := local.abs() - half
			var outside := Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0))
			var inside := minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
			var gap := outside.length() + inside
			var normal: Vector3
			if gap > 0.0:
				normal = Vector3(outside.x * signf(local.x), outside.y * signf(local.y), outside.z * signf(local.z))
			elif q.x >= q.y and q.x >= q.z:
				normal = Vector3(signf(local.x) if local.x != 0.0 else 1.0, 0, 0)
			elif q.y >= q.z:
				normal = Vector3(0, signf(local.y) if local.y != 0.0 else 1.0, 0)
			else:
				normal = Vector3(0, 0, signf(local.z) if local.z != 0.0 else 1.0)
			return [gap, _dir(xf.basis * normal)]
	return [INF, Vector3.UP]

static func _dir(v: Vector3, fallback := Vector3.UP) -> Vector3:
	if v.length_squared() > 0.0000001:
		return v.normalized()
	if fallback.length_squared() > 0.0000001:
		return fallback.normalized()
	return Vector3.UP

# --- Arms ------------------------------------------------------------------

static func _suffix(side: float) -> String:
	return ".R" if side > 0.0 else ".L"

## Sample points of one arm, world: [[point, part index into ARM_PARTS], ...].
static func arm_samples(motion: MOTION, side: float) -> Array:
	var suffix := _suffix(side)
	var shoulder := bone(motion, "UpperArm" + suffix)
	var elbow := bone(motion, "Forearm" + suffix)
	var wrist := bone(motion, "Hand" + suffix)
	var palm: Vector3 = motion.palm_surface(side)[0]
	return [[shoulder.lerp(elbow, 0.75), 0], [elbow, 1], [elbow.lerp(wrist, 0.33), 2],
		[elbow.lerp(wrist, 0.66), 2], [wrist, 3], [palm, 4]]

## Worst gap of the arm of [param side] to the body and [param obstacles]:
## [gap, normal, part index, label]. The upper arm is tested against the
## legs only below the hips (it starts at the trunk's edge).
static func arm_gap(motion: MOTION, side: float, body: Array, obstacles := []) -> Array:
	var worst := [INF, Vector3.UP, -1, ""]
	var other_elbow := bone(motion, "Forearm" + _suffix(-side))
	var other_wrist := bone(motion, "Hand" + _suffix(-side))
	var k := body_scale(motion)
	var cross := capsule(other_elbow, other_wrist, FOREARM_CROSS_RADIUS * 2.0 * k, "antebraço" + _suffix(-side))
	var together := (motion.palm_surface(side)[0] as Vector3).distance_to(motion.palm_surface(-side)[0]) < HANDS_TOGETHER
	for sample in arm_samples(motion, side):
		var point: Vector3 = sample[0]
		var part: int = sample[1]
		for shape in body:
			var radius: float = float(PART_RADII[part]) * k if String(shape.kind) == "capsule" else 0.0
			var hit := gap_to(shape, point)
			var gap: float = float(hit[0]) - radius
			if gap < float(worst[0]):
				worst = [gap, hit[1], part, "%s%s na %s" % [ARM_PARTS[part], _suffix(side), shape.name]]
		if (part == 2 or part == 3) and not together:
			var hit := gap_to(cross, point)
			if float(hit[0]) < float(worst[0]):
				worst = [float(hit[0]), hit[1], part, "%s%s no %s" % [ARM_PARTS[part], _suffix(side), cross.name]]
		for shape in obstacles:
			var hit := gap_to(shape, point)
			var gap: float = float(hit[0]) - float(PART_RADII[part]) * k
			if gap < float(worst[0]):
				worst = [gap, hit[1], part, "%s%s em %s" % [ARM_PARTS[part], _suffix(side), shape.get("name", "objeto")]]
	return worst

## Smallest gap between the arms and the body (head, trunk, pelvis, legs,
## the other forearm): [gap, label]. Below 0 an arm is inside the body.
static func self_clearance(motion: MOTION, obstacles := []) -> Array:
	var body := body_shapes(motion)
	var worst := [INF, ""]
	for side in SIDES:
		var hit := arm_gap(motion, side, body, obstacles)
		if float(hit[0]) < float(worst[0]):
			worst = [hit[0], hit[3]]
	return worst

# --- Held objects ----------------------------------------------------------

## Sample points of a held object: [param points] in [param node]'s local
## space, each a sphere of [param radius] (m, world).
static func held(node: Node3D, sides: Array, points: PackedVector3Array, radius: float, name := "objeto") -> Dictionary:
	return {"node": node, "sides": sides, "points": points, "r": radius, "name": name}

## Samples along a rod from [param a] to [param b] (local), [param count] points.
static func rod_points(a: Vector3, b: Vector3, count := 6) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in count:
		out.append(a.lerp(b, float(i) / float(maxi(count - 1, 1))))
	return out

## Samples over an ellipse of [param radii] around [param center] in the
## local x-y plane (a racket's head), rim and middle.
static func disc_points(center: Vector3, radii: Vector2, rim := 10) -> PackedVector3Array:
	var out := PackedVector3Array([center])
	for i in rim:
		var angle := TAU * float(i) / float(rim)
		out.append(center + Vector3(cos(angle) * radii.x, sin(angle) * radii.y, 0.0))
		out.append(center + Vector3(cos(angle) * radii.x, sin(angle) * radii.y, 0.0) * 0.5 + center * 0.5)
	return out

## Worst gap of a held object to [param shapes] (body + world obstacles): [gap, normal, label].
static func held_gap(item: Dictionary, shapes: Array) -> Array:
	var node: Node3D = item.node
	var worst := [INF, Vector3.UP, ""]
	if not is_instance_valid(node) or not node.is_inside_tree() or not node.is_visible_in_tree():
		return worst
	var ignore: Array = item.get("ignore", [])
	var xf := node.global_transform
	for local in item.points:
		var point: Vector3 = xf * local
		for shape in shapes:
			if not ignore.is_empty() and String(shape.get("name", "")) in ignore:
				continue
			var hit := gap_to(shape, point)
			var gap: float = float(hit[0]) - float(item.r)
			if gap < float(worst[0]):
				worst = [gap, hit[1], "%s na %s" % [item.name, shape.name]]
	return worst

# --- Solver ----------------------------------------------------------------

static func _hand_xf(motion: MOTION, side: float) -> Transform3D:
	var rig := motion.experimental_skeleton
	return rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Hand" + _suffix(side)))

static func _snapshot(motion: MOTION, side: float) -> Dictionary:
	var rig := motion.experimental_skeleton
	var poses := {}
	for name in ARM_BONES:
		var index := rig.find_bone(name + _suffix(side))
		if index >= 0:
			poses[index] = [rig.get_bone_pose_position(index), rig.get_bone_pose_rotation(index), rig.get_bone_pose_scale(index)]
	return {"poses": poses, "roll": motion.last_roll.duplicate()}

static func _restore(motion: MOTION, snap: Dictionary) -> void:
	var rig := motion.experimental_skeleton
	for index in snap.poses:
		var pose: Array = snap.poses[index]
		rig.set_bone_pose_position(index, pose[0])
		rig.set_bone_pose_rotation(index, pose[1])
		rig.set_bone_pose_scale(index, pose[2])
	motion.last_roll = snap.roll.duplicate()

## Solves the arm of [param side] again with its wrist at [param wrist]
## (world), the elbow toward [param pole] (a direction), the hand keeping its
## current fingers and palm directions and the arm its current stretch.
static func _reach(motion: MOTION, side: float, wrist: Vector3, pole: Vector3) -> void:
	var palm: Array = motion.palm_surface(side)
	var frozen := motion.freeze_stretch
	motion.freeze_stretch = true
	motion.reach_experimental_arm(side, wrist, pole, palm[2], palm[1])
	motion.freeze_stretch = frozen

## Current elbow direction of [param side] (from the shoulder-wrist line).
static func _elbow_pole(motion: MOTION, side: float) -> Vector3:
	var suffix := _suffix(side)
	var shoulder := bone(motion, "UpperArm" + suffix)
	var elbow := bone(motion, "Forearm" + suffix)
	var wrist := bone(motion, "Hand" + suffix)
	return _dir(elbow - shoulder.lerp(wrist, 0.5), Vector3.DOWN)

## Moves the hands of [param sides] by [param shift] (world) and solves their
## arms again, the elbows pushed toward [param push].
static func _shift_hands(motion: MOTION, sides: Array, shift: Vector3, push: Vector3) -> void:
	for s in sides:
		var side := float(s)
		var wrist := bone(motion, "Hand" + _suffix(side))
		_reach(motion, side, wrist + shift, _elbow_pole(motion, side) + push * 0.6)

## Last pass over a posed athlete. [param obstacles]: world shapes the arms
## must stay out of. [param items]: held objects (held()), carried with their
## first side's hand. [param anchored]: sides whose hand is fixed in place (a
## billiards bridge): their arms are left to the sport that pinned them.
## Returns {"fixes": n, "gap": worst gap left, "label": where}.
static func solve(motion: MOTION, obstacles := [], items := [], anchored := []) -> Dictionary:
	var report := {"fixes": 0, "gap": INF, "label": ""}
	if motion == null or motion.experimental_skeleton == null:
		return report
	var body := body_shapes(motion)
	# Held objects ride on their hand: remember where, put them back after.
	var riding := []
	for item in items:
		var node: Node3D = item.node
		if is_instance_valid(node) and not (item.sides as Array).is_empty():
			riding.append([item, _hand_xf(motion, float(item.sides[0])).affine_inverse() * node.global_transform])
	# 1. Held objects out of BOTH the body and world obstacles (nets, tables, other players).
	var all_solids := body.duplicate()
	all_solids.append_array(obstacles)
	for entry in riding:
		var item: Dictionary = entry[0]
		var pinned := false
		for s in item.sides:
			pinned = pinned or anchored.has(float(s))
		if pinned:
			continue
		var hit := held_gap(item, all_solids)
		if float(hit[0]) >= -TOLERANCE:
			continue
		var best := float(hit[0])
		var snaps := {}
		for s in item.sides:
			snaps[float(s)] = _snapshot(motion, float(s))
		for step in MAX_STEPS:
			var push_dist := minf(MARGIN - float(hit[0]), 0.10)
			_shift_hands(motion, item.sides, (hit[1] as Vector3) * push_dist, hit[1])
			item.node.global_transform = _hand_xf(motion, float(item.sides[0])) * (entry[1] as Transform3D)
			body = body_shapes(motion)
			all_solids = body.duplicate()
			all_solids.append_array(obstacles)
			hit = held_gap(item, all_solids)
			report.fixes += 1
			if float(hit[0]) > best:
				best = float(hit[0])
				for s in item.sides:
					snaps[float(s)] = _snapshot(motion, float(s))
			if best >= -TOLERANCE:
				break
		for s in item.sides:
			_restore(motion, snaps[float(s)])
		item.node.global_transform = _hand_xf(motion, float(item.sides[0])) * (entry[1] as Transform3D)
	# 2. Arms out of the body and the obstacles; twice, since taking the second
	# arm out may lay it across the first (a clear arm costs one check).
	for side in SIDES + SIDES:
		var group: Array = [side]
		for entry in riding:
			if (entry[0].sides as Array).has(side):
				for other in entry[0].sides:
					if not group.has(float(other)):
						group.append(float(other))
		var hit := arm_gap(motion, side, body, obstacles)
		if float(hit[0]) >= -TOLERANCE:
			continue
		var fixed_hand := false
		for s in group:
			if anchored.has(s):
				fixed_hand = true
		# A pinned hand belongs to its sport: turning its elbow would turn the
		# wrist past its limit and slide the palm off its spot.
		if fixed_hand:
			continue
		var best := float(hit[0])
		var snaps := {}
		for s in group:
			snaps[s] = _snapshot(motion, s)
		for step in MAX_STEPS:
			var normal: Vector3 = hit[1]
			if fixed_hand or (int(hit[2]) <= 1 and step < 2):
				# Upper arm or elbow inside: same hand, the elbow turned out.
				var wrist := bone(motion, "Hand" + _suffix(side))
				_reach(motion, side, wrist, _elbow_pole(motion, side) + normal * (1.5 + step) + Vector3.UP * (0.5 * step if fixed_hand else 0.0))
			else:
				_shift_hands(motion, group, normal * (MARGIN - float(hit[0])), normal)
			for entry in riding:
				var item: Dictionary = entry[0]
				item.node.global_transform = _hand_xf(motion, float(item.sides[0])) * (entry[1] as Transform3D)
			hit = arm_gap(motion, side, body, obstacles)
			report.fixes += 1
			if float(hit[0]) > best:
				best = float(hit[0])
				for s in group:
					snaps[s] = _snapshot(motion, s)
			if best >= -TOLERANCE:
				break
		for s in group:
			_restore(motion, snaps[s])
		for entry in riding:
			var item: Dictionary = entry[0]
			item.node.global_transform = _hand_xf(motion, float(item.sides[0])) * (entry[1] as Transform3D)
	var left := self_clearance(motion, obstacles)
	report.gap = left[0]
	report.label = left[1]
	var final_solids := body.duplicate()
	final_solids.append_array(obstacles)
	for entry in riding:
		var hit := held_gap(entry[0], final_solids)
		if float(hit[0]) < float(report.gap):
			report.gap = hit[0]
			report.label = hit[2]
	return report

## Moves [param root] (the node that places the athlete) sideways out of the
## [param obstacles] (world shapes) so the trunk, the pelvis, the legs and the
## head stay outside. Returns the shift applied (world).
static func push_out(motion: MOTION, root: Node3D, obstacles: Array, margin := 0.02) -> Vector3:
	var total := Vector3.ZERO
	if motion == null or motion.experimental_skeleton == null or obstacles.is_empty():
		return total
	for step in 4:
		var deepest := 0.0
		var push := Vector3.ZERO
		for sample in body_samples(motion):
			var point: Vector3 = sample[0]
			for shape in obstacles:
				var hit := gap_to(shape, point)
				var gap: float = float(hit[0]) - float(sample[1]) - margin
				if gap < deepest:
					deepest = gap
					push = hit[1]
		if deepest >= 0.0:
			break
		push.y = 0.0
		if push.length_squared() < 0.0001:
			break
		var shift := push.normalized() * -deepest
		root.global_position += shift
		total += shift
	return total

## Sample spheres of the body for push_out(): [[point, radius], ...].
static func body_samples(motion: MOTION) -> Array:
	var hips := bone(motion, "Hips")
	var neck := bone(motion, "Head")
	var k := body_scale(motion)
	var out: Array = [[head_center(motion), head_radius(motion)]]
	for i in 4:
		out.append([hips.lerp(neck, float(i) / 3.0), TORSO_DEPTH * k])
	for suffix in [".L", ".R"]:
		var thigh := bone(motion, "Thigh" + suffix)
		var shin := bone(motion, "Shin" + suffix)
		var foot := bone(motion, "Foot" + suffix)
		if thigh.is_finite() and shin.is_finite() and foot.is_finite():
			out.append([thigh, PELVIS_RADIUS * k])
			out.append([thigh.lerp(shin, 0.5), THIGH_RADIUS * k])
			out.append([shin, SHIN_RADIUS * k])
			out.append([shin.lerp(foot, 0.5), SHIN_RADIUS * k])
	return out
