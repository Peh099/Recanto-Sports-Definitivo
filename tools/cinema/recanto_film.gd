extends CanvasLayer
## CONTRALUZ — a film-only master, independent of gameplay and the old intro.
const ART := preload('res://tools/cinema/film_art.gd')
const LOOK := preload('res://game/avatar/avatar_look.gd')
const MOTION := preload('res://game/avatar/athlete_motion.gd')
const TOUCH := preload('res://game/avatar/volley_touch.gd')
const PROPS := preload('res://game/ui/recanto/sports_props.gd')
const THEME := preload('res://game/ui/recanto/recanto_theme.gd')
const DURATION := 30.0
const CUTS := [0.0,2.2,4.6,6.8,9.6,11.4,13.6,16.8,18.6,21.4,24.0,26.0]
const STILLS := [1.3,3.3,5.6,8.2,10.4,12.4,15.3,17.6,20.1,22.6,24.8,28.0]
var _clock := 0.0
var _still := 0
var _stage: Node3D
var _urban: Node3D
var _garden: Node3D
var _beach: Node3D
var _daylight: DirectionalLight3D
var _environment: Environment
var _camera: Camera3D
var _lens: CameraAttributesPractical
var _viewport: SubViewport
var _surface: Control
var _shade: ColorRect
var _grade: ShaderMaterial
var _title: VBoxContainer
var _actors: Array[Node3D] = []
var _motions: Array[MOTION] = []
var _basket: Node3D
var _tennis: Node3D
var _volley: Node3D
var _racket: Node3D
var _hoop: Node3D
var _tennis_net: Node3D
var _volley_net: Node3D
var _coral: SpotLight3D
var _mint: SpotLight3D
var _lavender: SpotLight3D
var _contact := Vector3.ZERO
var _previous_shot := -1
var _qa_samples := 0
var _qa_min_clearance := INF

func _ready() -> void:
	set_process(false)
	get_window().content_scale_factor = 1.0
	_surface = Control.new()
	add_child(_surface)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var container := SubViewportContainer.new()
	container.stretch = true
	_surface.add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_8X
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_viewport)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	ART.environment(_stage)
	_environment = (_stage.get_child(0) as WorldEnvironment).environment
	_urban = Node3D.new()
	_stage.add_child(_urban)
	ART.court(_urban)
	ART.neighborhood(_urban)
	_garden = preload("res://game/stage/kits/garden_court.tscn").instantiate()
	_stage.add_child(_garden)
	_garden.scale = Vector3(0.48, 0.7, 0.48)
	ART.tennis_surface(_garden)
	_beach = preload("res://game/stage/kits/beach_sunset.tscn").instantiate()
	_stage.add_child(_beach)
	_daylight = DirectionalLight3D.new()
	_daylight.rotation_degrees = Vector3(-32, -35, 0)
	_daylight.light_energy = 0.48
	_daylight.shadow_enabled = true
	_stage.add_child(_daylight)
	_hoop = ART.hoop(_stage)
	_tennis_net = ART.net(_stage,0.9)
	_volley_net = ART.net(_stage,1.65)
	# Neutral softbox exposes the face; colored rims never replace skin color.
	ART.soft_light(_stage,Vector3(-3.0,4.6,4.0),Vector3(0,0.9,0),'#fff0db',3.5,44)
	ART.soft_light(_stage,Vector3(4.0,2.6,3.5),Vector3(0,0.8,0),'#c8daee',1.4,48)
	ART.soft_light(_stage,Vector3(-2,5,-6),Vector3(0,0,-2),'#d5e8ff',3.5,52)
	_coral = ART.soft_light(_stage,Vector3(-3.5,3.2,-2.5),Vector3(0,1,0),'#ff9c79',3.2)
	_mint = ART.soft_light(_stage,Vector3(3.5,3.0,-2.8),Vector3(0,1,0),'#88e4ce',3.2)
	_lavender = ART.soft_light(_stage,Vector3(2.8,4,-3.5),Vector3(0,1,0),'#c3b3f3',3.6)
	_cast()
	_basket = ART.sphere(_stage,0.145,_basket_paint())
	_tennis = ART.sphere(_stage,0.042,_tennis_paint())
	_volley = ART.sphere(_stage,0.16,PROPS.volleyball_material())
	_racket = ART.racket(_stage)
	_camera = Camera3D.new()
	_camera.near = 0.025
	_camera.far = 65
	_stage.add_child(_camera)
	_lens = CameraAttributesPractical.new()
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_near_enabled = true
	_lens.dof_blur_amount = 0.065
	_camera.attributes = _lens
	_camera.make_current()
	_overlay()
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	if '--storyboard-only' in args:
		var folder := args[args.find('--storyboard-only')+1]
		for i in STILLS.size():
			for settle in range(20): _frame(STILLS[i],1.0/30)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(folder.path_join('shot_%02d.png' % i))
		print('CINEMA_STORYBOARD_PASS shots=',STILLS.size(),' samples=',_qa_samples,' min_body_gap=',_qa_min_clearance)
		get_tree().quit()
		return
	_frame(0,1.0/30)
	set_process(true)

