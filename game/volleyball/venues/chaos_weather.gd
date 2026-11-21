extends Node3D
## Modo Caos weather (design/gdd/volei-caos.md), 6 s each, drawn as the
## real thing: rain (falling streaks, splashes and rings on the wet deck,
## the sky darkening and lightning striking the city), wind (gust streaks,
## dust and leaves), a tornado (a twisting cloud funnel with debris whirling
## around it) and spikes (steel spikes bursting out of the deck along the
## edges and sinking back). chaos_rules.gd reads the tornado's place and
## the spikes' strip.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const KIT := preload("res://game/volleyball/venues/chaos_fx_kit.gd")
const SECONDS := 6.0
## Weather fades in and out over this long (s).
const FADE := 0.6
## Lightning: a strike every LIGHTNING_EVERY s, lit for LIGHTNING_LIT s.
const LIGHTNING_EVERY := 1.9
const LIGHTNING_LIT := 0.14
## Spikes burst up over SPIKE_RISE s (one after another along each edge,
## SPIKE_STAGGER s apart at most) and sink back over the last SPIKE_SINK s.
const SPIKE_RISE := 0.16
const SPIKE_STAGGER := 0.35
const SPIKE_SINK := 0.45
const SPIKE_DEPTH := 0.75

var kind: String = ""
var left: float = 0.0
var direction: float = 1.0
var half_length: float
var half_width: float
var tornado_position: Vector3
var _effect: Node3D
var _elapsed: float
var _bolt: MeshInstance3D
var _flash: OmniLight3D
var _gloom: ColorRect
var _ripples: ShaderMaterial
var _systems: Array[GPUParticles3D] = []
var _spikes_list: Array[MeshInstance3D] = []
var _funnels: Array[MeshInstance3D] = []
var _strike := -1
var _bolts: Array[ArrayMesh] = []
var _pool: Dictionary = {}

## Allocate both directions before play. Nodes and instance IDs remain stable
## across activations, including replay and LAN snapshots.
func prepare(width: float, length: float) -> void:
	for event in ["rain", "wind", "tornado", "spikes"]:
		for side in [-1.0, 1.0]:
			start(event, side, width, length)
	stop()

func stop() -> void:
	if is_instance_valid(_effect):
		_effect.hide()
	for system in _systems:
		system.emitting = false
	if is_instance_valid(_gloom):
		_gloom.get_parent().hide()
	if is_instance_valid(_flash):
		_flash.light_energy = 0.0
	left = 0.0
	kind = ""

func start(event: String, side: float, width: float, length: float) -> void:
	stop()
	kind = event
	direction = side
	half_length = length
	half_width = width
	left = SECONDS
	_elapsed = 0.0
	_strike = -1
	var key := "%s:%s:%s:%s" % [event, side, width, length]
	if _pool.has(key):
		var cached: Dictionary = _pool[key]
		_effect = cached.effect
		_systems.assign(cached.systems)
		_spikes_list.assign(cached.spikes)
		_funnels.assign(cached.funnels)
		_bolts.assign(cached.bolts)
		_bolt = cached.bolt
		_flash = cached.flash
		_gloom = cached.gloom
		_ripples = cached.ripples
	else:
		_build_event()
		_pool[key] = {"effect": _effect, "systems": _systems.duplicate(),
			"spikes": _spikes_list.duplicate(), "funnels": _funnels.duplicate(),
			"bolts": _bolts.duplicate(), "bolt": _bolt, "flash": _flash,
			"gloom": _gloom, "ripples": _ripples}
	_effect.position = Vector3.ZERO if event != "tornado" else Vector3(0, 0, -side * length)
	_effect.show()
	if is_instance_valid(_gloom):
		_gloom.color.a = 0.0
		_gloom.get_parent().show()
	if is_instance_valid(_bolt):
		_bolt.hide()
	for system in _systems:
		system.restart()
		system.emitting = true

