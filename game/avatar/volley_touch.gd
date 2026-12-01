extends RefCounted
## Volleyball contacts for the cutscenes (opening, loading screen): the
## hands are posed first, then the ball is put against the real palms of the
## avatar (athlete_motion.palm_surface), so a set, a pass or a spike always
## touches the ball instead of passing near it. Pure helpers, no state.

const MOTION := preload("res://game/avatar/athlete_motion.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
## Gap between the palm surface and the ball (m): the ball sits on the skin.
const SKIN := 0.012
## The chibi's head as a sphere (centre this far up the Head bone, radius)
## and the trunk as a capsule from the hips to the neck (radius), world m
## (the same shapes tools/captura_abertura.gd checks the rackets against).
## The head's are measured at HEAD_SIZES_AT head scale and scale with the
## current one (head_rise(), head_radius()): the sphere of a 75% head around
## a 50% head sent the hands far off the real head and stretched the arms.
const HEAD_RISE := 0.22
const HEAD_RADIUS := 0.25
const HEAD_SIZES_AT := 0.75
const TORSO_RADIUS := 0.14
## The trunk is flatter front to back than across (chibi): half-depth (m).
const TORSO_DEPTH := 0.1
## Arms that must reach over the head stretch, cartoon style, up to this
## (on top of athlete_motion.arm_length_scale(); total 1.51 on the 1.45 arm,
## as on the 1.25 arm before).
const OVERHEAD_STRETCH := 1.04
## Overhead hands sit this far outside the head's surface.
const OVERHEAD_CLEAR := 0.05

## Head sphere radius (m) for the current head scale.
static func head_radius() -> float:
	return HEAD_RADIUS * MOTION.head_scale() / HEAD_SIZES_AT

## Head sphere centre rise up the Head bone (m) for the current head scale.
static func head_rise() -> float:
	return HEAD_RISE * MOTION.head_scale() / HEAD_SIZES_AT

## Middle of the palms of [param sides] (> 0 = ".R"), world space.
static func palms(motion: MOTION, sides: Array) -> Vector3:
	var sum := Vector3.ZERO
	for side in sides:
		sum += motion.palm_surface(side)[0] as Vector3
	return sum / float(maxi(sides.size(), 1))

## Centre of a ball of [param radius] resting on the palms of [param sides],
## pushed out along [param out] (world, e.g. UP for an overhead set). With
## two palms the ball sits in the cradle between them, touching both.
## Palms too far apart to hold it between them: it rests on the one nearer
## [param near] (or the first).
static func ball_on_palms(motion: MOTION, sides: Array, out: Vector3, radius: float, near := Vector3.INF) -> Vector3:
	var reach := radius + SKIN
	if sides.size() == 2:
		var a: Vector3 = motion.palm_surface(sides[0])[0]
		var b: Vector3 = motion.palm_surface(sides[1])[0]
		var half := a.distance_to(b) * 0.5
		if half < reach:
			return (a + b) * 0.5 + out.normalized() * sqrt(maxf(reach * reach - half * half, 0.0))
		var one := a if near == Vector3.INF or near.distance_to(a) <= near.distance_to(b) else b
		return one + (near - one).normalized() * reach if near != Vector3.INF else one + out.normalized() * reach
	return palms(motion, sides) + out.normalized() * reach

## Keep the entire ball outside the head and trunk, including its radius.
## Alternate projections because clearing one volume can enter the other.
static func clear_ball(motion: MOTION, point: Vector3, radius: float, forward: Vector3) -> Vector3:
	var safe := point
	var ends := trunk(motion)
	var head := head_center(motion)
	for i in 4:
		var core := Geometry3D.get_closest_point_to_segment(safe, ends[0], ends[1])
		var away := safe - core
		var reach := TORSO_RADIUS + radius + SKIN
		if away.length() < reach:
			safe = core + (away.normalized() if away.length() > 0.001 else forward.normalized()) * reach
		away = safe - head
		reach = head_radius() + radius + SKIN
		if away.length() < reach:
			safe = head + (away.normalized() if away.length() > 0.001 else forward.normalized()) * reach
	return safe

## Wrist target [param fraction] of the arm's reach from the shoulder of
## [param side] along [param direction] (world): always reachable, so the
## hand really gets there.
static func reach_point(motion: MOTION, side: float, direction: Vector3, fraction := 0.97) -> Vector3:
	return motion.experimental_shoulder(side) + direction.normalized() * motion.experimental_arm_length(side) * fraction

## Overhead set rhythm over one cycle [param u] (0..1, contact at 0): hand
## height (athlete space, m) catching at [param catch_h], giving down by
## [param give] and pushing up to [param push_h] at the release; whether the
## ball is in the hands; and the ball's 0..1 flight progress when it is not.
## [param contact] is the share of the cycle on each side of 0 in the hands.
static func set_cycle(u: float, catch_h: float, give: float, push_h: float, contact := 0.14) -> Dictionary:
	u = fposmod(u, 1.0)
	if u < contact or u > 1.0 - contact:
		# From the catch (u = 1 − contact) through the give to the release (u = contact).
		var w := (u + contact) / (2.0 * contact) if u < contact else (u - (1.0 - contact)) / (2.0 * contact)
		var low := catch_h - give
		var h := lerpf(catch_h, low, smoothstep(0.0, 0.4, w)) if w < 0.4 else lerpf(low, push_h, smoothstep(0.4, 1.0, w))
		return {"hand": h, "held": true, "flight": 0.0}
	var v := (u - contact) / (1.0 - 2.0 * contact)
	return {"hand": lerpf(push_h, catch_h, smoothstep(0.0, 0.5, v)), "held": false, "flight": v}

## Gap from [param point] to the head: the sphere, counted only above the
## neck (below it the sphere would swallow the shoulders, which are not head).
static func head_gap(motion: MOTION, point: Vector3) -> float:
	var neck := trunk(motion)[1] as Vector3
	if point.y < neck.y + 0.04:
		return INF
	return point.distance_to(head_center(motion)) - head_radius()

## Centre of the head sphere (world).
static func head_center(motion: MOTION) -> Vector3:
	var rig := motion.experimental_skeleton
	var head := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Head"))
	return head.origin + head.basis.y.normalized() * head_rise()

## Gap from [param point] to the trunk: an elliptic cylinder from the hips to
## the neck, TORSO_RADIUS across and TORSO_DEPTH front to back.
static func trunk_gap(motion: MOTION, point: Vector3) -> float:
	var ends := trunk(motion)
	var axis := Geometry3D.get_closest_point_to_segment(point, ends[0], ends[1])
	var off := point - axis
	var rig_basis := motion.experimental_skeleton.global_basis.orthonormalized()
	var across := absf(off.dot(rig_basis.x))
	var depth := absf(off.dot(rig_basis.z))
	var scaled := Vector2(across / TORSO_RADIUS, depth / TORSO_DEPTH).length()
	return (scaled - 1.0) * (TORSO_DEPTH if depth > across else TORSO_RADIUS) if scaled > 0.0 else -TORSO_DEPTH

## Neck and hips (world): the trunk capsule's ends.
static func trunk(motion: MOTION) -> Array:
	var rig := motion.experimental_skeleton
	var neck := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)
	var hips := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hips")).origin)
	return [hips, neck]

## Wrist target of [param side] for an overhead touch: on a shell just
## outside the head, up and ahead of it (athlete [param basis]: + z is the
## facing), [param apart] m to that side, [param lift] m further out.
static func overhead_wrist(motion: MOTION, basis: Basis, side: float, apart: float, lift := 0.0, ahead := 1.1) -> Vector3:
	var out := (basis * Vector3(0.0, 1.0, ahead)).normalized()
	return head_center(motion) + out * (head_radius() + OVERHEAD_CLEAR + lift) + basis * Vector3(side * apart, 0.0, 0.0)

## Smallest gap (m) between the arms (elbows, forearms, wrists, palms) and
## the head sphere or the trunk capsule: below 0 an arm is inside the body.
static func arm_clearance(motion: MOTION) -> float:
	return float(arm_clearance_detail(motion)[0])

## arm_clearance with where: [gap, "arm point / body part"].
static func arm_clearance_detail(motion: MOTION) -> Array:
	var rig := motion.experimental_skeleton
	var label := ""
	var head := head_center(motion)
	var ends := trunk(motion)
	var worst := INF
	for suffix in [".L", ".R"]:
		var shoulder := rig.to_global(rig.get_bone_global_pose(rig.find_bone("UpperArm" + suffix)).origin)
		var elbow := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Forearm" + suffix)).origin)
		var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hand" + suffix)).origin)
		var points: Array[Vector3] = [shoulder.lerp(elbow, 0.75), elbow, elbow.lerp(wrist, 0.5), wrist]
		points.append(motion.palm_surface(1.0 if suffix == ".R" else -1.0)[0])
		var names := ["braço", "cotovelo", "antebraço", "punho", "palma"]
		for k in points.size():
			var point := points[k]
			var to_head := head_gap(motion, point)
			var to_trunk := trunk_gap(motion, point)
			if minf(to_head, to_trunk) < worst:
				worst = minf(to_head, to_trunk)
				label = "%s%s na %s" % [names[k], suffix, "cabeça" if to_head < to_trunk else "barriga/tronco"]
	return [worst, label]

## Point on a shell [param extra] m outside the head, along [param direction]
## (world): arm paths are swept on it so a hand never goes through the head.
static func around_head(motion: MOTION, direction: Vector3, extra: float) -> Vector3:
	return head_center(motion) + direction.normalized() * (head_radius() + extra)

