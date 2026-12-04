extends VBoxContainer

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const PAD_CONTROLS := preload("res://game/tennis/pad_controls.gd")
var pads_config: PAD_CONTROLS
var preferred_device := -1
var controller_status: Label
var binding_buttons: Array[Button] = []
var awaiting_binding := -1

func _ready() -> void:
	add_theme_constant_override("separation", 5)
	_label(self, "CONFIGURAR CONTROLE", 27)
	controller_status = _label(self, "", 15)
	controller_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var grid := GridContainer.new()
	grid.columns = 2
	add_child(grid)
	for action in range(9):
		_label(grid, ["Topspin (efeito p/ frente)", "Slice (cortada)", "Flat (batida reta)", "Lob (balão)", "Curta (deixadinha)", "Zona (câmera lenta)", "Especial / cancelar", "Rolada (esquiva)", "Velocidade da Zona"][action], 17)
		var button := _button(grid, "", func():
			awaiting_binding = action
			controller_status.text = "Pressione o botão desejado no controle. Esc ou Start cancela."
		)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		binding_buttons.append(button)
	_label(self, "Zona morta do analógico", 16)
	var deadzone := HSlider.new()
	deadzone.min_value = 0.08
	deadzone.max_value = 0.5
	deadzone.step = 0.02
	deadzone.value = pads_config.deadzone
	deadzone.custom_minimum_size.y = 24
	add_child(deadzone)
	deadzone.value_changed.connect(func(value):
		pads_config.deadzone = value
		pads_config.save()
	)
	var axes := HBoxContainer.new()
	add_child(axes)
	for component in range(2):
		var axis_choice := OptionButton.new()
		for axis in range(8):
			axis_choice.add_item(("Horizontal" if component == 0 else "Vertical") + " • eixo %d" % axis)
		axis_choice.select(pads_config.axis_x if component == 0 else pads_config.axis_y)
		axes.add_child(axis_choice)
		axis_choice.item_selected.connect(func(value):
			if component == 0: pads_config.axis_x = value
			else: pads_config.axis_y = value
			pads_config.save()
		)
	var vibration := CheckButton.new()
	vibration.text = "Vibração"
	vibration.button_pressed = pads_config.vibration
	add_child(vibration)
	vibration.toggled.connect(func(value):
		pads_config.vibration = value
		pads_config.save()
	)
	_button(self, "RESTAURAR BOTÕES PADRÃO", func():
		var device := _selected_device()
		if device >= 0: pads_config.reset(device)
		refresh()
	)
	Input.joy_connection_changed.connect(func(_device, _connected):
		awaiting_binding = -1
		refresh())
	visibility_changed.connect(func():
		awaiting_binding = -1
		if is_visible_in_tree():
			refresh())
	refresh()

func focus_first() -> void:
	for button in binding_buttons:
		if not button.disabled:
			button.grab_focus.call_deferred()
			return

func _selected_device() -> int:
	var devices := Input.get_connected_joypads()
	if devices.is_empty():
		return -1
	return preferred_device if preferred_device in devices else devices[0]

func refresh() -> void:
	var device := _selected_device()
	if device < 0:
		controller_status.text = "Conecte um controle por USB ou Bluetooth para remapear os botões."
	else:
		controller_status.text = Input.get_joy_name(device) + " • selecione uma ação para trocar o botão"
	for action in binding_buttons.size():
		var button := binding_buttons[action]
		button.disabled = device < 0
		button.text = "Conecte um controle" if device < 0 else pads_config.label(device, pads_config.binding(device, action))

func _input(event: InputEvent) -> void:
	if awaiting_binding < 0 or not is_visible_in_tree():
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index != JOY_BUTTON_START:
			pads_config.set_binding(event.device, awaiting_binding, event.button_index)
			preferred_device = event.device
	elif not (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		return
	awaiting_binding = -1
	refresh()
	get_viewport().set_input_as_handled()

func _label(parent: Node, text: String, size: int = 22) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", VISUAL.CREAM)
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size.y = 44
	VISUAL.button(button)
	parent.add_child(button)
	button.pressed.connect(callback)
	return button
