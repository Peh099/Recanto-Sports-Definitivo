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
	## Label size of the buttons (smaller for long lists of long names).
	var font_pixels := 23

	func configure(labels: Array, icon_name: String, accents: Array[Color] = []) -> void:
		add_theme_constant_override("separation", 8)
		_tint_icons = not icon_name.is_empty()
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
			FX.juice(button, 1.03)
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
