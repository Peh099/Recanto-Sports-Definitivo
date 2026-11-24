extends RefCounted
const V := preload("res://game/ui/recanto/recanto_theme.gd")

static func panel(root: Control, preset: int, offset: Vector2, width: float) -> VBoxContainer:
	var p := PanelContainer.new()
	root.add_child(p)
	p.set_anchors_and_offsets_preset(preset)
	p.position += offset
	if preset in [Control.PRESET_BOTTOM_LEFT,Control.PRESET_BOTTOM_RIGHT]:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
		p.offset_top = -12
		p.offset_bottom = -12
	p.custom_minimum_size.x = width
	p.add_theme_stylebox_override("panel",V.surface(Color("#101816d9"),10,10,Color("#41534a")))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",5)
	p.add_child(column)
	return column

static func build(g: Node3D) -> void:
	var layer := CanvasLayer.new()
	g.add_child(layer)
	var root := Control.new()
	root.theme = V.build()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := panel(root,Control.PRESET_TOP_LEFT,Vector2(14,12),315)
	var score_row := HBoxContainer.new()
	top.add_child(score_row)
	score_row.add_child(V.label("SINUCA • BOLA 8",18,V.MINT,V.DISPLAY))
	g.score_label = V.label("",24,V.CREAM,V.NUMBERS)
	score_row.add_child(g.score_label)
	g.turn_label = V.label("",13)
	top.add_child(g.turn_label)
	g.status_label = V.label("",12,V.MUTED)
	g.status_label.clip_text = true
	top.add_child(g.status_label)
	var toolbar := panel(root,Control.PRESET_TOP_RIGHT,Vector2(-326,12),312)
	var row := HBoxContainer.new()
	toolbar.add_child(row)
	g.view_button = g._button(row,"Visão superior [C]",g.toggle_view)
	g._button(row,"Tacada",func(): g.options_panel.visible = not g.options_panel.visible)
	g._button(row,"Ⅱ",func(): g.pause_menu.set_open(true))
	var options: VBoxContainer = g._column(root,Control.PRESET_TOP_RIGHT,Vector2(-254,64),240)
	g.options_panel = options.get_parent().get_parent()
	g.options_panel.offset_top = 66
	g.options_panel.offset_bottom = -170
	g.options_panel.hide()
	options.add_child(V.label("CANTADA E EFEITO",23,V.YELLOW,V.DISPLAY))
	g.ball_picker = OptionButton.new()
	options.add_child(g.ball_picker)
	g.ball_picker.item_selected.connect(func(i): g.called = g.ball_picker.get_item_id(i))
	g.pocket_picker = OptionButton.new()
	for i in 6: g.pocket_picker.add_item("Caçapa %d" % (i+1))
	g.pocket_picker.item_selected.connect(func(i): g.pocket = i)
	options.add_child(g.pocket_picker)
	g.bank_toggle = CheckButton.new()
	g.bank_toggle.text = "Via tabela"
	g.bank_toggle.toggled.connect(func(on): g.bank = on)
	options.add_child(g.bank_toggle)
	g.bank_toggle.hide()
	g.spin_label = V.label("",13,V.MUTED)
	g.spin_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	options.add_child(g.spin_label)
	g.spin_control = preload("res://game/billiards/spin_control.gd").new()
	g.spin_control.changed.connect(func(value):
		if g._my_turn(): g.spin = value)
	options.add_child(g.spin_control)
	var spin_row := HBoxContainer.new()
	spin_row.add_theme_constant_override("separation",4)
	options.add_child(spin_row)
	g._button(spin_row,"Puxar",func(): g.spin.y = clampf(g.spin.y-0.12,-0.7,0.7))
	g._button(spin_row,"Centro",func(): g.spin = Vector2.ZERO)
	g._button(spin_row,"Seguir",func(): g.spin.y = clampf(g.spin.y+0.12,-0.7,0.7))
	for button in spin_row.get_children(): button.add_theme_font_size_override("font_size",14)
	g.chalk_label = V.label("",13,V.MUTED)
	g.chalk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	options.add_child(g.chalk_label)
	g.chalk_bar = ProgressBar.new()
	g.chalk_bar.custom_minimum_size.y = 8
	g.chalk_bar.show_percentage = false
	options.add_child(g.chalk_bar)
	var footer := panel(root,Control.PRESET_BOTTOM_LEFT,Vector2(14,-118),350)
	var actions := HBoxContainer.new()
	footer.add_child(actions)
	g.shot_button = g._button(actions,"Dar tacada",g._request_shot)
	g.chalk_button = g._button(actions,"Passar giz",func(): g._command({"action":"chalk"}))
	g.place_button = g._button(footer,"Confirmar branca",func(): g._command({"action":"place","p":g.placement}))
	g.refuse_button = g._button(footer,"Recusar jogada",func(): g._command({"action":"refuse"}))
	g.accept_break = g._button(footer,"Aceitar mesa após saída",func(): g._command({"action":"break_accept"}))
	g.repeat_break = g._button(footer,"Repetir saída bloqueada",func(): g._command({"action":"break_repeat"}))
	g.controls_label = V.label("",12,V.MUTED)
	g.controls_label.custom_minimum_size = Vector2(320,34)
	g.controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(g.controls_label)
	var power_panel := panel(root,Control.PRESET_BOTTOM_RIGHT,Vector2(-105,-238),90)
	g.power_panel = power_panel.get_parent()
	power_panel.add_child(V.label("FORÇA",13,V.CREAM,V.NUMBERS))
	var strength_row := HBoxContainer.new()
	power_panel.add_child(strength_row)
	g.power_bar = ProgressBar.new()
	g.power_bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	g.power_bar.custom_minimum_size = Vector2(18,165)
	g.power_bar.show_percentage = false
	strength_row.add_child(g.power_bar)
	var slider := VSlider.new()
	slider.custom_minimum_size = Vector2(30,165)
	slider.min_value = 0.02
	slider.max_value = 1
	slider.step = 0.01
	slider.value = g.power
	slider.value_changed.connect(func(value): g.power = value)
	strength_row.add_child(slider)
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
	g.pause_menu.set_key_sport("sinuca")
