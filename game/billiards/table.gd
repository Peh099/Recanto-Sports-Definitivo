extends RefCounted
const P := preload("res://game/billiards/physics.gd")
const H := 0.78
const COLORS := [Color("#f8f4dd"),Color("#d32f36"),Color("#efcc32"),Color("#279353"),Color("#74442e"),Color("#2273ba"),Color("#ed8caa"),Color("#161a24")]

static func material(color: Color, roughness := 0.55) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material(color)
	parent.add_child(node)
	node.position = at
	return node

static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color, end_radius := -1.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if end_radius < 0 else end_radius
	mesh.bottom_radius = radius
	mesh.height = maxf(0.0001,a.distance_to(b))
	mesh.radial_segments = 16
	node.mesh = mesh
	node.material_override = material(color,0.32)
	parent.add_child(node)
	node.position = (a+b)*0.5
	var along := (b-a).normalized()
	var right := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
	node.basis = Basis(right,along,right.cross(along)).orthonormalized()
	return node

static func line(parent: Node3D, points: Array[Vector3], color: Color, width := 0.0015) -> void:
	for i in range(points.size()-1): rod(parent,points[i],points[i+1],width,color)

static func build(parent: Node3D, physics: RefCounted) -> void:
	load("res://game/billiards/table_mesh.gd").build(parent,physics)

static func ball(parent: Node3D, id: int) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = P.R
	mesh.height = 2*P.R
	mesh.radial_segments = 32
	mesh.rings = 16
	node.mesh = mesh
	var m := material(COLORS[id],0.18)
	m.clearcoat_enabled = true
	m.clearcoat = 0.5
	node.material_override = m
	root.add_child(node)
	return root
