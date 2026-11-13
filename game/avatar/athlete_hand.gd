extends MeshInstance3D

var _knuckles: Array[Node3D] = []
var _middle_joints: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _thumb := Node3D.new()
var _thumb_tip := Node3D.new()
var _side := 1.0

func setup(side: float, radius: float, skin: Material) -> void:
	_side = side
	material_override = skin
	var unit := radius / 0.068
	_oval(self, Vector3(0, -0.004, 0) * unit, Vector3(0.045, 0.052, 0.021) * unit)
	_oval(self, Vector3(0, -0.042, 0) * unit, Vector3(0.029, 0.034, 0.022) * unit)
	var lengths := [0.041, 0.053, 0.059, 0.055]
	for i in 4:
		var length: float = lengths[i] * unit
		var width := lerpf(0.0085, 0.0115, float(i) / 3.0) * unit
		var knuckle := Node3D.new()
		knuckle.position = Vector3(side * (0.0315 - i * 0.021), 0.037 + (0.006 if i in [1, 2] else 0.0), 0) * unit
		add_child(knuckle)
		_knuckles.append(knuckle)
		_segment(knuckle, length * 0.45, width)
		var middle := Node3D.new()
		middle.position.y = length * 0.45
		knuckle.add_child(middle)
		_middle_joints.append(middle)
		_segment(middle, length * 0.32, width * 0.90)
		var tip := Node3D.new()
		tip.position.y = length * 0.32
		middle.add_child(tip)
		_tips.append(tip)
		_segment(tip, length * 0.23, width * 0.76)
	_thumb.position = Vector3(-side * 0.038, -0.018, 0.011) * unit
	add_child(_thumb)
	_segment(_thumb, 0.035 * unit, 0.016 * unit)
	_thumb_tip.position.y = 0.032 * unit
	_thumb.add_child(_thumb_tip)
	_segment(_thumb_tip, 0.025 * unit, 0.013 * unit)
	pose_fingers(0.24, 0.45)

func pose_fingers(curl: float, spread: float) -> void:
	curl = clampf(curl, 0.0, 1.0)
	spread = clampf(spread, 0.0, 1.0)
	for i in _knuckles.size():
		var flex := clampf(curl + float(3 - i) * 0.035, 0.0, 1.0)
		_knuckles[i].rotation = Vector3(0.86 * flex, 0, _side * (float(i) - 1.5) * 0.15 * spread)
		_middle_joints[i].rotation.x = 1.30 * flex
		_tips[i].rotation.x = 0.72 * flex
	_thumb.rotation = Vector3(lerpf(0.16, 0.70, curl), -_side * 0.30 * curl,
		_side * lerpf(0.92 + 0.22 * spread, 0.50, curl))
	_thumb_tip.rotation.x = lerpf(0.12, 0.90, curl)

func _segment(parent: Node3D, length: float, radius: float) -> void:
	_oval(parent, Vector3(0, length * 0.5, 0), Vector3(radius, length * 0.5 + radius * 0.57, radius * 0.86))

func _oval(parent: Node3D, at: Vector3, radii: Vector3) -> void:
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = 16
	shape.rings = 8
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material_override
	part.position = at
	part.scale = radii
	parent.add_child(part)
