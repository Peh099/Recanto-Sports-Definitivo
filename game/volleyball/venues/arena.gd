extends Node3D
## Volleyball arena for one venue of venue_table.gd: environment, sun, the
## venue scenery (the user's builder scripts), court floor and lines, and the
## net with tape, cord, posts and antennas. The net wobbles on hits
## (net_hit()). Court size and net height come from game/data/volei.json.

const TABLE := preload("res://game/volleyball/venues/venue_table.gd")
const SKY := preload("res://game/volleyball/venues/sky_env_volei.gdshader")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")

## Sky colour presets per TABLE.SKY_* (zenith, horizon, ground, sun, stars).
const SKY_LOOKS := {
	TABLE.SKY_DAY: [Color("#3f7fd6"), Color("#cfe6ff"), Color("#7e8f7a"), Color("#fff2db"), 0.0],
	TABLE.SKY_EVENING: [Color("#5b5aa6"), Color("#ffb788"), Color("#6a5468"), Color("#ffb788"), 0.0],
	TABLE.SKY_NIGHT: [Color("#0b1230"), Color("#2b3f78"), Color("#141a33"), Color("#9ab6ff"), 1.0],
	TABLE.SKY_SUNSET: [Color("#2b3d70"), Color("#eb8a59"), Color("#7a5a55"), Color("#ffd0a0"), 0.0],
}

var venue: Dictionary
var half_width := 4.5
var half_length := 9.0
var net_height := 2.2
var _net_mesh: MeshInstance3D
var _net_material: ShaderMaterial
var _antennas: Array[Node3D] = []
var _wobble := 0.0
var _wobble_x := 0.0
var _wobble_y := 0.5

## Builds venue [param index] (0 = Modo Caos).
func build(index: int) -> void:
	venue = TABLE.venue(index)
	var court: Dictionary = TUNING.get_section("quadra")
	half_width = float(court.meia_largura)
	half_length = float(court.meia_profundidade)
	net_height = float(TUNING.get_section("rede").altura)
	_environment()
	var scenery := Node3D.new()
	scenery.name = "Cenario"
	scenery.set_script(load(venue.builder))
	add_child(scenery)
	_court()
	_net()
	_border()

func _environment() -> void:
	var env := Environment.new()
	if int(venue.sky) == TABLE.SKY_FLAT:
		env.background_mode = Environment.BG_COLOR
		env.background_color = venue.sky_color
	else:
		var look: Array = SKY_LOOKS[int(venue.sky)]
		var material := ShaderMaterial.new()
		material.shader = load("res://game/volleyball/venues/beach_sky.gdshader") if int(venue.sky) == TABLE.SKY_SUNSET else SKY
		material.set_shader_parameter("zenith", look[0])
		material.set_shader_parameter("horizon", look[1])
		material.set_shader_parameter("ground", look[2])
		material.set_shader_parameter("sun_tint", look[3])
		material.set_shader_parameter("stars", look[4])
		var sky := Sky.new()
		sky.sky_material = material
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		env.background_mode = Environment.BG_SKY
		env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = venue.ambient
	env.ambient_light_energy = float(venue.ambient_energy)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = venue.fog
	env.fog_depth_begin = float(venue.fog_begin)
	env.fog_depth_end = float(venue.fog_end)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var quality := get_node_or_null("/root/GameConfig")
	if RenderingServer.get_current_rendering_method() == "forward_plus" and (quality == null or int(quality.shadows) >= 2):
		env.ssao_enabled = true
		env.ssao_radius = 0.28
		env.ssao_intensity = 1.15
		env.ssao_detail = 1.5
		env.ssao_light_affect = 0.12
	if venue.bloom:
		env.glow_enabled = true
		env.glow_intensity = 0.25
		env.glow_strength = 0.65
		env.glow_hdr_threshold = 1.4
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_color = venue.sun_color
	sun.light_energy = float(venue.sun)
	sun.shadow_enabled = quality == null or int(quality.shadows) > 0
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.shadow_normal_bias = 0.8
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.2
	add_child(sun)

