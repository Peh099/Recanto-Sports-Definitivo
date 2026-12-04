extends RefCounted
const P := preload("res://game/billiards/physics.gd")
const H := 0.78
const COLORS := [Color("#f8f4dd"),Color("#d32f36"),Color("#efcc32"),Color("#279353"),Color("#74442e"),Color("#2273ba"),Color("#ed8caa"),Color("#161a24")]
const POOL_COLORS := [Color("#f8f4dd"),Color("#edc21e"),Color("#2265c6"),Color("#d53632"),Color("#683ca4"),Color("#eb7825"),Color("#238c55"),Color("#782f37"),Color("#151719")]
const DIGITS := ["111101101101111","010110010010111","111001111100111","111001111001111","101101111001001","111100111001111","111100111101111","111001001001001","111101111101111","111101111001111"]
static var _ball_textures := {}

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
	mesh.radial_segments = 32
	mesh.rings = 16
	node.mesh = mesh
	var m := material(Color.WHITE if pool else COLORS[id],0.18)
	if pool: m.albedo_texture = _pool_texture(id)
	m.clearcoat_enabled = true
	m.clearcoat = 0.5
	node.material_override = m
	root.add_child(node)
	return root

static func _pool_texture(id: int) -> ImageTexture:
	if _ball_textures.has(id): return _ball_textures[id]
	var picture := Image.create(256,128,false,Image.FORMAT_RGB8)
	var color: Color = POOL_COLORS[id if id <= 8 else id-8]
	picture.fill(color)
	if id > 8:
		var cream := Color("#f8f4dd")
		picture.fill_rect(Rect2i(0, 0, 256, 42), cream)
		picture.fill_rect(Rect2i(0, 86, 256, 42), cream)
	if id > 0:
		var spot := Color("#fbf5df")
		var ink := Color("#11151a")
		for cx in [64,192]:
			for y in range(49,80):
				var dy := float(y - 64)
				var span := int(floor(sqrt(maxf(0.0, 196.0 - dy * dy))))
				if span > 0:
					picture.fill_rect(Rect2i(cx - span, y, span * 2 + 1, 1), spot)
			var text := str(id)
			var start: int = cx-(text.length()*8-2)/2
			for digit in text.length():
				var pattern: String = DIGITS[int(text[digit])]
				for i in 15:
					if pattern[i] == "1":
						picture.fill_rect(Rect2i(start + digit * 8 + (i % 3) * 2, 59 + (i / 3) * 2, 2, 2), ink)
	var result := ImageTexture.create_from_image(picture)
	_ball_textures[id] = result
	return result
