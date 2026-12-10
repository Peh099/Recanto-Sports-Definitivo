extends MeshInstance3D
## Colored ribbon that follows the volleyball (volei.json "rastro"). Each frame
## push() adds the drawn ball position; points live rastro.vida seconds and
## the ribbon thins and fades toward the tail. The color comes from the ball
## speed at each point: lavender when slow, yellow, coral on hard hits, so a
## spike leaves a hot streak that cools as the ball slows.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const COLD := VISUAL.LAVENDER
const WARM := VISUAL.YELLOW
const HOT := VISUAL.CORAL

var _points: Array = []   ## {p: Vector3, t: float, c: Color, w: float}
var _clock := 0.0
var _mesh := ImmediateMesh.new()
var _cfg: Dictionary

func _init() -> void:
	_cfg = TUNING.get_section("rastro")
	mesh = _mesh
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat

## Trail color for a ball moving at [param speed] m/s.
static func tint_for(speed: float, stops: Array) -> Color:
	if speed <= float(stops[1]):
		return COLD.lerp(WARM, clampf(inverse_lerp(float(stops[0]), float(stops[1]), speed), 0.0, 1.0))
	return WARM.lerp(HOT, clampf(inverse_lerp(float(stops[1]), float(stops[2]), speed), 0.0, 1.0))

## Drops every point (serve, new rally, replay start).
func clear() -> void:
	_points.clear()
	_mesh.clear_surfaces()

## Adds the ball at [param at] moving at [param speed] m/s, ages the trail by
## [param dt] and redraws it facing [param camera].
func push(at: Vector3, speed: float, dt: float, camera: Camera3D) -> void:
	_clock += dt
	if not _points.is_empty() and (_points[-1].p as Vector3).distance_to(at) > float(_cfg.get("salto", 3.0)):
		_points.clear()
	var widths: Array = _cfg.get("largura", [0.09, 0.2])
	var stops: Array = _cfg.get("cores_vel", [6.0, 13.0, 22.0])
	var fast := clampf(inverse_lerp(float(stops[0]), float(stops[2]), speed), 0.0, 1.0)
	_points.append({"p": at, "t": _clock, "c": tint_for(speed, stops), "w": lerpf(float(widths[0]), float(widths[1]), fast)})
	var life := float(_cfg.get("vida", 0.34))
	while not _points.is_empty() and _clock - float(_points[0].t) > life:
		_points.pop_front()
	_draw(camera, life)

func _draw(camera: Camera3D, life: float) -> void:
	_mesh.clear_surfaces()
	if _points.size() < 2 or camera == null:
		return
	var eye := camera.global_position
	var alpha := float(_cfg.get("alfa", 0.85))
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _points.size()
	for i in n:
		var p: Vector3 = _points[i].p
		var along: Vector3 = (_points[mini(i + 1, n - 1)].p as Vector3) - (_points[maxi(i - 1, 0)].p as Vector3)
		var side := along.cross(eye - p)
		if side.length_squared() < 1e-8:
			side = Vector3.UP.cross(eye - p)
		side = side.normalized()
		# 0 at the tail, 1 at the head.
		var fresh := clampf(1.0 - (_clock - float(_points[i].t)) / life, 0.0, 1.0)
		var half: float = float(_points[i].w) * 0.5 * (0.35 + 0.65 * fresh)
		var c: Color = _points[i].c
		c.a = alpha * fresh
		_mesh.surface_set_color(c)
		_mesh.surface_add_vertex(p + side * half)
		_mesh.surface_set_color(c)
		_mesh.surface_add_vertex(p - side * half)
	_mesh.surface_end()
