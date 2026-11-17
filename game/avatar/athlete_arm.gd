extends RefCounted

const SHOULDER := Vector3(0.208, 1.13, 0.015)
const WRIST := 0.070
const UPPER := 0.236
const LOWER := 0.251

var wrist_offset := WRIST
var model_motion: RefCounted
var shoulder_position := Vector3.ZERO
var upper: MeshInstance3D
var forearm: MeshInstance3D
var sleeve: MeshInstance3D
var elbow_joint: MeshInstance3D
var wrist_joint: MeshInstance3D
var shoulder_cover: MeshInstance3D
var _elbow_direction := Vector3.ZERO
var _shoulder_offset := Vector3.ZERO
var _wrist_bias := Vector3.ZERO
var _target := Vector3.ZERO
var _has_target := false

func _init(parent: Node3D, hand: MeshInstance3D, shirt: Color, first_person := false) -> void:
	upper = _segment(parent, 0.066, 0.060, hand.material_override)
	forearm = _segment(parent, 0.050, 0.059, hand.material_override)
	var cuff := StandardMaterial3D.new()
	cuff.albedo_color = shirt
	cuff.roughness = 0.76
	sleeve = _segment(parent, 0.075, 0.081, cuff)
	var sphere := SphereMesh.new()
	sphere.radius = 0.061
	sphere.height = 0.122
	sphere.radial_segments = 12
	sphere.rings = 6
	elbow_joint = _part(parent, sphere, hand.material_override)
	# The hand (procedural or the sculpted MODEL_HANDS mesh) is oriented by an
	# independent grip_axis that represents the wrist's own rotation, while the
	# forearm cylinder is oriented by the elbow-to-wrist bone direction. Those
	# two axes routinely diverge (that is what lets the wrist bend on its own,
	# like a real wrist), so the forearm's end cap and the hand's wrist opening
	# are not always coplanar. A full sphere here read as a bulging "ball" stuck
	# onto the wrist, so instead this is a flattened cuff (an oblate spheroid,
	# squashed along its local Y) sized to match the forearm's own radius. It is
	# re-oriented every frame in place_joints to straddle the blended bone/palm
	# axis, so it reads as a soft wrist crease bridging the two parts instead of
	# a disconnected bead, regardless of the angle between forearm and hand.
	var wrist_sphere := SphereMesh.new()
	wrist_sphere.radius = 0.064
	wrist_sphere.height = 0.086
	wrist_sphere.radial_segments = 20
	wrist_sphere.rings = 10
	wrist_joint = _part(parent, wrist_sphere, hand.material_override)
	if first_person:
		for part in [upper, forearm, sleeve, elbow_joint, wrist_joint]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func cover_shoulder(parent: Node3D) -> void:
	var cloth := SphereMesh.new()
	cloth.radius = 0.10
	cloth.height = 0.20
	cloth.radial_segments = 24
	cloth.rings = 12
	shoulder_cover = _part(parent, cloth, sleeve.material_override)
	shoulder_cover.scale = Vector3(1.02, 0.86, 0.96)

func _segment(parent: Node3D, top: float, bottom: float, material: Material) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = 1.0
	cylinder.radial_segments = 12
	cylinder.rings = 1
	return _part(parent, cylinder, material)

func _part(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part)
	return part

func recolor(skin: Material, shirt: Color) -> void:
	for part in [upper, forearm, elbow_joint, wrist_joint]:
		part.material_override = skin
	(sleeve.material_override as StandardMaterial3D).albedo_color = shirt

static func shoulder(actor: Node3D, rig: Node3D, side: float, height: float, weight: float) -> Vector3:
	var model := rig.get_node_or_null("SportsAvatar") as Node3D
	if model == null:
		return Vector3(side * 0.21, 1.04, 0.0)
	var mirror := signf(model.global_basis.x.dot(actor.global_basis.x))
	var local := SHOULDER
	local.x *= side * mirror * (1.0 + weight * 0.21)
	local.y += height * (0.22 if height >= 0.0 else 0.17)
	var body: Transform3D = model.get_meta("motion_body", Transform3D.IDENTITY)
	return actor.to_local(model.to_global(body * local))

