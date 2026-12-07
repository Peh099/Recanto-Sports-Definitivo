extends RefCounted

const NIGHT := Color("#0b0f14")
const PANEL := Color("#151c26")
const PANEL_GLASS := Color("#151c26cc")
const CREAM := Color("#f4f7fb")
const MUTED := Color("#93a3b8")
const CORAL := Color("#ff6b4a")
const MINT := Color("#00e599")
const ACTION := MINT
const ACTION_INK := Color("#081410")
const YELLOW := Color("#facc15")
const LAVENDER := Color("#a78bfa")
const FOCUS := Color("#60a5fa")
const CYAN := Color("#38bdf8")
const GOLF := Color("#4ade80")
const LINE := Color("#2b384a")
const GLASS_EDGE := Color(1.0, 1.0, 1.0, 0.14)
const HOVER_BG := Color("#1e2938")
const PRESSED_BG := Color("#17202d")
const DISPLAY := preload("res://game/ui/recanto/font_display.tres")
const BODY := preload("res://game/ui/recanto/font_body.tres")
const BODY_BOLD := preload("res://game/ui/recanto/font_body_bold.tres")
const NUMBERS := preload("res://game/ui/recanto/font_numbers.tres")
const DISPLAY_SCALE := 0.88
const BODY_SCALE := 0.94
const NUMBERS_SCALE := 0.90

static func fit_size(pixels: int, face: Font) -> int:
	var scale := DISPLAY_SCALE if face == DISPLAY else (NUMBERS_SCALE if face == NUMBERS else BODY_SCALE)
	return maxi(10, roundi(float(pixels) * scale))

static func surface(color: Color, radius: int, padding: int, border := LINE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style

static func glass(radius := 16, padding := 20, border := GLASS_EDGE, alpha := 0.80) -> StyleBoxFlat:
	var style := surface(Color(PANEL, alpha), radius, padding, border)
	style.shadow_color = Color(Color.BLACK, 0.42)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 6)
	return style

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = BODY
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", CREAM)
	theme.set_constant("separation", "HBoxContainer", 12)
	theme.set_constant("separation", "VBoxContainer", 12)
	theme.set_stylebox("panel", "PanelContainer", glass(16, 20))
	theme.set_stylebox("panel", "TabContainer", glass(16, 16))
	theme.set_stylebox("tab_selected", "TabContainer", surface(Color(PANEL, 0.95), 10, 12, FOCUS))
	theme.set_stylebox("tab_unselected", "TabContainer", surface(Color(NIGHT, 0.82), 10, 12))
	theme.set_color("font_selected_color", "TabContainer", CREAM)
	theme.set_color("font_unselected_color", "TabContainer", MUTED)
	theme.set_font("font", "TabContainer", BODY_BOLD)
	theme.set_stylebox("panel", "PopupMenu", glass(12, 8, LINE, 0.94))
	theme.set_stylebox("hover", "PopupMenu", surface(HOVER_BG, 6, 4, FOCUS))
	theme.set_color("font_color", "PopupMenu", CREAM)
	theme.set_color("font_hover_color", "PopupMenu", CREAM)
	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, surface(Color(PANEL, 0.78), 10, 10, GLASS_EDGE))
		theme.set_stylebox("hover", type, surface(Color(HOVER_BG, 0.92), 10, 10, FOCUS))
		theme.set_stylebox("pressed", type, surface(PRESSED_BG, 10, 10, FOCUS))
		theme.set_stylebox("focus", type, focus())
		theme.set_font("font", type, BODY_BOLD)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			theme.set_color(state, type, CREAM)
	theme.set_stylebox("normal", "LineEdit", surface(Color(NIGHT, 0.86), 10, 10, LINE))
	theme.set_stylebox("focus", "LineEdit", focus())
	theme.set_color("font_color", "LineEdit", CREAM)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_color("caret_color", "LineEdit", CREAM)
	return theme

static func focus() -> StyleBoxFlat:
	var style := surface(Color.TRANSPARENT, 10, 0, FOCUS)
	style.set_border_width_all(2)
	style.shadow_color = Color(FOCUS, 0.35)
	style.shadow_size = 6
	return style

