extends "res://game/ui/recanto/abertura.gd"
## Offline cinematic master. No match, input, HUD or gameplay simulation.
const ARRIVAL := 6.4
const DURATION := 16.8 + ARRIVAL
var _arrival_stage: Node3D
var _arriving := true
var _film_time := 0.0
var _shot := -1
var _voice_started := false
var _music: AudioStreamPlayer
var _still_index := 0
const STILLS := [0.9, 3.6, 7.8, 11.3, 15.0, 17.9, 21.0]

func _ready() -> void:
	set_process(false)
	get_window().content_scale_factor = 1.0
	_build_ui()
	_build_stage()
	_build_arrival_court()
	for node in _camera.get_parent().get_children():
		if node is OmniLight3D: node.light_energy *= 0.4
		if node is DirectionalLight3D: node.light_energy = 1.0
		if node is MeshInstance3D and node.mesh is PlaneMesh:
			node.material_override.albedo_color = VISUAL.NIGHT.lightened(0.035)
		if node is WorldEnvironment:
			node.environment.ambient_light_color = Color("#cbd3e2")
			node.environment.ambient_light_energy = 0.6
	_viewport.msaa_3d = Viewport.MSAA_8X
	for control in [_press, _left_word, _right_word, _center_word, _curtain]: control.hide()
	_overlay.bars = 0.085
	_backdrop.fields = 0.0
	_caption.add_theme_font_size_override("font_size", 46)
	_caption.add_theme_constant_override("outline_size", 0)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_caption.position = Vector2(100, 870)
	_caption.size = Vector2(900, 100)
	_brand.position.y = 150
	_brand.modulate.a = 0
	for child in _brand.get_children():
		if child is Label:
			child.add_theme_constant_override("shadow_offset_x", 2)
			child.add_theme_constant_override("shadow_offset_y", 3)
	_music = AudioStreamPlayer.new()
	_music.stream = preload("res://game/audio/musica/vestiario_beat.ogg")
	_music.volume_db = -20
	add_child(_music)
	# Deterministic first frame, including movie writer mode.
	_frame(0.0, 0.0)
	await get_tree().process_frame
	_music.play()
	set_process(true)

func _process(delta: float) -> void:
	_film_time += delta
	_frame(_film_time, delta)
	if not _voice_started and _film_time >= 11.6 + ARRIVAL:
		_voice_started = true
		_play_logo_cue()
	if _film_time > 11.3 + ARRIVAL:
		_music.volume_db = lerpf(-20, -34, smoothstep(11.3 + ARRIVAL, 12.3 + ARRIVAL, _film_time))
	var args := OS.get_cmdline_user_args()
	if "--intro-stills" in args and _still_index < STILLS.size() and _film_time >= STILLS[_still_index]:
		var destination := args[args.find("--intro-stills") + 1]
		_still_index += 1
		_save_still(destination.path_join("shot_%02d.png" % _still_index))
	if _film_time >= DURATION:
		get_tree().quit()

