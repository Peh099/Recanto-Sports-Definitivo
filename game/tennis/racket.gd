extends RefCounted
## Fitted tennis equipment: the grip, throat and string bed do not overlap.
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const HEAD := Vector3(0, 0.64, 0)
const RADII := Vector2(0.23, 0.25)

static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "TennisRacket"
	root.set_meta("head_center", HEAD)
	root.set_meta("head_radius", RADII)
	root.set_meta("support_point", Vector3(0, 0.09, 0))
	root.set_meta("grip_min", -0.11)
	root.set_meta("grip_max", 0.25)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.225
	rim.outer_radius = 0.245
	rim.rings = 48
	rim.ring_segments = 12
	var frame := _mesh(root, rim, HEAD, VISUAL.YELLOW)
	frame.rotation.x = PI * 0.5
	frame.scale = Vector3(RADII.x / 0.235, 1, RADII.y / 0.235)
	var grip := CylinderMesh.new()
	grip.top_radius = 0.022
	grip.bottom_radius = 0.024
	grip.height = 0.36
	grip.radial_segments = 20
	_mesh(root, grip, Vector3(0, 0.07, 0), VISUAL.PANEL)
	for side in [-1.0, 1.0]:
		_rod(root, Vector3(0, 0.25, 0), Vector3(side * 0.095, 0.425, 0), 0.009, VISUAL.YELLOW)
	for i in range(-4, 5):
		var x := float(i) * 0.045
		var y_span := 0.228 * sqrt(maxf(0.0, 1.0 - pow(x / 0.212, 2.0)))
		_rod(root, HEAD + Vector3(x, -y_span, 0), HEAD + Vector3(x, y_span, 0), 0.0017, Color.WHITE)
		var y := float(i) * 0.046
		var x_span := 0.212 * sqrt(maxf(0.0, 1.0 - pow(y / 0.228, 2.0)))
		_rod(root, HEAD + Vector3(-x_span, y, 0), HEAD + Vector3(x_span, y, 0), 0.0017, Color.WHITE)
	return root

static func _rod(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = from.distance_to(to)
	cylinder.radial_segments = 8
	var node := _mesh(parent, cylinder, (from + to) * 0.5, color)
	node.basis = Basis(Quaternion(Vector3.UP, from.direction_to(to)))

static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	node.material_override = material
	parent.add_child(node)
	return node