static func button(control: Button, kind := "secondary", accent := Color(-1, 0, 0), style_font := true) -> void:
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var explicit_accent := accent.r >= 0.0
	var tint := accent if explicit_accent else ACTION
	var primary := kind == "primary"
	var normal := tint if primary else Color(PANEL, 0.78)
	var ink := ACTION_INK if primary else CREAM
	var border := Color(tint.lightened(0.18), 0.7) if primary else (Color(tint, 0.45) if explicit_accent else GLASS_EDGE)
	control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, 48.0)
	var raised := surface(normal, 10, 12, border)
	raised.shadow_color = Color(tint, 0.24) if primary else Color(Color.BLACK, 0.28)
	raised.shadow_size = 10 if primary else 6
	raised.shadow_offset = Vector2(0, 3)
	var hover := raised.duplicate() as StyleBoxFlat
	hover.bg_color = tint.lightened(0.12) if primary else Color(HOVER_BG, 0.92)
	hover.border_color = tint.lightened(0.25) if primary else tint
	hover.shadow_color = Color(tint, 0.36)
	hover.shadow_size = 14
	var pressed := surface(tint.darkened(0.14) if primary else PRESSED_BG, 10, 12, tint)
	control.add_theme_stylebox_override("normal", raised)
	control.add_theme_stylebox_override("hover", hover)
	control.add_theme_stylebox_override("pressed", pressed)
	control.add_theme_stylebox_override("hover_pressed", pressed)
	control.add_theme_stylebox_override("disabled", surface(Color(PANEL, 0.55), 10, 12, Color(LINE, 0.5)))
	control.add_theme_stylebox_override("focus", focus())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(state, ink)
	control.add_theme_color_override("font_disabled_color", MUTED)
	if not style_font:
		return
	control.add_theme_font_override("font", BODY_BOLD)

static func label(value: String, pixels: int, color := CREAM, face: Font = BODY) -> Label:
	var result := Label.new()
	var sized := fit_size(pixels, face)
	result.text = value
	result.add_theme_font_override("font", face)
	result.add_theme_font_size_override("font_size", sized)
	result.add_theme_color_override("font_color", color)
	if face == DISPLAY and sized >= 18 and color != NIGHT and color != ACTION_INK:
		result.add_theme_color_override("font_shadow_color", Color(NIGHT, 0.55))
		result.add_theme_constant_override("shadow_offset_x", 0)
		result.add_theme_constant_override("shadow_offset_y", 2)
		result.add_theme_constant_override("shadow_outline_size", 2 if sized >= 32 else 0)
	return result
static func meter(bar: ProgressBar, tint: Color, height: int) -> StyleBoxFlat:
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = height
	bar.add_theme_stylebox_override("background", surface(Color(NIGHT, 0.85), 5, 0, GLASS_EDGE))
	var fill := surface(tint, 5, 0, tint)
	bar.add_theme_stylebox_override("fill", fill)
	return fill

static func hud_panel(accent := LINE, padding := 10) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge := GLASS_EDGE if accent == LINE else Color(accent, 0.65)
	panel.add_theme_stylebox_override("panel", glass(14, padding, edge, 0.82))
	return panel

static func world_label(label: Label3D, tint := CREAM) -> void:
	label.font = DISPLAY
	label.modulate = tint
	label.outline_modulate = NIGHT