func _save_still(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _frame(t: float, dt: float) -> void:
	if t < ARRIVAL:
		_arrival_frame(t, dt)
		return
	if _arriving:
		_arriving = false
		_arrival_stage.hide()
		for i in _cast.size():
			_cast[i].position = Vector3(CAST[i].x, 0.0, CAST[i].z)
			_cast[i].rotation.y = -signf(CAST[i].x) * 0.22 if CAST[i].x != 0 else 0.0
	_sports_frame(t - ARRIVAL, dt)

func _sports_frame(t: float, dt: float) -> void:
	var shot := 0 if t < 3.5 else 1 if t < 6.8 else 2 if t < 10.2 else 3 if t < 12.3 else 4
	var start: float = [0.0,3.5,6.8,10.2,12.3][shot]
	var length: float = [3.5,3.3,3.4,2.1,4.5][shot]
	var u := clampf((t-start)/length,0,1)
	if shot != _shot:
		_shot = shot
		_shot_from = _dribble_ball.global_position
		_volley_from = _volleyball.global_position
		_toss_from = _racket_ball.global_position
		_set_from = Vector3.INF
		_spike_from = Vector3.INF
		_volley_last = -1
	for i in _cast.size():
		_cast[i].visible = shot == 4 or (i < 3 if shot in [0,3] else i >= 3 and i < 6 if shot == 1 else i >= 6)
		if _rackets[i] != null: _rackets[i].visible = _cast[i].visible
	action = shot in [2,3]
	_logo_shown = false
	var ct := lerpf(3.20,4.43,u) if shot == 2 else lerpf(3.20,4.35,u)
	var animation_time := t*0.42 if shot == 0 else 0.35+u*1.25
	_pose_cast(animation_time,ct if action else -1.0,dt,0.0)
	if action:
		_action_balls(ct)
	else:
		_tennis_balls(animation_time, int(animation_time/BEAT))
	_basketball.hide()
	_tennis_ball.hide()
	_dribble_ball.visible = shot in [0,3]
	_racket_ball.visible = shot == 1
	_volleyball.visible = shot == 2
	var eye: Vector3
	var focus: Vector3
	_camera.fov = 35
	match shot:
		0:
			var base := _cast[0].position
			focus = base + Vector3(0,lerpf(0.50,1.02,smoothstep(0.1,0.9,u)),0)
			eye = base + Vector3(lerpf(1.25,0.65,u),0.95,lerpf(2.5,2.8,u))
		1:
			focus = _cast[3].position + Vector3(0,1.13,0)
			eye = focus + Vector3(lerpf(-1.5,-0.7,u),0.15,lerpf(3.2,2.7,u))
		2:
			focus = _cast[8].position + Vector3(0,1.20,0)
			focus = focus.lerp(_volleyball.position, 0.4)
			eye = focus + Vector3(lerpf(1.7,0.8,u),0.1,3.8)
		3:
			focus = _cast[0].position.lerp(HOOP,smoothstep(0.2,0.95,u)) + Vector3.UP*0.35
			focus = focus.lerp(_dribble_ball.position, 0.45)
			eye = focus + Vector3(1.5,0.15,3.9)
		4:
			focus = Vector3(0,0.88,-0.8)
			eye = Vector3(lerpf(-0.25,0.25,u),1.5,11.4)
	_camera.look_at_from_position(eye,focus)
	_caption.text = ["01  /  BASQUETE", "02  /  TÊNIS", "03  /  VÔLEI", "", ""][shot]
	_caption.modulate = Color([VISUAL.CORAL,VISUAL.MINT,VISUAL.LAVENDER,VISUAL.CREAM,VISUAL.CREAM][shot],smoothstep(0.10,0.24,u)*(1-smoothstep(0.72,0.95,u)))
	_brand.modulate.a = smoothstep(12.3,13.1,t)
	_overlay.dip = 1-smoothstep(0.0,0.6,t)
	if shot > 0 and shot < 4: _overlay.dip = maxf(_overlay.dip,(1-smoothstep(0,0.14,t-start))*0.85)
	_overlay.queue_redraw()
	_backdrop.queue_redraw()

func _input(_event: InputEvent) -> void:
	pass

func _build_arrival_court() -> void:
	_arrival_stage = Node3D.new()
	_camera.get_parent().add_child(_arrival_stage)
	var floor := PlaneMesh.new()
	floor.size = Vector2(16, 20)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#28364a")
	paint.roughness = 0.85
	_part(_arrival_stage, floor, Vector3(0,-0.015,4),paint)
	var line := StandardMaterial3D.new()
	line.albedo_color = VISUAL.CREAM.darkened(0.15)
	for z in [-3.5,3.0,9.5]:
		var stripe := BoxMesh.new()
		stripe.size = Vector3(13,0.01,0.035)
		_part(_arrival_stage,stripe,Vector3(0,0.012,z),line)
	for x in [-6.5,6.5]:
		var stripe := BoxMesh.new()
		stripe.size = Vector3(0.035,0.01,13)
		_part(_arrival_stage,stripe,Vector3(x,0.012,3),line)
	var circle := TorusMesh.new()
	circle.inner_radius = 1.65
	circle.outer_radius = 1.68
	circle.rings = 64
	circle.ring_segments = 8
	_part(_arrival_stage,circle,Vector3(0,0.025,3),line)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = VISUAL.MINT.darkened(0.6)
	for x in [-4.3,4.3]:
		var post := BoxMesh.new()
		post.size = Vector3(0.10,3.0,0.10)
		_part(_arrival_stage,post,Vector3(x,1.5,8.5),metal)
	var beam := BoxMesh.new()
	beam.size = Vector3(8.7,0.10,0.12)
	_part(_arrival_stage,beam,Vector3(0,3.0,8.5),metal)
	var sign := Label3D.new()
	sign.text = "QUADRA DO RECANTO"
	sign.font = VISUAL.DISPLAY
	sign.font_size = 96
	sign.pixel_size = 0.004
	sign.modulate = VISUAL.CREAM
	sign.outline_modulate = VISUAL.NIGHT
	sign.position = Vector3(0,3.3,8.5)
	sign.rotation.y = PI
	_arrival_stage.add_child(sign)
	var skyline := StandardMaterial3D.new()
	skyline.albedo_color = Color("#20283c")
	for i in range(11):
		var building := BoxMesh.new()
		building.size = Vector3(1.7,2.2+float(i%3)*0.65,1.5)
		_part(_arrival_stage,building,Vector3(-10+i*2,building.size.y*0.5,14),skyline)

func _arrival_frame(t: float, dt: float) -> void:
	action = false
	_logo_shown = false
	_brand.modulate.a = 0
	_caption.text = "A QUADRA É NOSSA"
	_caption.modulate = Color(VISUAL.CREAM,smoothstep(0.3,1.1,t)*(1-smoothstep(5.0,6.2,t)))
	for i in _cast.size():
		var athlete := _cast[i]
		athlete.show()
		var elapsed := maxf(0.0,t-float(i)*0.055)
		var u := clampf(elapsed/5.7,0.0,1.0)
		# Preserve each group's left/right and front/back order along the path.
		# Reversing the entry columns makes the trio cross through one another.
		var row := 0 if i >= 6 else 1 if i < 3 else 2
		var origin := Vector3(float(CAST[i].x)*0.9,0,8.6+float(row)*1.6)
		var destination := Vector3(CAST[i].x,0,CAST[i].z)
		var path := destination-origin
		var travel := path.length()*smoothstep(0.0,1.0,u)
		var speed := path.length()*6.0*u*(1.0-u)/5.7 if u < 1.0 else 0.0
		athlete.position = origin.lerp(destination,smoothstep(0.0,1.0,u))
		athlete.rotation.y = atan2(path.x,path.z)
		athlete.scale = Vector3.ONE
		var motion := _motions[i]
		if motion == null: continue
		var walking := speed > 0.08
		motion.animate("jog" if walking else "idle",dt,0.8,true,-1.0,true,Vector2(fposmod(travel/1.25,1.0),smoothstep(1.2,3.5,speed)) if walking else Vector2(-1,0),walking)
		if _rackets[i] != null:
			_rackets[i].show()
			motion.set_hand_wrap(1.0,GRIP_WRAP)
			grip(_rackets[i],motion)
		if i == SHOOTER: _dribble(athlete,motion,t*0.75)
	_basketball.hide()
	_tennis_ball.hide()
	_racket_ball.hide()
	_volleyball.hide()
	_dribble_ball.show()
	var progress := smoothstep(0.0,ARRIVAL,t)
	var focus := Vector3(0,1.0,lerpf(5.2,0.3,progress))
	var eye := Vector3(lerpf(5.0,3.1,progress),lerpf(2.7,1.8,progress),lerpf(-4.5,-6.0,progress))
	_camera.fov = 42
	_camera.look_at_from_position(eye,focus)
	_overlay.dip = 1-smoothstep(0.0,0.6,t)
	_overlay.queue_redraw()
	_backdrop.queue_redraw()