## [param ready] (0..1), standing only: a basketball ready position, elbows
## bent and the hands carried in front of the thighs instead of hanging.
## [param athletic] (0..1), moving: a sprinter's arms, elbows near a right
## angle and a wide swing from the shoulder (basketball; tennis keeps 0).
func walk(hand: MeshInstance3D, shoulder_anchor: Vector3, side: float, cycle: Vector2,
		forward: Vector3, height: float, palm_normal := Vector3.ZERO, ready := 0.0, athletic := 0.0) -> void:
	var model_side := side * signf(forward.z)
	var resting := cycle.x < 0.0
	var angle := cycle.x * TAU + (PI if model_side < 0.0 else 0.0)
	var run := clampf(cycle.y, 0.0, 1.0)
	var effort := lerpf(0.58, 1.0, run)
	var swing := 0.0 if resting else -cos(angle) * effort
	# Running form: shoulders drive the elbows forward and back, with a bent arm
	# and a small outward track so the hands do not swing across the chest.
	var upper_angle := swing * lerpf(lerpf(0.34, 0.49, run), lerpf(0.55, 0.85, run), athletic) + 0.025
	var flex := 0.16 if resting else lerpf(lerpf(0.43, 0.93, run), lerpf(1.15, 1.45, run), athletic) + maxf(swing, 0.0) * lerpf(0.09, 0.25, athletic)
	if resting:
		upper_angle += 0.20 * ready
		flex = lerpf(flex, 0.95, ready)
	var spread := deg_to_rad(lerpf(8.0, 11.0, effort) - maxf(swing, 0.0) * 1.2)
	var upper_dir := Vector3.RIGHT * side * sin(spread) + (
		Vector3.DOWN * cos(upper_angle) + forward * sin(upper_angle)) * cos(spread)
	var lower_angle := upper_angle + flex
	var forearm := (Vector3.RIGHT * side * lerpf(0.045, 0.015, maxf(swing, 0.0)) +
		Vector3.DOWN * cos(lower_angle) + forward * sin(lower_angle)).normalized()
	var glide := Vector3(side * (0.014 + absf(swing) * 0.012),
		(0.0 if resting else sin(angle) * effort * 0.020) + maxf(swing, 0.0) * 0.014, 0) + forward * swing * lerpf(0.065, 0.090, run)
	var shoulder := shoulder_anchor + glide
	var size := 0.84 + height * 0.09
	var elbow := shoulder + upper_dir * UPPER * size
	place_joints(hand, shoulder_anchor, shoulder, elbow, elbow + forearm * LOWER * size, forearm, palm_normal)
	_target = hand.position
	_has_target = true

static func sport_glide(anchor: Vector3, target: Vector3, side: float, forward: Vector3) -> Vector3:
	var reach := target - anchor
	var raise := smoothstep(0.05, 0.46, reach.y)
	var reach_forward := smoothstep(0.10, 0.48, reach.dot(forward))
	var rotate := clampf(reach.x * side, -0.30, 0.32)
	return Vector3(side * rotate * 0.06, raise * 0.040, 0) + forward * (
		reach_forward * 0.046 - (1.0 - reach_forward) * raise * 0.012)

func track(target: Vector3, delta: float, response: float) -> Vector3:
	if not _has_target or delta <= 0.0:
		_target = target
		_has_target = true
	else:
		_target = _target.lerp(target, 1.0 - exp(-response * delta))
	return _target

func pose(hand: MeshInstance3D, shoulder_anchor: Vector3, target: Vector3, bend: Vector3,
		size := 1.0, delta := 0.0, wrist_bias := Vector3.ZERO, forward := Vector3.ZERO, shoulder_glide := Vector3.ZERO,
		grip_axis := Vector3.ZERO, palm_normal := Vector3.ZERO, bend_strength := 0.50, contact := false) -> void:
	if model_motion != null and model_motion.experimental_skeleton != null:
		var parent := hand.get_parent_node_3d()
		var rig_side := _rig_side(parent, shoulder_anchor)
		var goal := target
		if not contact:
			goal = outside_body(parent, body_target(parent, shoulder_anchor, target, size), forward)
		model_motion.reach_experimental_arm(rig_side, parent.to_global(goal - grip_axis * 0.04), parent.global_basis * bend, parent.global_basis * grip_axis, parent.global_basis * palm_normal)
		_follow_real_palm(hand, rig_side)
		for piece in [hand, upper, forearm, sleeve, elbow_joint, wrist_joint, shoulder_cover]:
			if piece != null:
				piece.hide()
		return
	var reach := (UPPER + LOWER) * size
	var requested := target - shoulder_anchor
	var direction := requested.normalized()
	# A long reach raises and advances the shoulder a little before the elbow opens.
	var reach_weight := smoothstep(reach * 0.62, reach * 1.12, requested.length())
	var elevation := maxf(direction.y, 0.0) * 0.044 * size
	var desired_offset := (direction * 0.038 * size + Vector3.UP * elevation) * reach_weight
	var blend := 1.0 - exp(-16.0 * delta) if delta > 0.0 else 1.0
	_shoulder_offset = _shoulder_offset.lerp(desired_offset, blend)
	_wrist_bias = _wrist_bias.lerp(wrist_bias, blend)
	var start := shoulder_anchor + _shoulder_offset + shoulder_glide
	var offset := target - grip_axis * wrist_offset - start
	var axis := offset.normalized() if offset.length_squared() > 0.00001 else Vector3.DOWN
	var distance := clampf(offset.length() - (wrist_offset if grip_axis == Vector3.ZERO else 0.0), reach * (0.53 if grip_axis == Vector3.ZERO else 0.12), reach * 0.97)
	var end := start + axis * distance
	var hint := bend
	if forward != Vector3.ZERO:
		var outward := Vector3.RIGHT * signf(shoulder_anchor.x)
		var natural := Vector3.DOWN + outward * 0.34 - forward * 0.12
		var gesture := bend.limit_length() * bend_strength
		hint = natural + gesture
	var pole := _bend_direction(axis, hint, delta)
	var upper_length := UPPER * size
	var lower_length := LOWER * size
	var along := (upper_length * upper_length - lower_length * lower_length + distance * distance) / (2.0 * distance)
	var rise := sqrt(maxf(upper_length * upper_length - along * along, 0.0))
	var center := start + axis * along
	if forward != Vector3.ZERO:
		pole = _limit_elbow(pole, axis, forward, center - shoulder_anchor, end - shoulder_anchor, rise, size)
	# Keep the elbow slightly outside the rib cage. This anatomical pole constraint
	# prevents a tracked hand or racket pose from pulling the upper arm through the
	# torso when the wrist crosses the character's center line.
	var outward := Vector3.RIGHT * signf(shoulder_anchor.x)
	var lateral := outward - axis * outward.dot(axis)
	if lateral.length_squared() > 0.0001:
		lateral = lateral.normalized()
		var outwardness := pole.dot(lateral)
		var minimum_outward := 0.22
		if outwardness < minimum_outward:
			var tangent := pole - lateral * outwardness
			if tangent.length_squared() < 0.0001:
				tangent = axis.cross(lateral)
			pole = lateral * minimum_outward + tangent.normalized() * sqrt(1.0 - minimum_outward * minimum_outward)
	_elbow_direction = pole
	var elbow := center + pole * rise
	var forearm_axis := (end - elbow).normalized()
	var flex := _wrist_bias + axis * 0.13
	flex = (flex - forearm_axis * flex.dot(forearm_axis)).limit_length(0.24)
	var palm_axis := (forearm_axis + flex).normalized()
	place_joints(hand, shoulder_anchor, start, elbow, end, grip_axis if grip_axis != Vector3.ZERO else palm_axis, palm_normal)

