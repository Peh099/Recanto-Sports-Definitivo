extends RefCounted

const SHOULDER := Vector3(0.208, 1.13, 0.015)
const WRIST := 0.070
const UPPER := 0.236
const LOWER := 0.251

var upper: MeshInstance3D
var forearm: MeshInstance3D
var sleeve: MeshInstance3D
var elbow_joint: MeshInstance3D
var _elbow_direction := Vector3.ZERO
var _shoulder_offset := Vector3.ZERO
var _wrist_bias := Vector3.ZERO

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
	if first_person:
		for part in [upper, forearm, sleeve, elbow_joint]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	for part in [upper, forearm, elbow_joint]:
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

func pose(hand: MeshInstance3D, shoulder_anchor: Vector3, target: Vector3, bend: Vector3,
		size := 1.0, delta := 0.0, wrist_bias := Vector3.ZERO) -> void:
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
	var start := shoulder_anchor + _shoulder_offset
	var offset := target - start
	var axis := offset.normalized() if offset.length_squared() > 0.00001 else Vector3.DOWN
	var distance := clampf(offset.length() - WRIST, reach * 0.35, reach * 0.97)
	var end := start + axis * distance
	var pole := _bend_direction(axis, bend, delta)
	var upper_length := UPPER * size
	var lower_length := LOWER * size
	var along := (upper_length * upper_length - lower_length * lower_length + distance * distance) / (2.0 * distance)
	var rise := sqrt(maxf(upper_length * upper_length - along * along, 0.0))
	var elbow := start + axis * along + pole * rise
	var forearm_axis := (end - elbow).normalized()
	var palm_axis := (forearm_axis * 0.70 + axis * 0.30 + _wrist_bias).normalized()
	var palm_side := hand.basis.x - palm_axis * hand.basis.x.dot(palm_axis)
	if palm_side.length_squared() < 0.0001:
		palm_side = _basis(palm_axis).x
	palm_side = palm_side.normalized()
	hand.basis = Basis(palm_side, palm_axis, palm_side.cross(palm_axis))
	hand.position = end + hand.basis.y * WRIST
	elbow_joint.position = elbow
	_fit(upper, start, elbow, 0.016)
	_fit(forearm, elbow, end, 0.026)
	_fit(sleeve, shoulder_anchor - (elbow - start).normalized() * 0.025, start.lerp(elbow, 0.42), 0.018)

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
	_elbow_direction = wanted
	return wanted

func _fit(part: MeshInstance3D, start: Vector3, end: Vector3, overlap: float) -> void:
	var delta := end - start
	part.position = (start + end) * 0.5
	part.basis = _basis(delta.normalized()).scaled_local(Vector3(1.0, delta.length() + overlap, 1.0))

func _basis(axis: Vector3) -> Basis:
	var forward := Vector3.BACK if absf(axis.z) < 0.94 else Vector3.UP
	var side := axis.cross(forward).normalized()
	return Basis(side, axis, side.cross(axis))
