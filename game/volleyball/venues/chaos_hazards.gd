extends Node3D
## Modo Caos events on the deck (design/gdd/volei-caos.md): the airplane,
## the hole, the ice and the wave, with their gameplay areas and timings,
## drawn as the real thing: a jet with a contrail, the floor cracking and
## caving into a pit, ice freezing outward and melting, a breaking wave with
## spray and foam. chaos_rules.gd reads the areas; chaos_weather.gd holds
## rain, wind, tornado and spikes.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const KIT := preload("res://game/volleyball/venues/chaos_fx_kit.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")

const HOLE_RADIUS: float = 1.65
const WARNING_TIME: float = 1.1
const OPEN_TIME: float = 4.4
## The hole closes over its last HOLE_CLOSE seconds.
const HOLE_CLOSE: float = 0.4
const ICE_RADIUS: float = 2.35
const ICE_SECONDS: float = 5.0
## Ice freezes out over ICE_FREEZE s and melts over the last ICE_MELT s.
const ICE_FREEZE: float = 0.4
const ICE_MELT: float = 0.8
## Wave profile across its front (z ahead, y up, foam 0..1): a back slope,
## the crest, the lip curling over and the concave face down to the toe.
const WAVE_PROFILE := [
	Vector3(-2.6, 0.0, 0.0), Vector3(-1.8, 0.35, 0.2), Vector3(-1.0, 0.95, 0.45), Vector3(-0.4, 1.55, 0.7),
	Vector3(0.05, 1.95, 0.9), Vector3(0.45, 2.08, 1.0), Vector3(0.82, 1.9, 1.0), Vector3(0.95, 1.6, 0.96),
	Vector3(0.7, 1.4, 0.8), Vector3(0.48, 1.0, 0.6), Vector3(0.52, 0.5, 0.42), Vector3(0.78, 0.0, 0.25)]
const WAVE_SEGMENTS := 64

var hole_center: Vector3
var hole_open: bool:
	get: return _hole_left > 0.0 and _hole_left <= OPEN_TIME
var _hole_left: float = 0.0
var _hole: Node3D
var _cracks: MeshInstance3D
var _pit: Node3D
var _debris: Array[MeshInstance3D] = []
var _dust: GPUParticles3D
var _was_open := false
var _plane: Node3D
var _contrail: GPUParticles3D
var _flyby: Tween
var _wave: Node3D
var _wave_body: MeshInstance3D
var _wave_half := 1.0
var _spray: GPUParticles3D
var _foam: MeshInstance3D
var weather = preload("res://game/volleyball/venues/chaos_weather.gd").new()
var _wave_tween: Tween
var wave_direction: float = 1.0
var wave_active: bool:
	get: return _wave.visible
var other_disaster_active: bool:
	get: return _plane.visible or _hole_left > 0.0 or _ice_left > 0.0
var _ice: MeshInstance3D
var _ice_material: ShaderMaterial
var _ice_shards: Node3D
var _ice_mist: GPUParticles3D
var _ice_center: Vector3
var _ice_left: float = 0.0

func _ready() -> void:
	add_child(weather)
	_build_hole()
	_build_ice()
	_build_plane()
	_build_wave()

# --- Hole ----------------------------------------------------------------------

