extends VBoxContainer

signal play_requested(options: Dictionary)

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const TENNIS_SETUP := preload("res://game/tennis/setup_page.gd")
const CHOICES := preload("res://game/ui/recanto/choice_buttons.gd")

var room_mode := "local"
var _team := 0
var _title: Label
var _format: CHOICES.Options
var _length: CHOICES.Options
var _rules: CHOICES.Options
var _difficulty: CHOICES.Options
var _extra: CheckButton
var _fill: CheckButton
var _start: Button
var _team_choices: CHOICES.Options
var _lineups: Array[Label] = []

func _ready() -> void:
	custom_minimum_size.x = 660
	add_theme_constant_override("separation", 8)
	_title = VISUAL.label("PARTIDA LOCAL", 50, VISUAL.CREAM, VISUAL.DISPLAY)
	add_child(_title)
	_team_choices = CHOICES.add_to(self, "Lado", ["Casa", "Visitante"], "singleplayer", [VISUAL.CORAL, VISUAL.MINT])
	_team_choices.item_selected.connect(_select_team)
	var lineups := HBoxContainer.new()
	add_child(lineups)
	for side in range(2):
		var lineup := VISUAL.label("", 15, VISUAL.MUTED)
		lineup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lineup.size_flags_horizontal = SIZE_EXPAND_FILL
		lineups.add_child(lineup)
		_lineups.append(lineup)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)
	_format = CHOICES.add_to(grid, "Equipes", ["1 × 1", "2 × 2"], "multiplayer")
	_rules = CHOICES.add_to(grid, "Regras", ["Especiais", "Simples"], "star")
	_length = CHOICES.add_to(grid, "Duração", ["1 set", "Melhor de 3", "Torneio"], "trophy")
	for index in TENNIS_SETUP.DURATIONS.size():
		_length.option(index).tooltip_text = TENNIS_SETUP.DURATION_DETAILS[index]
	_difficulty = CHOICES.add_to(grid, "Nível dos bots", ["Iniciante", "Normal", "Difícil"], "gamepad")
	_difficulty.select(1)
	_format.item_selected.connect(func(_index): _refresh())
	_extra = _check("2º jogador local")
	_fill = _check("Preencher com bots")
	_start = Button.new()
	VISUAL.button(_start, "primary")
	_start.icon = UiStyle.icon("right", false, true)
	_start.add_theme_constant_override("icon_max_width", 22)
	_start.pressed.connect(_play)
	add_child(_start)
	open("local")

func open(kind: String) -> void:
	room_mode = kind
	var host := kind == "host"
	_title.text = "CRIAR SALA  ·  TÊNIS" if host else "PARTIDA LOCAL  ·  TÊNIS"
	_start.text = "Criar sala" if host else "Iniciar partida"
	_extra.visible = not host
	_fill.visible = host
	_refresh()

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

func _play() -> void:
	var bots: Array[Dictionary] = []
	for slot in range(4):
		bots.append(GameConfig.bot_character(slot % 2, slot).to_dict())
	play_requested.emit({
		"kind": room_mode, "team": _team, "count": (_format.selected + 1) * 2,
		"length": _length.selected, "simple": _rules.selected, "difficulty": _difficulty.selected,
		"local_two": _extra.button_pressed, "fill_bots": _fill.button_pressed, "bots": bots,
	})
