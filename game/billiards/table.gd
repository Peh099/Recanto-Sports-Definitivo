extends RefCounted
const P := preload("res://game/billiards/physics.gd")
const H := 0.78
const COLORS := [Color("#f8f4dd"),Color("#d32f36"),Color("#efcc32"),Color("#279353"),Color("#74442e"),Color("#2273ba"),Color("#ed8caa"),Color("#161a24")]
const POOL_COLORS := [Color("#f8f4dd"),Color("#edc21e"),Color("#2265c6"),Color("#d53632"),Color("#683ca4"),Color("#eb7825"),Color("#238c55"),Color("#782f37"),Color("#151719")]
## Crisp 5x7 bold digit bitmaps (35 chars each) for high-res pool ball numbers.
const DIGITS := [
	"01110100011001110101110011000101110", # 0
	"00100011000010000100001000010001110", # 1
	"01110100010000100110010001000011111", # 2
	"01110100010000100110000011000101110", # 3
	"00010001100101010010111110001000010", # 4
	"11111100001111000001000011000101110", # 5
	"01110100001000011110100011000101110", # 6
	"11111000010001000100010000100001000", # 7
	"01110100011000101110100011000101110", # 8
	"01110100011000101111000010000101110", # 9
]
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
	mesh.radial_segments = 48
	mesh.rings = 24
	node.mesh = mesh
	var m := material(Color.WHITE if pool else COLORS[id],0.16)
	if pool:
		m.albedo_texture = _pool_texture(id)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.clearcoat_enabled = true
	m.clearcoat = 0.55
	node.material_override = m
	root.add_child(node)
	return root

static func _pool_texture(id: int) -> ImageTexture:
	if _ball_textures.has(id): return _ball_textures[id]
	var w := 1024
	var h := 512
	var picture := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var color: Color = POOL_COLORS[id if id <= 8 else id-8]
	picture.fill(color)
	if id > 8:
		var cream := Color("#fbf7e6")
		var band_rim := color.darkened(0.28)
		picture.fill_rect(Rect2i(0, 0, w, 152), cream)
		picture.fill_rect(Rect2i(0, 360, w, 152), cream)
		picture.fill_rect(Rect2i(0, 152, w, 4), band_rim)
		picture.fill_rect(Rect2i(0, 356, w, 4), band_rim)
	if id > 0:
		var spot := Color("#fdfaf0")
		var ink := Color("#0d1117")
		var r_out := 86.0
		var r_in := 79.0
		var cy := 256
		for cx: int in [256, 768]:
			for y in range(cy - int(r_out) - 1, cy + int(r_out) + 2):
				var dy := float(y - cy)
				var outer_span := int(floor(sqrt(maxf(0.0, r_out * r_out - dy * dy))))
				if outer_span > 0:
					picture.fill_rect(Rect2i(cx - outer_span, y, outer_span * 2 + 1, 1), ink)
				var inner_span := int(floor(sqrt(maxf(0.0, r_in * r_in - dy * dy))))
				if inner_span > 0:
					picture.fill_rect(Rect2i(cx - inner_span, y, inner_span * 2 + 1, 1), spot)
			var text := str(id)
			var cell_w := 14 if text.length() == 1 else 10
			var cell_h := 14 if text.length() == 1 else 13
			var gap := 10
			var digit_w := 5 * cell_w
			var total_w := text.length() * digit_w + (text.length() - 1) * gap
			var total_h := 7 * cell_h
			var start_x := cx - total_w / 2
			var start_y := cy - total_h / 2 - (4 if id == 6 or id == 9 else 0)
			for digit in text.length():
				var pattern: String = DIGITS[int(text[digit])]
				var dx := start_x + digit * (digit_w + gap)
				for i in 35:
					if pattern[i] == "1":
						picture.fill_rect(Rect2i(dx + (i % 5) * cell_w, start_y + (i / 5) * cell_h, cell_w, cell_h), ink)
			if id == 6 or id == 9:
				picture.fill_rect(Rect2i(cx - 28, start_y + total_h + 7, 56, 7), ink)
	picture.generate_mipmaps()
	var result := ImageTexture.create_from_image(picture)
	_ball_textures[id] = result
	return result
