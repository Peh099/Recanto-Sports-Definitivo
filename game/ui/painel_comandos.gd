class_name PainelComandos
extends CanvasLayer
## In-game command card shared by every sport.
##
## Two parts:
## - the compact card, bottom left: a few rows of "glyph + action" for what
##   the player can do right now (the sport calls set_rows() as the moment
##   changes: with the ball, on defence, charging a shot...), ending with
##   "F1  Mostrar todos os comandos";
## - F1 opens the full sheet: a drawn keyboard and mouse with the keys in use
##   lit and a callout on each, in tabs by situation (set_tabs()).
##
## Glyphs come from the player's keys (game/core/teclas_esportes.gd), so a
## changed key shows at once; on the gamepad the card shows its buttons.
##
## Usage:
##   painel = PainelComandos.make(self, "basquete")
##   painel.blocked = func(): return pause_menu.is_open()
##   painel.set_tabs([{"title": "GERAL", "color": VISUAL.YELLOW,
##       "items": [["mover", "Mover"], ["correr", "Correr"]]}, ...])
##   painel.set_rows([["arremessar", "(Segure) Arremessar"], ["passar", "Passar"]])
##
## A row or tab item is [what, text] (optionally a third entry: the callout
## colour). [i]what[/i] is a command of the sport ("arremessar") or one of:
## "mover" (the four move keys), "mira" (moving the mouse / right stick),
## "roda" (mouse wheel), "esc" (pause), "tecla:<name>" for a fixed key
## ("tecla:1", "tecla:Space") or "mouse:<button>" for a fixed mouse button
## ("mouse:2", the right one).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const MOUSE_ICON := "res://game/ui_icon/Keyboard & Mouse/Default/%s.png"
## Width of the glyph column of the compact card (px).
const GLYPH_W := 44.0
const ROW_FONT := 15
## Seconds the compact rows take to fade in after they change.
const FADE := 0.16
## Gamepad button -> glyph token of InputPrompts.
const PAD_TOKEN := {
	JOY_BUTTON_A: "face_down", JOY_BUTTON_B: "face_right", JOY_BUTTON_X: "face_left", JOY_BUTTON_Y: "face_up",
	JOY_BUTTON_BACK: "view", JOY_BUTTON_START: "start", JOY_BUTTON_LEFT_STICK: "lstick_press",
	JOY_BUTTON_RIGHT_STICK: "rstick_press", JOY_BUTTON_LEFT_SHOULDER: "lb", JOY_BUTTON_RIGHT_SHOULDER: "rb",
	JOY_BUTTON_DPAD_UP: "dpad_up", JOY_BUTTON_DPAD_DOWN: "dpad_down", JOY_BUTTON_DPAD_LEFT: "dpad_left",
	JOY_BUTTON_DPAD_RIGHT: "dpad_right",
}

## Sport whose keys are shown (teclas_esportes.gd ids).
var sport := ""
## Returns true while the game has a menu up (pause, results): the card and
## the sheet step aside.
var blocked: Callable
## Hides the compact card (intros, cutscenes); F1 still works.
var hidden := false
## Accent of the sheet's title.
var accent := VISUAL.YELLOW
## Extra room under the card (px), for a sport with something in that
## corner already (tennis: the energy box).
var lift := 0.0:
	set(value):
		lift = value
		if _card != null:
			_card.offset_bottom = -16.0 - value
			_card.offset_top = -16.0 - value

var _root: Control
var _card: PanelContainer
var _list: VBoxContainer
var _rows: Array = []
var _sig := ""
var _row_nodes: Array = []
var _tabs: Array = []
var _tab := 0
var _open := false
var _sheet: Control
var _sheet_panel: PanelContainer
var _tab_row: HBoxContainer
var _keyboard: Teclado
var _mouse: Mouse
var _title: Label
var _sheet_sig := ""


