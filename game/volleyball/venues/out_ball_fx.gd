extends Node3D

## Visible ball mesh of the match; hidden while the proxy plays.
var _ball: Node3D
const BALL_RADIUS := 0.26
var _proxy: Node3D

func play(ball: Node3D, start: Vector3, velocity: Vector3, stage: String, tint: Color) -> void:
	_ball = ball
	_proxy = ball.duplicate() as Node3D
	add_child(_proxy)
	_proxy.global_position = start
	_ball.hide()
	var direction := Vector3(velocity.x, 0.0, velocity.z).normalized()
	if direction.is_zero_approx():
		direction = Vector3.RIGHT if start.x >= 0.0 else Vector3.LEFT
	var track := create_tween()
	if stage in ["beach_sunset", "beach"]:
		var edge := start + direction * 2.5
		if stage == "beach_sunset":
			var unit := Vector2(start.x / 13.8, start.z / 22.0)
			if unit.length() < 1.04:
				unit = unit.normalized()
				if unit.is_zero_approx():
					unit = Vector2(direction.x, direction.z).normalized()
				edge = Vector3(unit.x * 14.6, 0.0, unit.y * 23.2)
		edge.y = -0.1
		track.tween_property(_proxy, "global_position", edge, 0.65)
		track.tween_callback(_splash.bind(edge))
		track.tween_property(_proxy, "global_position:y", -0.9, 0.25)
		track.tween_callback(_proxy.hide)
		track.tween_interval(0.55)
	elif stage in ["rooftop", "rooftop_night", "chaos_court"]:
		var edge := start
		if absf(start.x) / 14.0 > absf(start.z) / 19.0:
			edge.x = 14.6 if start.x >= 0.0 else -14.6
			edge.z = clampf(start.z, -18.5, 18.5)
		else:
			edge.z = 19.5 if start.z >= 0.0 else -19.5
			edge.x = clampf(start.x, -13.8, 13.8)
		edge.y = 0.95
		track.tween_property(_proxy, "global_position", edge, 0.66)
		track.tween_property(_proxy, "global_position:y", -22.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		track.tween_callback(_proxy.queue_free)
		# Keep the landed ball hidden until the next serve replaces it.
		return
	else:
		var impact := start + direction * 1.6
		impact.y = BALL_RADIUS
		track.tween_property(_proxy, "global_position", impact, 0.23)
		track.tween_callback(_impact.bind(impact, tint, false))
		var rebound := impact - direction * 0.55 + Vector3.UP * 0.63
		track.tween_property(_proxy, "global_position", rebound, 0.18).set_ease(Tween.EASE_OUT)
		track.tween_property(_proxy, "global_position", rebound - direction * 0.52 - Vector3.UP * 0.63, 0.27)
		track.tween_interval(0.22)
	track.tween_callback(queue_free)

func _process(delta: float) -> void:
	if is_instance_valid(_proxy):
		_proxy.rotate_x(delta * 10.0)

func _exit_tree() -> void:
	if is_instance_valid(_ball):
		_ball.show()

func _splash(at: Vector3) -> void:
	_impact(at, Color("#bcecf4"), true)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.13
	ring.outer_radius = 0.155
	var ripple := _particle(ring, at, Color("#d3f1ee"))
	var spread := create_tween().set_parallel(true)
	spread.tween_property(ripple, "scale", Vector3(8.0, 0.38, 8.0), 0.55)
	spread.tween_property(ripple, "transparency", 1.0, 0.55)

func _impact(at: Vector3, tint: Color, water: bool) -> void:
	var speck := SphereMesh.new()
	speck.radius = 0.043 if water else 0.029
	speck.height = speck.radius * (3.4 if water else 2.0)
	speck.radial_segments = 6
	speck.rings = 3
	var count := 18 if water else 8
	for i in range(count):
		var angle := TAU * i / count
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var drop := _particle(speck, at, tint)
		var drift := direction * (0.45 + (i % 5) * 0.12)
		var height := (0.44 + (i % 4) * 0.13) if water else 0.12
		var arc := create_tween()
		arc.tween_property(drop, "global_position", at + drift * 0.5 + Vector3.UP * height, 0.16)
		arc.tween_property(drop, "global_position", at + drift, 0.26)
		arc.tween_callback(drop.queue_free)

func _particle(mesh: Mesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	part.mesh = mesh
	part.material_override = material
	add_child(part)
	part.global_position = at
	return part
