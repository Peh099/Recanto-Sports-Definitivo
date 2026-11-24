extends VBoxContainer
## Key list of one sport (menu CONTROLES and the pause menu): every command
## with its keyboard key and, for the sports that read it, its gamepad
## button. Pick a cell, then press the new key / mouse button (Teclado) or
## gamepad button / trigger (Controle). Esc or Start cancels. A key or button
## already on another command swaps with it. "Restaurar padrão" brings back
## the standard of both (game/core/teclas_esportes.gd).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")

## Sport id of the list ("basquete", "volei", "tenis", "futebol").
var sport := ""
var accent := VISUAL.CREAM
var _buttons: Dictionary = {}
var _pad_buttons: Dictionary = {}
var _status: Label
## Command waiting for its new key or button, "" when none.
var waiting := ""
## The wait is for a gamepad button (else a key or mouse button).
var waiting_pad := false

func _init(sport_id: String = "", tint: Color = VISUAL.CREAM) -> void:
	sport = sport_id
	accent = tint

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var with_pad := sport in KEYS.PAD_SPORTS
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var title := VISUAL.label(KEYS.SPORTS.get(sport, sport.to_upper()), 23, accent, VISUAL.DISPLAY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var reset := Button.new()
	reset.name = "Restaurar"
	reset.text = "Restaurar padrão"
	VISUAL.button(reset)
	reset.tooltip_text = "Volta às teclas e botões padrão deste esporte."
	reset.pressed.connect(func():
		KEYS.reset(sport)
		_cancel("Teclas e botões padrão restaurados.")
		refresh())
	head.add_child(reset)
	var grid := GridContainer.new()
	grid.columns = 3 if with_pad else 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	add_child(grid)
	grid.add_child(Control.new())
	grid.add_child(VISUAL.label("TECLADO", 13, VISUAL.MUTED, VISUAL.NUMBERS))
	if with_pad:
		grid.add_child(VISUAL.label("CONTROLE", 13, VISUAL.MUTED, VISUAL.NUMBERS))
	for entry in KEYS.COMMANDS[sport]:
		var command: String = entry[0]
		var name := VISUAL.label(entry[1], 15, VISUAL.MUTED)
		name.custom_minimum_size.x = 300
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name)
		var button := _cell("Tecla_" + command, "Clique e aperte a nova tecla ou botão do mouse. Esc cancela.")
		button.pressed.connect(_wait_for.bind(command, false))
		grid.add_child(button)
		_buttons[command] = button
		if with_pad:
			if KEYS.pad_command(sport, command):
				var pad := _cell("Controle_" + command, "Selecione e aperte o novo botão do controle (vale LT/RT). Start cancela.")
				pad.pressed.connect(_wait_for.bind(command, true))
				grid.add_child(pad)
				_pad_buttons[command] = pad
			else:
				var stick := VISUAL.label("Analógico esq.", 14, VISUAL.MUTED)
				stick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				grid.add_child(stick)
	_status = VISUAL.label("", 14, VISUAL.MINT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	refresh()

func _cell(node_name: String, hint: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.custom_minimum_size.x = 130
	VISUAL.button(button)
	button.tooltip_text = hint
	return button

## Shows the keys and buttons in use.
func refresh() -> void:
	for command in _buttons:
		(_buttons[command] as Button).text = "Aperte…" if command == waiting and not waiting_pad else KEYS.key(sport, command)
	for command in _pad_buttons:
		(_pad_buttons[command] as Button).text = "Aperte…" if command == waiting and waiting_pad else KEYS.pad_key(sport, command)

func _wait_for(command: String, pad: bool) -> void:
	waiting = command
	waiting_pad = pad
	_status.text = "%s: %s" % [KEYS.command_label(sport, command),
		"aperte o novo botão do controle (Start cancela)." if pad else "aperte a nova tecla ou botão do mouse (Esc cancela)."]
	_status.add_theme_color_override("font_color", VISUAL.YELLOW)
	refresh()

func _cancel(text: String) -> void:
	waiting = ""
	_status.text = text
	_status.add_theme_color_override("font_color", VISUAL.MINT)

func _input(event: InputEvent) -> void:
	if waiting.is_empty() or not is_visible_in_tree():
		return
	var cancel: bool = (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)
	if cancel:
		var command := waiting
		_cancel("")
		refresh()
		get_viewport().set_input_as_handled()
		_focus_cell(command)
		return
	var bind := KEYS.pad_bind_from_event(event) if waiting_pad else KEYS.bind_from_event(event)
	if bind.is_empty():
		# While waiting, the gamepad does not move the menu either.
		if event is InputEventJoypadButton or (waiting_pad and event is InputEventJoypadMotion):
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var command := waiting
	var swapped := KEYS.change_pad(sport, command, bind) if waiting_pad else KEYS.change(sport, command, bind)
	var shown := KEYS.pad_key(sport, swapped) if waiting_pad else KEYS.key(sport, swapped)
	if swapped.is_empty():
		_cancel("%s: %s." % [KEYS.command_label(sport, command), KEYS.label(bind)])
	else:
		_cancel("%s: %s · %s ficou com %s." % [KEYS.command_label(sport, command), KEYS.label(bind),
			KEYS.command_label(sport, swapped), shown])
	refresh()
	_focus_cell(command)

## After a change, the gamepad stays on the cell it changed.
func _focus_cell(command: String) -> void:
	var cell: Button = _pad_buttons.get(command) if waiting_pad else _buttons.get(command)
	if cell != null and cell.has_focus() == false and KEYS.using_pad():
		cell.grab_focus.call_deferred()