func _build_event() -> void:
	_systems.clear()
	_spikes_list.clear()
	_funnels.clear()
	_bolts.clear()
	_bolt = null
	_flash = null
	_gloom = null
	_ripples = null
	_effect = Node3D.new()
	add_child(_effect)
	match kind:
		"rain": _build_rain()
		"wind": _build_wind()
		"tornado": _build_tornado()
		"spikes": _build_spikes()

# --- Rain ----------------------------------------------------------------------

func _build_rain() -> void:
	var area := Vector3(half_width + 4.0, 0.5, half_length + 4.0)
	var drops := KIT.box_process(area, Vector3(0.12 * direction, -1, 0), 2.0, Vector2(17.0, 21.0), Vector3.ZERO, Vector2(0.8, 1.2))
	drops.particle_flag_align_y = true
	KIT.fade(drops, Color(0.74, 0.84, 1.0, 0.36), 0.05)
	var streak := KIT.quad(Vector2(0.018, 0.6), KIT.particle_material(Color.WHITE, BaseMaterial3D.BILLBOARD_FIXED_Y))
	var rain := KIT.particles(_effect, streak, drops, 2600, 0.6)
	rain.position.y = 11.0
	_systems.append(rain)
	var splash := KIT.box_process(Vector3(half_width + 2.0, 0.0, half_length + 2.0), Vector3.UP, 55.0,
		Vector2(0.8, 1.7), Vector3(0, -9.8, 0), Vector2(0.4, 1.0))
	KIT.fade(splash, Color(0.85, 0.92, 1.0, 0.6), 0.02)
	var drop := KIT.quad(Vector2.ONE * 0.07, KIT.puff_material(Color.WHITE))
	var splashes := KIT.particles(_effect, drop, splash, 900, 0.28)
	splashes.position.y = 0.03
	_systems.append(splashes)
	var wet := PlaneMesh.new()
	wet.size = Vector2(half_width + 2.0, half_length + 2.0) * 2.0
	_ripples = KIT.shaded(preload("res://game/volleyball/venues/chaos_ripples.gdshader"))
	wet.material = _ripples
	var floor_sheen := MeshInstance3D.new()
	floor_sheen.mesh = wet
	floor_sheen.position.y = 0.018
	_effect.add_child(floor_sheen)
	# Lightning over the city on the event's side, and its flash.
	_bolt = MeshInstance3D.new()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.94, 0.94, 1.0)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt.material_override = glow
	_bolt.hide()
	_effect.add_child(_bolt)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.82, 0.86, 1.0)
	_flash.omni_range = 70.0
	_flash.light_energy = 0.0
	_flash.position = Vector3(direction * (half_width + 6.0), 14.0, 0.0)
	_effect.add_child(_flash)
	var layer := CanvasLayer.new()
	layer.layer = -1
	_effect.add_child(layer)
	_gloom = ColorRect.new()
	_gloom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gloom.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gloom.color = Color(VISUAL.NIGHT, 0.0)
	layer.add_child(_gloom)
	for beat in 4:
		var rng := RandomNumberGenerator.new()
		rng.seed = 400 + beat
		_bolts.append(_bolt_mesh(rng))
	_bolt.mesh = _bolts[0]

## A forked bolt from the clouds down to a rooftop, as thin ribbons.
func _bolt_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(direction * (half_width + rng.randf_range(7.0, 12.0)), 18.0, rng.randf_range(-half_length, half_length))
	_ribbon(tool, rng, top, 14, 1.1, 0.16)
	_ribbon(tool, rng, top + Vector3(rng.randf_range(-1.5, 1.5), -rng.randf_range(4.0, 7.0), rng.randf_range(-1.5, 1.5)), 6, 0.9, 0.08)
	return tool.commit()

