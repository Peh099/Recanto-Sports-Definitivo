extends SceneTree
## Renders the title card background of the opening
## (game/ui/boot/films/recanto_intro_final.png) with the game's own athlete,
## so the hands, uniform and set stay sharp at any resolution.
##
## Reuses the beach spike of recanto_film.gd (shot 9) without changing it, and
## replaces only what the card needs: a sunset sky with the sun low behind
## the athlete (no fog), a warm rim light from the sun, the navy and yellow
## kit of the opening film and a side-on camera that leaves the left 43% of
## the frame for the title drawn by game/ui/recanto/film_intro.gd.
## Only the 3D render is saved: no letterbox, grain or film title.
##
##   godot --path . --resolution 1280x720 -s res://tools/cinema/titulo_still.gd -- <pasta> [opções]
##
## Opções (key=value, repeatable "view" renders several framings):
##   size=3840x2160   output size (default 3840x2160)
##   u=0.42           progress inside the spike shot, 0..1
##   view=az,dist,h,shift
##       az    camera azimuth around the athlete, degrees (0 = the film's side)
##       dist  distance to the athlete, metres
##       h     camera height relative to the chest, metres (negative looks up)
##       shift horizontal offset of the view, metres (negative = athlete to the right)

const FILM := "res://tools/cinema/recanto_film.tscn"
const LOOK := "res://game/avatar/avatar_look.gd"
const SPIKE := 9
const SPIKER := 2
const CHEST := Vector3(0, 1.55, -0.12)
## The opening film's athlete: navy and yellow kit, turquoise wristbands.
const KIT := {"skin": Color("#a8704f"), "hair_style": 12, "hair": Color("#1d1a1d"), "eye_style": 7,
	"mouth": 1, "height": 0.2, "equipped": {"roupa": "uniform_basket_street", "pulsos": "wristbands"}}
const SKY := """
shader_type sky;
uniform vec3 sun_dir = vec3(0.0, 0.08, -1.0);
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
void sky() {
	float h = EYEDIR.y;
	vec3 horizon = lin(vec3(0.96, 0.56, 0.33));
	vec3 mid = lin(vec3(0.70, 0.40, 0.44));
	vec3 top = lin(vec3(0.27, 0.20, 0.40));
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.12, h));
	c = mix(c, top, smoothstep(0.12, 0.45, h));
	vec3 s = normalize(sun_dir);
	float d = distance(EYEDIR, s);
	c += lin(vec3(1.0, 0.70, 0.40)) * smoothstep(0.6, 0.0, d) * 0.45;
	c = mix(c, lin(vec3(1.0, 0.93, 0.55)) * 1.5, smoothstep(0.098, 0.09, d));
	if (h < 0.0) { c = horizon * 0.7; }
	COLOR = c;
}
"""

var _film: Node
var _camera: Camera3D
var _sun_material: ShaderMaterial
var _rim: DirectionalLight3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else OS.get_environment("TEMP")
	var size := Vector2i(3840, 2160)
	var u := 0.42
	var views: Array = []
	for i in range(1, args.size()):
		var pair := String(args[i]).split("=")
		match pair[0]:
			"size":
				var wh := pair[1].split("x")
				size = Vector2i(int(wh[0]), int(wh[1]))
			"u":
				u = float(pair[1])
			"view":
				views.append(Array(pair[1].split(",")).map(func(v): return float(v)))
	if views.is_empty():
		views = [[0.0, 3.6, -0.35, -0.9]]
	_film = load(FILM).instantiate()
	root.add_child(_film)
	for i in 3:
		await process_frame
	_film.set_process(false)
	var viewport: SubViewport = _film.get("_viewport")
	(viewport.get_parent() as SubViewportContainer).stretch = false
	viewport.size = size
	_camera = _film.get("_camera")
	_dress()
	_sunset()
	if "atleta" in args:
		await _athlete_card(views[0], u)
		quit()
		return
	var cuts: Array = _film.get_script().get_script_constant_map()["CUTS"]
	var t := lerpf(float(cuts[SPIKE]), float(cuts[SPIKE + 1]), u)
	for view in views:
		for settle in 20:
			_film.call("_frame", t, 1.0 / 30.0)
			if "golpe" in args:
				_downward_spike()
			else:
				_right_handed_spike(u)
		_frame_card(view)
		for i in 3:
			await RenderingServer.frame_post_draw
		var path := folder.path_join("titulo_%d_%d_%d_%d.png" % [view[0], roundi(view[1] * 10), roundi(view[2] * 100), roundi(view[3] * 100)])
		viewport.get_texture().get_image().save_png(path)
		print("TITULO_STILL ", path)
	quit()

