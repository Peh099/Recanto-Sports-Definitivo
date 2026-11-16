extends Node3D
## Neon rooftop deck (Terraço Neon and Modo Caos venues).

func _ready() -> void:
	_build_rooftop()

func _box(center: Vector3, size: Vector3, tint: Color, emission := 0.0, unshaded := false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.9
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = emission
	var prop := MeshInstance3D.new()
	prop.mesh = mesh
	prop.material_override = mat
	prop.position = center
	add_child(prop)


func _build_rooftop() -> void:
	_box(Vector3(0, -0.16, 0), Vector3(29, 0.3, 39), Color("#23273b"))
	_box(Vector3(0, -0.018, 0), Vector3(10.2, 0.026, 19.2), Color("#38345c"))
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 13.9, 0.35, 0), Vector3(0.4, 0.7, 38), Color("#34374e"))
		_box(Vector3(0, 0.35, side * 18.8), Vector3(28, 0.7, 0.4), Color("#34374e"))
		_box(Vector3(side * 13.85, 0.72, 0), Vector3(0.08, 0.06, 38), Color("#48d6ed"), 1.4)
		_box(Vector3(0, 0.72, side * 18.75), Vector3(28, 0.06, 0.08), Color("#d268e3"), 1.2)
		for z in [-15.0, 15.0]:
			var spot := OmniLight3D.new()
			spot.position = Vector3(side * 8.5, 4.6, z)
			spot.light_color = Color("#91b7ff") if side < 0.0 else Color("#e1a3f0")
			spot.light_energy = 1.0
			spot.omni_range = 23.0
			add_child(spot)
	var rng := RandomNumberGenerator.new()
	rng.seed = 440
	for i in range(13):
		var lane := -42.0 + i * 7.0
		for side in [-1.0, 1.0]:
			_tower(Vector3(side * 26.0, 0.0, lane), rng, i)
			_tower(Vector3(lane, 0.0, side * 34.0), rng, i + 3)

func _tower(at: Vector3, rng: RandomNumberGenerator, index: int) -> void:
	var height := rng.randf_range(14.0, 31.0)
	var roof := rng.randf_range(-3.0, 11.0)
	var width := rng.randf_range(4.3, 6.2)
	var shape := BoxMesh.new()
	shape.size = Vector3(width, height, width * 0.83)
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/volleyball/venues/rooftop_facade.gdshader")
	material.set_shader_parameter("concrete", Color("#26364f").lightened((index % 4) * 0.045))
	material.set_shader_parameter("building_seed", rng.randf_range(0.0, 500.0))
	var tower := MeshInstance3D.new()
	tower.mesh = shape
	tower.material_override = material
	tower.position = at + Vector3.UP * (roof - height * 0.5)
	add_child(tower)
	_box(at + Vector3.UP * roof, Vector3(width + 0.18, 0.23, width * 0.83 + 0.18), Color("#40506a"), 0.1)
	if index % 3 == 0:
		_box(at + Vector3.UP * (roof + 0.49), Vector3(width * 0.46, 0.82, width * 0.31), Color("#364559"), 0.1)
		_box(at + Vector3.UP * (roof + 1.56), Vector3(0.07, 1.7, 0.07), Color("#536578"), 0.12)
		_box(at + Vector3.UP * (roof + 2.42), Vector3(0.14, 0.11, 0.14), Color("#ff535c"), 1.3)