func _build_hole() -> void:
	_hole = Node3D.new()
	add_child(_hole)
	_hole.hide()
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * HOLE_RADIUS * 2.0
	disc.material = KIT.shaded(preload("res://game/volleyball/venues/chaos_cracks.gdshader"),
		{"glow": VISUAL.YELLOW})
	_cracks = MeshInstance3D.new()
	_cracks.mesh = disc
	_cracks.position.y = 0.02
	_hole.add_child(_cracks)
	_pit = Node3D.new()
	_hole.add_child(_pit)
	var floor_disc := PlaneMesh.new()
	floor_disc.size = Vector2.ONE * HOLE_RADIUS * 2.0
	floor_disc.material = KIT.shaded(preload("res://game/volleyball/venues/chaos_pit.gdshader"))
	var inside := MeshInstance3D.new()
	inside.mesh = floor_disc
	inside.position.y = 0.03
	_pit.add_child(inside)
	_pit.add_child(_jagged_rim())
	# Broken slabs of the deck that drop into the hole when it opens.
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in 14:
		var slab := MeshInstance3D.new()
		var size := Vector3(rng.randf_range(0.35, 0.75), 0.12, rng.randf_range(0.3, 0.65))
		slab.mesh = KIT.box(size, KIT.lit(KIT.DECK.lightened(rng.randf_range(0.0, 0.12)), 0.0, 0.85))
		slab.set_meta("home", Vector3(cos(i * 2.39), 0.0, sin(i * 2.39)) * HOLE_RADIUS * sqrt((i + 0.5) / 14.0) * 0.85)
		_hole.add_child(slab)
		slab.hide()
		_debris.append(slab)
	var dust := KIT.ring_process(HOLE_RADIUS * 0.95, HOLE_RADIUS * 0.4, Vector3.UP, 35.0, Vector2(1.2, 3.0),
		Vector3(0, -2.0, 0), Vector2(0.5, 1.2))
	KIT.fade(dust, Color(0.62, 0.6, 0.72, 0.55))
	_dust = KIT.particles(self, KIT.quad(Vector2.ONE * 0.6, KIT.puff_material(Color.WHITE)), dust, 70, 0.9, true)

## The hole's broken edge: a ring of deck with a ragged inner side.
func _jagged_rim() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var count := 40
	var inner: Array[float] = []
	for i in count:
		inner.append(HOLE_RADIUS * rng.randf_range(0.86, 0.98))
	for i in count:
		var a0 := TAU * i / count
		var a1 := TAU * (i + 1) / count
		var r0 := inner[i]
		var r1 := inner[(i + 1) % count]
		var o0 := Vector3(cos(a0), 0, sin(a0)) * (HOLE_RADIUS + 0.05)
		var o1 := Vector3(cos(a1), 0, sin(a1)) * (HOLE_RADIUS + 0.05)
		var i0 := Vector3(cos(a0), 0, sin(a0)) * r0
		var i1 := Vector3(cos(a1), 0, sin(a1)) * r1
		for v in [i0, o0, o1, i0, o1, i1]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(v + Vector3.UP * 0.045)
		# The broken face going down into the pit.
		var d0 := i0 + Vector3.DOWN * 0.35
		var d1 := i1 + Vector3.DOWN * 0.35
		for v in [i0 + Vector3.UP * 0.045, i1 + Vector3.UP * 0.045, d1, i0 + Vector3.UP * 0.045, d1, d0]:
			tool.set_normal(-Vector3(v.x, 0, v.z).normalized())
			tool.add_vertex(v)
	var rim := MeshInstance3D.new()
	rim.mesh = tool.commit()
	var material := KIT.lit(KIT.DECK.lightened(0.08), 0.0, 0.9)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	rim.material_override = material
	return rim

func open_hole(center: Vector3) -> void:
	hole_center = center
	_hole_left = WARNING_TIME + OPEN_TIME
	_hole.position = Vector3(center.x, 0.0, center.z)
	_hole.show()
	_pit.hide()
	_pit.scale = Vector3.ONE
	_cracks.show()
	_was_open = false
	for slab in _debris:
		slab.hide()

func _update_hole(delta: float) -> void:
	_hole_left = maxf(_hole_left - delta, 0.0)
	_hole.visible = _hole_left > 0.0
	if not _hole.visible:
		return
	if _hole_left > OPEN_TIME:
		# Cracks spread out and the floor trembles before it gives way.
		var warn := 1.0 - (_hole_left - OPEN_TIME) / WARNING_TIME
		(_cracks.mesh.material as ShaderMaterial).set_shader_parameter("progress", smoothstep(0.0, 0.85, warn))
		_cracks.position.x = sin(warn * 90.0) * 0.012 * warn
		return
	if not _was_open:
		_was_open = true
		_cracks.hide()
		_pit.show()
		KIT.burst(_dust, _hole.global_position + Vector3.UP * 0.1)
		for slab in _debris:
			_drop_slab(slab)
	# Closing: the deck knits back over the pit.
	_pit.scale = Vector3.ONE * smoothstep(0.0, HOLE_CLOSE, _hole_left)

