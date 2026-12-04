extends RefCounted
const V := preload("res://game/ui/recanto/recanto_theme.gd")

static func panel(root: Control, preset: int, offset: Vector2, width: float) -> VBoxContainer:
	var p := PanelContainer.new()
	root.add_child(p)
	p.set_anchors_and_offsets_preset(preset)
	p.position += offset
	if preset in [Control.PRESET_BOTTOM_LEFT,Control.PRESET_BOTTOM_RIGHT,Control.PRESET_CENTER_BOTTOM]:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
		p.offset_top = -16
		p.offset_bottom = -16
	if preset in [Control.PRESET_CENTER_TOP,Control.PRESET_CENTER_BOTTOM]:
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
		p.offset_left = -width*0.5
		p.offset_right = width*0.5
	p.custom_minimum_size.x = width
	# The HUD panel every sport uses (recanto_theme.gd hud_panel).
	p.add_theme_stylebox_override("panel",V.surface(Color(V.PANEL,0.96),14,10,V.LINE))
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
	# Scoreboard at the top centre, as in the other sports.
	var top := panel(root,Control.PRESET_CENTER_TOP,Vector2(0,12),440)
	var score_row := HBoxContainer.new()
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation",14)
	top.add_child(score_row)
	score_row.add_child(V.label("EQUIPE 1",20,V.CORAL,V.DISPLAY))
	g.score_label = V.label("",28,V.CREAM,V.NUMBERS)
	score_row.add_child(g.score_label)
	score_row.add_child(V.label("EQUIPE 2",20,V.MINT,V.DISPLAY))
	g.turn_label = V.label("",15,V.CREAM,V.DISPLAY)
	g.turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(g.turn_label)
	g.status_label = V.label("",13,V.MUTED)
	g.status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	g.options_panel.offset_bottom = -255
	g.options_panel.hide()
	options.add_child(V.label("CANTADA E EFEITO",23,V.YELLOW,V.DISPLAY))
	options.add_child(V.label("Escolha somente o ponto de contato na branca.",13,V.MUTED))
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
	# Stroke buttons low in the middle; the command card (painel_comandos.gd)
	# has the bottom-left corner.
	var footer := panel(root,Control.PRESET_CENTER_BOTTOM,Vector2.ZERO,360)
	var actions := HBoxContainer.new()
	footer.add_child(actions)
	g.shot_button = g._button(actions,"Dar tacada",g._request_shot)
	g.chalk_button = g._button(actions,"Passar giz",func(): g._command({"action":"chalk"}))
	g.place_button = g._button(footer,"Confirmar branca",func(): g._command({"action":"place","p":g.placement}))
	g.refuse_button = g._button(footer,"Recusar jogada",func(): g._command({"action":"refuse"}))
	g.accept_break = g._button(footer,"Aceitar mesa após saída",func(): g._command({"action":"break_accept"}))
	g.repeat_break = g._button(footer,"Repetir saída bloqueada",func(): g._command({"action":"break_repeat"}))
	var power_panel := panel(root,Control.PRESET_BOTTOM_RIGHT,Vector2(-84,-238),68)
	g.power_panel = power_panel.get_parent()
	var power_title := V.label("FORÇA",13,V.CREAM,V.NUMBERS)
	power_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_panel.add_child(power_title)
	g.power_bar = ProgressBar.new()
	g.power_bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	g.power_bar.custom_minimum_size = Vector2(22,165)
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
