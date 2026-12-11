extends Node3D
## Anime / Super Onze (Inazuma Eleven) visual effects for futebol:
## - Elemental glowing ball ribbon trail (color and width scale with speed and
##   signature hissatsu moves: Cometa, Relâmpago, Meteoro, Bicicleta Estelar).
## - Expanding 3D shockwave rings on powerful kicks, hissatsu strikes, epic
##   saves/blocks and goals.
## - Charging / hissatsu ground energy aura + rising sparks around athletes.
## - Radial impact sparks at contact points.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

const COLD := Color("#6ce5ff")
const WARM := VISUAL.YELLOW
const HOT := Color("#ff6a1a")

var _trail_mesh := ImmediateMesh.new()
var _trail_node: MeshInstance3D
var _points: Array = [] ## {p: Vector3, t: float, c: Color, w: float}
var _clock := 0.0

## Active expanding shockwave rings: [{node, mat, t, dur, max_s, base_a}]
var _rings: Array = []
## Active athlete energy aura (reused each frame for the active charger/actor).
var _aura_root: Node3D
var _aura_ring: MeshInstance3D
var _aura_pillar: MeshInstance3D
var _aura_ring_mat: StandardMaterial3D
var _aura_pillar_mat: StandardMaterial3D
var _aura_spin := 0.0

## Shared meshes for shockwaves and sparks.
var _ring_mesh: TorusMesh
var _spark_mesh: BoxMesh

func _init() -> void:
	top_level = true

func _ready() -> void:
	_setup_trail()
	_setup_aura()
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.78
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 32
	_ring_mesh.ring_segments = 12
	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.06, 0.06, 0.28)

func _setup_trail() -> void:
	_trail_node = MeshInstance3D.new()
	_trail_node.mesh = _trail_mesh
	_trail_node.top_level = true
	_trail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	_trail_node.material_override = mat
	add_child(_trail_node)

func _setup_aura() -> void:
	_aura_root = Node3D.new()
	_aura_root.visible = false
	add_child(_aura_root)

	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.92
	torus.rings = 32
	torus.ring_segments = 12
	_aura_ring = MeshInstance3D.new()
	_aura_ring.mesh = torus
	_aura_ring.scale = Vector3(1.0, 0.08, 1.0)
	_aura_ring.position = Vector3(0, 0.05, 0)
	_aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_ring_mat = StandardMaterial3D.new()
	_aura_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_aura_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aura_ring.material_override = _aura_ring_mat
	_aura_root.add_child(_aura_ring)

	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.85
	cyl.bottom_radius = 0.52
	cyl.height = 1.9
	cyl.radial_segments = 24
	cyl.cap_top = false
	cyl.cap_bottom = false
	_aura_pillar = MeshInstance3D.new()
	_aura_pillar.mesh = cyl
	_aura_pillar.position = Vector3(0, 0.95, 0)
	_aura_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_pillar_mat = StandardMaterial3D.new()
	_aura_pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_aura_pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aura_pillar.material_override = _aura_pillar_mat
	_aura_root.add_child(_aura_pillar)

## Trail color for a ball moving at [param speed] m/s, optionally overridden
## by an elemental [param tint] (hissatsu shots).
static func trail_color(speed: float, tint := Color(0, 0, 0, 0)) -> Color:
	if tint.a > 0.01:
		return tint
	if speed <= 15.0:
		return COLD.lerp(WARM, clampf(inverse_lerp(7.5, 15.0, speed), 0.0, 1.0))
	return WARM.lerp(HOT, clampf(inverse_lerp(15.0, 26.0, speed), 0.0, 1.0))

## Clears the ball trail (kick-off, replay start).
func clear_trail() -> void:
	_points.clear()
	_trail_mesh.clear_surfaces()

## Advances the ball trail and active shockwaves by [param dt] s.
func step(ball_pos: Vector3, speed: float, dt: float, camera: Camera3D, tint := Color(0, 0, 0, 0), boost := false) -> void:
	_clock += dt
	_step_rings(dt)
	var min_speed := 5.0 if boost else 8.5
	if not _points.is_empty() and (_points[-1].p as Vector3).distance_to(ball_pos) > 3.5:
		_points.clear()
	if speed >= min_speed or boost:
		var fast := clampf(inverse_lerp(8.0, 28.0, speed), 0.0, 1.0)
		var width := lerpf(0.24, 0.56, fast) if boost else lerpf(0.10, 0.34, fast)
		_points.append({"p": ball_pos, "t": _clock, "c": trail_color(speed, tint), "w": width})
	var life := 0.42 if boost else 0.28
	while not _points.is_empty() and _clock - float(_points[0].t) > life:
		_points.pop_front()
	_draw_trail(camera, life, boost)

