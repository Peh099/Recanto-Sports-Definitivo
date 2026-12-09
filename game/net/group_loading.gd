extends Node
## Online group / olympiad match: the loading screen everyone sees from the
## moment the leader presses "Começar partida" until the match is on. It
## covers the sport's room (no team picking, no "Pronto", no "Iniciar": the
## seats were chosen on the "Nova partida" page) while the people connect.
## If the connection fails, it says why and Esc / Enter goes back to the menu.
##
## Usage (a sport session, when its options carry "olimpiada"):
##   GROUP_LOADING.attach(self, "basquete", func(): return started, func(): return status.text)

const SHOWCASE := preload("res://game/ui/recanto/sports_showcase.gd")
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const MENU := "res://game/ui/menu.tscn"
## Words of a session's status text that mean the connection is over.
const FAILURE_WORDS := ["falha", "falhou", "desconect", "não foi possível", "não tem vaga", "lotad", "cheia", "encerrou", "esgotad", "parou de responder", "já começou", "incompatível"]

var sport := "basquete"
## Returns true once the match is on (the cover then fades away).
var done: Callable
## Returns the session's status text (shown small; also used to spot a failure).
var status: Callable
## Called instead of going to the menu when the player gives up (optional).
var leave: Callable

var _cover: CanvasLayer
var _card: PanelContainer
var _dots: Dots
var _detail: Label
var _key: PanelContainer
var _key_label: Label
var _hint: Label
var _clock := 0.0
var _finishing := false
var _failed := false
var _count_pattern := RegEx.create_from_string("^(\\d+) de (\\d+)")

## Seats as dots: filled for who is in, a pulsing ring for who is coming;
## with no count, three dots that bounce in turn (still connecting).
class Dots extends Control:
	var connected := 0
	var total := 0
	var failed := false
	var clock := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(26, 26)

	func set_count(now: int, all: int) -> void:
		connected = now
		total = all
		var shown := total if total > 0 else 3
		custom_minimum_size.x = shown * 22.0 - 6.0

	func _process(delta: float) -> void:
		clock += delta
		queue_redraw()

	func _draw() -> void:
		var y := size.y * 0.5
		if failed:
			var c := Vector2(9, y)
			draw_circle(c, 9.0, VISUAL.CORAL, true, -1.0, true)
			draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), VISUAL.NIGHT, 2.5, true)
			draw_line(c + Vector2(4, -4), c + Vector2(-4, 4), VISUAL.NIGHT, 2.5, true)
			return
		if total <= 0:
			for i in 3:
				var lift := maxf(0.0, sin(clock * 6.0 - i * 0.9)) * 4.0
				draw_circle(Vector2(8 + i * 22, y - lift), 5.0, Color(VISUAL.MINT, 0.55 + lift * 0.1), true, -1.0, true)
			return
		for i in total:
			var c := Vector2(8 + i * 22, y)
			if i < connected:
				draw_circle(c, 7.0, VISUAL.MINT, true, -1.0, true)
				draw_circle(c, 10.0, Color(VISUAL.MINT, 0.18), true, -1.0, true)
			else:
				var pulse := 0.35 + 0.35 * (0.5 + 0.5 * sin(clock * 4.0 + i))
				draw_arc(c, 7.0, 0.0, TAU, 24, Color(VISUAL.YELLOW, pulse), 2.0, true)