func _court() -> void:
	var lines: Color = venue.lines
	_box(Vector3(0, -0.03, 0), Vector3(half_width * 2.0 + 1.2, 0.06, half_length * 2.0 + 1.2), venue.floor)
	var w := 0.05
	for end in [-1.0, 1.0]:
		_box(Vector3(0, 0.002, end * half_length), Vector3(half_width * 2.0 + w, 0.005, w), lines, 0.2)
		_box(Vector3(end * half_width, 0.002, 0), Vector3(w, 0.005, half_length * 2.0 + w), lines, 0.2)
		# Attack line, 3 m from the net.
		_box(Vector3(0, 0.002, end * 3.0), Vector3(half_width * 2.0, 0.005, w * 0.8), lines, 0.2)
	_box(Vector3(0, 0.002, 0), Vector3(half_width * 2.0, 0.005, w), lines, 0.2)

func _net() -> void:
	var span := (half_width + 0.2) * 2.0
	var depth := 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2(span, depth)
	quad.subdivide_width = 40
	quad.subdivide_depth = 6
	_net_material = ShaderMaterial.new()
	_net_material.shader = load("res://game/volleyball/venues/spatial_env_volei_net.gdshader")
	_net_material.set_shader_parameter("mesh_color", Color(0.05, 0.05, 0.08))
	_net_material.set_shader_parameter("span", Vector2(span, depth))
	_net_mesh = MeshInstance3D.new()
	_net_mesh.mesh = quad
	_net_mesh.material_override = _net_material
	_net_mesh.position = Vector3(0, net_height - depth * 0.5, 0)
	_net_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_net_mesh)
	_box(Vector3(0, net_height - 0.035, 0), Vector3(span, 0.07, 0.02), Color(0.96, 0.96, 0.93))
	_box(Vector3(0, net_height - depth, 0), Vector3(span, 0.015, 0.015), Color(0.05, 0.05, 0.08))
	for side in [-1.0, 1.0]:
		_box(Vector3(side * (half_width + 0.55), net_height * 0.5 + 0.05, 0), Vector3(0.11, net_height + 0.1, 0.11), Color(0.82, 0.16, 0.15))
		_box(Vector3(side * (half_width + 0.55), 0.6, 0), Vector3(0.24, 1.2, 0.24), Color(0.82, 0.16, 0.15).darkened(0.25))
		var antenna := Node3D.new()
		antenna.position = Vector3(side * half_width, net_height, 0)
		add_child(antenna)
		for k in 6:
			var stripe := _box(Vector3(0, 0.08 + k * 0.165, 0), Vector3(0.02, 0.165, 0.02), Color.WHITE if k % 2 == 0 else Color(0.85, 0.12, 0.12))
			stripe.reparent(antenna, false)
			stripe.position = Vector3(0, 0.08 + k * 0.165, 0)
		_antennas.append(antenna)

## Invisible walls around the play area (24 × 14 × 32): the ball bounces off.
func _border() -> void:
	var body := StaticBody3D.new()
	body.name = "Borda"
	add_child(body)
	var size := Vector3(24, 14, 32)
	for spec in [[Vector3(size.x * 0.5, 7, 0), Vector3(0.4, 14, size.z)], [Vector3(-size.x * 0.5, 7, 0), Vector3(0.4, 14, size.z)],
			[Vector3(0, 7, size.z * 0.5), Vector3(size.x, 14, 0.4)], [Vector3(0, 7, -size.z * 0.5), Vector3(size.x, 14, 0.4)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec[1]
		shape.shape = box
		shape.position = spec[0]
		body.add_child(shape)

## Net reaction to a ball hit at net-local x/height (spec §9).
func net_hit(hit_x: float, hit_y: float, impact_speed: float) -> void:
	var strength := clampf(impact_speed / 13.0, 0.35, 1.9)
	_wobble = maxf(_wobble, strength)
	_wobble_x = hit_x
	_wobble_y = clampf((hit_y - (net_height - 1.0)) / 1.0, 0.0, 1.0)

## Small shake from a player brushing the net.
func net_brush() -> void:
	_wobble = maxf(_wobble, 0.45)

func _process(delta: float) -> void:
	_wobble *= exp(-1.1 * delta)
	if _net_material != null:
		_net_material.set_shader_parameter("wobble", _wobble)
		_net_material.set_shader_parameter("hit", Vector2(_wobble_x, _wobble_y))
	for antenna in _antennas:
		antenna.rotation.z = sin(Time.get_ticks_msec() * 0.02) * 0.06 * _wobble

func _box(center: Vector3, size: Vector3, tint: Color, glow := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.85
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = glow
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	item.position = center
	add_child(item)
	return item
