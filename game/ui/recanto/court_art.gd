extends RefCounted

const NIGHT := Color("#14172b")
const PANEL := Color("#232943")
const CREAM := Color("#fff3da")
const CORAL := Color("#ff806d")
const MINT := Color("#60e3bb")
const GOLD := Color("#ffd45d")
const LAVENDER := Color("#b7a2ff")
const CLOUDS := preload("res://game/court/anime_sky_sunset.gdshader")
const STARS := preload("res://game/court/space_sky.gdshader")

static func light_court(parent: Node3D, kind: String) -> void:
	var colors: Array = {
		"street": [Color("#66549b"), Color("#ed8b71"), Color("#ffd3a1"), Color("#bc7d95"), Color("#ffd09b"), Color("#b9b0e2")],
		"jungle": [Color("#496292"), Color("#a8c4a9"), Color("#fff3c8"), Color("#7e91ad"), Color("#ffe3b1"), Color("#b5d7ce")],
		"space": [NIGHT, PANEL, LAVENDER, PANEL, Color("#d8caff"), Color("#9fa9e0")],
		"tennis": [Color("#253f83"), Color("#83a8e0"), Color("#a7d5f6"), Color("#555397"), Color("#dcecff"), Color("#a6b9e9")],
	}[kind]
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var material := ShaderMaterial.new()
	material.shader = STARS if kind == "space" else CLOUDS
	if kind != "space":
		for i in 5:
			material.set_shader_parameter(["top_color", "horizon_color", "cloud_color", "cloud_shade", "sun_color"][i], colors[i])
		material.set_shader_parameter("cloud_cover", 0.59)
		material.set_shader_parameter("cloud_scale", 0.82)
		material.set_shader_parameter("cloud_softness", 0.075)
	sky.sky_material = material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = colors[5]
	environment.ambient_light_energy = 0.62
	var world := WorldEnvironment.new()
	world.environment = environment
	parent.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-43, -30, 0)
	key.light_color = colors[4]
	key.light_energy = 0.82 if kind in ["street", "jungle"] else 0.70
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 44.0
	parent.add_child(key)

static func matte(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	material.metallic_specular = 0.25
	return material

static func _part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = matte(color)
	part.position = at
	parent.add_child(part)
	return part

static func tree(parent: Node3D, at: Vector3, height: float, crown: Color, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var trunk := CylinderMesh.new()
	trunk.height = height * 0.72
	trunk.bottom_radius = height * 0.076
	trunk.top_radius = height * 0.037
	trunk.radial_segments = 12
	_part(parent, trunk, at + Vector3.UP * trunk.height * 0.5, Color("#56455d"))
	var sphere := SphereMesh.new()
	sphere.radial_segments = 18
	sphere.rings = 9
	var center := at + Vector3.UP * height * 0.83
	for i in 6:
		var angle := float(i) * TAU / 5.0
		var offset := Vector3(cos(angle), rng.randf_range(-0.32, 0.04), sin(angle)) * height * 0.30 if i < 5 else Vector3.UP * height * 0.19
		var leaf := _part(parent, sphere, center + offset, crown.lightened(rng.randf_range(0.0, 0.17)))
		leaf.scale = Vector3(0.64, 0.48, 0.59) * height * rng.randf_range(0.91, 1.10)
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func sign(parent: Node3D, at: Vector3, yaw: float, width: float, accent: Color, title: String) -> void:
	var plaque := BoxMesh.new()
	plaque.size = Vector3(width, 0.94, 0.12)
	var panel := _part(parent, plaque, at, PANEL)
	panel.rotation.y = yaw
	var line := BoxMesh.new()
	line.size = Vector3(width, 0.06, 0.135)
	_part(panel, line, Vector3(0, -0.44, 0), accent)
	var letters := Label3D.new()
	letters.font = preload("res://game/ui/recanto/BarlowCondensed-ExtraBold.ttf")
	letters.text = title
	letters.font_size = 62
	letters.pixel_size = 0.012
	letters.outline_size = 0
	letters.modulate = CREAM
	letters.position.z = 0.071
	panel.add_child(letters)