func _cast() -> void:
	var looks := [
		{'skin':Color('#a76a48'),'hair_style':13,'hair':Color('#231e21'),'eye_style':7,'mouth':6,'height':0.20,'equipped':{'roupa':'uniform_basket_street','cabeça':'headband'}},
		{'skin':Color('#c58c65'),'hair_style':10,'hair':Color('#352623'),'eye_style':2,'mouth':6,'height':0.15,'equipped':{'roupa':'uniform_tennis_club','cabeça':'visor','pulsos':'wristbands'}},
		{'skin':Color('#89573e'),'hair_style':12,'hair':Color('#242026'),'eye_style':7,'mouth':1,'height':0.28,'equipped':{'roupa':'uniform_volley_night','pulsos':'wristbands_coral'}},
		{'skin':Color('#d3a17b'),'hair_style':16,'hair':Color('#593d2b'),'eye_style':2,'mouth':6,'equipped':{'roupa':'uniform_volley_beach'}}
	]
	for look in looks:
		var actor := Node3D.new()
		_stage.add_child(actor)
		var avatar := LOOK.attach(actor,LOOK.clean(look))
		_actors.append(actor)
		_motions.append(avatar.get_meta('motion'))

func _basket_paint() -> ShaderMaterial:
	var m := PROPS.basketball_material()
	var shader := Shader.new()
	shader.code = m.shader.code.replace('ROUGHNESS = 0.82;', '''
float pebble=sin(UV.x*1100.0)*sin(UV.y*900.0);
ALBEDO *= 0.94 + pebble*0.045;
NORMAL_MAP=vec3(0.5+sin(UV.x*1100.0)*0.085,0.5+cos(UV.y*900.0)*0.085,1.0);
ROUGHNESS=0.76;
''')
	m.shader = shader
	return m

func _tennis_paint() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = '''shader_type spatial; varying vec3 point;
void vertex(){point=normalize(VERTEX);}
void fragment(){
 float seam=abs(point.z-0.52*sin(point.y*3.4));
 float line=1.0-smoothstep(0.018,0.045,seam);
 float fuzz=sin(UV.x*1200.0)*sin(UV.y*1300.0);
 ALBEDO=mix(vec3(0.37,0.49,0.045),vec3(0.82,0.79,0.57),line)*(0.97+fuzz*0.025);
 ROUGHNESS=0.98;
}'''
	var m := ShaderMaterial.new()
	m.shader = shader
	return m

