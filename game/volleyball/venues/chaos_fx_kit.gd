extends RefCounted
## Building blocks for the Modo Caos events (chaos_hazards.gd,
## chaos_weather.gd): GPU particle systems, lit and unshaded materials and
## shader materials. Pure helpers, no state.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
## The terrace deck (design/gdd/volei-caos.md, Terraço Neon floor).
const DECK := Color(0.22, 0.22, 0.35)
## Particles are drawn wherever they fly over the arena.
const ARENA_AABB := AABB(Vector3(-30, -6, -30), Vector3(60, 30, 60))

## A GPU particle system under [param parent] drawing [param mesh] with
## [param process]; [param one_shot] systems emit once when restarted.
static func particles(parent: Node3D, mesh: Mesh, process: ParticleProcessMaterial, amount: int,
		lifetime: float, one_shot := false) -> GPUParticles3D:
	var system := GPUParticles3D.new()
	system.amount = amount
	system.lifetime = lifetime
	system.one_shot = one_shot
	system.explosiveness = 0.92 if one_shot else 0.0
	system.process_material = process
	system.draw_pass_1 = mesh
	system.local_coords = false
	system.visibility_aabb = ARENA_AABB
	system.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	system.emitting = false
	parent.add_child(system)
	return system

## A particle process emitting from a box of half size [param extents].
static func box_process(extents: Vector3, direction: Vector3, spread: float, speed: Vector2,
		gravity: Vector3, size: Vector2) -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extents
	process.direction = direction
	process.spread = spread
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.gravity = gravity
	process.scale_min = size.x
	process.scale_max = size.y
	return process

## A particle process emitting from a flat ring (radius [param radius]).
static func ring_process(radius: float, inner: float, direction: Vector3, spread: float, speed: Vector2,
		gravity: Vector3, size: Vector2) -> ParticleProcessMaterial:
	var process := box_process(Vector3.ZERO, direction, spread, speed, gravity, size)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_height = 0.05
	process.emission_ring_radius = radius
	process.emission_ring_inner_radius = inner
	return process

## Fades the particles' alpha out over their life (and in, a little).
static func fade(process: ParticleProcessMaterial, tint: Color, fade_in := 0.08) -> void:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(tint, 0.0))
	ramp.set_color(1, Color(tint, 0.0))
	ramp.add_point(fade_in, tint)
	ramp.add_point(0.65, Color(tint, tint.a * 0.7))
	var texture := GradientTexture1D.new()
	texture.gradient = ramp
	process.color_ramp = texture

## Unshaded, vertex-coloured (the particles' colour) and blended.
static func particle_material(tint := Color.WHITE, billboard := BaseMaterial3D.BILLBOARD_DISABLED) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_color = tint
	material.billboard_mode = billboard
	material.billboard_keep_scale = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

## A soft round puff (dust, mist, spray) for particle quads.
static func puff_material(tint: Color) -> StandardMaterial3D:
	var material := particle_material(tint, BaseMaterial3D.BILLBOARD_PARTICLES)
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var falloff := Gradient.new()
	falloff.set_color(0, Color(1, 1, 1, 1))
	falloff.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = falloff
	material.albedo_texture = dot
	return material

## A lit material: [param metal] 0..1, [param rough] 0..1.
static func lit(tint: Color, metal := 0.0, rough := 0.6) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = metal
	material.roughness = rough
	return material

## A shader material of [param shader] with [param params] set.
static func shaded(shader: Shader, params := {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	for key in params:
		material.set_shader_parameter(key, params[key])
	return material

## A quad mesh with [param material], [param size] wide.
static func quad(size: Vector2, material: Material) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh

## A box mesh with [param material].
static func box(size: Vector3, material: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh

## Restarts a one-shot system at [param at] (world).
static func burst(system: GPUParticles3D, at: Vector3) -> void:
	system.global_position = at
	system.restart()
	system.emitting = true
