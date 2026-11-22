extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const ARM := preload("res://game/avatar/athlete_arm.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const LOJA := preload("res://game/avatar/loja_ui.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
## A purchase saved a new credit balance (the menu's header shows it at once).
signal credits_changed(credits: int)
var data: Dictionary
var avatar: Node3D
var camera: Camera3D
var angle := 0.28
var pitch := 0.13
var distance := 3.7
var orbiting := false
var fields := {}
var profiles := OptionButton.new()
var balance := Label.new()
var status := Label.new()
var inventory: LOJA
var shop: LOJA
var save_timer := Timer.new()
var preview_item := ""
var preview_label := Label.new()
var motion_clip := ""
var motion_hands: Array[MeshInstance3D] = []
var motion_arms: Array[ARM] = []
var embedded := false
var _tabs: TabContainer
var _heading: Label
var _profile_controls: Array[Control] = []
var _purse: PanelContainer
var _shown_credits := -1

func _ready() -> void:
	theme = VISUAL.build()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var background := ColorRect.new()
	background.color = Color(VISUAL.NIGHT, 0.92) if embedded else VISUAL.NIGHT
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16 if embedded else 30)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	if not embedded:
		header.add_child(_button("Voltar", func():
			_flush_save()
			GameConfig.goto_scene("res://game/ui/menu.tscn")))
	var title := VISUAL.label("PERSONALIZAR ATLETA", 44, VISUAL.CREAM, VISUAL.DISPLAY)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading = title
	header.add_child(title)
	# Credit counter as a gold coin pill; the number rolls when it changes.
	_purse = PanelContainer.new()
	var purse_style := VISUAL.surface(VISUAL.NIGHT, 22, 8, VISUAL.YELLOW)
	purse_style.set_border_width_all(2)
	purse_style.border_width_bottom = 4
	purse_style.content_margin_left = 12
	purse_style.content_margin_right = 18
	_purse.add_theme_stylebox_override("panel", purse_style)
	_purse.size_flags_vertical = SIZE_SHRINK_CENTER
	var purse_row := HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", 8)
	_purse.add_child(purse_row)
	var coin := LOJA.coin(24)
	coin.size_flags_vertical = SIZE_SHRINK_CENTER
	purse_row.add_child(coin)
	balance.add_theme_font_override("font", VISUAL.NUMBERS)
	balance.add_theme_font_size_override("font_size", 22)
	balance.add_theme_color_override("font_color", VISUAL.YELLOW)
	purse_row.add_child(balance)
	header.add_child(_purse)
	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.custom_minimum_size.x = 290
	split.add_child(left)
	_build_preview(left)
	var hint := _label("Arraste para girar · Role para aproximar", 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(hint)
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.hide()
	left.add_child(preview_label)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 355
	split.add_child(panel)
	var profile_row := HBoxContainer.new()
	panel.add_child(profile_row)
	_profile_controls.append(profile_row)
	profile_row.add_child(_label("Perfil", 18))
	profiles.size_flags_horizontal = SIZE_EXPAND_FILL
	profile_row.add_child(profiles)
	profiles.item_selected.connect(_switch_profile)
	var new_profile := LineEdit.new()
	new_profile.placeholder_text = "Nome do novo perfil"
	new_profile.max_length = 24
	new_profile.size_flags_horizontal = SIZE_EXPAND_FILL
	var create := _button("Criar perfil", func():
		var display_name := new_profile.text.strip_edges()
		if display_name.is_empty():
			status.text = "Digite o nome do novo perfil."
			return
		_flush_save()
		var profile := ProfileStore.create_profile(display_name, false)
		if profile == null:
			status.text = "O limite de perfis foi atingido."
			return
		ProfileStore.switch_to(ProfileStore.profiles.find(profile))
		new_profile.clear()
		_load_profile())
	var add_row := HBoxContainer.new()
	add_row.add_child(new_profile)
	add_row.add_child(create)
	panel.add_child(add_row)
	_profile_controls.append(add_row)
	var tabs := TabContainer.new()
	_tabs = tabs
	tabs.tabs_visible = not embedded
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	panel.add_child(tabs)
	var custom := _tab(tabs, "Aparência")
	_color(custom, "Cor da pele", "skin")
	_color(custom, "Cor dos olhos", "eyes")
	_color(custom, "Cor das sobrancelhas", "brow_color")
	_choice(custom, "Estilo das sobrancelhas", "brow_style", LOOK.BROW_STYLES)
	_choice(custom, "Estilo dos olhos", "eye_style", LOOK.EYE_STYLES)
	_color(custom, "Cor do cabelo", "hair")
	_choice(custom, "Corte de cabelo", "hair_style", LOOK.HAIR_STYLES)
	_choice(custom, "Barba", "beard", LOOK.BEARD_STYLES)
	_color(custom, "Cor da barba", "beard_color")
	_choice(custom, "Estilo da boca", "mouth", LOOK.MOUTH_STYLES)
	_slider(custom, "Tamanho dos olhos", "eye_size")
	_slider(custom, "Tamanho do nariz", "nose_size")
	_slider(custom, "Sobrancelhas", "brow_size")
	_slider(custom, "Formato do rosto", "face")
	_slider(custom, "Tamanho da orelha", "ears")
	_slider(custom, "Altura", "height")
	_slider(custom, "Porte físico", "weight")
	inventory = _shop_screen(tabs, "Inventário", "inventario")
	shop = _shop_screen(tabs, "Loja", "loja")
	tabs.tab_changed.connect(func(index):
		if index != 2:
			_clear_preview())
	panel.add_child(status)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_timer.one_shot = true
	save_timer.wait_time = 0.3
	add_child(save_timer)
	save_timer.timeout.connect(_save)
	_load_profile()

func open_section(index: int) -> void:
	# Credits can change outside the wardrobe (daily reward, match rewards).
	data.credits = int(LOOK.read_profile().credits)
	_refresh_items()
	_tabs.current_tab = index
	_heading.text = ["PERFIL DO ATLETA", "INVENTÁRIO", "LOJA"][index]
	for control in _profile_controls:
		control.visible = index == 0

func close_section() -> void:
	_flush_save()
	_clear_preview()

func _build_preview(parent: Control) -> void:
	var frame := SubViewportContainer.new()
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.stretch = true
	parent.add_child(frame)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	frame.add_child(viewport)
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
	var platform := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.82
	cylinder.bottom_radius = 0.88
	cylinder.height = 0.13
	platform.mesh = cylinder
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#315775")
	platform.material_override = material
	platform.position.y = -0.07
	studio.add_child(platform)
	avatar = LOOK.attach(studio, {})
	_build_motion_preview(parent, studio)
	camera = Camera3D.new()
	camera.fov = 40
	studio.add_child(camera)
	camera.current = true
	_update_camera()
	frame.gui_input.connect(_orbit)

func _build_motion_preview(parent: Control, studio: Node3D) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(_label("Animação", 16))
	var choices := OptionButton.new()
	choices.size_flags_horizontal = SIZE_EXPAND_FILL
	choices.add_item("Pose de personalização")
	var names := MOTION.names()
	var labels := {"dive": "Mergulho", "dive_l": "Dash lateral esquerdo",
		"dive_r": "Dash lateral direito", "jog": "Corrida leve", "sprint": "Corrida rápida",
		"serve": "Saque", "spike": "Cortada", "set": "Levantamento"}
	for clip in names:
		choices.add_item(labels.get(clip, clip.capitalize()))
		choices.set_item_metadata(choices.item_count - 1, clip)
	row.add_child(choices)
	choices.item_selected.connect(func(index):
		motion_clip = "" if index == 0 else String(choices.get_item_metadata(index))
		_apply_look()
		_update_camera())
	for side in [-1.0, 1.0]:
		var hand := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.076
		mesh.height = 0.175
		hand.mesh = mesh
		hand.hide()
		studio.add_child(hand)
		motion_hands.append(hand)
		var arm := ARM.new(studio, hand, Color.WHITE)
		arm.model_motion = avatar.get_meta("motion")
		motion_arms.append(arm)

func _refresh_motion_arms(look: Dictionary) -> void:
	var active := not motion_clip.is_empty()
	var drive_arms := active and avatar.get_meta("motion").experimental_skeleton == null
	for mesh in avatar.find_children("*", "MeshInstance3D", true, false):
		var name := String(mesh.name).to_lower()
		if name.begins_with("braço") or name.begins_with("bra_o") or name.begins_with("manga") or name.begins_with("mão") or name.begins_with("m_o") or name.begins_with("polegar"):
			mesh.visible = not active
	for i in motion_hands.size():
		var hand := motion_hands[i]
		var arm := motion_arms[i]
		hand.visible = drive_arms
		for part in [arm.upper, arm.forearm, arm.sleeve, arm.elbow_joint]:
			part.visible = drive_arms
		var skin := StandardMaterial3D.new()
		skin.albedo_color = look.skin
		skin.roughness = 0.76
		hand.material_override = skin
		arm.recolor(skin, LOOK.shirt_color(look))
		LOOK.add_wristwear(hand, look)
	if active:
		_pose_preview(0.0)

func _process(delta: float) -> void:
	if not motion_clip.is_empty() and avatar != null:
		_pose_preview(delta)

func _pose_preview(delta: float) -> void:
	var animator: MOTION = avatar.get_meta("motion")
	animator.animate(motion_clip, delta, 1.0, true, -1.0, not motion_clip.begins_with("jump_") and not motion_clip.ends_with("_air"))
	if animator.experimental_skeleton != null:
		return
	var body: Transform3D = avatar.get_meta("motion_body")
	var studio := avatar.get_parent() as Node3D
	for i in motion_hands.size():
		var side := -1.0 if i == 0 else 1.0
		var start := studio.to_local(avatar.to_global(body * Vector3(side * ARM.SHOULDER.x, ARM.SHOULDER.y, ARM.SHOULDER.z)))
		var target := start + animator.arm_target(side) * avatar.scale.x
		motion_arms[i].pose(motion_hands[i], start, target, animator.arm_bend(side), 1.0, delta)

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
					distance = minf(6.0, distance + 0.25)
	elif event is InputEventMouseMotion and orbiting:
		if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			orbiting = false
			return
		angle -= event.relative.x * 0.012
		pitch = clampf(pitch + event.relative.y * 0.008, -0.6, 0.9)
	else:
		return
	_update_camera()

func _update_camera() -> void:
	var target := Vector3(0, 1.0, 0)
	var framing := distance if motion_clip.is_empty() else distance + 0.38
	camera.position = target + Vector3(sin(angle) * cos(pitch), sin(pitch), cos(angle) * cos(pitch)) * framing
	camera.look_at(target)

func _label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _button(value: String, action: Callable, kind := "secondary") -> Button:
	var button := Button.new()
	button.text = value
	VISUAL.button(button, kind)
	button.pressed.connect(action)
	return button

func _tab(parent: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	return list

## Shop or inventory screen as a tab (game/avatar/loja_ui.gd).
func _shop_screen(parent: TabContainer, title: String, screen_mode: String) -> LOJA:
	var screen := LOJA.new()
	screen.name = title
	screen.mode = screen_mode
	parent.add_child(screen)
	screen.selected.connect(_preview)
	screen.cleared.connect(_clear_preview)
	screen.action.connect(func(id: String):
		if id in data.owned:
			_equip(id)
		else:
			_buy(id))
	screen.open_shop.connect(func(): open_section(2))
	return screen

func _row(parent: VBoxContainer, title: String, field: Control) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 34
	var label := _label(title, 17)
	label.custom_minimum_size.x = 172
	row.add_child(label)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(field)
	parent.add_child(row)

func _color(parent: VBoxContainer, title: String, key: String) -> void:
	var field := ColorPickerButton.new()
	field.edit_alpha = false
	field.color_changed.connect(_change_color.bind(key))
	fields[key] = field
	_row(parent, title, field)

func _change_color(value: Color, key: String) -> void:
	_change(key, value)

func _choice(parent: VBoxContainer, title: String, key: String, options: Array) -> void:
	var field := OptionButton.new()
	for option in options:
		field.add_item(option)
	field.item_selected.connect(func(index): _change(key, index))
	fields[key] = field
	_row(parent, title, field)

func _slider(parent: VBoxContainer, title: String, key: String) -> void:
	var slider := HSlider.new()
	slider.min_value = -1.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value_changed.connect(func(value): _change(key, value))
	fields[key] = slider
	_row(parent, title, slider)

func _load_profile() -> void:
	preview_item = ""
	preview_label.hide()
	data = LOOK.read_profile()
	profiles.clear()
	for profile in ProfileStore.profiles:
		profiles.add_item(profile.name)
	profiles.select(ProfileStore.active_index)
	for key in fields:
		var field: Control = fields[key]
		if field is ColorPickerButton:
			field.color = data.look[key]
		elif field is OptionButton:
			field.select(data.look[key])
		else:
			field.set_value_no_signal(data.look[key])
	_apply_look()
	_refresh_items()
	status.text = ""

func _switch_profile(index: int) -> void:
	_flush_save()
	ProfileStore.switch_to(index)
	_load_profile()

func _change(key: String, value: Variant) -> void:
	if key in ["hair", "hair_style", "eyes", "eye_style", "brow_color", "brow_style", "beard", "beard_color", "mouth"]:
		angle = 0.18
		_update_camera()
	data.look[key] = value
	_apply_look()
	save_timer.start()

func _apply_look() -> void:
	if avatar != null:
		var displayed: Dictionary = data.look.duplicate(true)
		if not preview_item.is_empty():
			displayed.equipped[LOOK.CATALOG[preview_item].slot] = preview_item
		if motion_clip.is_empty():
			avatar.remove_meta("match_hands")
		else:
			avatar.set_meta("match_hands", true)
		LOOK.apply(avatar, displayed)
		_refresh_motion_arms(LOOK.clean(displayed))

func _flush_save() -> void:
	if not save_timer.is_stopped():
		save_timer.stop()
		_save()

func _save() -> void:
	if not LOOK.save_profile(data):
		status.text = "Não foi possível salvar a personalização."

func _refresh_items() -> void:
	_show_credits(int(data.credits))
	shop.refresh(data, preview_item)
	inventory.refresh(data, preview_item)

## Updates the coin pill: a spend rolls the number down with a "-N" popup.
func _show_credits(credits: int) -> void:
	if _shown_credits < 0 or credits == _shown_credits or not is_inside_tree():
		balance.text = str(credits)
		_shown_credits = credits
		return
	var before := _shown_credits
	_shown_credits = credits
	FX.count_up(balance, before, credits, 0.7)
	_purse.pivot_offset = _purse.size * 0.5
	var bump := _purse.create_tween()
	bump.tween_property(_purse, "scale", Vector2.ONE * 1.12, 0.1)
	bump.tween_property(_purse, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if credits < before:
		var at := _purse.global_position + Vector2(_purse.size.x * 0.3, _purse.size.y)
		FX.float_text(self, "-%d" % (before - credits), at, at + Vector2(0, 60), VISUAL.CORAL)

func _preview(id: String) -> void:
	preview_item = id
	preview_label.text = "Provando %s" % LOOK.CATALOG[id].name
	preview_label.show()
	var slot: String = LOOK.CATALOG[id].slot
	angle = PI - 0.45 if slot in ["costas", "asas"] else 0.28
	_update_camera()
	_apply_look()
	_refresh_items()

func _clear_preview() -> void:
	if preview_item.is_empty():
		return
	preview_item = ""
	preview_label.hide()
	_apply_look()
	_refresh_items()

func _buy(id: String) -> void:
	var item: Dictionary = LOOK.CATALOG[id]
	if id in data.owned or int(data.credits) < int(item.price):
		return
	var updated := data.duplicate(true)
	updated.credits -= item.price
	updated.owned.append(id)
	if LOOK.save_profile(updated):
		data = updated
		_refresh_items()
		credits_changed.emit(int(data.credits))
		shop.celebrate(id)
		status.text = "%s adicionado ao inventário." % item.name
	else:
		status.text = "Não foi possível salvar a compra."

func _equip(id: String) -> void:
	if id not in data.owned:
		return
	var updated := data.duplicate(true)
	var slot: String = LOOK.CATALOG[id].slot
	if updated.look.equipped.get(slot) == id:
		updated.look.equipped.erase(slot)
	else:
		updated.look.equipped[slot] = id
	if LOOK.save_profile(updated):
		data = updated
		_apply_look()
		_refresh_items()
		status.text = ""
	else:
		status.text = "Não foi possível salvar o equipamento."
