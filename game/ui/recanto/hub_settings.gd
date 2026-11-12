extends RefCounted

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const PAD := preload("res://game/tennis/pad_controls.gd")

static func system(box: VBoxContainer) -> void:
	box.add_child(VISUAL.label("CONFIGURAÇÕES DO SISTEMA", 46, VISUAL.CREAM, VISUAL.DISPLAY))
	box.add_child(VISUAL.label("ÁUDIO", 20, VISUAL.YELLOW, VISUAL.DISPLAY))
	for entry in [["master", "Volume geral"], ["music", "Música"], ["sfx", "Efeitos"], ["ambient", "Ambiente"], ["crowd", "Torcida"]]:
		var bus: String = entry[0]
		_slider(box, entry[1], 0.0, 1.0, 0.01, GameConfig.get_volume(bus), "%d%%",
			func(value): GameConfig.set_volume(bus, value), 100.0)
	box.add_child(VISUAL.label("VÍDEO", 20, VISUAL.LAVENDER, VISUAL.DISPLAY))
	var screen := OptionButton.new()
	for title in ["Janela", "Janela sem bordas", "Tela cheia"]:
		screen.add_item(title)
	screen.select(int(GameConfig.window_mode))
	_row(box, "Modo de exibição").add_child(screen)
	screen.item_selected.connect(func(index):
		GameConfig.window_mode = index as GameConfig.WindowMode
		_save_display())
	var fps := OptionButton.new()
	var limits := [0, 30, 60, 120, 144]
	for limit in limits:
		fps.add_item("Sem limite" if limit == 0 else "%d FPS" % limit)
	fps.select(limits.find(GameConfig.max_fps))
	if fps.selected < 0:
		fps.add_item("%d FPS" % GameConfig.max_fps)
		limits.append(GameConfig.max_fps)
		fps.select(limits.size() - 1)
	_row(box, "Limite de quadros").add_child(fps)
	fps.item_selected.connect(func(index):
		GameConfig.max_fps = limits[index]
		_save_display())
	_toggle(box, "Sincronização vertical", GameConfig.vsync, func(on):
		GameConfig.vsync = on
		_save_display())

static func controls(box: VBoxContainer) -> void:
	box.add_child(VISUAL.label("CONFIGURAÇÕES DE CONTROLE", 46, VISUAL.CREAM, VISUAL.DISPLAY))
	box.add_child(VISUAL.label("BASQUETE", 23, VISUAL.CORAL, VISUAL.DISPLAY))
	_slider(box, "Sensibilidade do mouse", 0.10, 3.0, 0.05, GameConfig.basketball_mouse_sensitivity, "%.2f×",
		func(value):
			GameConfig.basketball_mouse_sensitivity = value
			GameConfig.save_settings())
	box.add_child(VISUAL.label("WASD mover · Ctrl correr · Espaço pular · Q pegar ou proteger · E roubar ou dar toco", 15, VISUAL.MUTED))
	box.add_child(VISUAL.label("Mouse esquerdo arremessar · Mouse direito passar · X cancelar · C trocar de mão", 15, VISUAL.MUTED))
	box.add_child(VISUAL.label("TÊNIS", 23, VISUAL.MINT, VISUAL.DISPLAY))
	var pad := PAD.new()
	_slider(box, "Zona morta do analógico", 0.08, 0.50, 0.01, pad.deadzone, "%d%%",
		func(value):
			pad.deadzone = value
			pad.save(), 100.0)
	_toggle(box, "Vibração do controle", pad.vibration, func(on):
		pad.vibration = on
		pad.save())
	box.add_child(VISUAL.label("WASD mover · J topspin · K slice · L flat · I lob · O curta · Espaço rolada", 15, VISUAL.MUTED))
	box.add_child(VISUAL.label("Remapeie os botões do controle em Esc → Controles durante a partida de tênis.", 15, VISUAL.MUTED))

static func _save_display() -> void:
	GameConfig.apply_display.call_deferred()
	GameConfig.save_settings()

static func _row(box: VBoxContainer, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := VISUAL.label(title, 17)
	label.custom_minimum_size.x = 188
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	return row

static func _slider(box: VBoxContainer, title: String, low: float, high: float, step: float,
		initial: float, format: String, change: Callable, factor := 1.0) -> void:
	var row := _row(box, title)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = initial
	slider.custom_minimum_size = Vector2(245, 25)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in ["slider", "grabber_area", "grabber_area_highlight"]:
		var tint := VISUAL.LINE if key == "slider" else VISUAL.YELLOW
		var track := VISUAL.surface(tint, 4, 0, tint)
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		slider.add_theme_stylebox_override(key, track)
	row.add_child(slider)
	var readout := VISUAL.label(format % (initial * factor), 15, VISUAL.CREAM, VISUAL.NUMBERS)
	readout.custom_minimum_size.x = 66
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(readout)
	slider.value_changed.connect(func(value):
		readout.text = format % (value * factor)
		change.call(value))

static func _toggle(box: VBoxContainer, title: String, active: bool, action: Callable) -> void:
	var check := CheckButton.new()
	check.text = title
	check.button_pressed = active
	check.toggled.connect(action)
	box.add_child(check)