static func style_settings(settings: Control) -> void:
	settings.theme = build()
	var toggle_on := _toggle_icon(MINT, true)
	var toggle_off := _toggle_icon(LINE, false)
	var sb_track := surface(NIGHT, 4, 0, NIGHT)
	var sb_grab := surface(LINE, 4, 0, LINE)
	var sb_hover := surface(FOCUS, 4, 0, FOCUS)
	for node in settings.find_children("*", "Control", true, false):
		if node is CheckBox:
			var cb := node as CheckBox
			cb.add_theme_font_override("font", BODY)
			cb.add_theme_color_override("font_color", CREAM)
			cb.add_theme_color_override("font_hover_color", CREAM)
			cb.add_theme_color_override("font_pressed_color", CREAM)
			cb.add_theme_color_override("font_hover_pressed_color", CREAM)
			cb.add_theme_color_override("font_focus_color", CREAM)
			cb.icon = toggle_on if cb.button_pressed else toggle_off
			if not cb.has_meta("_recanto_toggle"):
				cb.set_meta("_recanto_toggle", true)
				cb.toggled.connect(func(on: bool): cb.icon = toggle_on if on else toggle_off, CONNECT_DEFERRED)
			cb.add_theme_stylebox_override("normal", surface(Color(NIGHT, 0.82), 10, 10, LINE))
			cb.add_theme_stylebox_override("hover", surface(HOVER_BG, 10, 10, MINT))
			cb.add_theme_stylebox_override("pressed", surface(PRESSED_BG, 10, 10, MINT))
			cb.add_theme_stylebox_override("hover_pressed", surface(HOVER_BG, 10, 10, MINT))
			cb.add_theme_stylebox_override("focus", focus())
		elif node is OptionButton:
			var ob := node as OptionButton
			ob.add_theme_font_override("font", BODY)
			ob.add_theme_color_override("font_color", CREAM)
			ob.add_theme_color_override("font_hover_color", CREAM)
			ob.add_theme_color_override("font_pressed_color", CREAM)
			ob.add_theme_color_override("font_focus_color", CREAM)
			ob.add_theme_color_override("font_disabled_color", MUTED)
			ob.add_theme_stylebox_override("normal", surface(Color(NIGHT, 0.82), 10, 10, LINE))
			ob.add_theme_stylebox_override("hover", surface(HOVER_BG, 10, 10, ACTION))
			ob.add_theme_stylebox_override("pressed", surface(PRESSED_BG, 10, 10, FOCUS))
			ob.add_theme_stylebox_override("disabled", surface(Color(NIGHT, 0.55), 10, 10, Color(LINE, 0.5)))
			ob.add_theme_stylebox_override("focus", focus())
			ob.custom_minimum_size.y = 40
		elif node is Button:
			var b := node as Button
			var is_reset := b.custom_minimum_size.x <= 40 and b.text.length() <= 2
			button(b, "secondary", Color(-1, 0, 0), not is_reset)
			if is_reset:
				b.add_theme_font_override("font", BODY)
				b.custom_minimum_size = Vector2(36, 36)
			else:
				b.custom_minimum_size.y = maxi(int(b.custom_minimum_size.y), 36)
		elif node is Label:
			node.add_theme_font_override("font", BODY)
			node.add_theme_color_override("font_color", CREAM)
		elif node is TabContainer:
			node.add_theme_stylebox_override("panel", glass(14, 12, LINE, 0.86))
			node.add_theme_stylebox_override("tab_selected", surface(ACTION, 10, 8, ACTION))
			node.add_theme_stylebox_override("tab_unselected", surface(Color(PANEL, 0.78), 10, 8, GLASS_EDGE))
			node.add_theme_color_override("font_selected_color", ACTION_INK)
			node.add_theme_color_override("font_unselected_color", MUTED)
			node.add_theme_font_override("font", BODY_BOLD)
		elif node is HSlider:
			node.add_theme_stylebox_override("slider", _sports_slider_track(LINE))
			node.add_theme_stylebox_override("grabber_area", _sports_slider_track(MINT))
			node.add_theme_stylebox_override("grabber_area_highlight", _sports_slider_track(FOCUS))
		elif node is ScrollContainer:
			var vbar := (node as ScrollContainer).get_v_scroll_bar()
			if vbar != null:
				vbar.add_theme_stylebox_override("scroll", sb_track)
				vbar.add_theme_stylebox_override("grabber", sb_grab)
				vbar.add_theme_stylebox_override("grabber_highlight", sb_hover)
				vbar.add_theme_stylebox_override("grabber_pressed", sb_hover)
		elif node is PanelContainer:
			node.add_theme_stylebox_override("panel", surface(Color(NIGHT, 0.80), 12, 8, GLASS_EDGE))

static func _toggle_icon(bg: Color, on: bool) -> ImageTexture:
	var w := 46
	var h := 26
	var r := 13.0
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var knob_cx := float(w) - r if on else r
	var knob_r := 9.0
	for y in h:
		for x in w:
			var px := float(x) + 0.5
			var py := float(y) + 0.5
			var dx := maxf(0.0, maxf(r - px, px - (float(w) - r)))
			var dy := py - r
			if dx * dx + dy * dy <= (r - 0.5) * (r - 0.5):
				img.set_pixel(x, y, bg)
			var kdx := px - knob_cx
			if kdx * kdx + dy * dy <= knob_r * knob_r:
				img.set_pixel(x, y, CREAM if on else MUTED)
	return ImageTexture.create_from_image(img)

static func _sports_slider_track(color: Color) -> StyleBoxFlat:
	var track := surface(color, 4, 0, color)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	return track
