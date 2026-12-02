extends RefCounted

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

## A stylized racket: head (rim and strings) along +Y, handle at the origin.
## [param handle_width] 0 keeps the classic square handle; above 0 the handle
## is a round grip of that diameter, thin enough for a closed hand.
static func tennis_racket(handle_width := 0.0) -> Node3D:
	var racket := Node3D.new()
	var rim := TorusMesh.new()
	rim.inner_radius = 0.275
	rim.outer_radius = 0.325
	rim.rings = 40
	rim.ring_segments = 12
	_mesh(racket, rim, Vector3(0, 0.48, 0), VISUAL.YELLOW).rotation_degrees.x = 90.0
	for j in range(-2, 3):
		_box(racket, Vector3(j * 0.085, 0.48, 0), Vector3(0.008, 0.48, 0.008), Color.WHITE)
		_box(racket, Vector3(0, 0.48 + j * 0.085, 0), Vector3(0.48, 0.008, 0.008), Color.WHITE)
	if handle_width > 0.0:
		var grip := CylinderMesh.new()
		grip.top_radius = handle_width * 0.5
		grip.bottom_radius = handle_width * 0.55
		grip.height = 0.35
		grip.radial_segments = 12
		_mesh(racket, grip, Vector3(0, 0.07, 0), VISUAL.PANEL)
		# Throat between the grip and the head.
		_box(racket, Vector3(0, 0.215, 0), Vector3(0.04, 0.06, 0.03), VISUAL.PANEL)
	else:
		_box(racket, Vector3(0, 0.07, 0), Vector3(0.08, 0.35, 0.08), VISUAL.PANEL)
	return racket


static func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh(parent, mesh, at, tint)


static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	item.material_override = material
	parent.add_child(item)
	return item


static func basketball_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 ball_point;
void vertex() {
	ball_point = VERTEX;
}
void fragment() {
	vec3 p = normalize(ball_point);
	float arc = 0.46 * (1.0 - p.y * p.y);
	float seam = min(min(abs(p.y), abs(p.x)), min(abs(p.z - arc), abs(p.z + arc)));
	float edge = max(fwidth(seam), 0.004);
	float stripe = 1.0 - smoothstep(0.024 - edge, 0.024 + edge, seam);
	vec3 grain = sin(p * 128.0);
	float pebble = abs(grain.x * grain.y * grain.z);
	float detail = 1.0 - smoothstep(0.006, 0.016, length(fwidth(p)));
	vec3 leather = vec3(0.91, 0.34, 0.085) * (1.0 - pebble * 0.12 * detail);
	ALBEDO = mix(leather, vec3(0.038, 0.022, 0.016), stripe);
	ROUGHNESS = 0.82;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func volleyball_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 ball_direction;
void vertex() {
	ball_direction = normalize(VERTEX);
}
void fragment() {
	float phase = atan(ball_direction.z, ball_direction.x) + ball_direction.y * 1.8;
	float panel = sin(phase * 3.0);
	float edge = max(fwidth(panel), 0.025);
	vec3 color = mix(vec3(0.96, 0.88, 0.67), vec3(0.10, 0.40, 0.64), smoothstep(-edge, edge, panel));
	float seam = 1.0 - smoothstep(0.025, 0.025 + edge, abs(panel));
	ALBEDO = color * (1.0 - seam * 0.28);
	ROUGHNESS = 0.72;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func volleyball_art() -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#765ea7"), Color("#443f77"), Color("#242842")])
	gradient.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	texture.gradient = gradient
	texture.width = 640
	texture.height = 360
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.ONE
	return texture


class VolleyballMark extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.30
		draw_circle(center + Vector2(0, radius * 0.12), radius * 1.05, Color("#292444"), true, -1.0, true)
		draw_circle(center, radius, Color("#f6ecc9"), true, -1.0, true)
		var ink := Color("#406b9f")
		for sector in 3:
			var rotation := float(sector) * TAU / 3.0 - 0.4
			var curve := PackedVector2Array()
			for sample in range(22):
				var t := float(sample) / 21.0
				var point := Vector2(t * radius, sin(t * PI) * radius * 0.36).rotated(rotation)
				curve.append(center + point)
			draw_polyline(curve, ink, maxf(2.0, radius * 0.08), true)
