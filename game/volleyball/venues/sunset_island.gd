extends Node3D

const OCEAN := preload("res://game/volleyball/venues/beach_ocean.gdshader")
const SAND := preload("res://game/volleyball/venues/beach_sand.gdshader")

func _ready() -> void:
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(320.0, 320.0)
	_surface(ocean, OCEAN, Vector3(0.0, -0.22, 0.0))
	var island := CylinderMesh.new()
	island.top_radius = 1.0
	island.bottom_radius = 1.035
	island.height = 0.27
	island.radial_segments = 96
	# Bake the radius into the mesh so the shader can use metre-scale coordinates.
	var tool := SurfaceTool.new()
	tool.create_from(island, 0)
	var mesh := tool.commit()
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var v := vertices[i]
		vertices[i] = Vector3(v.x * 13.8, v.y, v.z * 22.0)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var beach := ArrayMesh.new()
	beach.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_surface(beach, SAND, Vector3(0.0, -0.15, 0.0))
	for spot in [Vector2(-10, -10), Vector2(-11, -5), Vector2(10, 10), Vector2(11, 5)]:
		_palm(Vector3(spot.x, 0.0, spot.y), spot.x * 0.045)
	for side in [-1.0, 1.0]:
		_umbrella(Vector3(side * 10.1, 0.0, side * -6.5), Color("#bf6f54") if side > 0.0 else Color("#387f89"))

func _surface(mesh: Mesh, shader: Shader, at: Vector3) -> void:
	var material := ShaderMaterial.new()
	material.shader = shader
	_mesh(mesh, material, at)

func _palm(at: Vector3, lean: float) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.22
	trunk.height = 4.1
	_tinted(trunk, Color("#766044"), at + Vector3(lean, 1.95, 0.0)).rotation.z = -lean * 0.46
	for i in range(9):
		var angle := i * TAU / 9.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var crown := SphereMesh.new()
		crown.radius = 0.5
		crown.height = 1.0
		crown.radial_segments = 10
		crown.rings = 5
		var leaf := _tinted(crown, Color("#396e43").lightened(i * 0.025),
			at + Vector3(lean * 2.0, 4.0, 0.0) + direction * 0.84)
		leaf.scale = Vector3(2.7, 0.19, 0.63)
		leaf.rotation = Vector3(0.0, -angle, -0.18 - 0.09 * (i % 3))

func _umbrella(at: Vector3, tint: Color) -> void:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.06
	pole.height = 2.25
	_tinted(pole, Color("#9a8773"), at + Vector3.UP * 1.1)
	var shade := CylinderMesh.new()
	shade.top_radius = 0.12
	shade.bottom_radius = 1.38
	shade.height = 0.54
	shade.radial_segments = 10
	_tinted(shade, tint, at + Vector3.UP * 2.30)

func _tinted(mesh: Mesh, tint: Color, at: Vector3) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.9
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 0.13
	return _mesh(mesh, material, at)

func _mesh(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance
