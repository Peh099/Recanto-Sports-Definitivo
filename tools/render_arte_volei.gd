extends SceneTree
## Renders the volleyball sport card's art in the composition of
## basquete.png and tenis.png: a chibi athlete big in the foreground in the
## middle of the action (a spike at the top of the jump, the ball by the
## hand), a second one behind, the net and the Praia do Pôr do Sol at sunset
## in the background, a low camera. Same size as those (1672 x 941).
## Needs a window (GPU):
##
##   tools/rodar_oculto.sh tools/render_arte_volei.gd [saida.png] [fase]

const ARENA := preload("res://game/volleyball/venues/arena.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const SIZE := Vector2i(1672, 941)
const BEACH := 4
const SETTLE := 45
## Exposure of the grade (the sand washes out at 1).
const EXPOSURE := 0.78
## The spike's arms (athlete space, m): the hitting hand cocked back over the
## head, the other reaching up at the ball, and the ball just ahead of it.
const HIT_HAND := Vector3(0.2, 1.22, -0.1)
const AIM_HAND := Vector3(-0.2, 1.12, 0.26)
const BALL_AT := Vector3(-0.24, 1.36, 0.36)
## Sunset sky for the card: zenith, horizon and the sun's tint.
const SKY_ZENITH := Color("#3b2c6e")
const SKY_HORIZON := Color("#ff8a4c")
const SKY_SUN := Color("#ffd27a")
## A sunset gradient with a low sun glow and soft cloud bands (the card's sky).
const SKY_CODE := """shader_type sky;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 sun_tint : source_color;
void sky() {
	float height = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, zenith, smoothstep(0.0, 0.55, height));
	vec3 sun = normalize(vec3(-0.6, 0.08, -1.0));
	float toward = max(dot(EYEDIR, sun), 0.0);
	color += sun_tint * (pow(toward, 12.0) * 0.6 + smoothstep(0.9994, 0.9998, toward));
	float bands = smoothstep(0.55, 0.95, sin(EYEDIR.x * 9.0 + height * 40.0)) * smoothstep(0.05, 0.12, height) * (1.0 - smoothstep(0.18, 0.32, height));
	COLOR = mix(color, vec3(1.0, 0.62, 0.55), bands * 0.35);
}"""
## Athletes: look, place, facing (yaw, 0 = toward +z), clip, its phase, lift.
const CAST := [
	{"look": {"skin": Color("#6e4330"), "hair_style": 14, "hair": Color("#17171f"), "height": 0.3,
		"shirt": Color("#f08a4b"), "equipped": {"roupa": "uniform_volley_beach", "cabeça": "headband", "joelhos": "pads"}},
		"at": Vector3(0.35, 0, 2.6), "yaw": 0.55, "clip": "spike", "phase": 0.38, "lift": 0.75},
	{"look": {"skin": Color("#d59a6d"), "hair_style": 10, "hair": Color("#5a2f19"), "height": 0.0,
		"equipped": {"roupa": "uniform_volley_night", "cabeça": "visor", "joelhos": "pads_white"}},
		"at": Vector3(-0.75, 0, 3.15), "yaw": 0.6, "clip": "recieve", "phase": 0.5, "lift": 0.0},
	{"look": {"skin": Color("#9c6a4c"), "hair_style": 4, "hair": Color("#1b1b24"), "height": 0.5,
		"equipped": {"roupa": "uniform_volley_night", "joelhos": "pads"}},
		"at": Vector3(1.2, 0, -0.9), "yaw": 3.3, "clip": "block", "phase": 0.5, "lift": 0.55},
]

var _out := "res://game/ui/recanto/volei.png"
var _frames := 0
var _viewport: SubViewport
var _athletes: Array[Node3D] = []
var _motions: Array = []
var _ball: MeshInstance3D

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_8X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	var arena := ARENA.new()
	_viewport.add_child(arena)
	arena.build(BEACH)
	# The cards' grade: richer color, a soft glow, no fog over the sky.
	for node in arena.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (node as WorldEnvironment).environment
		env.fog_enabled = false
		env.glow_enabled = true
		env.glow_intensity = 0.8
		env.glow_bloom = 0.12
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.35
		env.adjustment_contrast = 1.15
		env.tonemap_exposure = EXPOSURE
		var sky_shader := Shader.new()
		sky_shader.code = SKY_CODE
		var sky_material := ShaderMaterial.new()
		sky_material.shader = sky_shader
		sky_material.set_shader_parameter("zenith", SKY_ZENITH)
		sky_material.set_shader_parameter("horizon", SKY_HORIZON)
		sky_material.set_shader_parameter("sun_tint", SKY_SUN)
		env.sky = Sky.new()
		env.sky.sky_material = sky_material
		env.background_mode = Environment.BG_SKY
	var look := load("res://game/avatar/avatar_look.gd")
	for entry in CAST:
		var spot := Node3D.new()
		_viewport.add_child(spot)
		spot.position = entry.at + Vector3(0, entry.lift, 0)
		spot.rotation.y = entry.yaw
		var avatar: Node3D = look.attach(spot, look.clean(entry.look))
		_athletes.append(spot)
		_motions.append(avatar.get_meta("motion") if avatar != null else null)
	_ball = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.21
	sphere.height = 0.42
	_ball.mesh = sphere
	_ball.material_override = PROPS.volleyball_material()
	_viewport.add_child(_ball)
	# Warm low sun from behind (a rim on the athletes) and a soft fill.
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-14, 200, 0)
	rim.light_color = Color("#ffae6b")
	rim.light_energy = 2.2
	_viewport.add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.8, 1.6, 5.4)
	fill.omni_range = 5.0
	fill.light_color = Color("#ffd9c0")
	fill.light_energy = 1.2
	_viewport.add_child(fill)
	var camera := Camera3D.new()
	camera.fov = 40.0
	_viewport.add_child(camera)
	# Low in the sand in front of the spiker, looking up past him at the net.
	camera.look_at_from_position(Vector3(1.45, 0.42, 5.1), Vector3(0.0, 1.55, 2.2))
	camera.current = true

func _process(delta: float) -> bool:
	_frames += 1
	for i in _athletes.size():
		var motion = _motions[i]
		if motion != null:
			motion.animate(CAST[i].clip, delta, 1.0, false, CAST[i].phase, CAST[i].lift <= 0.0)
	# The ball just above and ahead of the spiker's raised hand.
	var spiker := _athletes[0]
	_ball.global_position = spiker.to_global(BALL_AT)
	var motion = _motions[0]
	if motion != null:
		var basis: Basis = spiker.global_basis
		motion.reach_experimental_arm(1.0, spiker.to_global(HIT_HAND), basis * Vector3(0.6, -0.2, -0.8), basis * Vector3.UP, basis * Vector3.FORWARD)
		motion.reach_experimental_arm(-1.0, spiker.to_global(AIM_HAND), basis * Vector3(-0.6, -0.5, 0.3), basis * Vector3.UP, basis * Vector3.BACK)
	_ball.rotation = Vector3(0.5, 0.8, 0.2)
	if _frames == SETTLE:
		var image := _viewport.get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out)
		print("render_arte_volei: %s" % _out)
		quit(0)
		return true
	return false