func place_joints(hand: MeshInstance3D, shoulder_anchor: Vector3, start: Vector3,
		elbow: Vector3, end: Vector3, palm_axis: Vector3, palm_normal := Vector3.ZERO) -> void:
	shoulder_position = start
	var palm_side := hand.basis.x - palm_axis * hand.basis.x.dot(palm_axis)
	var oriented_side := palm_axis.cross(palm_normal)
	if oriented_side.length_squared() > 0.0001:
		palm_side = oriented_side
	if palm_side.length_squared() < 0.0001:
		palm_side = _basis(palm_axis).x
	palm_side = palm_side.normalized()
	hand.basis = Basis(palm_side, palm_axis, palm_side.cross(palm_axis))
	hand.position = end + hand.basis.y * wrist_offset
	if model_motion != null and model_motion.experimental_skeleton != null:
		var world := hand.get_parent_node_3d().global_basis
		var rig_side := _rig_side(hand.get_parent_node_3d(), shoulder_anchor)
		model_motion.follow_experimental_arm(rig_side, world * (elbow - start), world * (end - elbow))
		_follow_real_palm(hand, rig_side)
		for piece in [hand, upper, forearm, sleeve, elbow_joint, wrist_joint, shoulder_cover]:
			if piece != null:
				piece.hide()
		return
	elbow_joint.position = elbow
	# Always keep the wrist cuff centered on the true wrist point, oriented
	# along the midpoint between the forearm bone direction and the palm's
	# own axis. Splitting the difference keeps the flattened disc roughly
	# perpendicular to both parts even when the wrist is twisted, so it reads
	# as a smooth crease bridging them instead of a bead sitting off-axis.
	wrist_joint.position = end
	var bone_axis := elbow.direction_to(end) if not elbow.is_equal_approx(end) else palm_axis
	var wrist_axis := (bone_axis + palm_axis)
	wrist_joint.basis = _basis(wrist_axis.normalized() if wrist_axis.length_squared() > 0.0001 else palm_axis)
	if shoulder_cover == null:
		_fit(upper, start, elbow, 0.016)
		_fit(sleeve, shoulder_anchor - start.direction_to(elbow) * 0.025, start.lerp(elbow, 0.42), 0.018)
	else:
		var arm_axis := start.direction_to(elbow)
		var cuff := start.lerp(elbow, 0.52)
		shoulder_cover.position = shoulder_anchor.lerp(start, 0.52) - Vector3.RIGHT * signf(shoulder_anchor.x) * 0.015
		_fit(sleeve, start - arm_axis * 0.038, cuff, 0.014)
		# Start the skin inside the cuff, leaving no hidden shoulder mesh to poke through.
		_fit(upper, cuff - arm_axis * 0.014, elbow, 0.012)
	_fit(forearm, elbow, end, 0.040)

## Which skeleton arm (".R" > 0) serves the arm whose shoulder anchor is given.
func _rig_side(parent: Node3D, shoulder_anchor: Vector3) -> float:
	return signf(parent.global_basis.x.dot(model_motion.experimental_skeleton.global_basis.x)) * signf(shoulder_anchor.x)

## Hand poses in the sports code are written for the classic avatar, whose
## arm is about twice as long as the imported athlete's (≈0.55 m against
## ≈0.31 m). Taken literally, a "bent elbow in front of the waist" becomes
## an arm stretched straight ahead at shoulder height. This keeps the pose:
## the same offset from the shoulder, scaled to the real arm, starting at the
## real shoulder. Targets that must touch an object (ball, vine, rim) skip it.
func body_target(parent: Node3D, shoulder_anchor: Vector3, target: Vector3, size: float) -> Vector3:
	if model_motion == null or model_motion.experimental_skeleton == null:
		return target
	var rig_side := _rig_side(parent, shoulder_anchor)
	var real_shoulder := parent.to_local(model_motion.experimental_shoulder(rig_side))
	var ratio: float = model_motion.experimental_arm_length(rig_side) / maxf((UPPER + LOWER) * size, 0.01)
	# Poses were authored around the classic shoulder (SHOULDER, 1.13 m high),
	# not around the anchor the classic code computes for the current model.
	var authored := Vector3(signf(shoulder_anchor.x) * SHOULDER.x, SHOULDER.y, SHOULDER.z)
	return real_shoulder + (target - authored) * ratio

## Torso and head clearance for free hand poses (meters, athlete body).
const TORSO_DROP := 0.42
const TORSO_TOP := 0.08
const TORSO_FRONT := 0.24
## Head sphere for full-size heads: center rise above the chest and radius.
## The neck sits NECK_RISE above the chest; the head scales about the neck
## (athlete_motion.head_scale()).
const NECK_RISE := 0.02
const HEAD_RISE := 0.33
const HEAD_CLEAR := 0.38

## athlete_motion.gd, loaded on use (it is not preloaded here).
static func _motion_script() -> GDScript:
	return load("res://game/avatar/athlete_motion.gd")

## Head center rise above the chest, for the current head scale.
static func head_rise() -> float:
	var motion := _motion_script()
	# NECK_RISE already holds the lift the head has at NECK_LIFT_FROM scale.
	var extra: float = (motion.neck_lift() - motion.NECK_LIFT) * motion.SKELETON_TO_WORLD
	return NECK_RISE + extra + (HEAD_RISE - NECK_RISE) * motion.head_scale()

## Hand clearance radius around the head center, for the current head scale.
static func head_clear() -> float:
	return HEAD_CLEAR * _motion_script().head_scale()