## Puts the loading screen over [param owner] (a sport session).
static func attach(owner: Node, sport_id: String, is_done: Callable, status_text: Callable,
		on_leave: Callable = Callable()) -> Node:
	var node: Node = load("res://game/net/group_loading.gd").new()
	node.name = "GroupLoading"
	node.sport = sport_id
	node.done = is_done
	node.status = status_text
	node.leave = on_leave
	owner.add_child(node)
	return node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover = SHOWCASE.new()
	_cover.tennis = sport == "tenis"
	_cover.volleyball = sport == "volei"
	_cover.soccer = sport == "futebol"
	_cover.billiards = sport == "sinuca"
	_cover.golf = sport == "golfe"
	_cover.context_text = "PARTIDA ONLINE"
	add_child(_cover)
	_cover.show_stage("CONECTANDO JOGADORES...", 0.08)
	var layer := CanvasLayer.new()
	layer.layer = 116
	add_child(layer)
	# A card right above the loading bar, on its left edge (the bar spans
	# 16 %–84 % of the width, its top 172 px from the bottom).
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_card)
	_card.anchor_left = 0.16
	_card.anchor_right = 0.84
	_card.anchor_top = 1.0
	_card.anchor_bottom = 1.0
	_card.offset_top = -236
	_card.offset_bottom = -184
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(row)
	_dots = Dots.new()
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_dots)
	_detail = VISUAL.label("", 18, VISUAL.CREAM, VISUAL.BODY_BOLD)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_detail)
	# The key to leave, drawn as a key cap.
	_key = PanelContainer.new()
	_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_key)
	_key_label = VISUAL.label("ESC", 13, VISUAL.CREAM, VISUAL.NUMBERS)
	_key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key.add_child(_key_label)
	_hint = VISUAL.label("Sair", 15, VISUAL.MUTED, VISUAL.BODY_BOLD)
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_hint)
	_style(false)
	_refresh()

## Card and key cap colors: calm while connecting, coral on a failure.
func _style(failed: bool) -> void:
	var accent: Color = VISUAL.CORAL if failed else VISUAL.MINT
	var card := VISUAL.surface(Color(VISUAL.NIGHT, 0.9), 14, 0, Color(accent, 0.55))
	card.content_margin_left = 16
	card.content_margin_right = 14
	card.content_margin_top = 10
	card.content_margin_bottom = 10
	card.shadow_color = Color(0, 0, 0, 0.35)
	card.shadow_size = 10
	_card.add_theme_stylebox_override("panel", card)
	var cap := VISUAL.surface(VISUAL.PANEL, 7, 0, Color(VISUAL.CREAM, 0.35))
	cap.content_margin_left = 9
	cap.content_margin_right = 9
	cap.content_margin_top = 3
	cap.content_margin_bottom = 3
	cap.border_width_bottom = 3
	_key.add_theme_stylebox_override("panel", cap)
	_detail.add_theme_color_override("font_color", VISUAL.CORAL if failed else VISUAL.CREAM)
	_dots.failed = failed

func _process(delta: float) -> void:
	if _finishing:
		return
	_clock += delta
	if done.is_valid() and bool(done.call()):
		_finish()
		return
	_refresh()

func _refresh() -> void:
	var text := String(status.call()).strip_edges() if status.is_valid() else ""
	var lower := text.to_lower()
	var failed := false
	for word in FAILURE_WORDS:
		if word in lower:
			failed = true
	if failed != _failed:
		_style(failed)
	_failed = failed
	if failed:
		_dots.custom_minimum_size.x = 18.0
		_cover.show_stage("NÃO FOI POSSÍVEL ENTRAR", 0.0)
		_detail.text = text
		_hint.text = "Voltar ao menu"
		return
	# "x de y jogadores conectados": the dots show who is in.
	var count := _count_pattern.search(text)
	if count != null:
		_dots.set_count(int(count.get_string(1)), int(count.get_string(2)))
	else:
		_dots.set_count(0, 0)
	_detail.text = text if not text.is_empty() else "Conectando todos os jogadores…"
	_hint.text = "Sair"
	# The bar creeps on while people connect; it fills when the match starts.
	_cover.show_stage("CONECTANDO JOGADORES...", 0.08 + 0.6 * (1.0 - exp(-_clock / 12.0)))

func _finish() -> void:
	_finishing = true
	_cover.show_stage("PRONTO", 1.0)
	await _cover.fade_out()
	queue_free()

func _input(event: InputEvent) -> void:
	if _finishing:
		return
	var back := event.is_action_pressed("ui_cancel") or (_failed and event.is_action_pressed("ui_accept"))
	if not back:
		return
	get_viewport().set_input_as_handled()
	_finishing = true
	if leave.is_valid():
		leave.call()
	GameConfig.goto_scene(MENU)
