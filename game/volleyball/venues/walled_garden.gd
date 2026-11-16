extends Node3D

const TERRAIN = preload("res://game/volleyball/venues/garden_ground.gdshader")

func _ready() -> void:
	var ground := PlaneMesh.new()
	ground.size = Vector2(100, 100)
	var material := ShaderMaterial.new()
	material.shader = TERRAIN
	_mesh(ground, material, Vector3(0.0, -0.055, 0.0))
	var wall_mat := _material(Color("#b6a47e"))
	var coping := _material(Color("#d6c6a6"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 19011
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 15, 0.86, 0), Vector3(0.55, 1.8, 42), wall_mat)
		_box(Vector3(0, 0.86, side * 21), Vector3(30.4, 1.8, 0.55), wall_mat)
		_box(Vector3(side * 15, 1.77, 0), Vector3(0.68, 0.16, 42), coping)
		_box(Vector3(0, 1.77, side * 21), Vector3(30.5, 0.16, 0.68), coping)
		for i in range(6):
			_tree(Vector3(side * 13.1, 0, -18.0 + i * 7.2), rng)
		for i in range(5):
			_tree(Vector3(-10.0 + i * 5.0, 0, side * 18.8), rng)
	_grass(rng)

func _tree(at: Vector3, rng: RandomNumberGenerator) -> void:
	var trunk := CylinderMesh.new()
	trunk.height = 3.8
	trunk.top_radius = 0.13
	trunk.bottom_radius = 0.29
	trunk.radial_segments = 10
	_mesh(trunk, _material(Color("#65503a")), at + Vector3.UP * 1.9).rotation.z = rng.randf_range(-0.12, 0.12)
	var foliage := SphereMesh.new()
	foliage.radius = 0.5
	foliage.height = 1.0
	foliage.radial_segments = 12
	foliage.rings = 7
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://game/volleyball/venues/garden_leaves.gdshader")
	leaves.set_shader_parameter("leaf_tint", Color("#467337").lightened(rng.randf_range(0.0, 0.13)))
	for i in range(8):
		var angle := i * 2.39996
		var reach := 0.25 if i > 5 else rng.randf_range(0.65, 1.30)
		var crown := _mesh(foliage, leaves, at + Vector3(cos(angle) * reach,
			3.7 + float(i) * 0.20, sin(angle) * reach))
		crown.scale = Vector3(2.2, rng.randf_range(1.4, 2.1), 2.2)
		crown.rotation.y = angle

func _grass(rng: RandomNumberGenerator) -> void:
	var blade := PrismMesh.new()
	blade.size = Vector3(0.075, 0.25, 0.018)
	blade.material = _material(Color("#6d8c43"))
	blade.material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = blade
	mesh.instance_count = 2300
	for i in range(mesh.instance_count):
		var x := rng.randf_range(-14.4, 14.4)
		var z := rng.randf_range(-20.4, 20.4)
		if absf(x) < 6.8 and absf(z) < 11.8:
			x = (6.8 + absf(x)) * (1.0 if x > 0.0 else -1.0)
		var shape := Basis.from_euler(Vector3(0, rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
		shape = shape.scaled(Vector3.ONE * rng.randf_range(0.42, 1.18))
		mesh.set_instance_transform(i, Transform3D(shape, Vector3(x, 0.035, z)))
		mesh.set_instance_color(i, Color.WHITE.lerp(Color("#a0b65c"), rng.randf()))
	var cover := MultiMeshInstance3D.new()
	cover.multimesh = mesh
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cover)

func _material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.88
	return material

func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh(mesh, material, at)

func _mesh(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance
