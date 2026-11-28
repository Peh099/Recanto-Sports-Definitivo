extends CanvasLayer
## The end of a match, the same screen in all six sports: VITÓRIA / DERROTA /
## EMPATE, the score (or the golf placings), the XP and credits earned and
## the buttons. Outside an Olympiad: "Jogar de novo" (same rules and people;
## on LAN only the host restarts, guests wait) and "Voltar ao menu". In an
## Olympiad match (GameConfig meta "olimpiada_em_partida"): the points and
## medal this sport gave, and "Próximo esporte" (or "Resultado final"), which
## goes to the Olympiad panel, never to the main menu.
##
## Open it with show_end(host, info); info:
##   sport    olimpiada.gd id ("basquete", "tenis", …)
##   outcome  "win", "loss" or "draw"
##   score    the big line, e.g. "Casa  3 × 1  Visitante" ("" for none)
##   lines    smaller lines under it (golf placings, sets…), optional
##   reward   progresso_atleta.finish_match's result ({} for none)
##   again    Callable for "Jogar de novo", or Callable() when there is none
##   waiting  true on a LAN guest: "Aguardando o anfitrião" instead of "again"
##   back     Callable leaving the match (the sport's own way out); in an
##            Olympiad it is what "Próximo esporte" does too, since the menu
##            reopens the Olympiad panel by itself (sports_launcher.gd).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const OW := preload("res://game/ui/recanto/olimpiada_widgets.gd")
const PROGRESS := preload("res://game/core/progresso_atleta.gd")
const OLIMP := preload("res://game/core/olimpiada.gd")
const TITLES := {"win": "VITÓRIA!", "loss": "DERROTA", "draw": "EMPATE"}
const COLORS := {"win": VISUAL.MINT, "loss": VISUAL.CORAL, "draw": VISUAL.YELLOW}

var info: Dictionary = {}
var _panel: PanelContainer
var _olympiad_box: VBoxContainer
var _primary: Button

## Shows the end screen over [param host] (the sport's scene) and returns it.
static func show_end(host: Node, data: Dictionary) -> CanvasLayer:
	var old := host.get_node_or_null("FimDePartida")
	if old != null:
		old.queue_free()
	var screen: CanvasLayer = load("res://game/ui/recanto/fim_de_partida.gd").new()
	screen.name = "FimDePartida"
	screen.info = data
	host.add_child(screen)
	return screen

## True when this match is an Olympiad match.
static func in_olympiad() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var config: Node = tree.root.get_node_or_null("GameConfig") if tree != null else null
	return config != null and config.has_meta("olimpiada_em_partida")

func _ready() -> void:
	# Above everything of the match (versus intro 90, volleyball overlays 100),
	# below the loading cover (115).
	layer = 105
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var root := Control.new()
	root.theme = VISUAL.build()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(VISUAL.NIGHT, 0.6)
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outcome := String(info.get("outcome", "loss"))
	var accent: Color = COLORS.get(outcome, VISUAL.CORAL)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = 540
	var style := VISUAL.surface(VISUAL.PANEL, 24, 26, accent)
	style.set_border_width_all(3)
	style.shadow_color = Color(Color.BLACK, 0.5)
	style.shadow_size = 14
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var sport := String(info.get("sport", ""))
	box.add_child(_centered(VISUAL.label("%s  ·  FIM DE PARTIDA" % String(OLIMP.SPORT_NAMES.get(sport, sport)).to_upper(),
		16, VISUAL.MUTED, VISUAL.NUMBERS)))
	box.add_child(_centered(VISUAL.label(TITLES.get(outcome, "FIM DE JOGO"), 64, accent, VISUAL.DISPLAY)))
	var score := String(info.get("score", ""))
	if not score.is_empty():
		box.add_child(_centered(VISUAL.label(score, 30, VISUAL.CREAM, VISUAL.NUMBERS)))
	for line in info.get("lines", []):
		box.add_child(_centered(VISUAL.label(String(line), 18, VISUAL.CREAM)))
	var reward: Dictionary = info.get("reward", {})
	if not reward.is_empty():
		box.add_child(_centered(VISUAL.label(PROGRESS.reward_text(reward), 18, VISUAL.YELLOW, VISUAL.NUMBERS)))
	if in_olympiad():
		_olympiad_box = VBoxContainer.new()
		_olympiad_box.add_theme_constant_override("separation", 6)
		box.add_child(_olympiad_box)
		_fill_olympiad()
		# LAN guests get the result from the host a moment later.
		var room := get_tree().root.get_node_or_null("OlimpiadaLan")
		if room != null:
			room.connect("changed", _fill_olympiad)
	box.add_child(_buttons())
	_enter(outcome == "win")

func _centered(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

## The Olympiad part: what this sport gave this computer's athlete.
func _fill_olympiad() -> void:
	if not is_instance_valid(_olympiad_box):
		return
	for child in _olympiad_box.get_children():
		child.queue_free()
	var state: Dictionary = GameConfig.get_meta("olimpiada", {})
	var room := get_tree().root.get_node_or_null("OlimpiadaLan")
	var me := String(room.get("me")) if room != null else String(state.get("me", OLIMP.YOU))
	var band := OW.Band.new(4.0)
	_olympiad_box.add_child(band)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_olympiad_box.add_child(row)
	row.add_child(OW.Emblem.new(34.0))
	var mine: Variant = null
	for result in state.get("results", []):
		if String(result.sport) == String(info.get("sport", "")):
			mine = result.ranks.get(me)
	if mine is Dictionary:
		var place := int(mine.place)
		row.add_child(VISUAL.label("OLIMPÍADA  ·  %dº lugar  ·  +%s pts" % [place, OLIMP.points_text(float(mine.points))],
			20, VISUAL.CREAM, VISUAL.DISPLAY))
		if place <= 3:
			var medal := OW.Medal.new(OW.MEDALS[place - 1], -1, 30.0)
			medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(medal)
	else:
		row.add_child(VISUAL.label("OLIMPÍADA  ·  aguardando o resultado…", 18, VISUAL.MUTED, VISUAL.DISPLAY))
	if is_instance_valid(_primary):
		_primary.text = "Resultado final" if not state.is_empty() and OLIMP.is_finished(state) else "Próximo esporte"

func _buttons() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var back: Callable = info.get("back", Callable())
	if in_olympiad():
		# The Olympiad goes on: its panel (the menu reopens it), never the main menu.
		_primary = _button(row, "Próximo esporte", "primary", back)
		_fill_olympiad()
	else:
		var again: Callable = info.get("again", Callable())
		if bool(info.get("waiting", false)):
			var wait := _button(row, "Aguardando o anfitrião", "secondary", Callable())
			wait.disabled = true
		elif again.is_valid():
			_primary = _button(row, "Jogar de novo", "primary", again)
		var leave := _button(row, "Voltar ao menu", "secondary", back)
		if _primary == null:
			_primary = leave
	return row

func _button(row: Container, text: String, kind: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(200, 48)
	VISUAL.button(button, kind)
	if action.is_valid():
		button.pressed.connect(func():
			# Leave the overlay before the sport changes scene or restarts.
			queue_free()
			action.call())
	FX.juice(button, 1.04)
	row.add_child(button)
	return button

## The card pops in; a win also throws confetti (unless the menus are still).
func _enter(won: bool) -> void:
	if is_instance_valid(_primary):
		_primary.grab_focus.call_deferred()
	if FX.calm():
		return
	_panel.modulate.a = 0.0
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size * 0.5
	var tween := _panel.create_tween().set_parallel()
	tween.tween_property(_panel, "modulate:a", 1.0, 0.25)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.4).from(Vector2.ONE * 0.86)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if won:
		var root := get_child(0) as Control
		FX.confetti(root, Vector2(root.size.x * 0.5, _panel.position.y + 30.0), 110, 680.0)