## Adds a card for [param sport_id] to [param host] and returns it.
static func make(host: Node, sport_id: String, layer_index := 6) -> PainelComandos:
	var panel := PainelComandos.new()
	panel.sport = sport_id
	panel.layer = layer_index
	host.add_child(panel)
	return panel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = VISUAL.build()
	add_child(_root)
	_build_card()
	_build_sheet()
	if _tabs.is_empty():
		set_tabs(default_tabs(sport))


# ------------------------------------------------------------------ API ---
## Rows of the compact card: [[what, text], ...] (see the class notes). Cheap
## to call every frame: the card is rebuilt only when something changed.
func set_rows(rows: Array) -> void:
	_rows = rows


## Tabs of the F1 sheet: [{"title", "color", "items": [[what, text, colour?]]}].
func set_tabs(tabs: Array) -> void:
	_tabs = tabs
	_tab = clampi(_tab, 0, maxi(0, tabs.size() - 1))
	_sheet_sig = ""
	if _tab_row != null:
		_build_tabs()


## Whether the F1 sheet is up.
func is_open() -> bool:
	return _open


## Opens or closes the F1 sheet.
func set_open(on: bool) -> void:
	if on == _open:
		return
	_open = on
	_sig = ""
	if _sheet == null:
		return
	if on:
		_sheet_sig = ""
		_refresh_sheet()
		_sheet.show()
		_sheet.modulate.a = 0.0
		_sheet_panel.scale = Vector2(0.96, 0.96)
		var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_sheet, "modulate:a", 1.0, 0.14)
		tween.tween_property(_sheet_panel, "scale", Vector2.ONE, 0.2)
	else:
		_sheet.hide()


## One tab per situation for sports that did not set their own: every
## command of the sport in one tab.
static func default_tabs(sport_id: String) -> Array:
	var items: Array = [["mover", "Mover"]]
	for entry in KEYS.COMMANDS.get(sport_id, []):
		if entry[0] in KEYS.MOVES:
			continue
		items.append([entry[0], String(entry[1])])
	return [{"title": "COMANDOS", "color": VISUAL.YELLOW, "items": items}]


# ------------------------------------------------------------ the card ---
func _build_card() -> void:
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", VISUAL.surface(Color(VISUAL.NIGHT, 0.68), 12, 10, Color(VISUAL.LINE, 0.55)))
	_root.add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_left = 16
	_card.offset_bottom = -16.0 - lift
	_card.offset_top = -16.0 - lift
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override("separation", 4)
	_card.add_child(_list)


func _pad() -> bool:
	return KEYS.using_pad() and sport in KEYS.PAD_SPORTS


func _is_blocked() -> bool:
	return blocked.is_valid() and bool(blocked.call())


func _process(_delta: float) -> void:
	var stop := _is_blocked()
	if stop and _open:
		set_open(false)
	var pad := _pad()
	# Tennis keeps its own gamepad setup: its card is for the keyboard.
	var shown := not stop and not hidden and GameConfig.show_control_hints \
		and not (KEYS.using_pad() and sport not in KEYS.PAD_SPORTS)
	_card.visible = shown and not _open
	if not shown:
		return
	var rows := _rows.duplicate()
	if not pad:
		rows.append(["tecla:F1", "Esconder comandos" if _open else "Mostrar todos os comandos"])
	var sig := str(pad)
	for row in rows:
		sig += "|" + _glyph_sig(String(row[0]), pad) + ":" + String(row[1])
	if sig != _sig:
		_sig = sig
		_fill_card(rows, pad)
	# A held command lights its row, like a key being pressed.
	var commands: Array = KEYS.COMMANDS.get(sport, []).map(func(e): return e[0])
	for i in mini(_row_nodes.size(), rows.size()):
		var what := String(rows[i][0])
		var lit := what in commands and KEYS.held(sport, what)
		(_row_nodes[i] as Control).modulate = Color(VISUAL.YELLOW, 1.0) if lit else Color.WHITE
	if _open:
		_refresh_sheet()