## A slab of the deck tips and falls into the pit, tumbling.
func _drop_slab(slab: MeshInstance3D) -> void:
	var home: Vector3 = slab.get_meta("home")
	slab.position = home + Vector3.UP * 0.04
	slab.rotation = Vector3.ZERO
	slab.show()
	var delay := home.length() / HOLE_RADIUS * 0.12
	var fall := create_tween().set_parallel(true)
	fall.tween_property(slab, "position", home * 0.6 + Vector3.DOWN * 3.2, 0.62).set_delay(delay) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(slab, "rotation", Vector3(randf_range(-2.5, 2.5), randf_range(-1.0, 1.0), randf_range(-2.5, 2.5)), 0.62).set_delay(delay)
	fall.chain().tween_callback(slab.hide)

# --- Ice -----------------------------------------------------------------------

func _build_ice() -> void:
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * ICE_RADIUS * 2.0
	disc.subdivide_width = 8
	disc.subdivide_depth = 8
	_ice_material = KIT.shaded(preload("res://game/volleyball/venues/chaos_ice.gdshader"))
	disc.material = _ice_material
	_ice = MeshInstance3D.new()
	_ice.mesh = disc
	add_child(_ice)
	_ice.hide()
	# Crystals pushed up around the edge of the ice.
	_ice_shards = Node3D.new()
	_ice.add_child(_ice_shards)
	var crystal := CylinderMesh.new()
	crystal.top_radius = 0.0
	crystal.bottom_radius = 0.09
	crystal.height = 0.32
	crystal.radial_segments = 4
	var glass := KIT.lit(Color(0.78, 0.93, 1.0, 0.82), 0.1, 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crystal.material = glass
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.1, 0.1)
		var shard := MeshInstance3D.new()
		shard.mesh = crystal
		shard.position = Vector3(cos(a), 0.0, sin(a)) * ICE_RADIUS * rng.randf_range(0.82, 0.95) + Vector3.UP * 0.08
		shard.rotation = Vector3(sin(a) * 0.5, rng.randf_range(0, TAU), -cos(a) * 0.5)
		shard.scale = Vector3.ONE * rng.randf_range(0.6, 1.3)
		_ice_shards.add_child(shard)
	var mist := KIT.ring_process(ICE_RADIUS * 0.9, 0.0, Vector3.UP, 20.0, Vector2(0.05, 0.25),
		Vector3(0, 0.05, 0), Vector2(0.8, 1.6))
	KIT.fade(mist, Color(0.85, 0.95, 1.0, 0.18), 0.3)
	_ice_mist = KIT.particles(_ice, KIT.quad(Vector2.ONE * 0.8, KIT.puff_material(Color.WHITE)), mist, 40, 2.0)

func start_ice(center: Vector3) -> void:
	_ice_center = center
	_ice_left = ICE_SECONDS
	_ice.position = center + Vector3.UP * 0.026
	_ice.show()
	_ice_mist.emitting = true

func _update_ice(delta: float) -> void:
	_ice_left = maxf(_ice_left - delta, 0.0)
	_ice.visible = _ice_left > 0.0
	if not _ice.visible:
		_ice_mist.emitting = false
		return
	var since := ICE_SECONDS - _ice_left
	var grow := smoothstep(0.0, ICE_FREEZE, since)
	var melt := 1.0 - smoothstep(0.0, ICE_MELT, _ice_left)
	_ice_material.set_shader_parameter("grow", grow)
	_ice_material.set_shader_parameter("melt", melt)
	_ice_shards.scale = Vector3(1.0, grow * (1.0 - melt), 1.0)
	_ice_shards.visible = grow * (1.0 - melt) > 0.02
	_ice_mist.emitting = melt < 0.5

func on_ice(at: Vector3) -> bool:
	var offset := at - _ice_center
	return _ice_left > 0.0 and absf(offset.y) < 0.45\
	and Vector2(offset.x, offset.z).length_squared() < ICE_RADIUS * ICE_RADIUS

# --- Airplane ------------------------------------------------------------------

