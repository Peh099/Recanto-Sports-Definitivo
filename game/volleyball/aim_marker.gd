extends Node3D
## Ground aim ring under the mouse (where the next touch is sent) and the
## serve zone behind the end line. The ring pulses, takes the colour of the
## half it points at and turns cream outside the court; the zone glows green
## while the server stands inside it and red outside.
## While a serve toss is charged, a dotted arc shows the toss for the
## current charge and a ring marks where the ball would come down.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")

const PULSE_HZ := 1.5
const PULSE_DEPTH := 0.06
const RING_RADIUS := 0.55
const TINT_BLEND := 14.0
const ZONE_IN := Color(VISUAL.MINT, 0.32)
const ZONE_OUT := Color(VISUAL.CORAL, 0.32)
const TRAIL_DOTS := 26
const TRAIL_TINT := Color(VISUAL.YELLOW, 0.9)

var _ring: MeshInstance3D
var _dot: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _zone: MeshInstance3D
var _zone_mat: StandardMaterial3D
var _zone_edges: Array[MeshInstance3D] = []
var _trail: Array[MeshInstance3D] = []
var _trail_end: MeshInstance3D
var _tint := VISUAL.CREAM
var _tint_want := VISUAL.CREAM
var _t := 0.0

func _ready() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = RING_RADIUS * 0.78
	torus.outer_radius = RING_RADIUS
	torus.rings = 40
	torus.ring_segments = 6
	_ring_mat = _material(VISUAL.CREAM)
	_ring = _mesh(torus, _ring_mat)
	_ring.scale = Vector3(1, 0.08, 1)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.07
	disc.bottom_radius = 0.07
	disc.height = 0.01
	_dot = _mesh(disc, _ring_mat)
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	_zone_mat = _material(ZONE_IN)
	_zone = _mesh(quad, _zone_mat)
	_zone.top_level = true
	_zone.visible = false
	for i in 4:
		var edge := _mesh(BoxMesh.new(), _zone_mat)
		edge.top_level = true
		_zone_edges.append(edge)
	var bead := SphereMesh.new()
	bead.radius = 0.06
	bead.height = 0.12
	bead.radial_segments = 8
	bead.rings = 4
	var trail_mat := _material(TRAIL_TINT)
	for i in TRAIL_DOTS:
		var dot := _mesh(bead, trail_mat)
		dot.top_level = true
		dot.visible = false
		_trail.append(dot)
	var end_ring := TorusMesh.new()
	end_ring.inner_radius = 0.3
	end_ring.outer_radius = 0.4
	end_ring.rings = 32
	end_ring.ring_segments = 6
	_trail_end = _mesh(end_ring, trail_mat)
	_trail_end.top_level = true
	_trail_end.scale = Vector3(1, 0.08, 1)
	_trail_end.visible = false

## Puts the ring at [param point]; [param color] is the half's team colour,
## white when the point is outside the court.
func aim_at(point: Vector3, color: Color, in_bounds: bool) -> void:
	position = Vector3(point.x, 0.03, point.z)
	_tint_want = color if in_bounds else VISUAL.CREAM

## Shows the serve zone for the side [param side] (+1 home), sized from the
## court and the zone rules, green when [param inside].
func serve_zone(active: bool, side: float, half_width: float, half_length: float, zone: Dictionary, inside: bool) -> void:
	_zone.visible = active
	for edge in _zone_edges:
		edge.visible = active
	if not active:
		return
	var tape := float(TUNING.get_section("quadra").faixa)
	var width := (half_width + float(zone.zona_lado)) * 2.0
	var front := half_length + tape - float(zone.zona_tolerancia)
	var depth := maxf(0.5, float(zone.zona_fundo) - tape + float(zone.zona_tolerancia))
	var center := Vector3(0.0, 0.025, side * (front + depth * 0.5))
	(_zone.mesh as QuadMesh).size = Vector2(width, depth)
	_zone.global_position = center
	var tint := ZONE_IN if inside else ZONE_OUT
	_zone_mat.albedo_color = tint
	var edges := [[Vector3(0, 0, -depth * 0.5), Vector3(width, 0.02, 0.06)], [Vector3(0, 0, depth * 0.5), Vector3(width, 0.02, 0.06)],
		[Vector3(-width * 0.5, 0, 0), Vector3(0.06, 0.02, depth)], [Vector3(width * 0.5, 0, 0), Vector3(0.06, 0.02, depth)]]
	for i in 4:
		(_zone_edges[i].mesh as BoxMesh).size = edges[i][1]
		_zone_edges[i].global_position = center + edges[i][0]
		_zone_edges[i].material_override = _material(Color(tint, 0.9))

## Shows the toss arc through [param points] (first = hand, last = floor);
## an empty array hides it. Dots are spread evenly along the points.
func toss_trail(points: PackedVector3Array) -> void:
	var show := points.size() >= 2
	_trail_end.visible = show
	for i in TRAIL_DOTS:
		_trail[i].visible = show
		if show:
			var k := int(round(float(i) / float(TRAIL_DOTS - 1) * float(points.size() - 1)))
			_trail[i].global_position = points[k]
	if show:
		var last := points[points.size() - 1]
		_trail_end.global_position = Vector3(last.x, 0.04, last.z)

func _process(delta: float) -> void:
	_t += delta
	_tint = _tint.lerp(_tint_want, 1.0 - exp(-TINT_BLEND * delta))
	_ring_mat.albedo_color = Color(_tint, 0.95)
	var pulse := 1.0 + sin(_t * TAU * PULSE_HZ) * PULSE_DEPTH * 4.0
	_ring.scale = Vector3(pulse, 0.08, pulse)

func _material(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	mat.no_depth_test = false
	mat.render_priority = 1
	return mat

func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item
