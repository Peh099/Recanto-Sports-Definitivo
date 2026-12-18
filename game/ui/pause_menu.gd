class_name PauseMenu
extends Control









signal opened
signal closed


signal seat_requested(side: int)

@export var pauses_tree: = true
var sports_style := false
const SPORTS_VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
## Sport shown on the sports-style pause tag ("RECANTO SPORTS / <sport>") and
## its color; set before the menu enters the tree.
var sport_label := "BASQUETE"
var sport_color := SPORTS_VISUAL.CORAL


func set_teams_available(on: bool) -> void :
	$PausePanel / PauseBox / TeamsBtn.visible = on






signal couch_changed
const PAD_KEYBOARD: = preload("res://game/ui/style/pad_keyboard.gd")
const PAD_NAV: = preload("res://game/ui/style/pad_nav.gd")
const COUCH_DROPIN: = preload("res://game/ui/couch_dropin.gd")
var dropin_room: = Callable()
var dropin_seated: = Callable()
var _dropin: CanvasLayer = null
var _controllers_btn: Button = null

func set_dropin_available(on: bool, room_fn: = Callable(), seated_fn: = Callable()) -> void :
	dropin_room = room_fn
	dropin_seated = seated_fn
	if _controllers_btn != null:
		_controllers_btn.visible = on

func _dropin_up() -> bool:
	return is_instance_valid(_dropin)

func _open_dropin() -> void :
	if _dropin_up():
		return
	$PausePanel.visible = false
	_dropin = COUCH_DROPIN.new()
	_dropin.free_bodies = dropin_room
	_dropin.seated_fn = dropin_seated
	_dropin.closed.connect( func():
		_dropin = null
		if _open:
			$PausePanel.visible = true
		couch_changed.emit())
	get_tree().current_scene.add_child(_dropin)


func open_teams() -> void :
	var b: = $PausePanel / PauseBox / TeamsBtn as Button
	if _open and b.visible and not _teams_up():
		b.pressed.emit()



func set_seat_options(blue_free: int, red_free: int, playing: bool) -> void :
	var box: = $TeamsPopup / TeamsBox
	var blue: Button = box.get_node("BlueBtn")
	var red: Button = box.get_node("RedBtn")
	var watch: Button = box.get_node("WatchBtn")
	blue.disabled = blue_free <= 0
	red.disabled = red_free <= 0
	blue.text = "join home" if blue_free > 0 else "home is full"
	red.text = "join away" if red_free > 0 else "away is full"
	blue.add_theme_color_override("font_color", Rules.HOME_COLOR)
	red.add_theme_color_override("font_color", Rules.AWAY_COLOR)
	watch.disabled = not playing

var _open: = false
var _prev_mouse_mode: = Input.MOUSE_MODE_VISIBLE


var teams_state: = Callable()
var _teams: CanvasLayer = null


var _code_panel: PanelContainer = null
var _code_val: Label = null
var _code_btn: Button = null
var _code_eye: EyeButton = null
var _code_pw: Label = null
var _code_shown: = false


var leave_override: = Callable()
var _custom_controls := false
var _controls_label: Label = null
## Sports: the "Controles" submenu with the keys of the sport being played
## (game/ui/recanto/teclas_painel.gd); null until set_key_sport.
var _keys_popup: PanelContainer = null
var _keys_list: Control = null
var _keys_changed := Callable()

func set_controls_text(text: String) -> void:
	_custom_controls = true
	if sports_style:
		var how: Button = $PausePanel/PauseBox/HowToBtn
		how.disabled = false
		how.focus_mode = FOCUS_ALL
	$HowToPopup/HowToBox/Manual.hide()
	if _controls_label != null:
		_controls_label.text = text
		return
	var controls := Label.new()
	_controls_label = controls
	controls.text = text
	if sports_style:
		controls.add_theme_color_override("font_color", SPORTS_VISUAL.CREAM)
		controls.custom_minimum_size.x = 470
		controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		UiStyle.style_label(controls, "body")
	var box: VBoxContainer = $HowToPopup/HowToBox
	box.add_child(controls)
	box.move_child(controls, box.get_child_count() - 2)
var _tutorial_skip: = Callable()

