extends LobbyPanel
## Tennis setup uses the same team cards and match footer as volleyball.
signal play_requested(options: Dictionary)

const COURT_PREVIEW := preload("res://game/tennis/court_preview.jpg")
const DURATIONS := ["1 set", "Melhor de 3", "Torneio curto"]
const DURATION_DETAILS := [
	"Set a 6 games · diferença de 2 · tie-break em 6–6",
	"Vence quem ganhar 2 sets · tie-break em 6–6",
	"1 set até 2 games · tie-break em 1–1",
]

var room_mode := "local"
var team := 0
var format: UiSelect
var match_length: UiSelect
var rules_choice: UiSelect
var difficulty: UiSelect
var extra_player: CheckButton
var fill_bots: CheckButton
var bot_looks: Array[Dictionary] = []
var displayed_rosters := [[], []]

func _ready() -> void:
	banner.hide()
	rules.hide()
	spectate_btn.hide()
	shuffle_btn.hide()
	invite_btn.hide()
	_tell.get_parent().hide()
	for card in [home, away]:
		card.custom_minimum_size.y = 200
	back_btn.set_meta("page_back", true)
	add_child(court_banner())
	move_child(get_child(-1), banner.get_index() + 1)

	var panel := PanelContainer.new()
	var background := UiStyle.flat_box(UiStyle.card().lerp(UiStyle.SECONDARY, 0.08), 13)
	background.set_content_margin_all(9)
	panel.add_theme_stylebox_override("panel", background)
	add_child(panel)
	move_child(panel, rules.get_index() + 1)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	panel.add_child(body)
	var settings := HBoxContainer.new()
	settings.add_theme_constant_override("separation", 8)
	body.add_child(settings)
	format = option(settings, "Jogadores por equipe", ["1v1", "2v2"])
	match_length = option(settings, "Duração", DURATIONS)
	rules_choice = option(settings, "Regras", ["Energia e especiais", "Simples"])
	difficulty = option(settings, "Nível dos bots", ["Iniciante", "Normal", "Difícil"])
	difficulty.selected = 1
	var duration_note := Label.new()
	UiStyle.style_label(duration_note, "small", UiStyle.muted())
	duration_note.text = DURATION_DETAILS[match_length.selected]
	body.add_child(duration_note)
	match_length.picked.connect(func(index): duration_note.text = DURATION_DETAILS[index])

	extra_player = check(body, "Segundo jogador neste computador")
	fill_bots = check(body, "Completar vagas com bots")
	extra_player.toggled.connect(func(_value): _refresh_teams())
	fill_bots.toggled.connect(func(_value): _refresh_teams())
	format.picked.connect(func(_value): _refresh_teams())
	difficulty.picked.connect(func(_value): _refresh_teams())
	side_pressed.connect(func(side: int):
		team = 0 if side > 0 else 1
		_refresh_teams()
	)
	start_pressed.connect(_request_match)

func open(kind: String) -> void:
	room_mode = kind
	var hosting := kind == "host"
	_title.text = "Hospedar tênis LAN" if hosting else "Partida local"
	start_btn.text = "Criar sala" if hosting else "Iniciar partida"
	extra_player.visible = not hosting
	fill_bots.visible = hosting
	if bot_looks.is_empty():
		for slot in range(4):
			bot_looks.append(GameConfig.bot_character(slot % 2, slot).to_dict())
	_refresh_teams()

func _refresh_teams() -> void:
	var look := GameConfig.character.to_dict() if GameConfig.character != null and DisplayServer.get_name() != "headless" else {}
	var side_size := format.selected + 1
	for side in range(2):
		var entries: Array = []
		for seat in range(side_size):
			var slot := seat * 2 + side
			if seat == 0 and side == team:
				entries.append({"kind": "human", "name": "Você", "cfg": look, "you": true})
			elif seat == 0 and room_mode == "local" and extra_player.button_pressed:
				entries.append({"kind": "human", "name": "Jogador 2"})
			elif room_mode == "local" or fill_bots.button_pressed:
				entries.append({"kind": "cpu", "name": "Bot", "cfg": bot_looks[slot] if DisplayServer.get_name() != "headless" else {}, "diff": difficulty.selected})
			else:
				entries.append({"kind": "empty"})
		var card := home if side == 0 else away
		if entries != displayed_rosters[side]:
			displayed_rosters[side] = entries
			card.set_roster(entries, side_size, false)
		card.set_selected(side == team, true)

func _request_match() -> void:
	play_requested.emit({
		"kind": room_mode, "team": team, "count": (format.selected + 1) * 2,
		"length": match_length.selected, "simple": rules_choice.selected, "difficulty": difficulty.selected,
		"local_two": extra_player.button_pressed, "fill_bots": fill_bots.button_pressed,
		"bots": bot_looks.duplicate(true),
	})

static func court_banner() -> PanelContainer:
	var frame := PanelContainer.new()
	frame.clip_contents = true
	frame.custom_minimum_size.y = 72
	frame.add_theme_stylebox_override("panel", UiStyle.flat_box(UiStyle.INK, 15))
	var picture := TextureRect.new()
	picture.texture = COURT_PREVIEW
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.modulate = Color(0.62, 0.72, 0.81)
	frame.add_child(picture)
	var label := Label.new()
	label.text = "Quadra Recanto"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UiStyle.font(UiStyle.FONT_BLACK))
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", UiStyle.INK)
	label.add_theme_constant_override("outline_size", 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(label)
	return frame

static func option(parent: Node, title: String, values: Array) -> UiSelect:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	var label := Label.new()
	label.text = title
	UiStyle.style_label(label, "small", UiStyle.text())
	column.add_child(label)
	var button := UiSelect.new(values)
	button.custom_minimum_size.y = 32
	button.open_up = true
	column.add_child(button)
	return button

static func check(parent: Node, title: String) -> CheckButton:
	var button := CheckButton.new()
	button.text = title
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, UiStyle.text())
	parent.add_child(button)
	return button