func _fill_card(rows: Array, pad: bool) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_row_nodes.clear()
	for row in rows:
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 8)
		var slot := CenterContainer.new()
		slot.custom_minimum_size = Vector2(GLYPH_W, 24)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(_glyph(String(row[0]), pad))
		line.add_child(slot)
		var text := VISUAL.label(String(row[1]), ROW_FONT, VISUAL.CREAM)
		text.add_theme_color_override("font_outline_color", Color(VISUAL.NIGHT, 0.8))
		text.add_theme_constant_override("outline_size", 3)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if String(row[0]) == "tecla:F1":
			text.add_theme_color_override("font_color", VISUAL.MUTED)
		line.add_child(text)
		_list.add_child(line)
		_row_nodes.append(line)
	_list.modulate.a = 0.35
	create_tween().tween_property(_list, "modulate:a", 1.0, FADE)


## What a glyph looks like, as text (to notice a change of key or device).
func _glyph_sig(what: String, pad: bool) -> String:
	var b := _bind_of(what, pad)
	return what + "=" + str(b)


## The bind behind [param what]: a key/mouse/pad bind, or a token dict
## {"t": "mover"|"mira"|"roda"|"esc"}.
func _bind_of(what: String, pad: bool) -> Dictionary:
	if what.begins_with("mouse:"):
		return {"t": "mouse", "c": int(what.substr(6))}
	if what.begins_with("tecla:"):
		var code := OS.find_keycode_from_string(what.substr(6))
		return {"t": "key", "c": code if code != KEY_NONE else KEY_F1}
	match what:
		"mover", "mira", "roda":
			return {"t": what}
		"esc":
			return {"t": "joyb", "c": JOY_BUTTON_START} if pad else {"t": "key", "c": KEY_ESCAPE}
	if pad and KEYS.pad_command(sport, what):
		var pb := KEYS.pad_bind(sport, what)
		if not pb.is_empty():
			return pb
	return KEYS.bind(sport, what)


## The glyph of one row: a key cap, a mouse picture or a gamepad button.
func _glyph(what: String, pad: bool) -> Control:
	var b := _bind_of(what, pad)
	match String(b.get("t", "")):
		"mover":
			return _texture(_pad_tex("lstick")) if pad else _keycap(KEYS.move_keys(sport))
		"mira":
			return _texture(_pad_tex("rstick")) if pad else _texture(load(MOUSE_ICON % "mouse_move"))
		"roda":
			return _texture(load(MOUSE_ICON % "mouse_scroll_vertical"))
		"mouse":
			return _texture(load(MOUSE_ICON % _mouse_file(int(b.get("c", 1)))))
		"joyb":
			return _texture(_pad_tex(String(PAD_TOKEN.get(int(b.c), "face_down"))))
		"joya":
			return _texture(_pad_tex("lt" if int(b.c) == JOY_AXIS_TRIGGER_LEFT else "rt"))
		"key":
			return _keycap(_cap_text(int(b.c)))
	return _keycap("—")


static func _mouse_file(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT: return "mouse_left"
		MOUSE_BUTTON_RIGHT: return "mouse_right"
		MOUSE_BUTTON_MIDDLE: return "mouse_scroll"
		MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2: return "mouse_side"
	return "mouse"


func _pad_tex(token: String) -> Texture2D:
	return InputPrompts._load_glyph(InputPrompts.Kind.GAMEPAD, InputPrompts.active_style(), token)


func _texture(tex: Texture2D) -> Control:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(28, 28)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Short text of a key on a cap: "ESPAÇO" -> "ESPAÇO", "Ctrl" -> "CTRL".
static func _cap_text(code: int) -> String:
	match code:
		KEY_ESCAPE: return "ESC"
		KEY_SEMICOLON: return "Ç"
		KEY_SHIFT: return "SHIFT"
		KEY_CTRL: return "CTRL"
		KEY_ALT: return "ALT"
		KEY_SPACE: return "ESPAÇO"
		KEY_TAB: return "TAB"
	return KEYS.label({"t": "key", "c": code}).to_upper()


static func _keycap(text: String) -> Control:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VISUAL.surface(VISUAL.CREAM, 5, 0, VISUAL.CREAM)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 1
	box.content_margin_bottom = 2
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_offset = Vector2(0, 2)
	box.shadow_size = 0
	box.border_width_bottom = 3
	box.border_color = Color("#c9bea6")
	cap.add_theme_stylebox_override("panel", box)
	var label := VISUAL.label(text, 13, VISUAL.NIGHT, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = 12
	cap.add_child(label)
	return cap


# ----------------------------------------------------------- the sheet ---
func _build_sheet() -> void:
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.hide()
	_root.add_child(_sheet)
	var shade := ColorRect.new()
	shade.color = Color(VISUAL.NIGHT, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(shade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(center)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	center.add_child(column)
	# Title tab sitting on the panel, like a label on a box.
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	var title_box := PanelContainer.new()
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_style := VISUAL.surface(accent, 12, 0, accent)
	title_style.content_margin_left = 26
	title_style.content_margin_right = 26
	title_style.content_margin_top = 4
	title_style.content_margin_bottom = 4
	title_style.corner_radius_bottom_left = 0
	title_style.corner_radius_bottom_right = 0
	title_box.add_theme_stylebox_override("panel", title_style)
	_title = VISUAL.label("", 26, VISUAL.NIGHT, VISUAL.DISPLAY)
	title_box.add_child(_title)
	head.add_child(title_box)
	_sheet_panel = PanelContainer.new()
	_sheet_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet_panel.add_theme_stylebox_override("panel", VISUAL.surface(Color(VISUAL.PANEL, 0.97), 16, 0, VISUAL.LINE))
	_sheet_panel.resized.connect(func(): _sheet_panel.pivot_offset = _sheet_panel.size * 0.5)
	column.add_child(_sheet_panel)
	var inner := VBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", 0)
	_sheet_panel.add_child(inner)
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 0)
	inner.add_child(_tab_row)
	var body := MarginContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left", "right"]:
		body.add_theme_constant_override("margin_" + edge, 26)
	body.add_theme_constant_override("margin_top", 10)
	body.add_theme_constant_override("margin_bottom", 8)
	inner.add_child(body)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 34)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	_keyboard = Teclado.new()
	row.add_child(_keyboard)
	_mouse = Mouse.new()
	row.add_child(_mouse)
	var foot := VISUAL.label("←  →  trocar aba    ·    Esc / F1  fechar    ·    Pausa › Controles  trocar teclas", 14, VISUAL.MUTED, VISUAL.NUMBERS)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var foot_box := MarginContainer.new()
	foot_box.add_theme_constant_override("margin_bottom", 12)
	foot_box.add_child(foot)
	inner.add_child(foot_box)
	_build_tabs()


func _build_tabs() -> void:
	for child in _tab_row.get_children():
		_tab_row.remove_child(child)
		child.queue_free()
	for i in _tabs.size():
		var tab: Dictionary = _tabs[i]
		var button := Button.new()
		button.text = String(tab.get("title", "")).to_upper()
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(190, 44)
		button.add_theme_font_override("font", VISUAL.DISPLAY)
		button.add_theme_font_size_override("font_size", 22)
		button.pressed.connect(func(): _pick_tab(i))
		_tab_row.add_child(button)
	_style_tabs()


func _style_tabs() -> void:
	var count := _tab_row.get_child_count()
	for i in count:
		var button := _tab_row.get_child(i) as Button
		var tint: Color = _tabs[i].get("color", VISUAL.YELLOW)
		var on := i == _tab
		var style := VISUAL.surface(tint if on else Color(tint.darkened(0.55), 0.9), 0, 6, tint if on else Color(0, 0, 0, 0))
		style.corner_radius_top_left = 16 if i == 0 else 0
		style.corner_radius_top_right = 16 if i == count - 1 else 0
		for state in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, style)
		var ink := VISUAL.NIGHT if on else Color(VISUAL.CREAM, 0.75)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, ink)


