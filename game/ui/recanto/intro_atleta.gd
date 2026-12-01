extends Control
## The player's own athlete in the opening film, drawn live over it, so the
## opening always shows the look the player has today. The film
## (recanto_sports_intro.ogv) was shot with the athlete only casting its
## shadow; tools/cinema/intro_esportes.gd recorded, for every frame of it,
## the camera, the athlete's place and the pose of each bone of its rig, plus
## the arena scenery near it that may stand in front of it (a pool table, a
## net, a goal) (recanto_sports_intro_atleta.res). Here the player's avatar
## (avatar_look.gd local_look) takes that pose under the same camera, lit by
## each arena's sun, on a transparent view laid exactly over the video.
##
## Two views share one world: the athlete in colour, and a mask (the athlete
## in white, the scenery in black, depth-tested) so the athlete disappears
## where the scenery is in front of it. film_intro.gd sizes this control to
## the video and calls show_frame() as the film plays.

const TRACK := "res://game/ui/boot/films/recanto_sports_intro_atleta.res"
const LOOK := preload("res://game/avatar/avatar_look.gd")
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
## Floats per frame before the bones (intro_esportes.gd HEAD_FLOATS) and per bone.
const HEAD_FLOATS := 25
const BONE_FLOATS := 10
## Render layers: the coloured athlete, and the mask's athlete and scenery.
const LAYER_COLOUR := 1
const LAYER_MASK := 2
## The scenery is pushed this far back (m) along the view, so the soles meet
## the floor without flicker.
const OCCLUDER_BIAS := 0.05
## Around each wrist and fingertip (m) the scenery hides nothing.
const HAND_CLEAR := 0.11
## The bones whose places open the scenery's mask (hands[] in its shader).
const HAND_BONES := ["Hand.L", "Hand.R", "Fingers2.L", "Fingers2.R"]

## The athlete track to play (the film's by default; a tool may point it at
## one sport's track before adding this control).
var track_path := TRACK
var _colour: SubViewport
var _mask: SubViewport
var _picture: TextureRect
var _camera: Camera3D
var _mask_camera: Camera3D
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _environment: Environment
## The athlete in colour and its white twin for the mask, posed together.
var _avatars: Array[Node3D] = []
var _skeletons: Array[Skeleton3D] = []
## Index in each live skeleton of each recorded bone (-1: not in this rig).
var _bone_maps: Array[PackedInt32Array] = []
## Per sport, the scenery nodes that may hide the athlete.
var _occluders: Array = []
## The occluders' material (its hands[] follow the athlete).
var _black: ShaderMaterial
var _data := PackedFloat32Array()
var _stride := 0
var _frames := 0
var _cut := 58
var _lights: Array = []
var _sport_shown := -1

## False when the film has no athlete track (then nothing is drawn).
func ready_to_play() -> bool:
	return _frames > 0 and _skeletons.size() == 2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not ResourceLoader.exists(track_path):
		return
	var track := load(track_path)
	_data = track.get_meta("dados", PackedFloat32Array())
	_stride = int(track.get_meta("passo", 0))
	_frames = int(track.get_meta("quadros", 0))
	_cut = int(track.get_meta("corte", 58))
	_lights = track.get_meta("luzes", [])
	if _stride <= HEAD_FLOATS or _data.size() < _stride * _frames:
		_frames = 0
		return
	var shared := World3D.new()
	_colour = _view(shared)
	_mask = _view(shared)
	var world := WorldEnvironment.new()
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_CLEAR_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = VISUAL.CREAM
	_environment.ambient_light_energy = 0.55
	world.environment = _environment
	_colour.add_child(world)
	_camera = _film_camera(_colour, LAYER_COLOUR)
	_mask_camera = _film_camera(_mask, LAYER_MASK)
	# A still may be framed off-centre (the title card leaves room for the name).
	var shift: Vector2 = track.get_meta("deslocamento", Vector2.ZERO)
	for camera in [_camera, _mask_camera]:
		camera.h_offset = shift.x
		camera.v_offset = shift.y
	# The mask is plain white on black: no tonemapping, no light needed.
	var flat := Environment.new()
	flat.background_mode = Environment.BG_CLEAR_COLOR
	flat.background_color = Color(0, 0, 0, 0)
	flat.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_mask_camera.environment = flat
	_sun = DirectionalLight3D.new()
	_colour.add_child(_sun)
	# A soft fill from the camera side, so the face never sinks into shadow.
	_fill = DirectionalLight3D.new()
	_fill.light_color = VISUAL.LAVENDER
	_fill.light_energy = 0.3
	_colour.add_child(_fill)
	var look := LOOK.local_look()
	var bones: PackedStringArray = track.get_meta("ossos", PackedStringArray())
	for twin in 2:
		var holder := Node3D.new()
		_colour.add_child(holder)
		var avatar := LOOK.attach(holder, look)
		if avatar == null or not avatar.has_meta("motion") or avatar.get_meta("motion").experimental_skeleton == null:
			_frames = 0
			return
		var skeleton: Skeleton3D = avatar.get_meta("motion").experimental_skeleton
		var map := PackedInt32Array()
		for name in bones:
			map.append(skeleton.find_bone(name))
		if HEAD_FLOATS + BONE_FLOATS * map.size() != _stride:
			_frames = 0
			return
		_paint(avatar, twin == 0)
		_avatars.append(avatar)
		_skeletons.append(skeleton)
		_bone_maps.append(map)
	_build_occluders(track.get_meta("oclusores", []))
	_picture = TextureRect.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.texture = _colour.get_texture()
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform sampler2D mask : filter_linear;
void fragment() {
	vec4 colour = texture(TEXTURE, UV);
	COLOR = vec4(colour.rgb, colour.a * texture(mask, UV).r);
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("mask", _mask.get_texture())
	_picture.material = material
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit)
	_fit()