func _build_plane() -> void:
	_plane = Node3D.new()
	add_child(_plane)
	_plane.hide()
	_plane.scale = Vector3.ONE * 1.18
	var paint := KIT.lit(Color("#e4e7ef"), 0.35, 0.35)
	var hull := CylinderMesh.new()
	hull.top_radius = 0.3
	hull.bottom_radius = 0.42
	hull.height = 5.2
	hull.material = paint
	var body := _plane_part(hull, Vector3(-0.25, 0, 0))
	body.rotation.z = -PI / 2.0
	var nose := SphereMesh.new()
	nose.radius = 0.42
	nose.height = 0.84
	nose.material = paint
	_plane_part(nose, Vector3(2.35, 0, 0)).scale = Vector3(1.5, 0.95, 0.95)
	var tail := CylinderMesh.new()
	tail.top_radius = 0.06
	tail.bottom_radius = 0.3
	tail.height = 1.0
	tail.material = paint
	_plane_part(tail, Vector3(-3.3, 0.12, 0)).rotation.z = PI / 2.0
	_plane_part(KIT.box(Vector3(1.55, 0.1, 8.2), KIT.lit(Color("#a5bbd4"), 0.4, 0.4)), Vector3(-0.5, -0.12, 0.0))
	_plane_part(KIT.box(Vector3(0.85, 1.0, 0.1), KIT.lit(VISUAL.CORAL, 0.1, 0.5)), Vector3(-3.3, 0.6, 0.0))
	_plane_part(KIT.box(Vector3(0.82, 0.08, 2.7), paint), Vector3(-3.3, 0.2, 0.0))
	_plane_part(KIT.box(Vector3(0.85, 0.22, 0.6), KIT.lit(Color("#203449"), 0.2, 0.15)), Vector3(1.85, 0.24, 0.0))
	var window := KIT.box(Vector3(0.16, 0.12, 0.02), KIT.lit(Color("#203449"), 0.2, 0.15))
	for side in [-1.0, 1.0]:
		var engine := CylinderMesh.new()
		engine.top_radius = 0.2
		engine.bottom_radius = 0.24
		engine.height = 1.0
		engine.material = KIT.lit(Color("#5e718a"), 0.6, 0.3)
		_plane_part(engine, Vector3(-0.45, -0.34, side * 2.0)).rotation.z = PI / 2.0
		for k in 9:
			_plane_part(window, Vector3(1.2 - k * 0.45, 0.12, side * 0.36))
	var logo := preload("res://game/volleyball/venues/draco_plane.png")
	var decal := StandardMaterial3D.new()
	decal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	decal.albedo_texture = logo
	for side in [-1.0, 1.0]:
		var badge := MeshInstance3D.new()
		badge.mesh = KIT.quad(Vector2(0.57, 0.64), decal)
		badge.position = Vector3(-0.35, 0.0, side * 0.4)
		badge.rotation.y = PI if side < 0.0 else 0.0
		_plane.add_child(badge)
	var trail := KIT.box_process(Vector3(0.05, 0.05, 0.05), Vector3.ZERO, 180.0, Vector2(0.0, 0.2),
		Vector3.ZERO, Vector2(0.4, 0.9))
	KIT.fade(trail, Color(1, 1, 1, 0.45))
	_contrail = KIT.particles(self, KIT.quad(Vector2.ONE * 0.7, KIT.puff_material(Color.WHITE)), trail, 160, 1.4)

