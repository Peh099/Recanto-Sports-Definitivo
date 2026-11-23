extends VBoxContainer
## Key list of one sport on the menu's CONTROLES page: every command with a
## button showing its key. Click a button, then press the new key or mouse
## button (Esc cancels). A key already on another command swaps with it.
## "Restaurar padrão" goes back to the standard (game/core/teclas_esportes.gd).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")

## Sport id of the list ("basquete", "volei", "tenis", "futebol").
var sport := ""
var accent := VISUAL.CREAM
var _buttons: Dictionary = {}
var _status: Label
## Command waiting for its new key, "" when none.
var waiting := ""

func _init(sport_id: String = "", tint: Color = VISUAL.CREAM) -> void:
	sport = sport_id
	accent = tint

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var title := VISUAL.label(KEYS.SPORTS.get(sport, sport.to_upper()), 23, accent, VISUAL.DISPLAY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var reset := Button.new()
	reset.text = "Restaurar padrão"
	VISUAL.button(reset)
	reset.tooltip_text = "Volta às teclas padrão deste esporte."
	reset.pressed.connect(func():
		KEYS.reset(sport)
		_cancel("Teclas padrão restauradas.")
		refresh())
	head.add_child(reset)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	add_child(grid)
	for entry in KEYS.COMMANDS[sport]:
		var command: String = entry[0]
		var name := VISUAL.label(entry[1], 15, VISUAL.MUTED)
		name.custom_minimum_size.x = 200
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name)
		var button := Button.new()
		button.name = "Tecla_" + command
		button.custom_minimum_size.x = 120
		VISUAL.button(button)
		button.tooltip_text = "Clique e aperte a nova tecla ou botão do mouse. Esc cancela."
		button.pressed.connect(_wait_for.bind(command))
		grid.add_child(button)
		_buttons[command] = button
	_status = VISUAL.label("", 14, VISUAL.MINT)
	add_child(_status)
	refresh()

## Shows the keys in use.
func refresh() -> void:
	for command in _buttons:
		var button: Button = _buttons[command]
		button.text = "Aperte…" if command == waiting else KEYS.key(sport, command)

func _wait_for(command: String) -> void:
	waiting = command
	_status.text = "%s: aperte a nova tecla ou botão do mouse (Esc cancela)." % KEYS.command_label(sport, command)
	_status.add_theme_color_override("font_color", VISUAL.YELLOW)
	refresh()

func _cancel(text: String) -> void:
	waiting = ""
	_status.text = text
	_status.add_theme_color_override("font_color", VISUAL.MINT)

func _input(event: InputEvent) -> void:
	if waiting.is_empty() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		_cancel("")
		refresh()
		get_viewport().set_input_as_handled()
		return
	var bind := KEYS.bind_from_event(event)
	if bind.is_empty():
		return
	get_viewport().set_input_as_handled()
	var command := waiting
	var swapped := KEYS.change(sport, command, bind)
	if swapped.is_empty():
		_cancel("%s: %s." % [KEYS.command_label(sport, command), KEYS.label(bind)])
	else:
		_cancel("%s: %s · %s ficou com %s." % [KEYS.command_label(sport, command), KEYS.label(bind),
			KEYS.command_label(sport, swapped), KEYS.key(sport, swapped)])
	refresh()