func _ribbon(tool: SurfaceTool, rng: RandomNumberGenerator, from: Vector3, steps: int, step: float, width: float) -> void:
	var at := from
	for i in steps:
		var next := at + Vector3(rng.randf_range(-0.7, 0.7), -step * rng.randf_range(0.8, 1.3), rng.randf_range(-0.7, 0.7))
		var w := width * (1.0 - float(i) / steps * 0.6)
		for v in [at + Vector3(-w, 0, 0), at + Vector3(w, 0, 0), next + Vector3(w, 0, 0),
				at + Vector3(-w, 0, 0), next + Vector3(w, 0, 0), next + Vector3(-w, 0, 0),
				at + Vector3(0, 0, -w), at + Vector3(0, 0, w), next + Vector3(0, 0, w),
				at + Vector3(0, 0, -w), next + Vector3(0, 0, w), next + Vector3(0, 0, -w)]:
			tool.add_vertex(v)
		at = next

func _update_rain(strength: float) -> void:
	_ripples.set_shader_parameter("strength", strength)
	_gloom.color = Color(VISUAL.NIGHT, 0.28 * strength)
	var beat := int(floor(_elapsed / LIGHTNING_EVERY))
	var lit := fposmod(_elapsed, LIGHTNING_EVERY)
	if beat != _strike and _elapsed > 0.5:
		_strike = beat
		_bolt.mesh = _bolts[beat % _bolts.size()]
	var on := lit < LIGHTNING_LIT and _elapsed > 0.5
	# Two quick pulses, as lightning flickers.
	var flicker := 1.0 if lit < 0.05 or (lit > 0.08 and lit < LIGHTNING_LIT) else 0.25
	_bolt.visible = on
	_flash.light_energy = 6.0 * flicker if on else 0.0
	if on:
		_gloom.color = Color(Color(0.85, 0.88, 1.0), 0.18 * flicker)

# --- Wind ----------------------------------------------------------------------

func _build_wind() -> void:
	var area := Vector3(half_width + 3.0, 1.2, half_length + 2.0)
	var gusts := KIT.box_process(area, Vector3(direction, 0.02, 0), 3.0, Vector2(13.0, 19.0), Vector3.ZERO, Vector2(0.7, 1.4))
	gusts.particle_flag_align_y = true
	KIT.fade(gusts, Color(0.88, 0.96, 1.0, 0.32), 0.2)
	var streak := KIT.box(Vector3(0.015, 1.4, 0.015), KIT.particle_material())
	var lines := KIT.particles(_effect, streak, gusts, 160, 0.9)
	lines.position = Vector3(-direction * 3.0, 1.3, 0.0)
	_systems.append(lines)
	var debris := KIT.box_process(Vector3(half_width + 3.0, 0.3, half_length + 2.0), Vector3(direction, 0.15, 0), 18.0,
		Vector2(6.0, 10.0), Vector3(0, -0.6, 0), Vector2(0.6, 1.3))
	debris.angular_velocity_min = -540.0
	debris.angular_velocity_max = 540.0
	debris.turbulence_enabled = true
	debris.turbulence_noise_strength = 2.5
	debris.turbulence_noise_scale = 3.0
	KIT.fade(debris, Color(0.62, 0.7, 0.42, 0.9), 0.1)
	var leaf := KIT.quad(Vector2(0.12, 0.07), KIT.particle_material(Color.WHITE, BaseMaterial3D.BILLBOARD_PARTICLES))
	var leaves := KIT.particles(_effect, leaf, debris, 90, 1.6)
	leaves.position = Vector3(-direction * 4.0, 0.35, 0.0)
	_systems.append(leaves)
	var dust := KIT.box_process(Vector3(half_width + 3.0, 0.1, half_length + 2.0), Vector3(direction, 0.3, 0), 12.0,
		Vector2(4.0, 7.0), Vector3.ZERO, Vector2(0.8, 1.8))
	KIT.fade(dust, Color(0.75, 0.74, 0.86, 0.07), 0.2)
	var puffs := KIT.particles(_effect, KIT.quad(Vector2.ONE * 0.55, KIT.puff_material(Color.WHITE)), dust, 50, 1.6)
	puffs.position.y = 0.2
	_systems.append(puffs)

# --- Tornado -------------------------------------------------------------------