func _view(world: World3D) -> SubViewport:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.world_3d = world
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	return view

func _film_camera(view: SubViewport, layer: int) -> Camera3D:
	var camera := Camera3D.new()
	camera.near = 0.03
	camera.far = 1200.0
	camera.cull_mask = 1 << (layer - 1)
	view.add_child(camera)
	camera.current = true
	return camera

## Both views at the control's size in pixels (the video's).
func _fit() -> void:
	var pixels := Vector2i(maxi(int(size.x), 2), maxi(int(size.y), 2))
	for view in [_colour, _mask]:
		if view != null:
			view.size = pixels

## The colour athlete on its own layer; the twin plain white on the mask's.
func _paint(avatar: Node3D, colour: bool) -> void:
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color.WHITE
	for node in avatar.find_children("*", "VisualInstance3D", true, false):
		var visual := node as VisualInstance3D
		visual.layers = 1 << ((LAYER_COLOUR if colour else LAYER_MASK) - 1)
		if not colour and visual is GeometryInstance3D:
			(visual as GeometryInstance3D).material_override = white
			(visual as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The scenery of each sport, black on the mask, a little behind its place.
## Around the hands (HAND_CLEAR of the wrists and fingertips) it hides
## nothing: a hand resting on the pool cloth or a rail, the fingers dipping
## a little into it, stays in sight; the rest of the body is still hidden
## behind the table.
func _build_occluders(per_sport: Array) -> void:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float bias = %f;
uniform float clear = %f;
uniform vec3 hands[4];
varying vec3 world_at;
void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz += normalize(view.xyz) * bias;
	POSITION = PROJECTION_MATRIX * view;
}
void fragment() {
	for (int i = 0; i < 4; i++) {
		if (distance(world_at, hands[i]) < clear) {
			discard;
		}
	}
	ALBEDO = vec3(0.0);
}""" % [OCCLUDER_BIAS, HAND_CLEAR]
	_black = ShaderMaterial.new()
	var black := _black
	black.shader = shader
	for sport in per_sport:
		var group := Node3D.new()
		group.visible = false
		_colour.add_child(group)
		for piece in (sport as Array):
			var mesh := (piece as Dictionary).get("malha") as Mesh
			if mesh == null:
				continue
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.material_override = black
			node.layers = 1 << (LAYER_MASK - 1)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(node)
			node.global_transform = (piece as Dictionary).get("lugar", Transform3D.IDENTITY)
		_occluders.append(group)

## Poses the athlete on frame [param frame] of the film (30 per second; the
## last frame holds after the film's cuts).
func show_frame(frame: int) -> void:
	if not ready_to_play():
		visible = false
		return
	frame = clampi(frame, 0, _frames - 1)
	_show_sport(mini(frame / maxi(_cut, 1), _lights.size() - 1))
	var at := frame * _stride
	var eye := _transform(at)
	for camera in [_camera, _mask_camera]:
		camera.global_transform = eye
		camera.fov = _data[at + 12]
	var place := _transform(at + 13)
	for avatar in _avatars:
		avatar.global_transform = place
	_fill.look_at_from_position(eye.origin, place.origin + Vector3.UP, Vector3.UP)
	for twin in _skeletons.size():
		var skeleton := _skeletons[twin]
		var bone_at := at + HEAD_FLOATS
		for bone in _bone_maps[twin]:
			if bone >= 0:
				skeleton.set_bone_pose_rotation(bone, Quaternion(_data[bone_at], _data[bone_at + 1], _data[bone_at + 2], _data[bone_at + 3]).normalized())
				skeleton.set_bone_pose_position(bone, Vector3(_data[bone_at + 4], _data[bone_at + 5], _data[bone_at + 6]))
				skeleton.set_bone_pose_scale(bone, Vector3(_data[bone_at + 7], _data[bone_at + 8], _data[bone_at + 9]))
			bone_at += BONE_FLOATS
	# The hands open the scenery's mask where they are this frame.
	if _black != null:
		var skeleton := _skeletons[0]
		var hands := PackedVector3Array()
		for name in HAND_BONES:
			var bone := skeleton.find_bone(name)
			hands.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin if bone >= 0 else Vector3(0, -1000, 0))
		_black.set_shader_parameter("hands", hands)

func _transform(at: int) -> Transform3D:
	return Transform3D(
		Basis(Vector3(_data[at], _data[at + 1], _data[at + 2]), Vector3(_data[at + 3], _data[at + 4], _data[at + 5]),
			Vector3(_data[at + 6], _data[at + 7], _data[at + 8])),
		Vector3(_data[at + 9], _data[at + 10], _data[at + 11]))

## The sun, tonemapping and scenery of sport [param index]'s arena.
func _show_sport(index: int) -> void:
	if index == _sport_shown or index < 0:
		return
	_sport_shown = index
	for sport in _occluders.size():
		_occluders[sport].visible = sport == index
	var light: Dictionary = _lights[index]
	var toward := Vector3(float(light.direcao[0]), float(light.direcao[1]), float(light.direcao[2])).normalized()
	_sun.light_color = Color(String(light.cor))
	_sun.light_energy = float(light.energia)
	_sun.look_at_from_position(Vector3.ZERO, toward, Vector3.UP if absf(toward.y) < 0.98 else Vector3.FORWARD)
	_environment.tonemap_mode = int(light.tom) as Environment.ToneMapper
	_environment.tonemap_exposure = float(light.exposicao)
	_environment.tonemap_white = float(light.branco)
