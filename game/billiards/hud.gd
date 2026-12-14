extends RefCounted
const V := preload("res://game/ui/recanto/recanto_theme.gd")

static func panel(root: Control, preset: int, offset: Vector2, width: float, alpha := 0.56, pad := 7) -> VBoxContainer:
	var p := PanelContainer.new()
	root.add_child(p)
	p.set_anchors_and_offsets_preset(preset)
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
		p.offset_top = offset.y
		p.offset_bottom = offset.y
	elif preset in [Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT, Control.PRESET_CENTER_TOP]:
		p.offset_top = offset.y
		p.offset_bottom = offset.y
	if preset in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM]:
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
		p.offset_left = -width * 0.5 + offset.x
		p.offset_right = width * 0.5 + offset.x
	elif preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]:
		p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		p.offset_right = offset.x
		p.offset_left = offset.x - width
	else:
		p.offset_left = offset.x
		p.offset_right = offset.x + width
	p.custom_minimum_size.x = width
	var style := V.surface(Color(V.PANEL, alpha), 11, pad, Color(V.LINE, 0.42))
	style.content_margin_top = maxf(4.0, pad - 2.0)
	style.content_margin_bottom = maxf(4.0, pad - 2.0)
	p.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	p.add_child(column)
	return column

static func _compact_btn(b: Button, font_size := 13, min_h := 27.0) -> Button:
	b.add_theme_font_size_override("font_size", font_size)
	b.custom_minimum_size.y = min_h
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := b.get_theme_stylebox(state)
		if sb is StyleBoxFlat:
			var dup := (sb as StyleBoxFlat).duplicate() as StyleBoxFlat
			dup.bg_color.a = minf(dup.bg_color.a, 0.78)
			dup.content_margin_top = 3
			dup.content_margin_bottom = 3
			dup.content_margin_left = 8
			dup.content_margin_right = 8
			b.add_theme_stylebox_override(state, dup)
	return b

