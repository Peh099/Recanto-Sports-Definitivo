extends Control
## Open tennis_animation_viewer.tscn and press F6. Uses the court's controller.

const TENNIS := preload("res://game/tennis/athlete_visual.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const INSPECTOR := preload("res://tools/tennis_pose_inspector.gd")
const STEP := 1.0 / 120.0
const DURATION := 4.0
const MOVES := ["Pronto / aquecimento", "Caminhada", "Corrida", "Lateral direita", "Lateral esquerda",
	"Recuo", "Forehand", "Backhand", "Saque", "Golpe em corrida",
	"Arrancar e frear", "Troca de direção", "Diagonal", "Saque com salto", "Rolamento defensivo"]

var actor: Node3D
var rig: Node3D
var racket: Node3D
var tennis := TENNIS.new()
var selected := 0
var defense_direction := Vector3.RIGHT
var pending := 0.0
var status: Label
var floor_root: Node3D
var avatar: Node3D
var camera: Camera3D
var view: SubViewport
var container: SubViewportContainer
var layout: HBoxContainer
var inspector: INSPECTOR
var time := 0.0
var playing := true
var speed := 1.0
var angle := 0.28
var pitch := 0.13
var distance := 4.1
var orbiting := false
var focus := 0
var grip_view := -1
var timeline: HSlider
var play_button: Button
var time_label: Label
var tuning: Dictionary = {}
var saved_label: Label
var tuning_sliders := {}
var move_list: ItemList

func _ready() -> void:
	AppData.boot_succeeded()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout = HBoxContainer.new()
	layout.add_theme_constant_override("separation", 0)
	add_child(layout)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	container = SubViewportContainer.new()
	container.stretch = true
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(container)
	view = SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	container.add_child(view)
	_build_studio(view)
	tuning = tennis.body.tuning.duplicate(true)
	_build_panel()
	container.gui_input.connect(_orbit)

func _build_studio(viewport: SubViewport) -> void:
	var studio := Node3D.new()
	viewport.add_child(studio)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("25364c")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("e2eaff")
	environment.environment.ambient_light_energy = 0.8
	studio.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -25, 0)
	light.light_energy = 1.4
	studio.add_child(light)
	floor_root = Node3D.new()
	studio.add_child(floor_root)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("315775")
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100, 100)
	floor_mesh.mesh = plane
	floor_mesh.material_override = material
	floor_mesh.position.y = -0.005
	floor_root.add_child(floor_mesh)
	var line_material := StandardMaterial3D.new()
	line_material.albedo_color = Color("648195")
	for i in range(-40, 41):
		for axis in 2:
			var line := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(80, 0.002, 0.008) if axis == 0 else Vector3(0.008, 0.002, 80)
			line.mesh = box
			line.material_override = line_material
			line.position = Vector3(0, 0, i) if axis == 0 else Vector3(i, 0, 0)
			floor_root.add_child(line)
	actor = Node3D.new()
	studio.add_child(actor)
	rig = Node3D.new()
	actor.add_child(rig)
	avatar = LOOK.attach(rig, LOOK.local_look(), true)
	racket = TENNIS.RACKET.build()
	actor.add_child(racket)
	camera = Camera3D.new()
	camera.fov = 40
	camera.current = true
	studio.add_child(camera)
	inspector = INSPECTOR.new()
	inspector.visible = false
	studio.add_child(inspector)
	_update_camera()

