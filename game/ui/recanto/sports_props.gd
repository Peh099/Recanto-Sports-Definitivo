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
	rim.rings = 20
	rim.ring_segments = 8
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
	float stripe = 1.0 - smoothstep(0.018, 0.032, seam);
	ALBEDO = mix(vec3(0.91, 0.34, 0.085), vec3(0.038, 0.022, 0.016), stripe);
	ROUGHNESS = 0.82;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material