## Adds "Controles" to the pause menu: the keyboard and mouse keys of
## [param sport] ("basquete", "volei", "futebol"; teclas_esportes.gd), each
## one changeable. [param on_change] runs when the submenu closes, so the
## match can redraw its hints with the new keys.
func set_key_sport(sport: String, on_change := Callable()) -> void:
	_keys_changed = on_change
	var box: VBoxContainer = $PausePanel/PauseBox
	var button := Button.new()
	button.name = "KeysBtn"
	button.text = "Controles"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	SPORTS_VISUAL.button(button, "secondary")
	box.add_child(button)
	box.move_child(button, $PausePanel/PauseBox/SettingsBtn.get_index() + 1)
	_keys_popup = PanelContainer.new()
	_keys_popup.name = "KeysPopup"
	_keys_popup.hide()
	_keys_popup.add_theme_stylebox_override("panel", SPORTS_VISUAL.surface(SPORTS_VISUAL.PANEL, 24, 20, sport_color))
	add_child(_keys_popup)
	_keys_popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_keys_popup.offset_left = -470
	_keys_popup.offset_right = 470
	_keys_popup.offset_top = -330
	_keys_popup.offset_bottom = 330
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_keys_popup.add_child(column)
	column.add_child(SPORTS_VISUAL.label("CONTROLES  ·  " + sport_label, 36, SPORTS_VISUAL.CREAM, SPORTS_VISUAL.DISPLAY))
	var note := SPORTS_VISUAL.label("Escolha uma tecla ou botão e aperte o novo (teclado, mouse ou controle). Vale para este esporte; os outros ficam no menu CONTROLES.", 14, SPORTS_VISUAL.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_keys_list = preload("res://game/ui/recanto/teclas_painel.gd").new(sport, sport_color)
	_keys_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_keys_list)
	var back := Button.new()
	back.text = "Voltar"
	SPORTS_VISUAL.button(back)
	back.pressed.connect(_close_keys)
	column.add_child(back)
	button.pressed.connect(func():
		$PausePanel.visible = false
		_keys_list.call("refresh")
		_keys_popup.visible = true
		_focus_first_visible.call_deferred())

func _close_keys() -> void:
	if _keys_popup == null or not _keys_popup.visible:
		return
	_keys_popup.visible = false
	$PausePanel.visible = _open
	var keys_button := $PausePanel/PauseBox.get_node_or_null("KeysBtn") as Button
	if _open and keys_button != null and get_viewport().gui_get_focus_owner() == null:
		keys_button.grab_focus.call_deferred()
	if _keys_changed.is_valid():
		_keys_changed.call()

## The open submenus, the keys one included.
func _popups() -> Array:
	var popups: Array = [$SettingsPopup, $HowToPopup, $TeamsPopup]
	if _keys_popup != null:
		popups.append(_keys_popup)
	return popups


func set_tutorial_skip(cb: Callable) -> void :
	_tutorial_skip = cb
	var how: = $PausePanel / PauseBox / HowToBtn as Button
	if cb.is_valid():
		_style_pause_card(how, "arrowRight", "skip tutorial", "jump to the end", false)
	else:
		_style_pause_card(how, "question", "how to play", "controls & rules", false)
	_gate_howto()



func _gate_howto() -> void :
	var how: = $PausePanel / PauseBox / HowToBtn as Button
	var off: = not HowToPanel.available() and not _tutorial_skip.is_valid()
	how.disabled = off
	how.focus_mode = Control.FOCUS_NONE if off else Control.FOCUS_ALL
	if off:
		_style_pause_card(how, "question", "how to play", HowToPanel.closed_text(), false)




var _opened_frame: = -1
var _settings_washed: = false

