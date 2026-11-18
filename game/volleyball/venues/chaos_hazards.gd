extends Node3D

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

const HOLE_RADIUS: float = 1.65
const WARNING_TIME: float = 1.1
const OPEN_TIME: float = 4.4

var hole_center: Vector3
var hole_open: bool:
	get: return _hole_left > 0.0 and _hole_left <= OPEN_TIME
var _hole_left: float = 0.0
var _pit: MeshInstance3D
var _warning: MeshInstance3D
var _plane: Node3D
var _flyby: Tween
var _wave: Node3D
var weather = preload("res://game/volleyball/venues/chaos_weather.gd").new()
var _wave_tween: Tween
var wave_direction: float = 1.0
var wave_active: bool:
	get: return _wave.visible
var other_disaster_active: bool:
	get: return _plane.visible or _hole_left > 0.0 or _ice_left > 0.0
const ICE_RADIUS: float = 2.35
const ICE_SECONDS: float = 5.0
var _ice: MeshInstance3D
var _ice_center: Vector3
var _ice_left: float = 0.0

func _ready() -> void:
	add_child(weather)
	_warning = _disc(VISUAL.YELLOW, 0.018)
	_pit = _disc(Color("#100d24"), 0.035)
	_ice = _disc(Color("#a7e8fa"), 0.026, ICE_RADIUS)
	var ice_material := ShaderMaterial.new()
	ice_material.shader = preload("res://game/volleyball/venues/chaos_ice.gdshader")
	_ice.material_override = ice_material
	_plane = Node3D.new()
	add_child(_plane)
	_plane.hide()
	_plane.scale = Vector3.ONE * 1.18
	_wave = Node3D.new()
	add_child(_wave)
	_wave.hide()
	for layer in range(3):
		var crest := BoxMesh.new()
		crest.size = Vector3(2.0, 0.48, 0.42)
		_part(crest, Vector3(0.0, 0.28 + 0.46 * layer, -0.27 * layer),
			[Color("#087aa6"), Color("#24b6d5"), Color("#d4fcff")][layer], _wave)
	var hull := CylinderMesh.new()
	hull.top_radius = 0.26
	hull.bottom_radius = 0.42
	hull.height = 5.8
	var body := _part(hull, Vector3.ZERO, Color("#e4e7ef"), _plane)
	body.rotation.z = -PI / 2.0
	_box(Vector3(-0.5, -0.1, 0.0), Vector3(1.55, 0.14, 8.2), Color("#a5bbd4"))
	_box(Vector3(-2.1, 0.5, 0.0), Vector3(0.85, 1.0, 0.13), Color("#ed6949"))
	_box(Vector3(-2.1, 0.38, 0.0), Vector3(0.82, 0.12, 2.7), Color("#e4e7ef"))
	_box(Vector3(1.55, 0.22, 0.0), Vector3(0.85, 0.25, 0.52), Color("#203449"))
	for side in [-1.0, 1.0]:
		_box(Vector3(-0.55, -0.24, side * 2.0), Vector3(1.05, 0.44, 0.52), Color("#5e718a"))

	_plane_decals()

func _plane_decals() -> void:
	var logo := preload("res://game/volleyball/venues/draco_plane.png")
	var decal := StandardMaterial3D.new()
	decal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	decal.albedo_texture = logo
	var quad := QuadMesh.new()
	quad.size = Vector2(0.57, 0.64)
	for side in [-1.0, 1.0]:
		var badge := MeshInstance3D.new()
		badge.mesh = quad
		badge.material_override = decal
		badge.position = Vector3(-0.35, 0.0, side * 0.38)
		badge.rotation.y = PI if side < 0.0 else 0.0
		_plane.add_child(badge)

func _process(delta: float) -> void:
	_ice_left = maxf(_ice_left - delta, 0.0)
	_ice.visible = _ice_left > 0.0
	_hole_left = maxf(_hole_left - delta, 0.0)
	_pit.visible = hole_open
	_warning.visible = _hole_left > OPEN_TIME

func open_hole(center: Vector3) -> void:
	hole_center = center
	_hole_left = WARNING_TIME + OPEN_TIME
	_warning.position = center + Vector3.UP * 0.018
	_pit.position = center + Vector3.UP * 0.035

func start_ice(center: Vector3) -> void:
	_ice_center = center
	_ice_left = ICE_SECONDS
	_ice.position = center + Vector3.UP * 0.026
	_ice.show()

func on_ice(at: Vector3) -> bool:
	var offset := at - _ice_center
	return _ice_left > 0.0 and absf(offset.y) < 0.45\
	and Vector2(offset.x, offset.z).length_squared() < ICE_RADIUS * ICE_RADIUS

func plane_catches(at: Vector3) -> bool:
	return _plane.visible and absf(at.x - _plane.position.x) < 2.7\
	and absf(at.y - _plane.position.y) < 0.65 and (absf(at.z) < 1.1 or (absf(at.z) < 4.8 and absf(at.x - _plane.position.x) < 0.95))

func plane_carry_position() -> Vector3:
	return _plane.position + Vector3(0.0, 0.67, 0.0)

func plane_flying() -> bool:
	return _plane.visible

func start_wave(direction: float, half_width: float, half_length: float) -> void:
	if _wave_tween != null:
		_wave_tween.kill()
	wave_direction = direction
	var edge := half_length + 3.0
	_wave.scale.x = half_width + 2.0
	_wave.position.z = -direction * edge
	_wave.rotation.y = 0.0 if direction > 0.0 else PI
	_wave.show()
	_wave_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_wave_tween.tween_property(_wave, "position:z", direction * edge, 4.0)
	_wave_tween.tween_callback(_wave.hide)

func wave_reaches(at: Vector3) -> bool:
	return wave_active and at.y < 1.9 and at.y > -0.5\
	and absf(at.x) < _wave.scale.x and absf(at.z - _wave.position.z) < 0.85

func flyby(direction: float) -> void:
	if _flyby != null:
		_flyby.kill()
	_plane.position = Vector3(-direction * 25.0, 2.6, 0.0)
	_plane.rotation.y = 0.0 if direction > 0.0 else PI
	_plane.show()
	_flyby = create_tween()
	_flyby.tween_property(_plane, "position:x", direction * 25.0, 3.2)
	_flyby.tween_callback(_plane.hide)

func _disc(color: Color, height: float, radius: float = HOLE_RADIUS) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.height = 0.012
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	var disc := _part(mesh, Vector3.UP * height, color)
	disc.hide()
	return disc

func _box(at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(mesh, at, color, _plane)

func _part(mesh: Mesh, at: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = at
	if parent == null:
		add_child(part)
	else:
		parent.add_child(part)
	return part
