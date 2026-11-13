extends Control

const MOTION := preload("res://game/avatar/athlete_motion.gd")
const ARM := preload("res://game/avatar/athlete_arm.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")

var avatar: Node3D
var camera: Camera3D
var animator: MOTION
var clip := ""
var clip_length := 1.0
var time := 0.0
var playing := true
var speed := 1.0
var angle := 0.28
var pitch := 0.13
var distance := 4.1
var orbiting := false
var hands: Array[MeshInstance3D] = []
var arms: Array[ARM] = []
var timeline: HSlider
var play_button: Button
var time_label: Label
var container: SubViewportContainer
var view: SubViewport
var use_ik := false

func _ready() -> void:
	# Without this, the launch counter makes later runs relaunch into the main game.
	AppData.boot_succeeded()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	container = SubViewportContainer.new()
	container.stretch = true
	add_child(container)
	container.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	view = viewport
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	_build_studio(viewport)
	_build_panel()
	container.gui_input.connect(_orbit)

func _build_studio(viewport: SubViewport) -> void:
	var studio := Node3D.new()
	viewport.add_child(studio)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#25364c")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#e2eaff")
	environment.environment.ambient_light_energy = 0.7
	studio.add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -25, 0)
	key.light_energy = 1.4
	studio.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 140, 0)
	fill.light_color = Color("#9ad5ff")
	fill.light_energy = 0.6
	studio.add_child(fill)
	var floor_mesh := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.6
	disc.bottom_radius = 1.6
	disc.height = 0.02
	floor_mesh.mesh = disc
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#315775")
	floor_mesh.material_override = floor_material
	floor_mesh.position.y = -0.01
	studio.add_child(floor_mesh)
	avatar = LOOK.attach(studio, {})
	animator = avatar.get_meta("motion")
	var look := LOOK.clean({})
	var skin := StandardMaterial3D.new()
	skin.albedo_color = look.skin
	skin.roughness = 0.76
	for mesh in avatar.find_children("*", "MeshInstance3D", true, false):
		var name := String(mesh.name).to_lower()
		if name.begins_with("braço") or name.begins_with("bra_o") or name.begins_with("manga") or name.begins_with("mão") or name.begins_with("m_o") or name.begins_with("polegar"):
			mesh.hide()
	for i in 2:
		var hand := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.076
		sphere.height = 0.175
		hand.mesh = sphere
		hand.material_override = skin
		studio.add_child(hand)
		hands.append(hand)
		var arm := ARM.new(studio, hand, Color.WHITE)
		arm.model_motion = animator
		arm.recolor(skin, LOOK.shirt_color(look))
		arms.append(arm)
		LOOK.add_wristwear(hand, look)
		for piece in [hand, arm.upper, arm.forearm, arm.sleeve, arm.elbow_joint]:
			piece.hide()
	camera = Camera3D.new()
	camera.fov = 40
	studio.add_child(camera)
	camera.current = true
	_update_camera()

func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(270, 0)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var list := ItemList.new()
	list.size_flags_vertical = SIZE_EXPAND_FILL
	var names := MOTION.names()
	for name in names:
		list.add_item(name)
	list.item_selected.connect(func(index): _select(names[index]))
	column.add_child(list)
	play_button = Button.new()
	play_button.text = "Pausar"
	play_button.focus_mode = Control.FOCUS_NONE
	play_button.pressed.connect(func():
		playing = not playing
		play_button.text = "Pausar" if playing else "Reproduzir")
	column.add_child(play_button)
	var ik_toggle := CheckBox.new()
	ik_toggle.text = "Braços por IK (jogo)"
	ik_toggle.focus_mode = Control.FOCUS_NONE
	ik_toggle.toggled.connect(func(on):
		use_ik = on
		_pose(0.0))
	column.add_child(ik_toggle)
	column.add_child(_caption("Velocidade"))
	var speed_slider := HSlider.new()
	speed_slider.min_value = 0.1
	speed_slider.max_value = 2.0
	speed_slider.step = 0.05
	speed_slider.value = speed
	speed_slider.value_changed.connect(func(value): speed = value)
	column.add_child(speed_slider)
	time_label = _caption("")
	column.add_child(time_label)
	timeline = HSlider.new()
	timeline.min_value = 0.0
	timeline.max_value = 1.0
	timeline.step = 0.001
	timeline.value_changed.connect(func(value):
		time = value * clip_length
		_pose(0.0))
	column.add_child(timeline)
	var start := maxi(names.find("idle"), 0)
	list.select(start)
	_select(names[start])

func _caption(value: String) -> Label:
	var label := Label.new()
	label.text = value
	return label

func _select(name: String) -> void:
	clip = name
	time = 0.0
	var clips: Dictionary = MOTION.DATA.get_meta("clips")
	clip_length = float(clips[name].length)
	_pose(0.0)

func _process(delta: float) -> void:
	if playing:
		time += delta * speed
	_pose(delta * speed if playing else 0.0)

func _pose(delta: float) -> void:
	if animator == null or clip.is_empty():
		return
	var progress := fposmod(time / clip_length, 1.0)
	animator.animate(clip, delta, 1.0, true, progress, not clip.begins_with("jump_") and not clip.ends_with("_air"))
	var body: Transform3D = avatar.get_meta("motion_body")
	var studio := avatar.get_parent() as Node3D
	if not use_ik:
		return
	for i in hands.size():
		var side := -1.0 if i == 0 else 1.0
		var start := studio.to_local(avatar.to_global(body * Vector3(side * ARM.SHOULDER.x, ARM.SHOULDER.y, ARM.SHOULDER.z)))
		var target := start + animator.arm_target(side) * avatar.scale.x
		arms[i].pose(hands[i], start, target, animator.arm_bend(side), 1.0, delta)
	timeline.set_value_no_signal(progress)
	time_label.text = "%s  %.2fs / %.2fs" % [clip, progress * clip_length, clip_length]

func _orbit(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				orbiting = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					distance = maxf(1.9, distance - 0.25)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					distance = minf(8.0, distance + 0.25)
	elif event is InputEventMouseMotion and orbiting:
		angle -= event.relative.x * 0.012
		pitch = clampf(pitch + event.relative.y * 0.008, -0.6, 0.9)
	else:
		return
	_update_camera()

func _update_camera() -> void:
	var target := Vector3(0, 1.0, 0)
	camera.position = target + Vector3(sin(angle) * cos(pitch), sin(pitch), cos(angle) * cos(pitch)) * distance
	camera.look_at(target)