func _ready() -> void :

	process_mode = Node.PROCESS_MODE_ALWAYS
	$PausePanel / PauseBox / ResumeBtn.pressed.connect( func(): set_open(false))
	$PausePanel / PauseBox / SettingsBtn.pressed.connect( func():
		$PausePanel.visible = false
		$SettingsPopup.visible = true


		if not _settings_washed:
			_settings_washed = true
			UiStyle.wash($SettingsPopup / SettingsBox / Panel)
			if sports_style:
				_sports_submenus())
	$SettingsPopup / SettingsBox / SettingsBackBtn.pressed.connect( func():
		$SettingsPopup.visible = false
		$PausePanel.visible = true)




	var settings_panel: = $SettingsPopup / SettingsBox / Panel as SettingsPanel

	settings_panel.recanto_settings = sports_style
	# O painel se reconstrói ao aplicar, resetar e reabrir; com recanto_style ele
	# reaplica o visual escuro a cada reconstrução em vez de voltar ao estilo claro.
	settings_panel.recanto_style = sports_style
	settings_panel.set_scope(SettingsPanel.Scope.ALL)
	settings_panel.retheme_requested.connect( func(_dark: bool):
		UiStyle.wash(self)
		settings_panel.rebuild()
		if sports_style:
			_sports_submenus.call_deferred())





	$PausePanel / PauseBox / TeamsBtn.pressed.connect( func():
		$PausePanel.visible = false
		_teams = PlayerListOverlay.open(
			func(side: int):
				_teams = null
				seat_requested.emit(side)
				set_open(false), 
			func():
				_teams = null
				if _open:
					$PausePanel.visible = true, 
			teams_state)



		if _teams != null and InputPrompts.using_gamepad():
			_focus_first_visible.call_deferred())
	_controllers_btn = Button.new()
	_controllers_btn.name = "ControllersBtn"
	_controllers_btn.visible = false
	$PausePanel / PauseBox.add_child(_controllers_btn)
	$PausePanel / PauseBox.move_child(_controllers_btn, $PausePanel / PauseBox / TeamsBtn.get_index() + 1)
	_controllers_btn.pressed.connect(_open_dropin)
	$PausePanel / PauseBox / HowToBtn.pressed.connect( func():


		if _tutorial_skip.is_valid():
			set_open(false)
			_tutorial_skip.call()
			return
		if not _custom_controls and not HowToPanel.available():
			return
		$PausePanel.visible = false
		$HowToPopup.visible = true)
	$HowToPopup / HowToBox / HowToBackBtn.pressed.connect( func():
		$HowToPopup.visible = false
		$PausePanel.visible = true)
	$PausePanel / PauseBox / MenuBtn.pressed.connect( func():
		if leave_override.is_valid():
			set_open(false)
			leave_override.call()
			return




		_set_paused(false)



		var local_match: = not Net.active and not Net.party\
		and not GameConfig.tutorial_finale\
		and get_tree().current_scene != null\
		and get_tree().current_scene.scene_file_path == "res://game/main/main.tscn"

		if Net.party:





			if Net.is_host:
				Net.send_event("to_lobby", {})
			Net.end_match()
		elif Net.active and Net.custom_lobby and Net.is_host:


			Net.send_event("to_lobby", {})
			Net.end_match()
		elif Net.active:


			Net.leave()
		if local_match:
			GameConfig.menu_return_local = true
		GameConfig.goto_scene("res://game/ui/menu.tscn"))
	$PausePanel / PauseBox / ExitBtn.pressed.connect( func():


		_set_paused(false)
		if Net.active:
			Net.leave()
		get_tree().quit())


	UiStyle.wash(self)



	for panel in [$PausePanel, $SettingsPopup, $HowToPopup, $TeamsPopup]:
		panel.visibility_changed.connect(_on_panel_shown.bind(panel))
	if sports_style:
		_restyle_sports_pause()
	else:
		_restyle_pause_menu()