func _plane_part(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	_plane.add_child(part)
	return part

func plane_catches(at: Vector3) -> bool:
	return _plane.visible and absf(at.x - _plane.position.x) < 2.7\
	and absf(at.y - _plane.position.y) < 0.65 and (absf(at.z) < 1.1 or (absf(at.z) < 4.8 and absf(at.x - _plane.position.x) < 0.95))

func plane_carry_position() -> Vector3:
	return _plane.position + Vector3(0.0, 0.67, 0.0)

func plane_flying() -> bool:
	return _plane.visible

func flyby(direction: float) -> void:
	if _flyby != null:
		_flyby.kill()
	_plane.position = Vector3(-direction * 25.0, 2.6, 0.0)
	_plane.rotation.y = 0.0 if direction > 0.0 else PI
	_plane.show()
	_contrail.emitting = true
	_flyby = create_tween()
	_flyby.tween_property(_plane, "position:x", direction * 25.0, 3.2)
	_flyby.tween_callback(func():
		_plane.hide()
		_contrail.emitting = false)

func _update_plane() -> void:
	if _plane.visible:
		# The contrail streams from behind the tail; the wings rock a little.
		_contrail.global_position = _plane.to_global(Vector3(-3.7, 0.15, 0.0))
		_plane.rotation.x = sin(Time.get_ticks_msec() * 0.003) * 0.05

# --- Wave ----------------------------------------------------------------------

func _build_wave() -> void:
	_wave = Node3D.new()
	add_child(_wave)
	_wave.hide()
	_wave_body = MeshInstance3D.new()
	_wave_body.material_override = KIT.shaded(preload("res://game/volleyball/venues/chaos_wave.gdshader"))
	_wave_half = float(TUNING.get_section("quadra").meia_largura) + 2.0
	_wave_body.mesh = _wave_mesh(_wave_half)
	_wave.add_child(_wave_body)
	var foam := PlaneMesh.new()
	foam.size = Vector2(2.0, 3.5)
	_foam = MeshInstance3D.new()
	_foam.mesh = foam
	_foam.material_override = KIT.shaded(preload("res://game/volleyball/venues/chaos_foam.gdshader"))
	_foam.position = Vector3(0.0, 0.03, -3.9)
	_wave.add_child(_foam)
	var spray := KIT.box_process(Vector3(1.0, 0.1, 0.2), Vector3(0, 1, 0.8), 30.0, Vector2(2.0, 4.8),
		Vector3(0, -9.8, 0), Vector2(0.06, 0.16))
	KIT.fade(spray, Color(0.92, 0.97, 1.0, 0.85), 0.02)
	_spray = KIT.particles(_wave, KIT.quad(Vector2.ONE * 0.35, KIT.puff_material(Color.WHITE)), spray, 520, 0.8)
	_spray.position = Vector3(0.0, 1.95, 0.75)

## The wave's mesh for a half width of [param half]: WAVE_PROFILE swept
## across, tapering to nothing at both ends.
func _wave_mesh(half: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in WAVE_SEGMENTS + 1:
		var u := float(i) / WAVE_SEGMENTS
		var x := lerpf(-half, half, u)
		var taper := smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.88, u)
		var row: Array = []
		for p: Vector3 in WAVE_PROFILE:
			row.append([Vector3(x, p.y * taper, p.x * lerpf(0.6, 1.0, taper)), Vector2(u, p.z)])
		rows.append(row)
	for i in WAVE_SEGMENTS:
		for k in WAVE_PROFILE.size() - 1:
			var quad := [rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k], rows[i + 1][k + 1], rows[i][k + 1]]
			for corner in quad:
				tool.set_uv(corner[1])
				tool.add_vertex(corner[0])
	tool.generate_normals()
	return tool.commit()

func start_wave(direction: float, half_width: float, half_length: float) -> void:
	if _wave_tween != null:
		_wave_tween.kill()
	wave_direction = direction
	var edge := half_length + 3.0
	if not is_equal_approx(_wave_half, half_width + 2.0):
		_wave_half = half_width + 2.0
		_wave_body.mesh = _wave_mesh(_wave_half)
	_foam.scale = Vector3(_wave_half, 1.0, 1.0)
	(_spray.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(_wave_half * 0.9, 0.1, 0.2)
	_wave.position.z = -direction * edge
	_wave.rotation.y = 0.0 if direction > 0.0 else PI
	_wave.show()
	_spray.emitting = true
	_wave_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_wave_tween.tween_property(_wave, "position:z", direction * edge, 4.0)
	_wave_tween.tween_callback(func():
		_wave.hide()
		_spray.emitting = false)

func wave_reaches(at: Vector3) -> bool:
	return wave_active and at.y < 1.9 and at.y > -0.5\
	and absf(at.x) < _wave_half and absf(at.z - _wave.position.z) < 0.85

func _process(delta: float) -> void:
	_update_ice(delta)
	_update_hole(delta)
	_update_plane()
