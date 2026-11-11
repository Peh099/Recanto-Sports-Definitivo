extends Node3D

const ASPHALT := Color("#233245")
const CONCRETE := Color("#6a7683")
const STEEL := Color("#354c65")
const GLASS := Color("#16324a")
const IVORY := Color("#e5e9ed")
const CYAN := Color("#4ce4f5")
const AMBER := Color("#ffbd68")

var _materials: Dictionary = {}

func _ready() -> void:
	_box(self, Vector3(0, -0.21, 0), Vector3(120, 0.32, 120), ASPHALT)
	for side in [-1.0, 1.0]:
		_platform(side)
		_facade(side)
	for x in [-8.5, 8.5]:
		for z in [-13.0, 13.0]:
			_light(Vector3(x, 5.5, z), Color("#c5e5ff"), 1.15, 21.0)

func _platform(side: float) -> void:
	var x := side * 14.0
	_box(self, Vector3(x, 0.03, 0), Vector3(4.0, 0.22, 43), CONCRETE)
	_box(self, Vector3(x - side * 1.87, 0.16, 0), Vector3(0.17, 0.035, 43), AMBER)
	_box(self, Vector3(x, 4.45, 0), Vector3(5.6, 0.28, 43), STEEL)
	_box(self, Vector3(x - side * 2.74, 4.40, 0), Vector3(0.10, 0.10, 43), CYAN, 1.35)
	for i in range(5):
		var z := -18.0 + i * 9.0
		_box(self, Vector3(x + side * 1.4, 2.25, z), Vector3(0.25, 4.5, 0.28), STEEL)
		_box(self, Vector3(x, 4.27, z), Vector3(3.2, 0.07, 0.16), IVORY, 1.4)
		_box(self, Vector3(x - side * 0.25, 0.55, z + 1.4), Vector3(0.48, 0.15, 2.1), STEEL)
		_box(self, Vector3(x - side * 0.25, 0.28, z + 1.4), Vector3(0.19, 0.48, 0.22), STEEL)
	for i in range(4):
		var z := -15.0 + i * 10.0
		var palette: Array[Color] = [Color("#087e91"), Color("#dc643d"), Color("#5258ae"), Color("#2f966d")]
		_bus(Vector3(side * 19.0, 0.0, z), palette[i], side < 0.0)
		_sign(Vector3(x - side * 2.82, 4.04, z), -side * PI / 2.0, "PLATAFORMA %02d" % (i + 1))
	for i in range(20):
		_box(self, Vector3(side * 22.2, 0.003, i * 2.15 - 20.5),
			Vector3(0.10, 0.023, 0.95), Color("#b6c4cc"))

func _facade(side: float) -> void:
	var z := side * 24.0
	_box(self, Vector3(0, 2.45, z), Vector3(47, 5.0, 1.3), STEEL)
	_box(self, Vector3(0, 5.15, z - side * 1.4), Vector3(47, 0.32, 4.0), CONCRETE)
	_box(self, Vector3(0, 4.97, z - side * 3.3), Vector3(47, 0.09, 0.09), CYAN, 1.2)
	for i in range(12):
		var x := -20.0 + i * 3.65
		_box(self, Vector3(x, 2.46, z - side * 0.68), Vector3(3.3, 2.55, 0.09),
			GLASS.lerp(AMBER, 0.30 if i % 3 == 0 else 0.12), 0.35)
		_box(self, Vector3(x, 1.5, z - side * 0.76), Vector3(3.3, 0.07, 0.09), AMBER, 0.7)
	_sign(Vector3(0, 4.25, z - side * 0.76), 0.0 if side < 0.0 else PI, "TERMINAL NEON")

func _bus(at: Vector3, paint: Color, reverse: bool) -> void:
	var bus := Node3D.new()
	add_child(bus)
	bus.position = at
	bus.rotation.y = PI if reverse else 0.0
	_box(bus, Vector3(0, 1.52, 0), Vector3(2.55, 1.95, 8.0), paint)
	_box(bus, Vector3(0, 2.62, 0), Vector3(2.47, 0.29, 7.88), IVORY)
	_box(bus, Vector3(0, 2.79, -0.6), Vector3(1.45, 0.19, 2.2), STEEL)
	_box(bus, Vector3(0, 2.03, -4.03), Vector3(2.25, 0.88, 0.10), GLASS, 0.14)
	_box(bus, Vector3(0, 2.12, 4.02), Vector3(1.72, 0.61, 0.07), GLASS)
	_box(bus, Vector3(0, 0.83, -4.04), Vector3(2.55, 0.23, 0.13), ASPHALT)
	_sign(Vector3(0, 2.47, -4.10), PI, "08  TERMINAL", bus)
	for side in [-1.0, 1.0]:
		_box(bus, Vector3(side * 1.29, 1.23, 0), Vector3(0.05, 0.19, 7.98), IVORY)
		for i in range(5):
			_box(bus, Vector3(side * 1.29, 2.05, -3.20 + i * 1.42),
				Vector3(0.055, 0.77, 1.24), GLASS, 0.17)
		_box(bus, Vector3(side * 0.91, 1.02, -4.07), Vector3(0.43, 0.22, 0.08), IVORY, 1.4)
		_box(bus, Vector3(side * 1.0, 1.08, 4.04), Vector3(0.28, 0.27, 0.08), Color("#ff5758"), 1.15)
		for z in [-2.54, 2.65]:
			_wheel(bus, Vector3(side * 1.22, 0.50, z), 0.51, 0.36, Color("#131923"))
			_wheel(bus, Vector3(side * 1.42, 0.50, z), 0.24, 0.04, CONCRETE)

func _sign(at: Vector3, yaw: float, words: String, parent: Node3D = null) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 42
	label.pixel_size = 0.007
	label.modulate = AMBER
	label.outline_size = 4
	label.position = at
	label.rotation.y = yaw
	if parent == null:
		add_child(label)
	else:
		parent.add_child(label)

func _light(at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	add_child(lamp)

func _wheel(parent: Node3D, at: Vector3, radius: float, depth: float, tint: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = 16
	_part(parent, mesh, at, tint, 0.0).rotation.z = PI / 2.0

func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color, glow: float = 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(parent, mesh, at, tint, glow)

func _part(parent: Node3D, mesh: Mesh, at: Vector3, tint: Color, glow: float) -> MeshInstance3D:
	var key := "%s/%s" % [tint.to_html(), glow]
	var material: StandardMaterial3D = _materials.get(key)
	if material == null:
		material = StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = 0.55
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = maxf(glow, 0.16)
		_materials[key] = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