func _restyle_pause_menu() -> void :
	var p: = $PausePanel as PanelContainer
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())


	if _tint == null:
		_tint = ColorRect.new()
		_tint.name = "Tint"
		_tint.color = Color(0.04, 0.05, 0.09, 0.45)
		_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tint.visible = _open
		add_child(_tint)
		move_child(_tint, 0)


	var sp: = $SettingsPopup as PanelContainer
	var ssb: = UiStyle.flat_box(Color(UiStyle.bg(), 0.93), 30)
	ssb.set_content_margin_all(22)
	sp.add_theme_stylebox_override("panel", ssb)
	p.anchor_left = 0.0
	p.anchor_right = 0.0
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = 48.0
	p.offset_right = 540.0
	p.offset_top = -250.0
	p.offset_bottom = 250.0
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box: = $PausePanel / PauseBox as VBoxContainer
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var title: = $PausePanel / PauseBox / PauseTitle as Label
	title.add_theme_font_override("font", UiStyle.font(UiStyle.FONT_BLACK))
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.remove_theme_constant_override("outline_size")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_pause_card($PausePanel / PauseBox / ResumeBtn, "arrowRight", 
		"resume", "back to the match", true)
	_style_pause_card($PausePanel / PauseBox / SettingsBtn, "gear", 
		"settings", "audio, video, display", false, UiStyle.MUTED)


	_style_pause_card($PausePanel / PauseBox / TeamsBtn, "multiplayer", 
		"teams & players", "view teams & players" if GameConfig.quick_match and Net.active\
		else "switch teams & manage players", false, UiStyle.HIGHLIGHT)
	if _controllers_btn != null:
		_style_pause_card(_controllers_btn, "gamepad", "controllers", "drop in or out", 
			false, UiStyle.SUCCESS)
	_style_pause_card($PausePanel / PauseBox / HowToBtn, "question", 
		"how to play", "controls & rules", false)
	_gate_howto()

	var m_title: = "back to menu"
	var m_sub: = "leave the match"
	if Net.party:
		m_title = "back to party"
		m_sub = "return to your squad"
	elif Net.active and Net.custom_lobby and Net.is_host:


		m_title = "back to lobby"
		m_sub = "return to the room"
	elif Net.active and Net.custom_lobby:
		m_sub = "leave the match and the room"

	_style_pause_card($PausePanel / PauseBox / MenuBtn, "home", m_title, m_sub, false)


	_style_pause_card($PausePanel / PauseBox / ExitBtn, "exit", "exit game", 
		"close the game", false, UiStyle.RED)




var _tint: ColorRect = null

func _style_pause_card(b: Button, icon_name: String, title: String, 
		sub: String, primary: bool, tint: = UiStyle.SECONDARY) -> void :
	b.text = ""
	b.custom_minimum_size = Vector2(452, 76)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.clip_contents = false
	var fill: = UiStyle.PRIMARY if primary else UiStyle.card()
	for state in [["normal", fill], ["hover", fill.lightened(0.06) if primary else fill.lerp(UiStyle.SECONDARY, 0.06)], 
			["pressed", fill.darkened(0.06)], 
			["disabled", Color(UiStyle.card(), 0.55)]]:
		b.add_theme_stylebox_override(String(state[0]), UiStyle.flat_box(state[1], 24))
	var ring: = UiStyle.flat_box(fill.lightened(0.06), 24)
	ring.set_border_width_all(4)
	ring.border_color = UiStyle.SECONDARY
	b.add_theme_stylebox_override("focus", ring)

	for c in b.get_children():
		c.queue_free()
	if primary:
		UiBackdrop.doodles(b, Color(1, 1, 1, 0.38))
	var pad: = MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	b.add_child(pad)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 15)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	var st: = UiStyle.sticker(icon_name, Color.WHITE if primary else tint, 54, 
		-0.08 if _tilt.size() % 2 == 0 else 0.06, UiStyle.INK if primary else Color.WHITE)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(st)
	var col: = VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var t: = Label.new()
	t.text = title
	UiStyle.style_label(t, "title", UiStyle.INK if primary else UiStyle.text())
	t.add_theme_font_size_override("font_size", 25)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(t)
	var s: = Label.new()
	s.text = sub
	UiStyle.style_label(s, "small", 
		Color(UiStyle.INK, 0.66) if primary else UiStyle.muted())
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(s)
	if b not in _tilt:
		_tilt.append(b)