static func build(g: Node3D) -> void:
	var layer := CanvasLayer.new()
	g.add_child(layer)
	var root := Control.new()
	root.theme = V.build()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Compact, translucent scoreboard at top center so the pool table stays unobstructed.
	var top := panel(root, Control.PRESET_CENTER_TOP, Vector2(0, 8), 300, 0.50, 6)
	var score_row := HBoxContainer.new()
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation", 10)
	top.add_child(score_row)
	score_row.add_child(V.label("EQUIPE 1", 14, V.CORAL, V.DISPLAY))
	g.score_label = V.label("", 20, V.CREAM, V.NUMBERS)
	score_row.add_child(g.score_label)
	score_row.add_child(V.label("EQUIPE 2", 14, V.MINT, V.DISPLAY))
	g.turn_label = V.label("", 12, V.CREAM, V.DISPLAY)
	g.turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(g.turn_label)
	g.status_label = V.label("", 11, V.MUTED)
	g.status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.status_label.clip_text = true
	top.add_child(g.status_label)
	if bool(g.settings.get("steam", false)):
		g.steam_portraits = HBoxContainer.new()
		top.add_child(g.steam_portraits)
		if g.host:
			var actions := preload("res://game/net/sport_transport.gd").add_invite_controls(top)
			g.steam_start_button = g._button(actions, "Iniciar partida", g._start_steam_match)
		else:
			var ready := CheckButton.new()
			ready.text = "Estou pronto"
			ready.toggled.connect(func(_value: bool): g._toggle_steam_ready())
			top.add_child(ready)
			g.steam_ready_button = ready
	# Compact top-right utility bar (auto-sizes tightly when "Tacada" hides on opponent's turn).
	var toolbar := panel(root, Control.PRESET_TOP_RIGHT, Vector2(-10, 8), 0, 0.52, 5)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	toolbar.add_child(row)
	g.view_button = _compact_btn(g._button(row, "Visão superior [C]", g.toggle_view), 12, 26.0)
	if g._test_third_person_available():
		g.test_view_button = _compact_btn(g._button(row, "Teste: 1ªP [T]", g.toggle_test_third_person), 12, 26.0)
		g.test_view_button.tooltip_text = "Modo teste: alterna entre 1ª e 3ª pessoa na sua vez de jogar"
		g._refresh_test_view_button()
	g.tacada_button = _compact_btn(g._button(row, "Tacada", func():
		if g._my_turn(): g.options_panel.visible = not g.options_panel.visible), 12, 26.0)
	_compact_btn(g._button(row, "Ⅱ", func(): g.pause_menu.set_open(true)), 12, 26.0)
	# Compact, neatly framed, translucent shot-effect menu (visible only on the player's turn).
	var options := panel(root, Control.PRESET_TOP_RIGHT, Vector2(-10, 48), 204, 0.56, 8)
	g.options_panel = options.get_parent()
	g.options_panel.hide()
	var opt_title := V.label("TACADA E EFEITO", 15, V.YELLOW, V.DISPLAY)
	opt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	options.add_child(opt_title)
	g.bank_toggle = CheckButton.new()
	g.bank_toggle.text = "Via tabela"
	g.bank_toggle.toggled.connect(func(on): g.bank = on)
	options.add_child(g.bank_toggle)
	g.bank_toggle.hide()
	g.spin_control = preload("res://game/billiards/spin_control.gd").new()
	g.spin_control.changed.connect(func(value):
		if g._my_turn(): g.spin = value)
	options.add_child(g.spin_control)
	g.spin_label = V.label("", 11, V.MUTED)
	g.spin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.spin_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	options.add_child(g.spin_label)
	var spin_row := HBoxContainer.new()
	spin_row.alignment = BoxContainer.ALIGNMENT_CENTER
	spin_row.add_theme_constant_override("separation", 4)
	options.add_child(spin_row)
	_compact_btn(g._button(spin_row, "Puxar", func(): g.spin.y = clampf(g.spin.y - 0.12, -0.7, 0.7)), 11, 24.0)
	_compact_btn(g._button(spin_row, "Centro", func(): g.spin = Vector2.ZERO), 11, 24.0)
	_compact_btn(g._button(spin_row, "Seguir", func(): g.spin.y = clampf(g.spin.y + 0.12, -0.7, 0.7)), 11, 24.0)
	g.chalk_label = V.label("", 11, V.MUTED)
	g.chalk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.chalk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	options.add_child(g.chalk_label)
	g.chalk_bar = ProgressBar.new()
	g.chalk_bar.custom_minimum_size.y = 6
	g.chalk_bar.show_percentage = false
	options.add_child(g.chalk_bar)
	# Compact, translucent turn action menu at bottom center (shown ONLY on the player's turn).
	var footer := panel(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -10), 0, 0.52, 6)
	g.footer_panel = footer.get_parent()
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 6)
	footer.add_child(actions)
	g.shot_button = _compact_btn(g._button(actions, "Dar tacada", g._request_shot), 13, 28.0)
	g.chalk_button = _compact_btn(g._button(actions, "Passar giz", func(): g._command({"action": "chalk"})), 13, 28.0)
	g.place_button = _compact_btn(g._button(footer, "Confirmar branca", func(): g._command({"action": "place", "p": g.placement})), 13, 28.0)
	g.refuse_button = _compact_btn(g._button(footer, "Recusar jogada", func(): g._command({"action": "refuse"})), 13, 28.0)
	g.accept_break = _compact_btn(g._button(footer, "Aceitar mesa após saída", func(): g._command({"action": "break_accept"})), 12, 26.0)
	g.repeat_break = _compact_btn(g._button(footer, "Repetir saída bloqueada", func(): g._command({"action": "break_repeat"})), 12, 26.0)
	# Compact, translucent force bar at bottom right (shown ONLY on the player's turn).
	var power_panel := panel(root, Control.PRESET_BOTTOM_RIGHT, Vector2(-10, -10), 54, 0.52, 6)
	g.power_panel = power_panel.get_parent()
	var power_title := V.label("FORÇA", 11, V.CREAM, V.NUMBERS)
	power_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_panel.add_child(power_title)
	g.power_bar = ProgressBar.new()
	g.power_bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	g.power_bar.custom_minimum_size = Vector2(18, 128)
	g.power_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.power_bar.show_percentage = false
	power_panel.add_child(g.power_bar)
	g.result_panel = PanelContainer.new()
	root.add_child(g.result_panel)
	g.result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	g.result_panel.position -= Vector2(180,95)
	var results := VBoxContainer.new()
	g.result_panel.add_child(results)
	results.add_child(V.label("FIM DA PARTIDA",36,V.YELLOW,V.DISPLAY))
	g._button(results,"Jogar novamente",func(): g._command({"action":"restart"}))
	g._button(results,"Voltar aos esportes",g._leave)
	g.result_panel.hide()
	g.pause_menu = preload("res://game/ui/pause_menu.tscn").instantiate()
	g.pause_menu.sports_style = true
	g.pause_menu.sport_label = "SINUCA"
	g.pause_menu.sport_color = V.MINT
	g.pause_menu.pauses_tree = g.network.is_empty()
	g.pause_menu.leave_override = g._leave
	layer.add_child(g.pause_menu)
	g.pause_menu.set_controls_text(g._controls_text())
	g.pause_menu.set_key_sport("sinuca", func(): g.pause_menu.set_controls_text(g._controls_text()))
	InputPrompts.device_changed.connect(func(_id):
		if is_instance_valid(g.pause_menu): g.pause_menu.set_controls_text(g._controls_text()))
	g.painel = PainelComandos.make(g,"sinuca")
	g.painel.accent = V.MINT
	g.painel.blocked = func(): return g.pause_menu.is_open() or g.presenting or g.rules.winner >= 0
	g.painel.set_tabs(g._command_tabs())