func _overlay() -> void:
	var shader := Shader.new()
	shader.code = '''shader_type canvas_item;
uniform sampler2D film : hint_screen_texture,filter_linear;
uniform float film_time=0.0;
void fragment(){
 vec2 uv=SCREEN_UV;
 vec3 c=texture(film,uv).rgb;
 float edge=smoothstep(0.22,0.82,length((uv-0.5)*vec2(1.05,1.0)));
 float grain=fract(sin(dot(floor(uv/SCREEN_PIXEL_SIZE),vec2(12.9898,78.233))+floor(film_time*30.0))*43758.5453)-0.5;
 c*=1.0-edge*0.32;
 c+=grain*0.004;
 COLOR=vec4(c,1.0);
}'''
	_grade = ShaderMaterial.new()
	_grade.shader = shader
	var grade := ColorRect.new()
	grade.material = _grade
	_surface.add_child(grade)
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for top in [true,false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		_surface.add_child(bar)
		bar.anchor_left = 0
		bar.anchor_right = 1
		bar.anchor_top = 0 if top else 0.88
		bar.anchor_bottom = 0.12 if top else 1
	_title = VBoxContainer.new()
	_surface.add_child(_title)
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_title.offset_left = -650
	_title.offset_right = 650
	_title.offset_top = -155
	_title.offset_bottom = 155
	_title.alignment = BoxContainer.ALIGNMENT_CENTER
	_title.add_theme_constant_override('separation',22)
	var icon := TextureRect.new()
	icon.texture = preload('res://game/logo/recanto_icon.svg')
	icon.custom_minimum_size = Vector2(96,96)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title.add_child(icon)
	var logo := THEME.label('RECANTO SPORTS',106,THEME.CREAM,THEME.DISPLAY)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_color_override('font_shadow_color',Color(0,0,0,0.8))
	logo.add_theme_constant_override('shadow_offset_y',5)
	_title.add_child(logo)
	var line := THEME.label('BASQUETE  ·  TÊNIS  ·  VÔLEI',25,THEME.CREAM,THEME.BODY)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_child(line)
	_shade = ColorRect.new()
	_shade.color = Color.BLACK
	_surface.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(dt: float) -> void:
	_clock += dt
	_frame(_clock,dt)
	var args := OS.get_cmdline_user_args()
	if '--intro-stills' in args and _still < STILLS.size() and _clock >= STILLS[_still]:
		var folder := args[args.find('--intro-stills')+1]
		_still += 1
		_save(folder.path_join('film_%02d.png' % _still))
	if _clock >= DURATION:
		print('CINEMA_RENDER_PASS samples=',_qa_samples,' min_body_gap=',_qa_min_clearance)
		get_tree().quit()

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _pose(i: int, position: Vector3, yaw: float, phase: float, clip := 'idle', grounded := true) -> void:
	_actors[i].show()
	_actors[i].position = position
	_actors[i].rotation.y = yaw
	_motions[i].stretch_limit = 1.0
	_motions[i].head_tilt = 0
	_motions[i].animate(clip,1.0/30,0.6,false,phase,grounded)

func _hand(i: int, side: float, local: Vector3, normal := Vector3.FORWARD) -> void:
	var basis := _actors[i].global_basis
	_motions[i].reach_experimental_arm(side,_actors[i].to_global(local),basis*Vector3(side,-0.6,-0.5),basis*Vector3.UP,basis*normal)

func _racket_grip() -> void:
	var m := _motions[1]
	m.set_hand_wrap(1,Vector2(1.55,0.85))
	var surface: Array = m.palm_surface(1.0)
	var facing: Vector3 = surface[1]
	var fingers: Vector3 = surface[2]
	var thumb := fingers.cross(-facing).normalized()
	var handle := (thumb*0.82+fingers*0.42).normalized()
	var face := handle.cross(facing).normalized()
	_racket.position = (surface[0] as Vector3)+facing*0.022+fingers*0.017
	_racket.basis = Basis(face,handle,face.cross(handle)).scaled(Vector3.ONE*0.85)
	_racket.show()

func _ball_safe(i: int, ball: Node3D, radius: float) -> void:
	ball.position = TOUCH.clear_ball(_motions[i],ball.position,radius+0.02,_actors[i].global_basis.z)
	_qa_samples += 1
	var trunk := TOUCH.trunk(_motions[i])
	var axis := Geometry3D.get_closest_point_to_segment(ball.position,trunk[0],trunk[1])
	var trunk_gap := ball.position.distance_to(axis)-TOUCH.TORSO_RADIUS-radius
	_qa_min_clearance = minf(_qa_min_clearance,minf(TOUCH.head_gap(_motions[i],ball.position)-radius,trunk_gap))

func _frame(t: float, _dt: float) -> void:
	var shot := 0
	for k in CUTS.size():
		if t >= CUTS[k]: shot = k
	var start: float = CUTS[shot]
	var finish: float = CUTS[shot+1] if shot+1 < CUTS.size() else DURATION
	var u := clampf((t-start)/(finish-start),0,1)
	if shot != _previous_shot:
		_previous_shot = shot
		_contact = Vector3.ZERO
	for actor in _actors: actor.hide()
	for prop in [_basket,_tennis,_volley,_racket,_hoop,_tennis_net,_volley_net]: prop.hide()
	_title.modulate.a = 0
	_urban.visible = shot < 5 or shot == 11
	_garden.visible = shot >= 5 and shot <= 7
	_beach.visible = shot >= 8 and shot <= 10
	_daylight.visible = true
	_environment.background_color = Color("#bb7b77") if _beach.visible else Color("#617eaa")
	_daylight.light_color = Color("#ffceaa") if _beach.visible else Color("#f1f3ff")
	_coral.light_energy = 3.2 if shot < 5 else 0.45
	_mint.light_energy = 3.2 if shot in [5,6,7] else 0.45
	_lavender.light_energy = 3.6 if shot in [8,9,10] else 0.4
	var focus := Vector3.ZERO
	var eye := Vector3.ZERO
	var fov := 34.0
	var soft := 0.065
	match shot:
		0: # The player's shoe settles onto the painted line. Texture, weight, silence.
			_pose(0,Vector3.ZERO,0.12,u*0.15)
			_motions[0].apply_basketball_stance(smoothstep(0.15,0.8,u)*0.35,1,0.6)
			var rig := _motions[0].experimental_skeleton
			var foot_id := rig.find_bone('Foot.R')
			rig.set_bone_pose_rotation(foot_id,rig.get_bone_pose_rotation(foot_id)*Quaternion(Vector3.RIGHT,lerpf(-0.14,0,smoothstep(0.1,0.8,u))))
			var foot := rig.to_global(rig.get_bone_global_pose(foot_id).origin)
			focus = foot+Vector3(0,0.005,0.025)
			eye = focus+Vector3(lerpf(0.50,0.25,u),0.12,lerpf(0.85,0.55,u))
			fov = 30
		1: # Macro: palm pushes the pebbled leather down, then receives the rebound.
			_pose(0,Vector3.ZERO,0.12,u*0.2)
			_motions[0].apply_basketball_stance(0.45,1,0.65)
			var bounce := 0.145+sin(u*PI)*0.50
			_hand(0,1,Vector3(0.32,maxf(0.52,bounce+0.15),0.40),Vector3.DOWN)
			_basket.show()
			_basket.position = _actors[0].to_global(Vector3(0.32,bounce,0.40))
			_basket.rotation = Vector3(u*1.3,u*0.45,0.2)
			_ball_safe(0,_basket,0.145)
			focus = _basket.position.lerp(_motions[0].experimental_palm(1).origin,0.28)
			eye = focus+Vector3(0.42,0.035,0.86)
			fov = 31
		2: # Portrait: breath and a small head lift; the eye line finds the hoop.
			_pose(0,Vector3.ZERO,-0.10+u*0.10,u*0.15)
			_motions[0].head_tilt = 0.08*u
			_motions[0].alive = 0.7
			_motions[0].apply_basketball_stance(0.08,0,0.5)
			focus = TOUCH.head_center(_motions[0])+Vector3(0,-0.055,0.05)
			eye = focus+Vector3(lerpf(0.42,0.24,u),0.015,1.35)
			fov = 26
			soft = 0.09
		3: # Low camera, deliberate extension, then a suspended release.
			_hoop.show()
			var lift := sin(smoothstep(0.1,0.85,u)*PI)*0.48
			_pose(0,Vector3(0,lift,0),PI,smoothstep(0.1,0.85,u),'jump_rise',false)
			var release := smoothstep(0.12,0.58,u)
			_hand(0,1,Vector3(0.21,lerpf(1.06,1.50,release),lerpf(0.48,0.59,release)),Vector3.UP)
			_hand(0,-1,Vector3(-0.22,lerpf(1.04,1.40,release),0.51),Vector3.RIGHT)
			_basket.show()
			var held := TOUCH.ball_on_palms(_motions[0],[1.0],Vector3.UP,0.145)
			if u <= 0.58:
				_basket.position = held
				_contact = held
			else:
				if _contact == Vector3.ZERO: _contact = held
				var fly := (u-0.58)/0.42
				_basket.position = _contact.lerp(Vector3(0,2.8,-3.2),fly)+Vector3.UP*sin(fly*PI)*0.65
			_basket.rotation.x = u*3
			_ball_safe(0,_basket,0.145)
			focus = TOUCH.head_center(_motions[0]).lerp(_basket.position,0.28)+Vector3(0,-0.10,0)
			eye = focus+Vector3(lerpf(2.3,1.7,u),-0.65,lerpf(-2.6,-2.3,u))
			fov = 37
			soft = 0.035
		4: # Telephoto detail of the rim, the leather and the woven net.
			_hoop.show()
			_basket.show()
			_basket.position = Vector3(0,lerpf(3.22,2.08,u),-3.2)
			_basket.rotation = Vector3(u*1.5,0.3,u*0.3)
			_hoop.scale.y = 1+sin(u*PI)*0.025
			focus = Vector3(0,2.62,-3.2)
			eye = focus+Vector3(0.75,0.15,1.2)
			fov = 32
		5: # Match cut to a closed racket grip; strings catch the mint edge light.
			_pose(1,Vector3.ZERO,-0.08,u*0.1)
			_hand(1,1,Vector3(0.28,0.89+u*0.08,0.43),Vector3.FORWARD)
			_racket_grip()
			focus = _racket.position+_racket.basis.y*0.12
			eye = focus+Vector3(0.32,0.06,0.78)
			fov = 29
		6: # Serve in controlled slow motion. Toss, reach and full follow-through.
			_tennis_net.show()
			var swing := smoothstep(0.24,0.76,u)
			_pose(1,Vector3(0,sin(u*PI)*0.10,0),PI,u*0.3)
			_hand(1,1,Vector3(0.26,lerpf(0.95,1.45,sin(swing*PI)),lerpf(0.2,0.58,swing)),Vector3.FORWARD)
			_hand(1,-1,Vector3(-0.25,lerpf(1.15,0.75,swing),0.5),Vector3.UP)
			_racket_grip()
			_tennis.show()
			var head := _racket.position+_racket.basis.y*0.46
			if u < 0.57:
				_tennis.position = head+Vector3(0,0.30*(1-u/0.57),-0.035)
			elif u < 0.66:
				_tennis.position = head+Vector3(0,0,-0.045)
			else:
				_tennis.position = head+Vector3(-0.4,0.1,-5)*(u-0.66)
			_ball_safe(1,_tennis,0.042)
			_tennis.rotation.z = u*2
			focus = Vector3(0,1.15,-0.05)
			eye = focus+Vector3(lerpf(2.5,2.0,u),0.16,-2.2)
			fov = 36
			soft = 0.035
		7: # Impact insert: the ball clears the strings, their detail stays legible.
			_pose(1,Vector3.ZERO,0,u*0.05)
			_hand(1,1,Vector3(0.28,1.05,0.43),Vector3.FORWARD)
			_racket_grip()
			var center := _racket.position+_racket.basis.y*0.46
			_tennis.show()
			_tennis.position = center+_racket.basis.z*lerpf(0.045,0.22,u)
			_tennis.rotation.x = u*2
			focus = center
			eye = focus+Vector3(0.18,0.04,0.66)
			fov = 35
			soft = 0.04
		8: # A set, framed from inside the play; hands and ball make the cut.
			_volley_net.show()
			_pose(3,Vector3(-0.45,0,0),-0.12,u*0.12)
			var push := smoothstep(0.12,0.70,u)
			for side in [-1.0,1.0]:
				var wrist := TOUCH.overhead_wrist(_motions[3],_actors[3].global_basis,side,0.14,push*0.08)
				_motions[3].stretch_limit = 1.10
				_motions[3].reach_experimental_arm(side,wrist,Vector3(side,-0.2,0.7),Vector3.UP,Vector3.UP)
			_volley.show()
			var held := TOUCH.ball_on_palms(_motions[3],[-1.0,1.0],Vector3.UP,0.16)
			_volley.position = held+Vector3.UP*pow(maxf(0,u-0.55),1.15)*2.7
			_volley.rotation = Vector3(0,u*1.4,u*0.7)
			_ball_safe(3,_volley,0.16)
			focus = held+Vector3(0,-0.15,0)
			eye = focus+Vector3(lerpf(-1.1,-0.75,u),-0.20,2.25)
			fov = 34
		9: # Spike: side-on silhouette, open hand above the ball, down through contact.
			_volley_net.show()
			var jump := sin(lerpf(0.4,2.6,u))*0.58
			_pose(2,Vector3(0,jump,0),PI,0.25+u*0.45,'jump_rise',false)
			var stroke := smoothstep(0.36,0.84,u)
			_motions[2].stretch_limit = 1.10
			var wrist := TOUCH.overhead_wrist(_motions[2],_actors[2].global_basis,1,0.26,0.10-stroke*0.32)
			_motions[2].reach_experimental_arm(1,wrist,Vector3(0.6,-0.1,0.5),Vector3.DOWN,Vector3.DOWN)
			_hand(2,-1,Vector3(-0.32,0.98,0.35))
			_volley.show()
			var hand := TOUCH.palms(_motions[2],[1.0])
			var hit := hand+Vector3(0,-0.17,-0.10)
			_volley.position = hit+Vector3(0,-0.25,-1)*maxf(0,u-0.60)*4.8
			_volley.rotation = Vector3(u*3.2,u*0.9,0)
			_ball_safe(2,_volley,0.16)
			focus = Vector3(0,1.55,-0.12)
			eye = focus+Vector3(lerpf(2.6,2.1,u),-0.18,-1.2)
			fov = 36
			soft = 0.025
		10: # Suspended ball against the floodlights. A breath before the identity.
			_volley.show()
			_volley.position = Vector3(0,1.3,-0.4)
			_volley.rotation = Vector3(u*0.9,u*1.5,0.2)
			focus = _volley.position
			eye = focus+Vector3(0.40-u*0.20,0.05,1.10)
			fov = 29
			soft = 0.09
		11: # Brand reveal on the empty real set; no character line-up.
			focus = Vector3(0,1.0,-4.2)
			eye = Vector3(lerpf(0.8,1.5,u),2.4,6.8)
			fov = 39
			_title.modulate.a = smoothstep(0.02,0.30,u)
			soft = 0.10
	for i in _actors.size():
		if _actors[i].visible: TOUCH.keep_arms_out(_motions[i],_actors[i].global_basis)
	if t < 1.0:
		focus = Vector3(0, 0.2, -3.8)
		eye = Vector3(lerpf(6.0, 4.2, t), 3.9, 8.8)
		fov = 51.0
		soft = 0.0
	_camera.fov = fov
	_camera.look_at_from_position(eye,focus)
	var distance := eye.distance_to(focus)
	_lens.dof_blur_far_distance = distance+0.18
	_lens.dof_blur_far_transition = maxf(0.35,distance*0.6)
	_lens.dof_blur_near_distance = maxf(0.05,distance-0.16)
	_lens.dof_blur_near_transition = 0.25
	_lens.dof_blur_amount = soft
	_grade.set_shader_parameter('film_time',t)
	_shade.color.a = 1-smoothstep(0,0.65,t)
	if shot in [2,5,8,11]: _shade.color.a = maxf(_shade.color.a,(1-smoothstep(0,0.15,t-start))*0.4)
	if shot == 11: _shade.color.a = maxf(_shade.color.a,smoothstep(29.2,30,t))