var _tilt: Array = []
func _tilt_cards(delta: float) -> void :
	if _tilt.is_empty():
		return
	var vp: = get_viewport().get_visible_rect().size
	if vp.x <= 0.0:
		return
	var mouse: = get_viewport().get_mouse_position()
	var off: = (mouse / vp) - Vector2(0.5, 0.5)
	var k: = clampf(delta * 9.0, 0.0, 1.0)
	var depth: = 0
	for c in _tilt:
		var card: = c as Button
		if not is_instance_valid(card) or not card.is_visible_in_tree():
			continue
		card.offset_transform_enabled = true
		card.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
		var hovered: = card.has_focus() or card.get_global_rect().has_point(mouse)
		var recede: = 1.0 - 0.026 * float(depth)
		var fan: = 0.028 - 0.016 * float(depth)
		var want_rot: = 0.0 if hovered else fan - off.x * 0.06
		var want_scale: = 1.07 if hovered else recede - absf(off.x) * 0.012
		var want_x: = (52.0 if hovered else 8.0 * float(depth))\
		- off.x * (26.0 + 8.0 * float(depth))
		card.offset_transform_rotation = lerpf(
			card.offset_transform_rotation, want_rot, k)
		card.offset_transform_scale = card.offset_transform_scale.lerp(
			Vector2.ONE * want_scale, k)
		card.offset_transform_position.x = lerpf(
			card.offset_transform_position.x, want_x, k)
		card.z_index = 2 if hovered else 0
		depth += 1

func _on_panel_shown(panel: Control) -> void :




	if _open and panel.visible and InputPrompts.using_gamepad():
		_focus_first_visible.call_deferred()

func _set_paused(value: bool) -> void :

	if not is_inside_tree():
		return
	get_tree().paused = value

func is_open() -> bool:
	return _open

func toggle() -> void :
	set_open( not _open)

func set_open(value: bool) -> void :
	if value != _open:
		UiStyle.sfx("pause" if value else "unpause")
	_open = value
	if pauses_tree:
		_set_paused(value)
	_refresh_code_panel(value)
	$PausePanel.visible = value
	if _tint != null:
		_tint.visible = value


	$PausePanel / PauseBox / HowToBtn.visible = _custom_controls or pauses_tree or _tutorial_skip.is_valid()


	if not value:
		$SettingsPopup.visible = false
		$HowToPopup.visible = false
		$TeamsPopup.visible = false
		_close_keys()

		if is_instance_valid(_teams):
			_teams.queue_free()
		_teams = null

		if _dropin_up():
			_dropin.close()
	if value:



		UiStyle.pop_in($PausePanel)
		UiStyle.stagger_reveal($PausePanel / PauseBox, 0.05, 1)
		_opened_frame = Engine.get_process_frames()
		_prev_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Haptics.stop()
		opened.emit()
	else:
		Input.mouse_mode = _prev_mouse_mode
		closed.emit()




func _refresh_code_panel(opening: bool) -> void :



	var code: = Net.lobby_code()


	var want: = opening and code != "" and not GameConfig.quick_match
	if not want:
		if _code_panel != null:
			_code_panel.visible = false
		return
	_ensure_code_panel()
	_code_shown = false
	_refresh_code_text()
	_code_btn.text = "copy"
	_code_panel.visible = true

func _refresh_code_text() -> void :
	var code: = Net.lobby_code()
	_code_val.text = code if _code_shown else "•".repeat(code.length())
	_code_eye.shown = _code_shown
	var pw: = Net.password if Net.is_host and Net.privacy == Net.Priv.PASSWORD else ""
	_code_pw.visible = pw != ""
	_code_pw.text = "password: %s" % (pw if _code_shown else "•".repeat(pw.length()))

func _ensure_code_panel() -> void :
	if _code_panel != null:
		return
	_code_panel = PanelContainer.new()
	UiStyle.style_panel(_code_panel, UiStyle._AUTO, UiStyle.RADIUS)
	_code_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_code_panel.offset_top = 24.0
	_code_panel.offset_right = -24.0
	_code_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_code_panel.grow_vertical = Control.GROW_DIRECTION_END
	_code_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_code_panel)
	var pad: = MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + s, 12)
	_code_panel.add_child(pad)
	var v: = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pad.add_child(v)
	var head: = Label.new()
	head.text = "lobby code:"
	head.add_theme_font_override("font", UiStyle.font(UiStyle.FONT_XBOLD))
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", UiStyle.muted())
	v.add_child(head)


	var val_row: = HBoxContainer.new()
	val_row.add_theme_constant_override("separation", 8)
	v.add_child(val_row)
	_code_val = Label.new()
	_code_val.add_theme_font_override("font", UiStyle.font(UiStyle.FONT_XBOLD))
	_code_val.add_theme_font_size_override("font_size", 18)
	_code_val.add_theme_color_override("font_color", UiStyle.text())
	_code_val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val_row.add_child(_code_val)
	_code_eye = EyeButton.new()
	_code_eye.pressed.connect( func():
		_code_shown = not _code_shown
		_refresh_code_text())
	val_row.add_child(_code_eye)

	_code_pw = Label.new()
	_code_pw.add_theme_font_override("font", UiStyle.font(UiStyle.FONT_XBOLD))
	_code_pw.add_theme_font_size_override("font_size", 14)
	_code_pw.add_theme_color_override("font_color", UiStyle.muted())
	_code_pw.visible = false
	v.add_child(_code_pw)
	_code_btn = Button.new()
	_code_btn.text = "copy"
	UiStyle.style_button(_code_btn, "primary", 14)
	_code_btn.pressed.connect(_copy_code)
	v.add_child(_code_btn)