## Moves a hand target that would sit inside the torso or the head out in
## front of the body ([param forward] = facing, parent space). Cross-body
## finishes (serve, backhand) then pass in front of the chest instead of
## through it. The body is measured from the skeleton's two shoulders.
func outside_body(parent: Node3D, goal: Vector3, forward: Vector3) -> Vector3:
	if model_motion == null or model_motion.experimental_skeleton == null or forward == Vector3.ZERO:
		return goal
	var a: Vector3 = parent.to_local(model_motion.experimental_shoulder(1.0))
	var b: Vector3 = parent.to_local(model_motion.experimental_shoulder(-1.0))
	var chest := (a + b) * 0.5
	var across := Vector3(a.x - b.x, 0.0, a.z - b.z)
	var front := Vector3(forward.x, 0.0, forward.z).normalized()
	var half_width := across.length() * 0.5 + 0.05
	var right := across.normalized() if across.length_squared() > 0.0001 else front.cross(Vector3.UP)
	var offset := goal - chest
	var ahead := offset.dot(front)
	if offset.y > -TORSO_DROP and offset.y < TORSO_TOP and absf(offset.dot(right)) < half_width and ahead < TORSO_FRONT:
		goal += front * (TORSO_FRONT - ahead)
	var head := chest + Vector3.UP * head_rise()
	var from_head := goal - head
	if from_head.length() < head_clear():
		var out := from_head.normalized() if from_head.length_squared() > 0.0001 else front
		if out.dot(front) < 0.0 and absf(out.dot(right)) < 0.5:
			out = (out + front).normalized()
		goal = head + out * head_clear()
	return goal

## Keeps the hidden classic hand on the real palm, so props attached to it
## (racket) and code reading its position follow the visible hand.
func _follow_real_palm(hand: MeshInstance3D, rig_side: float) -> void:
	var palm: Transform3D = model_motion.experimental_palm(rig_side)
	hand.global_transform = Transform3D(palm.basis.orthonormalized(), palm.origin)

func show_wrist_segment(hand: MeshInstance3D, length: float) -> void:
	var wrist := hand.position - hand.basis.y * wrist_offset
	var start := wrist.move_toward(elbow_joint.position, length)
	_fit(forearm, start, wrist, 0.018)
	forearm.show()
	wrist_joint.show()


func _limit_elbow(pole: Vector3, axis: Vector3, forward: Vector3, center: Vector3,
		wrist: Vector3, radius: float, size: float) -> Vector3:
	# Restrict the fore-aft component without changing the length of either bone.
	var front := forward - axis * forward.dot(axis)
	var leverage := front.length() * radius
	if leverage < 0.001:
		return pole
	var front_axis := front.normalized()
	var center_depth := center.dot(forward)
	var wrist_depth := wrist.dot(forward)
	var low := clampf((minf(-0.064 * size, wrist_depth) - center_depth) / leverage, -1.0, 1.0)
	var high := clampf((maxf(wrist_depth, 0.0) + 0.014 * size - center_depth) / leverage, low, 1.0)
	var alignment := pole.dot(front_axis)
	var constrained := clampf(alignment, low, high)
	if is_equal_approx(alignment, constrained):
		return pole
	var tangent := pole - front_axis * alignment
	if tangent.length_squared() < 0.0001:
		tangent = axis.cross(front_axis)
	return front_axis * constrained + tangent.normalized() * sqrt(maxf(0.0, 1.0 - constrained * constrained))

func _bend_direction(axis: Vector3, hint: Vector3, delta: float) -> Vector3:
	var wanted := hint - axis * hint.dot(axis)
	var previous := _elbow_direction - axis * _elbow_direction.dot(axis)
	if wanted.length_squared() < 0.0001:
		wanted = previous
	if wanted.length_squared() < 0.0001:
		wanted = _basis(axis).z
	wanted = wanted.normalized()
	if delta > 0.0 and previous.length_squared() > 0.0001:
		previous = previous.normalized()
		var turn := atan2(axis.dot(previous.cross(wanted)), previous.dot(wanted))
		var step := turn * (1.0 - exp(-16.0 * delta))
		wanted = previous.rotated(axis, clampf(step, -9.0 * delta, 9.0 * delta))
	return wanted

func _fit(part: MeshInstance3D, start: Vector3, end: Vector3, overlap: float) -> void:
	var delta := end - start
	part.position = (start + end) * 0.5
	part.basis = _basis(delta.normalized()).scaled_local(Vector3(1.0, delta.length() + overlap, 1.0))

func _basis(axis: Vector3) -> Basis:
	var forward := Vector3.BACK if absf(axis.z) < 0.94 else Vector3.UP
	var side := axis.cross(forward).normalized()
	return Basis(side, axis, side.cross(axis))