func _pick_tab(index: int) -> void:
	if _tabs.is_empty():
		return
	_tab = wrapi(index, 0, _tabs.size())
	_sheet_sig = ""
	_style_tabs()
	_refresh_sheet()


func _refresh_sheet() -> void:
	_title.text = "COMANDOS  ·  %s" % String(KEYS.SPORTS.get(sport, "SINUCA" if sport == "sinuca" else sport.to_upper()))
	if _tabs.is_empty():
		return
	var tab: Dictionary = _tabs[_tab]
	var tint: Color = tab.get("color", VISUAL.YELLOW)
	var sig := str(_tab)
	var keys := []   # [keycode, text, colour]
	var mouse := []  # [button or token, text, colour]
	var move_text := ""
	var move_color := tint
	for item in tab.get("items", []):
		var what := String(item[0])
		var text := String(item[1]).to_upper()
		var color: Color = item[2] if item.size() > 2 else tint
		var b := _bind_of(what, false)
		sig += "|%s=%s" % [what, str(b)]
		match String(b.get("t", "")):
			"mover":
				move_text = text
				move_color = color
			"mira":
				mouse.append(["mira", text, color])
			"roda":
				mouse.append([MOUSE_BUTTON_WHEEL_UP, text, color])
			"mouse":
				mouse.append([int(b.c), text, color])
			"key":
				keys.append([int(b.c), text, color])
	if sig == _sheet_sig:
		return
	_sheet_sig = sig
	var lit := {}
	for k in keys:
		lit[k[0]] = k[2]
	if not move_text.is_empty():
		for command in KEYS.MOVES:
			var mb := KEYS.bind(sport, command)
			if String(mb.get("t", "")) == "key":
				lit[int(mb.c)] = move_color
		var anchor := KEYS.bind(sport, "tras")
		if String(anchor.get("t", "")) == "key":
			keys.append([int(anchor.c), move_text, move_color])
	_keyboard.show_keys(lit, keys)
	_mouse.show_buttons(mouse)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_BACK:
			if _is_blocked():
				return
			set_open(not _open)
			get_viewport().set_input_as_handled()
			return
		if _open:
			if jb == JOY_BUTTON_B:
				set_open(false)
				get_viewport().set_input_as_handled()
			elif jb in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER]:
				_pick_tab(_tab - 1)
				get_viewport().set_input_as_handled()
			elif jb in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER]:
				_pick_tab(_tab + 1)
				get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if code == KEY_F1:
		if _is_blocked():
			return
		set_open(not _open)
		get_viewport().set_input_as_handled()
	elif _open and code == KEY_ESCAPE:
		set_open(false)
		get_viewport().set_input_as_handled()
	elif _open and code in [KEY_LEFT, KEY_RIGHT]:
		_pick_tab(_tab + (1 if code == KEY_RIGHT else -1))
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------- drawings ---
## A keyboard drawn key by key, the keys in use filled with their colour
## and a callout per command above (top rows) or below (bottom rows).
class Teclado:
	extends Control
	const U := 34.0
	const GAP := 4.0
	const CALL_H := 22.0
	const LEVEL := 28.0
	const LEVELS := 3
	const BAND := LEVEL * LEVELS + 6
	## [code, label, width in units] rows; null leaves a gap of that width.
	const LAYOUT := [
		[[KEY_ESCAPE, "ESC", 1.0], [null, "", 1.0], [KEY_F1, "F1", 1.0], [KEY_F2, "F2", 1.0], [KEY_F3, "F3", 1.0], [KEY_F4, "F4", 1.0], [null, "", 0.5],
			[KEY_F5, "F5", 1.0], [KEY_F6, "F6", 1.0], [KEY_F7, "F7", 1.0], [KEY_F8, "F8", 1.0], [null, "", 0.5],
			[KEY_F9, "F9", 1.0], [KEY_F10, "F10", 1.0], [KEY_F11, "F11", 1.0], [KEY_F12, "F12", 1.0]],
		[[KEY_QUOTELEFT, "'", 1.0], [KEY_1, "1", 1.0], [KEY_2, "2", 1.0], [KEY_3, "3", 1.0], [KEY_4, "4", 1.0], [KEY_5, "5", 1.0],
			[KEY_6, "6", 1.0], [KEY_7, "7", 1.0], [KEY_8, "8", 1.0], [KEY_9, "9", 1.0], [KEY_0, "0", 1.0], [KEY_MINUS, "-", 1.0],
			[KEY_EQUAL, "=", 1.0], [KEY_BACKSPACE, "⟵", 2.0]],
		[[KEY_TAB, "TAB", 1.5], [KEY_Q, "Q", 1.0], [KEY_W, "W", 1.0], [KEY_E, "E", 1.0], [KEY_R, "R", 1.0], [KEY_T, "T", 1.0],
			[KEY_Y, "Y", 1.0], [KEY_U, "U", 1.0], [KEY_I, "I", 1.0], [KEY_O, "O", 1.0], [KEY_P, "P", 1.0], [KEY_BRACKETLEFT, "´", 1.0],
			[KEY_BRACKETRIGHT, "[", 1.0], [KEY_BACKSLASH, "]", 1.5]],
		[[KEY_CAPSLOCK, "CAPS", 1.75], [KEY_A, "A", 1.0], [KEY_S, "S", 1.0], [KEY_D, "D", 1.0], [KEY_F, "F", 1.0], [KEY_G, "G", 1.0],
			[KEY_H, "H", 1.0], [KEY_J, "J", 1.0], [KEY_K, "K", 1.0], [KEY_L, "L", 1.0], [KEY_SEMICOLON, "Ç", 1.0], [KEY_APOSTROPHE, "~", 1.0],
			[KEY_ENTER, "ENTER", 2.25]],
		[[KEY_SHIFT, "SHIFT", 2.25], [KEY_Z, "Z", 1.0], [KEY_X, "X", 1.0], [KEY_C, "C", 1.0], [KEY_V, "V", 1.0], [KEY_B, "B", 1.0],
			[KEY_N, "N", 1.0], [KEY_M, "M", 1.0], [KEY_COMMA, ",", 1.0], [KEY_PERIOD, ".", 1.0], [KEY_SLASH, ";", 1.0], [-KEY_SHIFT, "SHIFT", 2.75]],
		[[KEY_CTRL, "CTRL", 1.5], [KEY_META, "WIN", 1.25], [KEY_ALT, "ALT", 1.5], [KEY_SPACE, "ESPAÇO", 6.5], [-KEY_ALT, "ALT GR", 1.5],
			[-KEY_META, "WIN", 1.25], [-KEY_CTRL, "CTRL", 1.5]],
	]
	var _lit := {}
	var _calls: Array = []
	var _rects := {}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(15.0 * U - GAP, BAND * 2 + 6.0 * U)
		var y := BAND
		for row in LAYOUT:
			var x := 0.0
			for key in row:
				var w: float = key[2] * U
				if key[0] != null:
					_rects[key[0]] = Rect2(x, y, w - GAP, U - GAP)
				x += w
			y += U

	## [param lit]: keycode -> colour; [param calls]: [[keycode, text, colour]].
	func show_keys(lit: Dictionary, calls: Array) -> void:
		_lit = lit
		_calls = []
		var font: Font = VISUAL.DISPLAY
		var merged := {}
		for c in calls:
			if not _rects.has(c[0]):
				continue
			if merged.has(c[0]):
				merged[c[0]][1] += "  /  " + String(c[1])
			else:
				merged[c[0]] = [c[0], String(c[1]), c[2]]
		var up: Array = []
		var down: Array = []
		for c in merged.values():
			var r: Rect2 = _rects[c[0]]
			(up if r.position.y < BAND + 3.0 * U else down).append(c)
		for side in [up, down]:
			side.sort_custom(func(a, b): return _rects[a[0]].get_center().x < _rects[b[0]].get_center().x)
			var ends := []
			ends.resize(LEVELS)
			ends.fill(-INF)
			for c in side:
				var r: Rect2 = _rects[c[0]]
				var w := font.get_string_size(c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
				var x := clampf(r.get_center().x - w * 0.5, -40.0, custom_minimum_size.x + 40.0 - w)
				# First level (nearest the keys) where it fits; else the one
				# that ends first, nudged right.
				var level := -1
				for l in LEVELS:
					if x >= ends[l] + 6.0:
						level = l
						break
				if level < 0:
					level = ends.find(ends.min())
					x = ends[level] + 6.0
				ends[level] = x + w
				# Callouts live in the bands above and below the keyboard.
				var top := (BAND - 6.0 - CALL_H - level * LEVEL) if side == up else (BAND + 6.0 * U + 2.0 + level * LEVEL)
				_calls.append({"rect": Rect2(x, top, w, CALL_H), "key": r, "up": side == up, "text": c[1], "color": c[2]})
		queue_redraw()

	func _draw() -> void:
		var font: Font = VISUAL.DISPLAY
		for code in _rects:
			var r: Rect2 = _rects[code]
			var real: int = absi(int(code))
			var on := _lit.has(real) and int(code) > 0
			var fill: Color = _lit[real] if on else Color("#3a4163")
			var box := StyleBoxFlat.new()
			box.bg_color = fill
			box.set_corner_radius_all(5)
			box.border_width_bottom = 3
			box.border_color = fill.darkened(0.35) if on else Color("#2a3050")
			draw_style_box(box, r)
			var text := _label(code)
			var pixels := 12 if text.length() > 2 else 14
			var ink := VISUAL.NIGHT if on else Color(VISUAL.CREAM, 0.6)
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
			draw_string(font, Vector2(r.get_center().x - width * 0.5, r.get_center().y + pixels * 0.36), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, ink)
		for c in _calls:
			var cr: Rect2 = c.rect
			var kr: Rect2 = c.key
			var from := Vector2(kr.get_center().x, kr.position.y if c.up else kr.end.y)
			var to := Vector2(clampf(from.x, cr.position.x + 6.0, cr.end.x - 6.0), cr.end.y if c.up else cr.position.y)
			draw_line(from, to, c.color, 2.0, true)
			draw_circle(from, 3.0, c.color)
			var chip := StyleBoxFlat.new()
			chip.bg_color = c.color
			chip.set_corner_radius_all(5)
			draw_style_box(chip, cr)
			draw_string(font, Vector2(cr.position.x + 8.0, cr.position.y + 16.0), c.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, VISUAL.NIGHT)

	func _label(code) -> String:
		for row in LAYOUT:
			for key in row:
				if key[0] == code:
					return key[1]
		return ""


## A mouse drawn with its buttons, the ones in use lit with a callout:
## left button to the left, right to the right, wheel on top, moving it below.
class Mouse:
	extends Control
	const BODY := Rect2(165, 62, 90, 132)
	var _calls: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(420, 250)

	## [param calls]: [[button or "mira", text, colour]].
	func show_buttons(calls: Array) -> void:
		_calls = calls
		queue_redraw()

	func _color_of(what) -> Variant:
		for c in _calls:
			if typeof(c[0]) != typeof(what):
				continue
			if c[0] == what or (what is int and what == MOUSE_BUTTON_WHEEL_UP and c[0] == MOUSE_BUTTON_MIDDLE):
				return c[2]
		return null

	func _draw() -> void:
		var body := BODY
		var shell := StyleBoxFlat.new()
		shell.bg_color = Color("#3a4163")
		shell.set_corner_radius_all(44)
		shell.border_width_bottom = 5
		shell.border_color = Color("#2a3050")
		draw_style_box(shell, body)
		var half := body.size.x * 0.5
		var top_h := body.size.y * 0.42
		for side in [0, 1]:
			var button := MOUSE_BUTTON_LEFT if side == 0 else MOUSE_BUTTON_RIGHT
			var tint: Variant = _color_of(button)
			var piece := StyleBoxFlat.new()
			piece.bg_color = tint if tint != null else Color("#4a5277")
			piece.corner_radius_top_left = 44 if side == 0 else 0
			piece.corner_radius_top_right = 44 if side == 1 else 0
			piece.corner_radius_bottom_left = 4
			piece.corner_radius_bottom_right = 4
			draw_style_box(piece, Rect2(body.position.x + side * half + (2 if side == 1 else 0), body.position.y,
				half - 2, top_h))
		var wheel_tint: Variant = _color_of(MOUSE_BUTTON_WHEEL_UP)
		var wheel := StyleBoxFlat.new()
		wheel.bg_color = wheel_tint if wheel_tint != null else Color("#2a3050")
		wheel.set_corner_radius_all(6)
		draw_style_box(wheel, Rect2(body.get_center().x - 6, body.position.y + 16, 12, 30))
		var font: Font = VISUAL.DISPLAY
		for c in _calls:
			var text: String = c[1]
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
			var anchor: Vector2
			var chip: Rect2
			var what: Variant = c[0]
			if what is String:
				what = -1
			match what:
				-1:
					anchor = Vector2(body.get_center().x, body.end.y)
					chip = Rect2(anchor.x - w * 0.5, body.end.y + 26, w, 22)
				MOUSE_BUTTON_LEFT:
					anchor = Vector2(body.position.x + 18, body.position.y + 24)
					chip = Rect2(clampf(anchor.x - 40 - w, -60.0, INF), anchor.y - 40, w, 22)
				MOUSE_BUTTON_RIGHT:
					anchor = Vector2(body.end.x - 18, body.position.y + 24)
					chip = Rect2(anchor.x + 40, anchor.y - 40, w, 22)
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_MIDDLE:
					anchor = Vector2(body.get_center().x, body.position.y + 16)
					chip = Rect2(anchor.x - w * 0.5, 0, w, 22)
				_:
					anchor = Vector2(body.position.x, body.get_center().y + 20)
					chip = Rect2(anchor.x - 30 - w, anchor.y, w, 22)
			var color: Color = c[2]
			var to := Vector2(clampf(anchor.x, chip.position.x + 6, chip.end.x - 6),
				chip.end.y if chip.end.y <= anchor.y else chip.position.y)
			draw_line(anchor, to, color, 2.0, true)
			draw_circle(anchor, 3.0, color)
			var box := StyleBoxFlat.new()
			box.bg_color = color
			box.set_corner_radius_all(5)
			draw_style_box(box, chip)
			draw_string(font, Vector2(chip.position.x + 8, chip.position.y + 16), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, VISUAL.NIGHT)
		if _color_of("mira") != null:
			var arrow := Color(_color_of("mira"))
			var center := Vector2(body.get_center().x, body.end.y + 12)
			draw_line(center + Vector2(-22, 0), center + Vector2(22, 0), arrow, 2.0, true)
			for s in [-1.0, 1.0]:
				draw_line(center + Vector2(22 * s, 0), center + Vector2(15 * s, -5), arrow, 2.0, true)
				draw_line(center + Vector2(22 * s, 0), center + Vector2(15 * s, 5), arrow, 2.0, true)