func _draw_trail(camera: Camera3D, life: float, boost: bool) -> void:
	_trail_mesh.clear_surfaces()
	if _points.size() < 2 or camera == null:
		return
	var eye := camera.global_position
	var alpha := 0.92 if boost else 0.72
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _points.size()
	for i in n:
		var p: Vector3 = _points[i].p
		var along: Vector3 = (_points[mini(i + 1, n - 1)].p as Vector3) - (_points[maxi(i - 1, 0)].p as Vector3)
		var side := along.cross(eye - p)
		if side.length_squared() < 1e-8:
			side = Vector3.UP.cross(eye - p)
		side = side.normalized()
		var fresh := clampf(1.0 - (_clock - float(_points[i].t)) / life, 0.0, 1.0)
		var half: float = float(_points[i].w) * 0.5 * (0.2 + 0.8 * fresh)
		var c: Color = _points[i].c
		c.a = alpha * fresh * fresh
		_trail_mesh.surface_set_color(c)
		_trail_mesh.surface_add_vertex(p + side * half)
		_trail_mesh.surface_set_color(c)
		_trail_mesh.surface_add_vertex(p - side * half)
	_trail_mesh.surface_end()

## Shows a pulsing anime energy aura around [param at] with [param color] and
## intensity [param strength] (0..1); hides when strength <= 0.
func set_aura(at: Vector3, color: Color, strength: float, dt: float) -> void:
	if _aura_root == null:
		return
	if strength <= 0.01:
		_aura_root.visible = false
		return
	_aura_root.visible = true
	_aura_root.position = Vector3(at.x, 0.0, at.z)
	_aura_spin += dt * (4.5 + strength * 5.0)
	var pulse := 1.0 + 0.14 * sin(_aura_spin * 2.2)
	var s := lerpf(0.75, 1.32, strength) * pulse
	_aura_ring.rotation.y = _aura_spin
	_aura_ring.scale = Vector3(s, 0.08, s)
	_aura_ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.72 * strength)
	_aura_pillar.rotation.y = -_aura_spin * 0.6
	_aura_pillar.scale = Vector3(s * 0.85, lerpf(0.55, 1.25, strength) * pulse, s * 0.85)
	_aura_pillar_mat.albedo_color = Color(color.r, color.g, color.b, 0.15 * strength)

## Spawns an expanding 3D anime shockwave ring at [param at] facing [param normal].
func shockwave(at: Vector3, normal: Vector3, color: Color, max_radius := 2.4, duration := 0.38) -> void:
	if _ring_mesh == null:
		return
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.position = at
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dir := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	# Torus lies in XZ with normal along +Y; align +Y with dir.
	if absf(dir.dot(Vector3.UP)) < 0.99:
		ring.basis = Basis(Quaternion(Vector3.UP, dir))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.92)
	ring.material_override = mat
	ring.scale = Vector3.ONE * 0.18
	add_child(ring)
	_rings.append({"node": ring, "mat": mat, "t": 0.0, "dur": duration, "max_s": max_radius, "base_a": 0.92})

## Spawns a double hissatsu shockwave (white-hot core + elemental outer ring)
## plus radial anime impact sparks.
func hissatsu_impact(at: Vector3, normal: Vector3, color: Color, count := 38) -> void:
	shockwave(at, normal, Color.WHITE, 1.7, 0.28)
	shockwave(at, normal, color, 2.9, 0.44)
	sparks(at, color, count, 11.5)

## Spawns radial anime sparks at [param at] in [param color].
func sparks(at: Vector3, color: Color, count := 22, speed := 8.5) -> void:
	if _spark_mesh == null:
		return
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = count
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.48
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -6.0, 0)
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	p.mesh = _spark_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	p.material_override = mat
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

func _step_rings(dt: float) -> void:
	var keep: Array = []
	for entry in _rings:
		var node: MeshInstance3D = entry.node
		if not is_instance_valid(node):
			continue
		entry.t = float(entry.t) + dt
		var u := clampf(float(entry.t) / maxf(float(entry.dur), 0.01), 0.0, 1.0)
		if u >= 1.0:
			node.queue_free()
			continue
		var ease_out := 1.0 - pow(1.0 - u, 3.0)
		var s := lerpf(0.18, float(entry.max_s), ease_out)
		node.scale = Vector3(s, lerpf(0.28, 0.04, ease_out), s)
		var mat: StandardMaterial3D = entry.mat
		var c := mat.albedo_color
		c.a = float(entry.base_a) * (1.0 - u) * (1.0 - u)
		mat.albedo_color = c
		keep.append(entry)
	_rings = keep