func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 350
	layout.add_child(panel)
	layout.move_child(panel, 0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Laboratório de tênis"
	title.add_theme_font_size_override("font_size", 22)
	column.add_child(title)
	var info := Label.new()
	info.text = "Modelo e movimentos reais do jogo\nArraste a cena para girar · roda: zoom"
	info.add_theme_font_size_override("font_size", 12)
	column.add_child(info)
	var list := ItemList.new()
	move_list = list
	list.custom_minimum_size.y = 195
	for move in MOVES:
		list.add_item(move)
	list.select(0)
	list.item_selected.connect(func(index: int):
		selected = index
		_seek(0.0))
	column.add_child(list)
	var row := HBoxContainer.new()
	column.add_child(row)
	play_button = _button(row, "Pausar", func():
		playing = not playing
		_refresh())
	_button(row, "Reiniciar", func(): _seek(0.0))
	row = HBoxContainer.new()
	column.add_child(row)
	_button(row, "−1 quadro", func(): _frame(-1))
	_button(row, "+1 quadro", func(): _frame(1))
	var speed_label := Label.new()
	speed_label.text = "Velocidade: 1.00×"
	column.add_child(speed_label)
	var slider := HSlider.new()
	slider.min_value = 0.05
	slider.max_value = 1.5
	slider.step = 0.05
	slider.value = 1.0
	slider.value_changed.connect(func(value: float):
		speed = value
		speed_label.text = "Velocidade: %.2f×" % value)
	column.add_child(slider)
	time_label = Label.new()
	column.add_child(time_label)
	timeline = HSlider.new()
	timeline.max_value = DURATION
	timeline.step = STEP
	timeline.value_changed.connect(func(value: float):
		playing = false
		_seek(value))
	column.add_child(timeline)
	row = HBoxContainer.new()
	column.add_child(row)
	_button(row, "Frente", func(): grip_view = -1; angle = 0.0; _update_camera())
	_button(row, "Lado", func(): grip_view = -1; angle = PI * 0.5; _update_camera())
	_button(row, "Costas", func(): grip_view = -1; angle = PI; _update_camera())
	var focus_choice := OptionButton.new()
	for title_text in ["Corpo inteiro", "Braços e raquete", "Mão da raquete", "Mão de apoio", "Pernas e pés"]:
		focus_choice.add_item(title_text)
	focus_choice.item_selected.connect(func(index: int):
		grip_view = -1
		focus = index
		distance = [4.1, 1.6, 0.60, 0.60, 1.8][index]
		_update_camera())
	column.add_child(focus_choice)
	row = HBoxContainer.new()
	column.add_child(row)
	for index in 4:
		_button(row, ["Palma", "Dorso", "Polegar", "Dedos"][index], func():
			grip_view = index
			playing = false
			focus_choice.select(2)
			_refresh()
			_update_camera())
	var overlay := CheckButton.new()
	overlay.text = "Mostrar ossos e contatos"
	overlay.toggled.connect(func(on: bool): inspector.visible = on; _inspect(0.0))
	column.add_child(overlay)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 12)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	for entry in [["ready_hop_height", "Saltinhos na espera", 0.006, 0.032, 0.002], ["step_reach", "Passada", 0.06, 0.26, 0.005], ["step_lift", "Elevação na caminhada", 0.015, 0.09, 0.005], ["run_step_lift", "Elevação na corrida", 0.08, 0.20, 0.005], ["cycle_hz_fast", "Cadência da corrida", 2.0, 4.0, 0.1]]:
		_tuning_control(column, entry)
	row = HBoxContainer.new()
	column.add_child(row)
	_button(row, "Salvar no jogo", _save_tuning)
	_button(row, "Recarregar", _reload_tuning)
	saved_label = Label.new()
	saved_label.add_theme_font_size_override("font_size", 12)
	saved_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	saved_label.text = "Ajustes são prévias até salvar."
	column.add_child(saved_label)
	_button(column, "Voltar ao menu", func(): GameConfig.goto_scene("res://game/ui/menu.tscn"))
	_seek(0.0)

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _process(delta: float) -> void:
	if playing:
		pending += minf(delta, 0.1) * speed
		while pending >= STEP:
			pending -= STEP
			if time + STEP > DURATION:
				_seek(0.0)
			else:
				_advance()
	_refresh()
	_update_camera()

func _advance() -> void:
	time += STEP
	var velocity := Vector3.ZERO
	match selected:
		1: velocity = Vector3(0, 0, 0.85)
		2, 9: velocity = Vector3(0, 0, 6.3)
		3: velocity = Vector3(1.6, 0, 0)
		4: velocity = Vector3(-1.6, 0, 0)
		5: velocity = Vector3(0, 0, -3.0)
		10: velocity = Vector3(0, 0, 4.0 * smoothstep(0.1, 0.6, time) * (1.0 - smoothstep(1.8, 2.4, time)))
		11: velocity = Vector3(3.5 if time < 1.6 else -3.5, 0, 0)
		12: velocity = Vector3(1, 0, 1).normalized() * 4.5
		14: velocity = defense_direction * 3.8 if time > 0.6 and time < 1.0 else Vector3.ZERO
	actor.position += velocity * STEP
	if selected == 13:
		var jump := clampf((time - 0.60) / 0.65, 0.0, 1.0)
		actor.position.y = sin(jump * PI) * 0.35
	_pose_tennis(STEP)

func _pose_tennis(delta: float) -> void:
	var stroke := selected in [6, 7, 9]
	var side := -1.0 if selected == 7 else 1.0
	var serving := selected in [8, 13]
	var state := {"active": true, "serving": serving and time < 0.8,
		"toss": maxf(0.0, time - 0.2), "serve_pending": serving and time >= 0.695 and time < 0.8,
		"hit_at": 0.6, "overhead": maxf(0.0, 1.18 - time) if serving and time >= 0.8 else 0.0,
		"swing": maxf(0.0, 1.21 - time) if stroke and time >= 1.0 else 0.0,
		"side": side, "charging": stroke and time >= 0.25 and time < 1.0,
		"trick": selected == 14 and time > 0.6 and time < 1.0, "trick_phase": clampf((time - 0.6) / 0.4, 0.0, 1.0), "trick_side": 1.0,
		"trick_direction": defense_direction, "trick_duration": 0.4, "special": false}
	var valid: bool = tennis.update(actor, rig, racket, actor.position + Vector3(side, 1, 2), state, delta)
	if valid:
		_inspect(delta)
	else:
		status.text = "Modelo não carregado: verifique a importação dos personagens."

