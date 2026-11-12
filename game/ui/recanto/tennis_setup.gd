extends VBoxContainer

signal play_requested(options: Dictionary)

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const TENNIS_SETUP := preload("res://game/tennis/setup_page.gd")
const ART := preload("res://game/ui/recanto/tenis.png")

var room_mode := "local"
var _team := 0
var _title: Label
var _format: OptionButton
var _length: OptionButton
var _rules: OptionButton
var _difficulty: OptionButton
var _duration_note: Label
var _extra: CheckButton
var _fill: CheckButton
var _start: Button
var _team_choices: Array[Button] = []
var _lineups: Array[Label] = []

func _ready() -> void:
	custom_minimum_size.x = 660
	add_theme_constant_override("separation", 8)
	_title = VISUAL.label("PARTIDA LOCAL", 50, VISUAL.CREAM, VISUAL.DISPLAY)
	add_child(_title)
	var image := TextureRect.new()
	image.texture = ART
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.custom_minimum_size.y = 94
	image.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(image)
	var teams := HBoxContainer.new()
	add_child(teams)
	var group := ButtonGroup.new()
	for side in range(2):
		var accent := VISUAL.CORAL if side == 0 else VISUAL.MINT
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.NIGHT, 16, 12, accent))
		teams.add_child(panel)
		var column := VBoxContainer.new()
		panel.add_child(column)
		column.add_child(VISUAL.label("CASA" if side == 0 else "VISITANTE", 30, accent, VISUAL.DISPLAY))
		var lineup := VISUAL.label("", 17, VISUAL.MUTED)
		column.add_child(lineup)
		_lineups.append(lineup)
		var choice := Button.new()
		choice.toggle_mode = true
		choice.button_group = group
		choice.pressed.connect(_select_team.bind(side))
		column.add_child(choice)
		_team_choices.append(choice)
	var settings := GridContainer.new()
	settings.columns = 2
	settings.add_theme_constant_override("h_separation", 12)
	settings.add_theme_constant_override("v_separation", 8)
	add_child(settings)
	_format = _option(settings, "Jogadores por equipe", ["1 × 1", "2 × 2"])
	_length = _option(settings, "Duração", TENNIS_SETUP.DURATIONS)
	_rules = _option(settings, "Regras", ["Energia e especiais", "Simples"])
	_difficulty = _option(settings, "Nível dos bots", ["Iniciante", "Normal", "Difícil"])
	_difficulty.select(1)
	_duration_note = VISUAL.label(TENNIS_SETUP.DURATION_DETAILS[0], 15, VISUAL.MUTED)
	add_child(_duration_note)
	_format.item_selected.connect(func(_index): _refresh())
	_length.item_selected.connect(func(index): _duration_note.text = TENNIS_SETUP.DURATION_DETAILS[index])
	_extra = _check("Segundo jogador neste computador")
	_fill = _check("Completar vagas com bots")
	_start = Button.new()
	VISUAL.button(_start, "primary")
	_start.pressed.connect(_play)
	add_child(_start)
	open("local")

func open(kind: String) -> void:
	room_mode = kind
	var host := kind == "host"
	_title.text = "HOSPEDAR TÊNIS LAN" if host else "PARTIDA LOCAL"
	_start.text = "Criar sala" if host else "Iniciar partida"
	_extra.visible = not host
	_fill.visible = host
	_refresh()

func _option(parent: Control, title: String, choices: Array) -> OptionButton:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	parent.add_child(column)
	column.add_child(VISUAL.label(title, 16))
	var button := OptionButton.new()
	for choice in choices:
		button.add_item(choice)
	column.add_child(button)
	return button

func _check(title: String) -> CheckButton:
	var button := CheckButton.new()
	button.text = title
	button.toggled.connect(func(_value): _refresh())
	add_child(button)
	return button

func _select_team(side: int) -> void:
	_team = side
	_refresh()

func _refresh() -> void:
	var size := _format.selected + 1
	var local := room_mode == "local"
	for side in range(2):
		var selected := side == _team
		var seats := PackedStringArray()
		for seat in range(size):
			if seat == 0 and selected:
				seats.append("Você")
			elif seat == 0 and local and _extra.button_pressed:
				seats.append("Jogador 2")
			else:
				seats.append("Bot" if local or _fill.button_pressed else "Vaga livre")
		_lineups[side].text = "  ·  ".join(seats)
		var button := _team_choices[side]
		button.set_pressed_no_signal(selected)
		button.text = "Seu time" if selected else "Escolher lado"
		VISUAL.button(button, "primary" if selected else "secondary",
			VISUAL.CORAL if side == 0 else VISUAL.MINT)

func _play() -> void:
	var bots: Array[Dictionary] = []
	for slot in range(4):
		bots.append(GameConfig.bot_character(slot % 2, slot).to_dict())
	play_requested.emit({
		"kind": room_mode, "team": _team, "count": (_format.selected + 1) * 2,
		"length": _length.selected, "simple": _rules.selected, "difficulty": _difficulty.selected,
		"local_two": _extra.button_pressed, "fill_bots": _fill.button_pressed, "bots": bots,
	})
