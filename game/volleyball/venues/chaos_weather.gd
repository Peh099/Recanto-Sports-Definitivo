extends Node3D

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

var kind: String = ""
var left: float = 0.0
var direction: float = 1.0
var half_length: float
var half_width: float
var tornado_position: Vector3
var _effect: Node3D
var _elapsed: float
var _bolt: MeshInstance3D

func start(event: String, side: float, width: float, length: float) -> void:
	kind = event
	direction = side
	half_length = length
	half_width = width
	left = 6.0
	_elapsed = 0.0
	_effect = Node3D.new()
	add_child(_effect)
	match kind:
		"rain":
			var rng := RandomNumberGenerator.new()
			rng.seed = 374
			for i in range(120):
				var point := Vector3(rng.randf_range(-width - 2.0, width + 2.0),
					rng.randf_range(0.0, 9.0), rng.randf_range(-length - 2.0, length + 2.0))
				_box(point, Vector3(0.025, 0.66, 0.025), Color("#93c7ea")).rotation.z = -0.18
			_bolt = _box(Vector3(side * width * 0.7, 4.4, length * 0.18),
				Vector3(0.13, 9.0, 0.13), Color("#ffefae"))
			_bolt.rotation.z = 0.21
		"wind":
			for i in range(16):
				_box(Vector3((i % 4 - 1.5) * width * 0.65, 0.5 + (i % 3) * 0.33,
					(i / 15.0 - 0.5) * length * 2.0), Vector3(1.1, 0.025, 0.035), Color("#d8f5f8"))
		"tornado":
			for i in range(27):
				var height := i * 0.17
				var radius := 0.28 + height * 0.29
				var angle := i * 1.13
				var cloud := _box(Vector3(cos(angle) * radius, height, sin(angle) * radius),
					Vector3(0.75 + height * 0.23, 0.23, 0.48), Color("#9ea9bb").lightened(i / 55.0))
				cloud.rotation.y = -angle
			tornado_position = Vector3(0.0, 0.0, -direction * half_length)
			_effect.position = tornado_position
		"spikes":
			for side_sign in [-1.0, 1.0]:
				for i in range(32):
					var progress := i / 31.0 * 2.0 - 1.0
					_spikes(Vector3(side_sign * (width + 0.6), 0.0, progress * length))
					_spikes(Vector3(progress * width, 0.0, side_sign * (length + 0.6)))

func _process(delta: float) -> void:
	if left <= 0.0:
		return
	left = maxf(left - delta, 0.0)
	_elapsed += delta
	if left <= 0.0:
		_effect.queue_free()
		kind = ""
		return
	match kind:
		"rain":
			for drop: Node3D in _effect.get_children():
				if drop != _bolt:
					drop.position.y = fposmod(drop.position.y - delta * 14.0, 9.0)
			_bolt.visible = fposmod(_elapsed, 1.9) < 0.14
		"wind":
			_effect.position.x = sin(_elapsed * 3.0) * direction * 1.2
		"tornado":
			tornado_position = Vector3(sin(_elapsed * 2.0) * 1.25, 0.0,
				direction * lerpf(-half_length, half_length, _elapsed / 6.0))
			_effect.position = tornado_position
			_effect.rotate_y(delta * 8.0)

func on_spikes(at: Vector3) -> bool:
	if kind != "spikes" or left <= 0.0 or absf(at.y) > 0.35:
		return false
	var x := absf(at.x)
	var z := absf(at.z)
	return (x >= half_width and x <= half_width + 1.1 and z <= half_length + 1.1)\
		or (z >= half_length and z <= half_length + 1.1 and x <= half_width + 1.1)

func _spikes(at: Vector3) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.19
	cone.height = 0.58
	cone.radial_segments = 5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = VISUAL.CORAL
	var spike := MeshInstance3D.new()
	spike.mesh = cone
	spike.material_override = material
	spike.position = at + Vector3.UP * 0.26
	spike.rotation.z = 0.16 if at.x > 0.0 else -0.16
	_effect.add_child(spike)

func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	_effect.add_child(instance)
	return instance