func _seek(target: float) -> void:
	time = 0.0
	pending = 0.0
	actor.position = Vector3.ZERO
	var motion := MOTION.from_rig(rig) as MOTION
	if motion != null and motion.experimental_skeleton != null:
		motion.experimental_skeleton.reset_bone_poses()
		# Reset animation, then reapply the character's authored proportions.
		# Otherwise seeking silently changes head size and resting arm length.
		motion.apply_head_proportions()
	tennis = TENNIS.new()
	if not tuning.is_empty():
		tennis.body.tuning = tuning.duplicate(true)
	inspector.reset()
	_pose_tennis(0.0)
	for i in roundi(clampf(target, 0.0, DURATION) / STEP):
		_advance()
	_refresh()
	_update_camera()

func _frame(direction: int) -> void:
	playing = false
	_seek(time + direction / 60.0)

func _refresh() -> void:
	play_button.text = "Pausar" if playing else "Reproduzir"
	timeline.set_value_no_signal(time)
	time_label.text = "%s · %.3f / %.1f s" % [MOVES[selected], time, DURATION]
	if move_list != null:
		move_list.select(selected)

func _update_camera() -> void:
	if grip_view >= 0:
		var motion := MOTION.from_rig(rig) as MOTION
		if motion != null:
			var palm := motion.palm_surface(TENNIS.RACKET_SIDE)
			var normal: Vector3 = palm[1]
			var fingers: Vector3 = palm[2]
			var across := fingers.cross(-normal).normalized()
			var views := [normal, -normal, across + normal * 0.35, fingers + normal * 0.35]
			var center: Vector3 = palm[0]
			camera.look_at_from_position(center + (views[grip_view] as Vector3).normalized() * 0.60, center)
			return
	var target := actor.position + Vector3(0, 0.9, 0)
	if focus == 1:
		target = actor.position + Vector3(0, 0.85, 0.15)
	elif focus in [2, 3]:
		var motion := MOTION.from_rig(rig) as MOTION
		if motion != null:
			target = motion.palm_surface(TENNIS.RACKET_SIDE if focus == 2 else TENNIS.FREE_SIDE)[0]
	elif focus == 4:
		target = actor.position + Vector3(0, 0.25, 0)
	camera.position = target + Vector3(sin(angle) * cos(pitch), sin(pitch), cos(angle) * cos(pitch)) * distance
	camera.look_at(target)

func _orbit(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			orbiting = event.pressed
			if orbiting:
				grip_view = -1
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			distance = clampf(distance * (0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.25, 8.0)
	elif event is InputEventMouseMotion and orbiting:
		angle -= event.relative.x * 0.012
		pitch = clampf(pitch + event.relative.y * 0.008, -0.6, 0.9)
	_update_camera()

func _inspect(delta: float) -> void:
	inspector.inspect_pose(actor, rig, racket, tennis, delta)
	status.text = inspector.summary(tennis.support_active)
	status.modulate = Color("ffcf7b") if float(inspector.metrics.get("slip", 0.0)) > 0.3 or tennis.support_error > 0.015 else Color("bbebdf")

func _tuning_control(parent: Node, entry: Array) -> void:
	var key := String(entry[0])
	var title := Label.new()
	var slider := HSlider.new()
	slider.min_value = float(entry[2])
	slider.max_value = float(entry[3])
	slider.step = float(entry[4])
	slider.value = float(tuning[key])
	var update_title := func(value: float): title.text = "%s: %.3f" % [entry[1], value]
	update_title.call(slider.value)
	slider.value_changed.connect(func(value: float):
		update_title.call(value)
		tuning[key] = value
		saved_label.text = "Prévia alterada; salve para usar na partida."
		_seek(time))
	parent.add_child(title)
	parent.add_child(slider)
	tuning_sliders[key] = [slider, update_title]

func _save_tuning() -> void:
	var file := FileAccess.open(TENNIS.TENNIS_BODY.TUNING_PATH, FileAccess.WRITE)
	if file == null:
		saved_label.text = "Não foi possível salvar; abra este laboratório no projeto."
		return
	file.store_string(JSON.stringify(tuning, "  ") + "\n")
	file.close()
	saved_label.text = "Salvo. A próxima partida usará estes ajustes."

func _reload_tuning() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(TENNIS.TENNIS_BODY.TUNING_PATH))
	if not data is Dictionary:
		saved_label.text = "Arquivo de ajustes inválido."
		return
	tuning = data
	for key in tuning_sliders:
		tuning_sliders[key][0].set_value_no_signal(float(tuning[key]))
		tuning_sliders[key][1].call(float(tuning[key]))
	saved_label.text = "Ajustes do jogo recarregados."
	_seek(time)