func _build_tornado() -> void:
	var shader := preload("res://game/volleyball/venues/chaos_tornado.gdshader")
	for layer in 2:
		var funnel := MeshInstance3D.new()
		funnel.mesh = _funnel_mesh(0.3 + layer * 0.12, 2.6 - layer * 0.5, 9.0 - layer * 1.2)
		funnel.material_override = KIT.shaded(shader, {"spin": 1.4 + layer * 0.9, "density": 0.78 - layer * 0.2,
			"light": Color(0.8, 0.82, 0.9) if layer == 0 else Color(0.62, 0.62, 0.74)})
		_effect.add_child(funnel)
		_funnels.append(funnel)
	var orbit := KIT.ring_process(1.2, 0.4, Vector3.UP, 25.0, Vector2(1.0, 4.0), Vector3(0, 0.6, 0), Vector2(0.5, 1.4))
	orbit.orbit_velocity_min = 0.9
	orbit.orbit_velocity_max = 1.6
	orbit.radial_velocity_min = 0.3
	orbit.radial_velocity_max = 0.9
	orbit.angular_velocity_min = -720.0
	orbit.angular_velocity_max = 720.0
	KIT.fade(orbit, Color(0.48, 0.46, 0.58, 1.0), 0.05)
	var chunk := KIT.box(Vector3(0.12, 0.08, 0.1), KIT.particle_material())
	var debris := KIT.particles(_effect, chunk, orbit, 120, 1.8)
	debris.local_coords = true
	_systems.append(debris)
	var base := KIT.ring_process(1.4, 0.2, Vector3.UP, 60.0, Vector2(1.5, 3.5), Vector3(0, 0.4, 0), Vector2(1.0, 2.2))
	base.orbit_velocity_min = 0.5
	base.orbit_velocity_max = 0.9
	KIT.fade(base, Color(0.7, 0.7, 0.8, 0.3), 0.15)
	var dust := KIT.particles(_effect, KIT.quad(Vector2.ONE * 1.1, KIT.puff_material(Color.WHITE)), base, 90, 1.2)
	dust.local_coords = true
	_systems.append(dust)
	tornado_position = Vector3(0.0, 0.0, -direction * half_length)
	_effect.position = tornado_position

## A funnel: a lathe from [param bottom] radius at the floor to [param top]
## at [param height], flaring out like a horn.
func _funnel_mesh(bottom: float, top: float, height: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 36
	var rings := 22
	for j in rings:
		for i in around:
			var corners := []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var u := float(c[0]) / around
				var v := float(c[1]) / rings
				var r := lerpf(bottom, top, pow(v, 1.8))
				corners.append([Vector3(cos(u * TAU) * r, v * height, sin(u * TAU) * r), Vector2(u, v)])
			for corner in corners:
				tool.set_uv(corner[1])
				tool.add_vertex(corner[0])
	return tool.commit()

# --- Spikes --------------------------------------------------------------------

func _build_spikes() -> void:
	var steel := KIT.lit(Color(0.5, 0.52, 0.58), 0.9, 0.3)
	var tip := KIT.lit(VISUAL.CORAL, 0.4, 0.35)
	var scar := StandardMaterial3D.new()
	scar.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scar.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scar.albedo_color = Color(0.04, 0.03, 0.08, 0.85)
	var hole := CylinderMesh.new()
	hole.top_radius = 0.24
	hole.bottom_radius = 0.24
	hole.height = 0.01
	hole.material = scar
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for side_sign in [-1.0, 1.0]:
		for i in range(32):
			var progress := i / 31.0 * 2.0 - 1.0
			var order := (progress + 1.0) * 0.5
			_spike(Vector3(side_sign * (half_width + 0.6), 0.0, progress * half_length), order, steel, tip, hole, rng)
			_spike(Vector3(progress * half_width, 0.0, side_sign * (half_length + 0.6)), order, steel, tip, hole, rng)
	for side_sign in [-1.0, 1.0]:
		for along_x in [true, false]:
			var extents := Vector3(half_width + 0.6, 0.0, 0.15) if along_x else Vector3(0.15, 0.0, half_length + 0.6)
			var dust := KIT.box_process(extents, Vector3.UP, 40.0, Vector2(1.0, 2.6), Vector3(0, -3.0, 0), Vector2(0.5, 1.1))
			KIT.fade(dust, Color(0.6, 0.58, 0.7, 0.5))
			var puffs := KIT.particles(_effect, KIT.quad(Vector2.ONE * 0.55, KIT.puff_material(Color.WHITE)), dust, 60, 0.8, true)
			puffs.explosiveness = 0.5
			puffs.position = Vector3(0.0, 0.05, side_sign * (half_length + 0.6)) if along_x else Vector3(side_sign * (half_width + 0.6), 0.05, 0.0)
			_systems.append(puffs)

## One spike at [param at] (deck level): a steel cone with a coral tip in a
## scorched socket, rising in [param order] (0..1) along its edge.
func _spike(at: Vector3, order: float, steel: Material, tip: Material, socket: Mesh, rng: RandomNumberGenerator) -> void:
	var tall := rng.randf_range(0.48, 0.75)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = rng.randf_range(0.15, 0.21)
	cone.height = tall
	cone.radial_segments = 8
	cone.material = steel
	var spike := MeshInstance3D.new()
	spike.mesh = cone
	var point := SphereMesh.new()
	point.radius = 0.035
	point.height = 0.07
	point.material = tip
	var cap := MeshInstance3D.new()
	cap.mesh = point
	cap.position.y = tall * 0.5 - 0.03
	spike.add_child(cap)
	spike.set_meta("home", at + Vector3.UP * (tall * 0.5))
	spike.set_meta("delay", order * SPIKE_STAGGER + rng.randf_range(0.0, 0.05))
	spike.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0, TAU), rng.randf_range(-0.12, 0.12))
	spike.position = at + Vector3.DOWN * SPIKE_DEPTH
	_effect.add_child(spike)
	_spikes_list.append(spike)
	var mark := MeshInstance3D.new()
	mark.mesh = socket
	mark.position = at + Vector3.UP * 0.012
	_effect.add_child(mark)

