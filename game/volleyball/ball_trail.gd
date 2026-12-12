extends MeshInstance3D
## Colored ribbon that follows the volleyball (volei.json "rastro"). Each frame
## push() adds the drawn ball position; points live rastro.vida seconds and
## the ribbon thins and fades toward the tail. The color comes from the last
## touch (flight.gd Trail, rastro.cores): pass, set, tip, float serve, spike,
## hard spike, very hard spike, block. Each point keeps the color it was
## drawn with, so after a touch the new color chases the old one out. The
## width grows with the ball speed; the very hard spike is wider still.

const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const TRAIL := preload("res://game/volleyball/sim/flight.gd").Trail
const FALLBACK := Color("#a78bfa")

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

## Trail color for the touch style [param style] (flight.gd Trail) from
## [param colors] (rastro.cores, hex strings in Trail order).
static func tint_for(style: int, colors: Array) -> Color:
	if style < 0 or style >= colors.size():
		return FALLBACK
	return Color(String(colors[style]))

## Drops every point (serve, new rally, replay start).
func clear() -> void:
	_points.clear()
	_mesh.clear_surfaces()

## Adds the ball at [param at] moving at [param speed] m/s after a touch of
## trail [param style] (flight.gd Trail), ages the trail by [param dt] and
## redraws it facing [param camera].
func push(at: Vector3, speed: float, dt: float, camera: Camera3D, style: int = TRAIL.PASS) -> void:
	_clock += dt
	if not _points.is_empty() and (_points[-1].p as Vector3).distance_to(at) > float(_cfg.get("salto", 3.0)):
		_points.clear()
	var widths: Array = _cfg.get("largura", [0.09, 0.2])
	var stops: Array = _cfg.get("cores_vel", [6.0, 22.0])
	var fast := clampf(inverse_lerp(float(stops[0]), float(stops[-1]), speed), 0.0, 1.0)
	var width := lerpf(float(widths[0]), float(widths[1]), fast)
	if style == TRAIL.HUGE:
		width *= float(_cfg.get("largura_muito_forte", 1.45))
	_points.append({"p": at, "t": _clock, "c": tint_for(style, _cfg.get("cores", [])), "w": width})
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
