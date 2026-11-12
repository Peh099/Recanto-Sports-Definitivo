extends RefCounted

var _avatar: Node3D
var _original: Array[MeshInstance3D] = []
var _legs: Array[Array] = []

func _init(avatar: Node3D) -> void:
	_avatar = avatar
	for part in avatar.find_children("*", "MeshInstance3D", true, false):
		if String(part.name).to_lower().begins_with("perna"):
			_original.append(part)
	for side in 2:
		var thigh := _segment(0.054, 0.062)
		var calf := _segment(0.045, 0.054)
		var shorts := _segment(0.090, 0.103)
		var knee := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.055
		sphere.height = 0.11
		sphere.radial_segments = 16
		sphere.rings = 8
		knee.mesh = sphere
		knee.material_override = StandardMaterial3D.new()
		avatar.add_child(knee)
		_legs.append([thigh, calf, shorts, knee])
	display([])

func recolor(skin: Color, cloth: Color) -> void:
	for leg in _legs:
		for index in leg.size():
			var part: MeshInstance3D = leg[index]
			var material := part.material_override as StandardMaterial3D
			material.albedo_color = cloth if index == 2 else skin
			material.roughness = 0.76

func owns(part: Node3D) -> bool:
	for leg in _legs:
		if part in leg:
			return true
	return false

func display(joints: Array[Vector3]) -> void:
	var active := joints.size() == 6
	for part in _original:
		part.visible = not active
	for side in 2:
		var leg: Array = _legs[side]
		for part in leg:
			part.visible = active
		if not active:
			continue
		var hip := joints[side * 3]
		var knee := joints[side * 3 + 1]
		var ankle := joints[side * 3 + 2]
		_fit(leg[0], hip, knee, 0.012)
		_fit(leg[1], knee, ankle, 0.016)
		_fit(leg[2], hip - hip.direction_to(knee) * 0.040, hip.lerp(knee, 0.50), 0.0)
		leg[3].position = knee

func _segment(top: float, bottom: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.height = 1.0
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.radial_segments = 20
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = StandardMaterial3D.new()
	_avatar.add_child(part)
	return part

func _fit(part: MeshInstance3D, start: Vector3, end: Vector3, overlap: float) -> void:
	part.position = (start + end) * 0.5
	part.basis = Basis(Quaternion(Vector3.UP, start.direction_to(end))).scaled_local(
		Vector3(1.0, start.distance_to(end) + overlap, 1.0))