func _copy_code() -> void :
	var code: = Net.lobby_code()
	if code == "":
		return
	DisplayServer.clipboard_set(code)
	UiStyle.sfx("confirm")
	if _code_btn != null:
		_code_btn.text = "copied!"
		var tw: = create_tween()
		tw.tween_interval(1.2)
		tw.tween_callback( func(): if is_instance_valid(_code_btn): _code_btn.text = "copy")





const _NAV_FIRST: = 0.42
const _NAV_REPEAT: = 0.11
const _NAV_DEBOUNCE: = 0.07
const _BTN_DEBOUNCE: = 0.22
var _nav_dir: = ""
var _nav_repeat: = 0.0
var _nav_cd: = 0.0
var _acc_cd: = 0.0
var _can_cd: = 0.0
var _tab_cd: = 0.0

func _process(delta: float) -> void :
	if _open:
		_poll_nav(delta)
		if not sports_style:
			_tilt_cards(delta)

func _poll_nav(delta: float) -> void :
	if PAD_KEYBOARD.is_open():
		return
	var _fo: = get_viewport().gui_get_focus_owner()
	if _fo is LineEdit or _fo is TextEdit:
		return
	_nav_cd = maxf(_nav_cd - delta, 0.0)
	_acc_cd = maxf(_acc_cd - delta, 0.0)
	_can_cd = maxf(_can_cd - delta, 0.0)
	_tab_cd = maxf(_tab_cd - delta, 0.0)

	if UiStyle.dialog_active():
		UiStyle.drive_dialog(delta)
		return

	if _tab_cd <= 0.0 and UiSelect.active == null and ($SettingsPopup.visible or $HowToPopup.visible):
		var panel: Control = $SettingsPopup / SettingsBox / Panel if $SettingsPopup.visible else $HowToPopup / HowToBox / Manual
		if LocalPlayers.ui_just_pressed("menu_zone_next"):
			_tab_cd = _BTN_DEBOUNCE
			panel.call("cycle_tab", 1)
			return
		elif LocalPlayers.ui_just_pressed("menu_zone_prev"):
			_tab_cd = _BTN_DEBOUNCE
			panel.call("cycle_tab", -1)
			return

	if _dropin_up() and _dropin.swallows_nav():
		return

	if _keys_list != null and not String(_keys_list.get("waiting")).is_empty():
		return

	if LocalPlayers.ui_just_pressed("ui_accept") and _acc_cd <= 0.0:
		_acc_cd = _BTN_DEBOUNCE
		_activate(get_viewport().gui_get_focus_owner() as Control)


	if LocalPlayers.ui_just_pressed("ui_cancel") and _can_cd <= 0.0\
	and Engine.get_process_frames() != _opened_frame:
		_can_cd = _BTN_DEBOUNCE
		_nav_back()
		return

	var dir: = ""
	if LocalPlayers.ui_pressed("ui_down"): dir = "down"
	elif LocalPlayers.ui_pressed("ui_up"): dir = "up"
	elif LocalPlayers.ui_pressed("ui_right"): dir = "right"
	elif LocalPlayers.ui_pressed("ui_left"): dir = "left"
	if dir == "":
		_nav_dir = ""
		return
	if dir != _nav_dir:
		_nav_dir = dir
		_nav_repeat = _NAV_FIRST
		if _nav_cd <= 0.0:
			_nav_cd = _NAV_DEBOUNCE
			_nav_step(dir)
	elif _nav_repeat <= 0.0:
		_nav_repeat = _NAV_REPEAT
		_nav_step(dir)
	else:
		_nav_repeat -= delta