func _update_spikes() -> void:
	for spike in _spikes_list:
		var home: Vector3 = spike.get_meta("home")
		var since := _elapsed - float(spike.get_meta("delay"))
		var up := clampf(since / SPIKE_RISE, 0.0, 1.0)
		# Out with a little overshoot (ease out back), then down at the end.
		var rise := 1.0 + 2.2 * pow(up - 1.0, 3.0) + 1.2 * pow(up - 1.0, 2.0) if up > 0.0 else 0.0
		rise *= smoothstep(0.0, SPIKE_SINK, left)
		spike.position = home + Vector3.DOWN * SPIKE_DEPTH * (1.0 - rise)

# --- Every frame ---------------------------------------------------------------

func _process(delta: float) -> void:
	if left <= 0.0:
		return
	left = maxf(left - delta, 0.0)
	_elapsed += delta
	if left <= 0.0:
		stop()
		return
	var strength := smoothstep(0.0, FADE, _elapsed) * smoothstep(0.0, FADE, left)
	if left < FADE:
		for system in _systems:
			if not system.one_shot:
				system.emitting = false
	match kind:
		"rain":
			_update_rain(strength)
		"wind":
			_effect.position.x = sin(_elapsed * 3.0) * direction * 0.6
		"tornado":
			tornado_position = Vector3(sin(_elapsed * 2.0) * 1.25, 0.0,
				direction * lerpf(-half_length, half_length, _elapsed / SECONDS))
			_effect.position = tornado_position
			for funnel in _funnels:
				funnel.scale = Vector3(1.0, strength, 1.0) * lerpf(0.4, 1.0, strength)
		"spikes":
			_update_spikes()

func on_spikes(at: Vector3) -> bool:
	if kind != "spikes" or left <= 0.0 or absf(at.y) > 0.35:
		return false
	var x := absf(at.x)
	var z := absf(at.z)
	return (x >= half_width and x <= half_width + 1.1 and z <= half_length + 1.1)\
		or (z >= half_length and z <= half_length + 1.1 and x <= half_width + 1.1)
