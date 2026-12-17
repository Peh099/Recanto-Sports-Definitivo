extends RefCounted
const P := preload("res://game/billiards/physics.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
## Height of the cloth over the floor (m), for the athletic build's long arms:
## lower, they bend the arms so much that the cue rest comes out on near shots.
## Only looks and poses depend on it: the balls roll in 2D on the cloth
## (physics.gd), and the aim cameras are measured from it.
const H := 0.88
const COLORS := [Color("#f6f1df"),Color("#c82228"),Color("#e6b818"),Color("#177a42"),Color("#6d3822"),Color("#165eb3"),Color("#e37396"),Color("#12151c")]
## Authentic Aramith tournament phenolic resin palette (0 cue, 1..7 solids, 8 black; 9..15 stripes reuse 1..7).
const POOL_COLORS := [Color("#f6f1df"),Color("#eebc12"),Color("#1652b5"),Color("#cc2424"),Color("#5c2694"),Color("#e86214"),Color("#127542"),Color("#721e28"),Color("#111317")]
static var _ball_materials := {}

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

static func ball(parent: Node3D, id: int, pool := false) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = P.R
	mesh.height = 2*P.R
	mesh.radial_segments = 48
	mesh.rings = 24
	node.mesh = mesh
	node.material_override = _ball_material(id, pool)
	root.add_child(node)
	return root

static func _ball_material(id: int, pool: bool) -> ShaderMaterial:
	var key := "%d_%s" % [id, "p" if pool else "s"]
	if _ball_materials.has(key):
		return _ball_materials[key]
	var color: Color = POOL_COLORS[id if id <= 8 else id - 8] if pool else COLORS[id % COLORS.size()]
	var mat := PROPS.billiards_ball_material(id, color, pool)
	_ball_materials[key] = mat
	return mat
