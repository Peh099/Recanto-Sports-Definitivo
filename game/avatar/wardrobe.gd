extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const ARM := preload("res://game/avatar/athlete_arm.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const LOJA := preload("res://game/avatar/loja_ui.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const PERFIL := preload("res://game/avatar/perfil_ui.gd")
## A purchase saved a new credit balance (the menu's header shows it at once).
signal credits_changed(credits: int)
## The athlete was renamed on the profile card (the menu's header shows it).
signal profile_renamed(new_name: String)
## The launcher updates the soundtrack when switching profile, inventory and shop.
signal section_changed(index: int)
var data: Dictionary
var avatar: Node3D
var camera: Camera3D
var angle := 0.28
var pitch := 0.13
var distance := 3.7
var orbiting := false
var profile_screen: PERFIL
var balance := Label.new()
var status := Label.new()
var inventory: LOJA
var shop: LOJA
var save_timer := Timer.new()
var preview_item := ""
var preview_label := Label.new()
var motion_clip := "idle"
var motion_hands: Array[MeshInstance3D] = []
var motion_arms: Array[ARM] = []
var embedded := false
var initial_section := -1
var _tabs: TabContainer
var _viewport: SubViewport
var _tab_dirty := [true, true, true]
var _heading: Label
var _purse: PanelContainer
var _section_buttons: Array[Button] = []
var _hint_label: Label
var _shown_credits := -1

func _ready() -> void:
	theme = VISUAL.build()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	data = LOOK.read_profile()
	var background := ColorRect.new()
	background.color = Color(VISUAL.NIGHT, 0.92) if embedded else VISUAL.NIGHT
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12 if embedded else 24)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	layout.add_child(header)
	if not embedded:
		header.add_child(_button("Voltar", func():
			_flush_save()
			GameConfig.goto_scene("res://game/ui/menu.tscn")))
	var title := VISUAL.label("PERSONALIZAR ATLETA", 34 if embedded else 44, VISUAL.CREAM, VISUAL.DISPLAY)
	title.size_flags_horizontal = SIZE_EXPAND_FILL if not embedded else SIZE_SHRINK_BEGIN
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if embedded else HORIZONTAL_ALIGNMENT_CENTER
	_heading = title
	header.add_child(title)
	if embedded:
		var nav_gap := Control.new()
		nav_gap.size_flags_horizontal = SIZE_EXPAND_FILL
		header.add_child(nav_gap)
		var nav_row := HBoxContainer.new()
		nav_row.add_theme_constant_override("separation", 8)
		header.add_child(nav_row)
		var section_specs := [["PERFIL", VISUAL.LAVENDER], ["INVENTÁRIO", VISUAL.CYAN], ["LOJA", VISUAL.CORAL]]
		for i in section_specs.size():
			var sb := Button.new()
			sb.text = section_specs[i][0]
			sb.custom_minimum_size = Vector2(132, 38)
			sb.pressed.connect(func(): open_section(i))
			FX.juice(sb, 1.04)
			nav_row.add_child(sb)
			_section_buttons.append(sb)
	# Credit counter as a gold coin pill (hidden when embedded because the top bar already shows it).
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
	_purse.visible = not embedded
	header.add_child(_purse)
	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.custom_minimum_size.x = 290
	split.add_child(left)
	_build_preview(left)
	_hint_label = _label("", 14)
	_hint_label.add_theme_color_override("font_color", VISUAL.MUTED)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_hint_label)
	_refresh_hint()
	var prompts := get_node_or_null("/root/InputPrompts")
	if prompts != null:
		prompts.device_changed.connect(func(_k): _refresh_hint())
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.hide()
	left.add_child(preview_label)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 355
	split.add_child(panel)
	var tabs := TabContainer.new()
	_tabs = tabs
	tabs.tabs_visible = not embedded
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	panel.add_child(tabs)
	# One athlete per player: the profile tab is the athlete card and editor.
	profile_screen = PERFIL.new()
	profile_screen.name = "Perfil"
	tabs.add_child(profile_screen)
	profile_screen.changed.connect(_change)
	profile_screen.randomized.connect(func(patch: Dictionary):
		for key in patch:
			data.look[key] = patch[key]
		angle = 0.18
		_update_camera()
		_apply_look()
		save_timer.start()
		profile_screen.show_profile(data))
	profile_screen.athlete_renamed.connect(func(new_name: String): profile_renamed.emit(new_name))
	inventory = _shop_screen(tabs, "Inventário", "inventario")
	shop = _shop_screen(tabs, "Loja", "loja")
	tabs.tab_changed.connect(func(index: int):
		if index != 2:
			_clear_preview()
		_refresh_tab(index)
		section_changed.emit(index))
	panel.add_child(status)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_timer.one_shot = true
	save_timer.wait_time = 0.3
	add_child(save_timer)
	save_timer.timeout.connect(_save)
	_load_profile()

func _refresh_hint() -> void:
	if _hint_label == null:
		return
	if InputPrompts.using_gamepad():
		_hint_label.text = "Analógico dir.: girar  ·  LT / RT: zoom  ·  LB / RB: trocar seção"
	else:
		_hint_label.text = "Arraste para girar  ·  Role para aproximar"

func _style_section_buttons(active: int) -> void:
	var tints := [VISUAL.LAVENDER, VISUAL.MINT, VISUAL.CORAL]
	for i in _section_buttons.size():
		FX.sport_button(_section_buttons[i], tints[i], 20, i == active)
		_section_buttons[i].custom_minimum_size = Vector2(132, 38)

func open_section(index: int) -> void:
	# Credits can change outside the wardrobe (daily reward, match rewards).
	var latest_credits := int(LOOK.read_profile().credits)
	if latest_credits != int(data.credits):
		data.credits = latest_credits
		_tab_dirty = [true, true, true]
	credits_changed.emit(int(data.credits))
	_show_credits(int(data.credits))
	status.text = ""
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if index == 0:
		# Level and match history can change after every match.
		_tab_dirty[0] = true
	if _tabs.current_tab != index:
		_tabs.current_tab = index
	_style_section_buttons(index)
	_heading.text = ["PERFIL DO ATLETA", "INVENTÁRIO", "LOJA"][index]
	if index == 1:
		inventory.prepare_inventory_category(data)
	_refresh_tab(index)

## Gamepad focus inside the open section: the shop and inventory pick an
## item card, the profile its first control.
func focus_default() -> void:
	var tab := _tabs.get_current_tab_control()
	if tab == null:
		return
	if tab.has_method("focus_default"):
		tab.call("focus_default")
		return
	for node in tab.find_children("*", "Control", true, false):
		var control := node as Control
		# The profile rebuilds itself when it opens: skip what is being removed.
		if control.is_queued_for_deletion() or _dying(control):
			continue
		if control.focus_mode == FOCUS_ALL and control.is_visible_in_tree() and not (control is BaseButton and control.disabled):
			control.grab_focus()
			return

func _dying(node: Node) -> bool:
	while node != null:
		if node.is_queued_for_deletion():
			return true
		node = node.get_parent()
	return false

