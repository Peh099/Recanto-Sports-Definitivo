extends RefCounted

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")

class Options extends HBoxContainer:
	signal item_selected(index: int)

	const PALETTE: Array[Color] = [
		VISUAL.MINT,
		VISUAL.CORAL,
		VISUAL.CYAN,
		VISUAL.YELLOW,
		VISUAL.LAVENDER,
		VISUAL.GOLF,
	]

	var selected := 0
	var _buttons: Array[Button] = []
	var _accents: Array[Color] = []
	var _tint_icons := false
	var _locked := false
	## Clean flat segmented-bar mode (no individual button borders or repeated icons).
	var segmented := false
	## Label size of the buttons (smaller for long lists of long names).
	var font_pixels := 23

	func configure(labels: Array, icon_name: String, accents: Array[Color] = []) -> void:
		add_theme_constant_override("separation", 3 if segmented else 8)
		_tint_icons = not icon_name.is_empty() and not segmented
		var group := ButtonGroup.new()
		for index in labels.size():
			var button := Button.new()
			button.text = labels[index]
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			button.toggle_mode = true
			button.button_group = group
			if _tint_icons:
				button.icon = UiStyle.icon(icon_name, true)
				button.add_theme_constant_override("icon_max_width", 20)
			button.pressed.connect(func():
				if _locked:
					return
				select(index)
				item_selected.emit(index))
			FX.juice(button, 1.02 if segmented else 1.03)
			_buttons.append(button)
			_accents.append(accents[index] if index < accents.size() else PALETTE[index % PALETTE.size()])
			add_child(button)
		select(0)

	func select(index: int) -> void:
		selected = clampi(index, 0, _buttons.size() - 1)
		for i in _buttons.size():
			var button := _buttons[i]
			var active := i == selected
			button.set_pressed_no_signal(active)
			if segmented:
				_style_segment(button, active, _accents[i])
			else:
				VISUAL.button(button, "primary" if active else "secondary", _accents[i], false)
				var ink: Color = VISUAL.NIGHT if active else VISUAL.CREAM
				if _tint_icons:
					for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
						button.add_theme_color_override("icon_" + state + "_color", ink)
				button.add_theme_font_override("font", VISUAL.DISPLAY)
				button.add_theme_font_size_override("font_size", font_pixels)
				button.add_theme_color_override("font_shadow_color", Color(Color.BLACK, 0.48) if not active else Color(_accents[i].lightened(0.55), 0.62))
				button.add_theme_constant_override("shadow_offset_y", 1)
				button.custom_minimum_size.y = 43
		_apply_locked_style()

	func _style_segment(button: Button, active: bool, accent: Color) -> void:
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.custom_minimum_size.y = 32
		var normal := StyleBoxFlat.new()
		normal.set_corner_radius_all(4)
		normal.content_margin_left = 10
		normal.content_margin_right = 10
		normal.content_margin_top = 4
		normal.content_margin_bottom = 4
		# Quiet treatment: the active segment is a lifted dark tile marked by an
		# accent underline and accent text, with no colored glow.
		if active:
			normal.bg_color = VISUAL.NIGHT.lightened(0.10)
			normal.border_color = accent
			normal.border_width_bottom = 3
		else:
			normal.bg_color = Color(1.0, 1.0, 1.0, 0.0)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = VISUAL.HOVER_BG if active else Color(1.0, 1.0, 1.0, 0.07)
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = VISUAL.PRESSED_BG if active else Color(1.0, 1.0, 1.0, 0.11)
		var disabled_sb := normal.duplicate() as StyleBoxFlat
		disabled_sb.bg_color = Color(VISUAL.NIGHT.lightened(0.10), 0.5) if active else Color(1.0, 1.0, 1.0, 0.0)
		disabled_sb.border_color = Color(accent, 0.4)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("hover_pressed", pressed)
		button.add_theme_stylebox_override("disabled", disabled_sb)
		button.add_theme_stylebox_override("focus", VISUAL.focus())
		var ink := accent.lightened(0.15) if active else Color(VISUAL.CREAM, 0.78)
		var hover_ink := accent.lightened(0.25) if active else VISUAL.CREAM
		button.add_theme_color_override("font_color", ink)
		button.add_theme_color_override("font_hover_color", hover_ink)
		button.add_theme_color_override("font_pressed_color", hover_ink)
		button.add_theme_color_override("font_focus_color", hover_ink)
		button.add_theme_color_override("font_disabled_color", Color(VISUAL.MUTED, 0.55))
		button.add_theme_font_override("font", VISUAL.BODY_BOLD)
		button.add_theme_font_size_override("font_size", font_pixels)
		button.remove_theme_color_override("font_shadow_color")

	func set_disabled(disabled: bool) -> void:
		for button in _buttons:
			button.disabled = disabled

	## Read-only: the choice still shows, clicks and focus pass it by, and
	## unselected options soften so it reads as controlled by the leader.
	func set_locked(locked: bool) -> void:
		_locked = locked
		_apply_locked_style()

	func _apply_locked_style() -> void:
		for i in _buttons.size():
			var button := _buttons[i]
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE if _locked else Control.MOUSE_FILTER_STOP
			button.focus_mode = Control.FOCUS_NONE if _locked else Control.FOCUS_ALL
			button.mouse_default_cursor_shape = Control.CURSOR_ARROW if _locked else Control.CURSOR_POINTING_HAND
			if _locked:
				button.modulate.a = 0.94 if i == selected else 0.48
			else:
				button.modulate.a = 1.0

	func option(index: int) -> Button:
		return _buttons[index]


static func add_to(parent: Control, title: String, labels: Array, icon: String, accents: Array[Color] = []) -> Options:
	var section := PanelContainer.new()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var background := VISUAL.surface(VISUAL.NIGHT.lightened(0.05), 14, 9)
	background.border_width_top = 2
	section.add_theme_stylebox_override("panel", background)
	parent.add_child(section)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	section.add_child(column)
	column.add_child(VISUAL.label(title.to_upper(), 17, VISUAL.CREAM, VISUAL.DISPLAY))
	var buttons := Options.new()
	buttons.configure(labels, icon, accents)
	column.add_child(buttons)
	return buttons


## Clean horizontal match-sheet row: uppercase label on the left, unified dark
## segmented rail on the right, separated by a thin hairline (no nested boxes).
static func add_row_to(parent: Control, title: String, labels: Array, accents: Array[Color] = [],
		font_size := 16) -> Options:
	var wrapper := VBoxContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrapper.add_theme_constant_override("separation", 5)
	parent.add_child(wrapper)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	wrapper.add_child(row)
	var caption := VISUAL.label(title.to_upper(), 13, Color(VISUAL.CREAM, 0.62), VISUAL.BODY_BOLD)
	caption.custom_minimum_size.x = 148
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caption.clip_text = true
	row.add_child(caption)
	var rail := PanelContainer.new()
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rail_sb := StyleBoxFlat.new()
	rail_sb.bg_color = Color(VISUAL.NIGHT, 0.72)
	rail_sb.border_color = Color(1.0, 1.0, 1.0, 0.08)
	rail_sb.set_border_width_all(1)
	rail_sb.set_corner_radius_all(6)
	rail_sb.set_content_margin_all(3)
	rail.add_theme_stylebox_override("panel", rail_sb)
	row.add_child(rail)
	var buttons := Options.new()
	buttons.segmented = true
	buttons.font_pixels = font_size
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.configure(labels, "", accents)
	rail.add_child(buttons)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color(1.0, 1.0, 1.0, 0.07)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(rule)
	return buttons