## The game's title card (game/ui/recanto/film_intro.gd), shown with the
## player's own look: PLATE is the beach set rendered with the spiker only
## casting its shadow, and ATHLETE_TRACK one frame of the camera (with its
## framing offsets), the spiker's place and the pose of each bone, and the
## warm rim light. game/ui/recanto/intro_atleta.gd draws the player's
## avatar in that pose over the plate.
const PLATE := "res://game/ui/boot/films/recanto_intro_final.png"
const ATHLETE_TRACK := "res://game/ui/boot/films/recanto_intro_final_atleta.res"
const PLATE_SIZE := Vector2i(2560, 1440)

func _athlete_card(view: Array, u: float) -> void:
	var cuts: Array = _film.get_script().get_script_constant_map()["CUTS"]
	var t := lerpf(float(cuts[SPIKE]), float(cuts[SPIKE + 1]), u)
	for settle in 20:
		_film.call("_frame", t, 1.0 / 30.0)
		_downward_spike()
	_frame_card(view)
	var actor: Node3D = (_film.get("_actors") as Array)[SPIKER]
	var avatar: Node3D
	for child in actor.get_children():
		if child.has_meta("motion"):
			avatar = child
	var skeleton: Skeleton3D = avatar.get_meta("motion").experimental_skeleton
	for mesh in avatar.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var data := PackedFloat32Array()
	for transform in [_camera.global_transform]:
		_put(data, transform)
	data.append(_camera.fov)
	_put(data, avatar.global_transform)
	var bones := PackedStringArray()
	for bone in skeleton.get_bone_count():
		bones.append(skeleton.get_bone_name(bone))
		var turn := skeleton.get_bone_pose_rotation(bone)
		var at := skeleton.get_bone_pose_position(bone)
		var size := skeleton.get_bone_pose_scale(bone)
		data.append_array([turn.x, turn.y, turn.z, turn.w, at.x, at.y, at.z, size.x, size.y, size.z])
	var facing := -_rim.global_basis.z
	var env: Environment = _film.get("_environment")
	var light := {"direcao": [facing.x, facing.y, facing.z], "cor": _rim.light_color.to_html(false),
		"energia": _rim.light_energy, "tom": int(env.tonemap_mode), "exposicao": env.tonemap_exposure,
		"branco": env.tonemap_white}
	for i in 3:
		await RenderingServer.frame_post_draw
	var viewport: SubViewport = _film.get("_viewport")
	var image := viewport.get_texture().get_image()
	image.resize(PLATE_SIZE.x, PLATE_SIZE.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(ProjectSettings.globalize_path(PLATE))
	var track := Resource.new()
	track.set_meta("ossos", bones)
	track.set_meta("passo", data.size())
	track.set_meta("quadros", 1)
	track.set_meta("corte", 1)
	track.set_meta("dados", data)
	track.set_meta("luzes", [light])
	track.set_meta("oclusores", [[]])
	track.set_meta("deslocamento", Vector2(_camera.h_offset, _camera.v_offset))
	ResourceSaver.save(track, ATHLETE_TRACK, ResourceSaver.FLAG_COMPRESS)
	print("TITULO_ATLETA ", PLATE, " ", ATHLETE_TRACK)

## The title card's spike, readable at a glance: the RIGHT arm high and
## reaching forward, the open palm over the top of the ball driving it
## down, the ball just under and ahead of the hand, the left arm pulled
## down. (Model side -1 is this athlete's right; see _right_handed_spike.)
## Where the hitting wrist goes, from the head's centre in the athlete's
## space (right, up, front; m), and where the ball is from the palm: below
## it and a little ahead, on its way down.
const STRIKE_WRIST := Vector3(-0.14, 0.42, 0.46)
const STRIKE_BALL := Vector3(0.0, -0.15, 0.14)

func _downward_spike() -> void:
	var touch: GDScript = load("res://game/avatar/volley_touch.gd")
	var actor: Node3D = (_film.get("_actors") as Array)[SPIKER]
	var motion = (_film.get("_motions") as Array)[SPIKER]
	var basis := actor.global_basis
	motion.stretch_limit = 1.10
	motion.measured_palm = true
	var palm_dir := (basis * Vector3(0.0, -1.0, 0.25)).normalized()
	var fingers := (basis * Vector3(0.0, -0.25, 1.0)).normalized()
	var wrist: Vector3 = touch.head_center(motion) + basis * STRIKE_WRIST
	motion.reach_experimental_arm(-1, wrist, basis * Vector3(-0.6, -0.1, 0.5), fingers, palm_dir)
	_film.call("_hand", SPIKER, 1.0, Vector3(0.34, 0.55, -0.05))
	touch.keep_arms_out(motion, basis)
	var volley: Node3D = _film.get("_volley")
	var hand: Vector3 = touch.palms(motion, [-1.0])
	volley.position = hand + basis * STRIKE_BALL

static func _put(data: PackedFloat32Array, t: Transform3D) -> void:
	for axis in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
		data.append_array([axis.x, axis.y, axis.z])

## The film's spike (recanto_film.gd shot 9) hits with model side +1, the
## LEFT hand of this athlete model. The card re-poses it right-handed: the same
## swing on side -1 (offsets mirrored in the athlete's own space), the free
## hand on side +1, and the ball under the right palm.
func _right_handed_spike(u: float) -> void:
	var touch: GDScript = load("res://game/avatar/volley_touch.gd")
	var actor: Node3D = (_film.get("_actors") as Array)[SPIKER]
	var motion = (_film.get("_motions") as Array)[SPIKER]
	var basis := actor.global_basis
	var mirror := func(world: Vector3) -> Vector3:
		var local := basis.inverse() * world
		return basis * Vector3(-local.x, local.y, local.z)
	var stroke := smoothstep(0.36, 0.84, u)
	motion.stretch_limit = 1.10
	motion.measured_palm = true
	var wrist: Vector3 = touch.overhead_wrist(motion, basis, -1, 0.26, 0.10 - stroke * 0.32)
	motion.reach_experimental_arm(-1, wrist, mirror.call(Vector3(0.6, -0.1, 0.5)), Vector3.DOWN, Vector3.DOWN)
	_film.call("_hand", SPIKER, 1.0, Vector3(0.32, 0.98, 0.35))
	var volley: Node3D = _film.get("_volley")
	var hand: Vector3 = touch.palms(motion, [-1.0])
	var hit: Vector3 = hand + mirror.call(Vector3(0, -0.17, -0.10))
	volley.position = hit + mirror.call(Vector3(0, -0.25, -1)) * maxf(0, u - 0.60) * 4.8
	touch.keep_arms_out(motion, basis)

## Dresses the spiker like the athlete of the opening film.
func _dress() -> void:
	var look: GDScript = load(LOOK)
	var actor: Node3D = (_film.get("_actors") as Array)[SPIKER]
	for child in actor.get_children():
		if child.has_meta("motion"):
			look.apply(child, look.clean(KIT))

## Sunset sky, no fog, warm sun light from behind the athlete.
func _sunset() -> void:
	var env: Environment = _film.get("_environment")
	var shader := Shader.new()
	shader.code = SKY
	_sun_material = ShaderMaterial.new()
	_sun_material.shader = shader
	var sky := Sky.new()
	sky.sky_material = _sun_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.5
	env.tonemap_exposure = 0.8
	env.glow_intensity = 0.35
	_rim = DirectionalLight3D.new()
	_rim.light_color = Color("#ffb877")
	_rim.light_energy = 1.6
	_rim.shadow_enabled = true
	(_film.get("_stage") as Node3D).add_child(_rim)

func _frame_card(view: Array) -> void:
	# The film's camera for this shot looks from +x; rotate around the athlete.
	var base := Vector3(2.6, -0.18, -1.2).normalized()
	var dir := base.rotated(Vector3.UP, deg_to_rad(view[0]))
	dir.y = 0.0
	dir = dir.normalized()
	var eye := CHEST + dir * float(view[1]) + Vector3.UP * float(view[2])
	_camera.fov = 38.0
	_camera.look_at_from_position(eye, CHEST + Vector3.UP * 0.05)
	_camera.h_offset = float(view[3])
	_camera.v_offset = -0.18
	# Sun low behind the athlete, a little right of them in the frame.
	var away := (-dir).rotated(Vector3.UP, deg_to_rad(-14.0))
	var sun := (away + Vector3.UP * 0.05).normalized()
	_sun_material.set_shader_parameter("sun_dir", sun)
	_rim.look_at_from_position(Vector3.ZERO, -sun)
	var lens: CameraAttributesPractical = _film.get("_lens")
	var distance := float(view[1])
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = distance + 1.2
	lens.dof_blur_far_transition = distance * 1.5
	lens.dof_blur_near_enabled = false
	lens.dof_blur_amount = 0.04