func close_section() -> void:
	_flush_save()
	_clear_preview()
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _build_preview(parent: Control) -> void:
	var frame := SubViewportContainer.new()
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.stretch = true
	parent.add_child(frame)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	viewport.texture_mipmap_bias = -0.35
	_viewport = viewport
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
	avatar = LOOK.attach(studio, data.look if data is Dictionary and data.has("look") else {})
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
	choices.add_item("Parado (vivo)")
	choices.set_item_metadata(0, "idle")
	choices.add_item("Pose de personalização (braços abertos)")
	choices.set_item_metadata(1, "")
	var names := MOTION.names()
	var labels := {
		"idle": "Parado", "idle_alt": "Parado (alternativo)", "stand": "Base",
		"jog": "Corrida leve", "sprint": "Corrida rápida", "sprint_start": "Arrancada",
		"run_back": "Corrida de costas", "strafe_fwd": "Deslocamento à frente",
		"strafe_left": "Deslocamento à esquerda", "strafe_right": "Deslocamento à direita",
		"charge": "Preparando força", "jump": "Salto", "jump_up": "Salto (subida)",
		"jump_air": "Salto (no ar)", "jump_land": "Aterrissagem",
		"dive": "Mergulho", "dive_l": "Mergulho à esquerda", "dive_r": "Mergulho à direita",
		"serve": "Saque", "spike": "Cortada", "set": "Levantamento", "block": "Bloqueio",
		"dribble": "Drible", "shoot": "Arremesso", "dunk": "Enterrada",
		"fut_chute": "Futebol · Chute", "fut_passe": "Futebol · Passe", "fut_carrinho": "Futebol · Carrinho",
		"fut_defesa_l": "Futebol · Defesa esquerda", "fut_defesa_r": "Futebol · Defesa direita",
		"fut_lancamento": "Futebol · Lançamento", "fut_comemora_aviao": "Futebol · Comemoração avião",
		"golfe_swing": "Golfe · Tacada", "golfe_swing_recupera": "Golfe · Final da tacada",
		"golfe_putt": "Golfe · Putt", "golfe_putt_recupera": "Golfe · Final do putt",
	}
	for clip in names:
		if clip == "idle":
			continue
		var pretty: String = labels.get(clip, clip.replace("_", " ").capitalize())
		choices.add_item(pretty)
		choices.set_item_metadata(choices.item_count - 1, clip)
	row.add_child(choices)
	choices.item_selected.connect(func(index):
		motion_clip = String(choices.get_item_metadata(index))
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
		for part in [arm.upper, arm.forearm, arm.sleeve, arm.elbow_joint, arm.wrist_joint]:
			if part != null:
				part.visible = drive_arms
		var skin := StandardMaterial3D.new()
		skin.albedo_color = look.skin
		skin.roughness = 0.76
		hand.material_override = skin
		arm.recolor(skin, LOOK.shirt_color(look))
		LOOK.add_wristwear(hand, look)
	if avatar != null and avatar.has_meta("body_guard"):
		var bg: Node = avatar.get_meta("body_guard")
		if is_instance_valid(bg):
			bg.set("enabled", not motion_clip.is_empty() and motion_clip != "idle")
	if active:
		_pose_preview(0.0)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not motion_clip.is_empty() and avatar != null:
		_pose_preview(delta)
	# Gamepad: the right stick turns the athlete and tilts the view, the
	# triggers zoom (the mouse drags and scrolls).
	if is_visible_in_tree() and camera != null:
		var dev := maxi(0, InputPrompts.device_id())
		var stick := Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))
		var zoom := Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT)
		if stick.length() > 0.25 or absf(zoom) > 0.25:
			angle -= stick.x * delta * 2.6
			pitch = clampf(pitch + stick.y * delta * 1.6, -0.6, 0.9)
			if absf(zoom) > 0.25:
				distance = clampf(distance - zoom * delta * 2.0, 1.9, 6.0)
			_update_camera()

func _pose_preview(delta: float) -> void:
	var animator: MOTION = avatar.get_meta("motion")
	animator.alive = 1.0 if motion_clip in ["idle", "idle_alt", "stand"] else 0.0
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

func _load_profile() -> void:
	preview_item = ""
	preview_label.hide()
	if data == null or data.is_empty():
		data = LOOK.read_profile()
	_refresh_motion_arms(LOOK.clean(data.look))
	_tab_dirty = [true, true, true]
	_show_credits(int(data.credits))
	# When embedded, open_section(initial_section) is called immediately by the launcher,
	# so avoid building all 3 tabs twice inside _ready().
	if not embedded or initial_section < 0:
		_refresh_tab(_tabs.current_tab)
	status.text = ""

func _change(key: String, value: Variant) -> void:
	if key in ["hair", "hair_style", "eyes", "eye_style", "brow_color", "brow_style", "beard", "beard_color", "mouth"]:
		angle = 0.18
		_update_camera()
	data.look[key] = value
	_apply_look()
	save_timer.start()

func _apply_look() -> void:
	if avatar != null:
		var displayed: Dictionary = LOOK.preview_look(data.look, preview_item)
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

func _refresh_tab(index: int) -> void:
	if index < 0 or index >= _tab_dirty.size() or not _tab_dirty[index]:
		return
	_tab_dirty[index] = false
	if index == 0:
		if profile_screen != null and profile_screen.is_inside_tree():
			profile_screen.show_profile(data)
	elif index == 1:
		inventory.refresh(data, preview_item)
	elif index == 2:
		shop.refresh(data, preview_item)

func _refresh_items() -> void:
	_show_credits(int(data.credits))
	_tab_dirty = [true, true, true]
	_refresh_tab(_tabs.current_tab)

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
	var slot: String = LOOK.CATALOG[id].slot
	var already_wearing: bool = data.look.equipped.get(slot) == id
	if already_wearing:
		preview_item = ""
		preview_label.hide()
	else:
		preview_item = id
		preview_label.text = "Provando %s" % LOOK.CATALOG[id].name
		preview_label.show()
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
		preview_item = ""
		preview_label.hide()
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
	updated.look.equipped = LOOK.equip_item(updated.look.equipped, id)
	if LOOK.save_profile(updated):
		data = updated
		if preview_item == id:
			preview_item = ""
			preview_label.hide()
		_apply_look()
		_refresh_items()
		status.text = ""
	else:
		status.text = "Não foi possível salvar o equipamento."