func _activate(foc: Control) -> void :
	if foc is UiSelect and not (foc as UiSelect).is_open():
		(foc as UiSelect).open_and_focus()
	elif foc is BaseButton and not (foc as BaseButton).disabled:
		var b: = foc as BaseButton
		if b.toggle_mode:
			b.button_pressed = not b.button_pressed
			UiStyle.sfx("tick")
		else:
			b.pressed.emit()
	elif foc == null:
		_focus_first_visible()

func _nav_step(dir: String) -> void :
	if UiSelect.active != null:
		UiSelect.active.step_focus(dir)
		return
	var foc: = get_viewport().gui_get_focus_owner() as Control
	if foc == null or not foc.is_visible_in_tree():
		_focus_first_visible()
		return

	if foc is Range and (dir == "left" or dir == "right"):
		var r: = foc as Range

		var st: float = maxf(r.step, (r.max_value - r.min_value) / 10.0)
		r.value += st if dir == "right" else - st
		UiStyle.sfx("tick")
		return


	var nxt: = PAD_NAV.neighbor(foc, dir, _nav_root())


	if nxt != null and _teams_up() and not _teams.is_ancestor_of(nxt):
		return
	if nxt != null and _dropin_up() and not _dropin.is_ancestor_of(nxt):
		return
	if nxt != null and nxt != foc:
		nxt.grab_focus()
		PAD_NAV.follow(nxt)
		UiStyle.sfx("hover")


func _nav_root() -> Node:
	if _teams_up():
		return _teams
	if _dropin_up():
		return _dropin.nav_root()
	for popup in _popups():
		if (popup as Control).visible:
			return popup
	return $PausePanel


func _teams_up() -> bool:
	return is_instance_valid(_teams) and _teams.visible

func _nav_back() -> void :
	if UiSelect.active != null:
		UiSelect.active.close()
		return
	if _dropin_up():
		_dropin.back()
		return

	if _teams_up():
		_teams.queue_free()
		_teams = null
		$PausePanel.visible = true
		return

	if _keys_popup != null and _keys_popup.visible:
		_close_keys()
		return
	for popup in [$SettingsPopup, $HowToPopup, $TeamsPopup]:
		if (popup as Control).visible:
			(popup as Control).visible = false
			$PausePanel.visible = true
			return
	set_open(false)

func _focus_first_visible() -> void :
	if _teams_up():

		var pick: Callable = _teams.get_meta("first_focus", Callable())
		var first: Control = pick.call() if pick.is_valid() else null
		if first != null and first.is_visible_in_tree():
			first.grab_focus()
		return
	var root: Control = null
	for c in [$PausePanel] + _popups():
		if (c as Control).visible:
			root = c
			break
	if root == null:
		return
	for b in root.find_children("*", "BaseButton", true, false):
		var btn: = b as BaseButton
		if btn != null and btn.is_visible_in_tree() and not btn.disabled\
		and btn.focus_mode != Control.FOCUS_NONE:
			btn.grab_focus()
			return

func _input(event: InputEvent) -> void :



	if not _open:
		return
	# Start closes the pause as it opened it (B goes back one step).
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START \
			and Engine.get_process_frames() != _opened_frame:
		set_open(false)
		get_viewport().set_input_as_handled()
		return


	if LocalPlayers.consume_foreign_ui(event):
		get_viewport().set_input_as_handled()
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return





	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		return
	if event is InputEventMouseButton or (event is InputEventMouseMotion\
	and (event as InputEventMouseMotion).relative.length() > 6.0):
		if get_viewport().gui_get_focus_owner() != null:
			get_viewport().gui_release_focus.call_deferred()
		return
	for a in ["ui_accept", "ui_up", "ui_down", "ui_left", "ui_right", "ui_cancel"]:
		if event.is_action_pressed(a):
			get_viewport().set_input_as_handled()
			return