## Back to normal arm length once an overhead pose is over.
static func release_stretch(motion: MOTION) -> void:
	motion.stretch_limit = 1.0
	for side in [-1.0, 1.0]:
		motion._set_arm_stretch(".R" if side > 0.0 else ".L", 1.0)

## Gap of one arm ([param side] > 0 = ".R") to the head and the trunk.
static func _arm_gap(motion: MOTION, side: float) -> float:
	var rig := motion.experimental_skeleton
	var suffix := ".R" if side > 0.0 else ".L"
	var head := head_center(motion)
	var ends := trunk(motion)
	var shoulder := rig.to_global(rig.get_bone_global_pose(rig.find_bone("UpperArm" + suffix)).origin)
	var elbow := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Forearm" + suffix)).origin)
	var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hand" + suffix)).origin)
	var worst := INF
	for point in [shoulder.lerp(elbow, 0.75), elbow, elbow.lerp(wrist, 0.5), wrist, motion.palm_surface(side)[0]]:
		worst = minf(worst, minf(head_gap(motion, point),
			trunk_gap(motion, point)))
	return worst

## Last pass over a posed athlete: an arm that went into the head or the
## trunk is solved again with its hand moved just outside (same finger and
## palm directions) and the elbow bent out to its side ([param basis]: the
## athlete's, + x = the ".R" side). Arms already clear are left alone.
static func keep_arms_out(motion: MOTION, basis: Basis, margin := 0.02) -> void:
	if motion == null or motion.experimental_skeleton == null:
		return
	var rig := motion.experimental_skeleton
	for side in [-1.0, 1.0]:
		if _arm_gap(motion, side) >= 0.0:
			continue
		var suffix := ".R" if side > 0.0 else ".L"
		var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hand" + suffix)).origin)
		var palm: Array = motion.palm_surface(side)
		var head := head_center(motion)
		var reach := head_radius() + margin + 0.04
		if wrist.distance_to(head) < reach:
			wrist = head + (wrist - head).normalized() * reach
		var ends := trunk(motion)
		var axis := Geometry3D.get_closest_point_to_segment(wrist, ends[0], ends[1])
		if wrist.distance_to(axis) < TORSO_RADIUS + margin + 0.04:
			var away := wrist - axis
			away.y = 0.0
			if away.length() < 0.01:
				away = basis * Vector3(side, 0.0, 0.3)
			wrist = axis + away.normalized() * (TORSO_RADIUS + margin + 0.04)
		# First keep the hand and turn the elbow further out to the side (the
		# upper arm then clears the head); only then move the hand a little out.
		var poles := [Vector3(1.0, -0.25, -0.2), Vector3(1.0, 0.0, -0.1), Vector3(1.0, 0.25, 0.0),
			Vector3(1.0, -0.5, 0.4), Vector3(0.8, -0.3, 0.7), Vector3(0.8, -0.3, 0.7)]
		for k in poles.size():
			if k == poles.size() - 1:
				# Last resort: the hand a little further from the head and,
				# sideways, from the trunk (never far).
				wrist = head + (wrist - head).normalized() * (wrist.distance_to(head) + 0.04)
				var core := Geometry3D.get_closest_point_to_segment(wrist, ends[0], ends[1])
				var side_way := wrist - core
				side_way.y = 0.0
				if side_way.length() < 0.01:
					side_way = basis * Vector3(side, 0.0, 0.0)
				wrist += side_way.normalized() * 0.06
			var pole: Vector3 = poles[k]
			motion.reach_experimental_arm(side, wrist, basis * Vector3(side * pole.x, pole.y, pole.z), palm[2], palm[1])
			if _arm_gap(motion, side) >= 0.0:
				break
		if _arm_gap(motion, side) < 0.0:
			# Around the head on the arm's own side, at about the same height
			# (an overhead hand reaches up beside the head, not across it).
			var up := clampf((wrist - head).normalized().dot(Vector3.UP), -0.2, 0.95)
			for lean in [0.45, 0.75]:
				var way: Vector3 = ((basis * Vector3(side, 0.0, 0.25)).normalized() * float(lean) + Vector3.UP * up).normalized()
				var spot := around_head(motion, way, 0.1)
				motion.reach_experimental_arm(side, spot, basis * Vector3(side, -0.2, -0.2), way, palm[1])
				if _arm_gap(motion, side) >= 0.0:
					break
		if _arm_gap(motion, side) < 0.0:
			# The pose wants the hand where the arm cannot get without crossing
			# the body (e.g. behind the head): the arm goes out to the side.
			var way := (basis * Vector3(side * 0.75, -0.45, 0.35)).normalized()
			motion.reach_experimental_arm(side, reach_point(motion, side, way, 0.92), basis * Vector3(side, 0.0, -0.4), way, basis * Vector3(-side, 0.0, 0.3))
	# The rest of the body (pelvis, legs, the other forearm): the general body
	# physics, which body_guard.gd also runs after every pose.
	COLLIDER.solve(motion)