func _restyle_sports_pause() -> void:
	theme = SPORTS_VISUAL.build()
	_tint = ColorRect.new()
	_tint.color = Color("#0b0f14b8")
	_tint.mouse_filter = MOUSE_FILTER_IGNORE
	_tint.hide()
	add_child(_tint)
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(_tint, 0)
	var panel: PanelContainer = $PausePanel
	panel.add_theme_stylebox_override("panel", SPORTS_VISUAL.surface(SPORTS_VISUAL.PANEL, 24, 24, sport_color))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	panel.offset_left = 40
	panel.offset_right = 428
	panel.offset_top = -218
	panel.offset_bottom = 218
	var box: VBoxContainer = $PausePanel/PauseBox
	box.add_theme_constant_override("separation", 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	# Top row: the sport tag, and "Sair do jogo" tucked in the corner (moved
	# out of the list below, so it is not taken for "Voltar ao menu").
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	box.move_child(top, 0)
	var tag := SPORTS_VISUAL.label("RECANTO SPORTS  /  " + sport_label, 13, sport_color, SPORTS_VISUAL.NUMBERS)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.clip_text = true
	top.add_child(tag)
	var title: Label = $PausePanel/PauseBox/PauseTitle
	title.text = "PARTIDA PAUSADA"
	title.add_theme_font_override("font", SPORTS_VISUAL.DISPLAY)
	title.add_theme_font_size_override("font_size", 43)
	title.add_theme_color_override("font_color", SPORTS_VISUAL.CREAM)
	title.remove_theme_constant_override("outline_size")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var labels := {
		"ResumeBtn": "Continuar partida", "SettingsBtn": "Configurações", "TeamsBtn": "Equipes",
		"ControllersBtn": "Controles conectados", "HowToBtn": "Como jogar",
		"MenuBtn": "Voltar ao menu",
	}
	for key in labels:
		var button: Button = box.get_node(key)
		button.text = labels[key]
		button.icon = null
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		SPORTS_VISUAL.button(button, "primary" if key == "ResumeBtn" else "secondary")
	var exit: Button = box.get_node("ExitBtn")
	exit.reparent(top, false)
	exit.text = "Sair do jogo"
	exit.icon = null
	exit.tooltip_text = "Fecha o Recanto Sports."
	SPORTS_VISUAL.button(exit, "secondary", SPORTS_VISUAL.CORAL)
	exit.custom_minimum_size = Vector2(0, 30)
	exit.size_flags_horizontal = Control.SIZE_SHRINK_END
	exit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exit.add_theme_font_size_override("font_size", 13)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		exit.add_theme_color_override(state, SPORTS_VISUAL.CORAL.lightened(0.15))
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style := exit.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		if style != null:
			style.content_margin_top = 4
			style.content_margin_bottom = 4
			style.content_margin_left = 10
			style.content_margin_right = 10
			if state == "normal":
				style.bg_color = Color(SPORTS_VISUAL.CORAL, 0.12)
			exit.add_theme_stylebox_override(state, style)
	_sports_submenus()

func _sports_submenus() -> void:
	for popup in [$SettingsPopup, $HowToPopup]:
		popup.add_theme_stylebox_override("panel", SPORTS_VISUAL.surface(SPORTS_VISUAL.PANEL, 24, 20))
	var how_popup: PanelContainer = $HowToPopup
	how_popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	how_popup.offset_left = -360
	how_popup.offset_right = 360
	how_popup.offset_top = -175
	how_popup.offset_bottom = 175
	for back in [$SettingsPopup/SettingsBox/SettingsBackBtn, $HowToPopup/HowToBox/HowToBackBtn]:
		back.text = "Voltar"
		SPORTS_VISUAL.button(back)
	var how_back: Button = $HowToPopup/HowToBox/HowToBackBtn
	how_back.custom_minimum_size = Vector2(220, 44)
	how_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var settings_title: Label = $SettingsPopup/SettingsBox/SettingsTitle
	var how_title: Label = $HowToPopup/HowToBox/HowToTitle
	settings_title.text = "CONFIGURAÇÕES"
	how_title.text = "COMO JOGAR"
	for title in [settings_title, how_title]:
		title.add_theme_font_override("font", SPORTS_VISUAL.DISPLAY)
		title.add_theme_font_size_override("font_size", 36)
		title.add_theme_color_override("font_color", SPORTS_VISUAL.CREAM)
	SPORTS_VISUAL.style_settings($SettingsPopup/SettingsBox/Panel)
