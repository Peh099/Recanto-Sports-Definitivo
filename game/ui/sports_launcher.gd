extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const BASKET_ART := preload("res://game/ui/recanto/basquete.png")
const TENNIS_ART := preload("res://game/ui/recanto/tenis.png")
## Volleyball key art (tools/render_arte_volei.gd), in the cards' style.
const VOLLEYBALL_ART := preload("res://game/ui/recanto/volei.png")
## Futebol card art (tools/captura_futebol.gd renders it from the pitch).
var SOCCER_ART: Texture2D = load("res://game/ui/recanto/futebol.png") if ResourceLoader.exists("res://game/ui/recanto/futebol.png") else null
const WARDROBE := preload("res://game/avatar/wardrobe.tscn")
const HUB_SETTINGS := preload("res://game/ui/recanto/hub_settings.gd")
const CHOICES := preload("res://game/ui/recanto/choice_buttons.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const WIDGETS := preload("res://game/ui/recanto/progress_widgets.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const VOLLEYBALL := preload("res://game/volleyball/catalog.gd")
const BASKETBALL_ARENAS := ["basketball_2v2", "basketball_jungle", "basketball_space"]

var _home: Control
var _main_menu: Control
var _header: PanelContainer
var _sport_choose: Control
var _basketball_page: Control
var _basketball_modes: Control
var _basketball_join: Control
var _volleyball_modes: Control
var _volleyball_join: Control
var _volleyball_network := ""
var _volleyball_play: Button
var _volleyball_setup: Control
var _tennis_modes: Control
var _tennis_setup: Control
var _tennis_join: Control
var _tennis_setup_panel: VBoxContainer
var _visible_page: Control
var _backdrop: TextureRect
var _shade: TextureRect
var _system: Control
var _controls: Control
var _wardrobe_page: MarginContainer
## Section open on the wardrobe page: 0 profile, 1 inventory, 2 shop.
var _wardrobe_section := 0
var _wardrobe: Control
var _header_back: Button
var _player_chip: WIDGETS.PlayerChip
var _daily: WIDGETS.DailyCard
var _pages: Array[Control] = []
var _page_blocker: Control
var _curtain: FX.Curtain

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = VISUAL.build()
	get_tree().node_added.connect(_prepare_pointer)
	_build_background()
	_build_header()
	_home = _page(false)
	_main_menu = _page(false, 72)
	_system = _page()
	_controls = _page()
	HUB_SETTINGS.system(_box(_system))
	HUB_SETTINGS.controls(_box(_controls))
	_wardrobe_page = _page_margin()
	_pages.append(_wardrobe_page)
	_sport_choose = _page(false)
	_build_opening()
	_build_main_menu()
	_build_sport_cards()
	_build_tennis_pages()
	_basketball_page = _page()
	_build_basketball_page()
	_basketball_modes = _page(false, 36)
	_build_basketball_modes()
	_volleyball_setup = _page()
	_build_volleyball_setup()
	_build_volleyball_modes()
	move_child(_header, get_child_count() - 1)
	_show(_main_menu if Engine.has_meta("recanto_entered") else _home)
	if GameConfig.has_meta("basketball_return"):
		_restore_basketball()
	elif GameConfig.has_meta("tennis_return"):
		GameConfig.remove_meta("tennis_return")
		_show(_tennis_modes)
	_page_blocker = Control.new()
	add_child(_page_blocker)
	_page_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_page_blocker.hide()
	_curtain = FX.Curtain.new()
	add_child(_curtain)
	_player_chip.refresh()
	_daily.refresh()
	for button in find_children("*", "BaseButton", true, false):
		FX.juice(button, 1.03)
	if not GameConfig.startup_loading and MusicManager.current() == "":
		MusicManager.play("recanto_menu", 0.6)
	if GameConfig.has_meta("recanto_reward"):
		_celebrate_reward.call_deferred(GameConfig.get_meta("recanto_reward"))
		GameConfig.remove_meta("recanto_reward")

## Banner and animated XP/credits for the match that just ended.
func _celebrate_reward(reward: Dictionary) -> void:
	_player_chip.show_before(reward)
	WIDGETS.reward_banner(self, reward)
	FX.play(self, FX.SFX_SUCCESS if reward.get("won", false) else FX.SFX_REWARD, -4.0)
	if reward.get("won", false):
		FX.confetti(self, Vector2(size.x * 0.5, 150.0), 110, 700.0)
	await get_tree().create_timer(0.7).timeout
	_player_chip.play_reward(reward)

func _on_daily_claimed(state: Dictionary) -> void:
	var from := _daily.button.global_position + _daily.button.size * 0.5 - Vector2(40, 20)
	FX.float_text(self, "+%d" % int(state.credits), from, _player_chip.coin_point() - Vector2(20, 18))
	await get_tree().create_timer(0.85).timeout
	_player_chip.roll_credits()

func _build_background() -> void:
	var base := ColorRect.new()
	base.color = VISUAL.NIGHT
	_background_layer(base)
	_backdrop = TextureRect.new()
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background_layer(_backdrop)
	_shade = TextureRect.new()
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_layer(_shade)

func _background_layer(control: Control) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _gradient(colors: PackedColorArray) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.40, 0.72, 1.0])
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.width = 256
	texture.height = 8
	texture.gradient = gradient
	return texture

func _build_header() -> void:
	var top := PanelContainer.new()
	_header = top
	var bar := VISUAL.surface(Color("#14172bf5"), 0, 10, VISUAL.YELLOW)
	bar.set_border_width_all(0)
	bar.border_width_bottom = 3
	bar.content_margin_left = 18
	bar.content_margin_right = 18
	top.add_theme_stylebox_override("panel", bar)
	add_child(top)
	top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	var row := HBoxContainer.new()
	top.add_child(row)
	row.add_child(_brand_mark(46))
	var logo := VISUAL.label("RECANTO SPORTS", 30, VISUAL.CREAM, VISUAL.DISPLAY)
	row.add_child(logo)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(spacer)
	_player_chip = WIDGETS.PlayerChip.new()
	row.add_child(_player_chip)
	_header_back = _text_option("Voltar", _navigate_back, 22)
	_action_icon(_header_back, "left", false, 18)
	_header_back.custom_minimum_size.x = 120
	row.add_child(_header_back)

## Main menu: a big PLAY button, sporty tiles for the other screens and the
## daily reward card on the right.
func _build_main_menu() -> void:
	var content := _box(_main_menu)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 40)
	content.add_child(layout)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	layout.add_child(column)
	var kicker := VISUAL.label("TEMPORADA 1  ·  QUADRA DO RECANTO", 16, VISUAL.MINT, VISUAL.NUMBERS)
	column.add_child(kicker)
	var play := Button.new()
	play.text = "JOGAR"
	FX.sport_button(play, VISUAL.YELLOW, 66)
	_action_icon(play, "right", true, 46)
	play.custom_minimum_size = Vector2(430, 104)
	play.size_flags_horizontal = SIZE_SHRINK_BEGIN
	play.pressed.connect(func(): _show(_sport_choose))
	column.add_child(play)
	_pulse(play)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	column.add_child(grid)
	for entry in [
		["LOJA", "shoppingCart", VISUAL.CORAL, true, _open_wardrobe.bind(2)],
		["INVENTÁRIO", "menuGrid", VISUAL.MINT, true, _open_wardrobe.bind(1)],
		["PERFIL", "singleplayer", VISUAL.LAVENDER, true, _open_wardrobe.bind(0)],
		["SISTEMA", "gear", VISUAL.MUTED, false, func(): _show(_system)],
		["CONTROLES", "gamepad", VISUAL.MUTED, false, func(): _show(_controls)],
		["SAIR", "exitRight", VISUAL.CORAL, false, get_tree().quit],
	]:
		var tile := Button.new()
		tile.text = entry[0]
		FX.sport_button(tile, entry[2], 28, entry[3])
		_action_icon(tile, entry[1], entry[3], 23)
		tile.custom_minimum_size = Vector2(200, 58)
		tile.pressed.connect(entry[4])
		grid.add_child(tile)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	layout.add_child(spacer)
	_daily = WIDGETS.DailyCard.new()
	_daily.size_flags_vertical = SIZE_SHRINK_CENTER
	_daily.claimed.connect(_on_daily_claimed)
	layout.add_child(_daily)
	_main_menu.set_meta("focus", play)

## Slow glow pulse that keeps the main call to action alive.
func _pulse(button: Button) -> void:
	var glow := button.create_tween().set_loops()
	glow.tween_property(button, "self_modulate", Color(1.12, 1.08, 0.95), 0.7).set_trans(Tween.TRANS_SINE)
	glow.tween_property(button, "self_modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)

func _text_option(title: String, action: Callable, pixels: int, tint := VISUAL.CREAM) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = pixels + 8
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_font_override("font", VISUAL.DISPLAY)
	button.add_theme_font_size_override("font_size", pixels)
	button.add_theme_color_override("font_color", tint)
	button.add_theme_color_override("font_hover_color", VISUAL.YELLOW)
	button.add_theme_color_override("font_pressed_color", VISUAL.MINT)
	button.add_theme_color_override("font_focus_color", VISUAL.LAVENDER)
	button.pressed.connect(action)
	return button

func _open_wardrobe(index: int) -> void:
	if _wardrobe == null:
		_wardrobe = WARDROBE.instantiate()
		_wardrobe.set("embedded", true)
		_wardrobe_page.add_child(_wardrobe)
		# Spending in the shop updates the header's credits right away.
		_wardrobe.connect("credits_changed", func(_credits: int): _player_chip.roll_credits())
		_wardrobe.connect("profile_renamed", func(_name: String): _player_chip.refresh())
	_wardrobe.call("open_section", index)
	_wardrobe_section = index
	_show(_wardrobe_page)
	# Already on the page (switching section): pick the music now.
	_pick_page_music(_wardrobe_page)

## Shop and inventory have their own track; the profile and the rest of the
## menu play the main menu track.
func _pick_page_music(page: Control) -> void:
	if page == _wardrobe_page and _wardrobe_section != 0:
		if MusicManager.current() != "vestiario":
			MusicManager.play("vestiario", 0.8)
	elif MusicManager.current() == "vestiario":
		MusicManager.play("recanto_menu", 0.8)

func _page_margin() -> MarginContainer:
	var page := MarginContainer.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("margin_top", 99)
	page.add_theme_constant_override("margin_bottom", 26)
	page.add_theme_constant_override("margin_right", 28)
	page.add_theme_constant_override("margin_left", 28)
	return page

func _page(framed := true, button_padding := 0) -> MarginContainer:
	var page := _page_margin()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	page.add_child(scroll)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.size_flags_vertical = SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(center)
	var parent: Container = center
	if button_padding > 0:
		# Slanted backgrounds and hover effects extend past the button rectangles.
		page.add_theme_constant_override("margin_left", 0)
		page.add_theme_constant_override("margin_right", 0)
		var inset := MarginContainer.new()
		inset.add_theme_constant_override("margin_left", button_padding)
		inset.add_theme_constant_override("margin_right", button_padding)
		inset.add_theme_constant_override("margin_top", 22)
		inset.add_theme_constant_override("margin_bottom", 22)
		center.add_child(inset)
		parent = inset
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_theme_constant_override("separation", 12)
	if framed:
		var panel := PanelContainer.new()
		panel.custom_minimum_size.x = 560
		var surface := VISUAL.surface(VISUAL.PANEL, 24, 24)
		surface.shadow_color = Color(Color.BLACK, 0.45)
		surface.shadow_size = 10
		surface.shadow_offset = Vector2(0, 4)
		panel.add_theme_stylebox_override("panel", surface)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		parent.add_child(panel)
		panel.add_child(content)
	else:
		parent.add_child(content)
	page.set_meta("content", content)
	_pages.append(page)
	return page

func _box(page: Control) -> VBoxContainer:
	return page.get_meta("content") as VBoxContainer

func _brand_mark(edge: int) -> TextureRect:
	var mark := TextureRect.new()
	mark.texture = preload("res://game/logo/recanto_icon.svg")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.size_flags_horizontal = SIZE_SHRINK_BEGIN
	mark.custom_minimum_size = Vector2(edge, edge)
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	return mark

func _build_opening() -> void:
	var content := _box(_home)
	content.size_flags_horizontal = SIZE_SHRINK_BEGIN
	(_home as MarginContainer).add_theme_constant_override("margin_left", 64)
	content.add_child(_brand_mark(92))
	var logo := VISUAL.label("RECANTO SPORTS", 84, VISUAL.CREAM, VISUAL.DISPLAY)
	content.add_child(logo)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	var start := _menu_btn("Entrar no jogo  →", "primary", _enter_menu)
	start.custom_minimum_size = Vector2(230, 58)
	actions.add_child(start)
	actions.add_child(_menu_btn("Sair", "secondary", get_tree().quit))
	_home.set_meta("focus", start)

func _build_sport_cards() -> void:
	var content := _box(_sport_choose)
	content.add_child(VISUAL.label("ESCOLHA O ESPORTE", 58, VISUAL.CREAM, VISUAL.DISPLAY))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 16)
	content.add_child(cards)
	var first := _sport_card(cards, "BASQUETE", BASKET_ART,
		VISUAL.CORAL, func(): _show(_basketball_modes))
	_sport_card(cards, "TÊNIS", TENNIS_ART,
		VISUAL.MINT, func(): _show(_tennis_modes))
	_sport_card(cards, "VÔLEI", VOLLEYBALL_ART,
		VISUAL.LAVENDER, func(): _show(_volleyball_modes))
	# Futebol arcade (prototype): starts a local 4x4 match at once.
	_sport_card(cards, "FUTEBOL", SOCCER_ART if SOCCER_ART != null else BASKET_ART,
		VISUAL.YELLOW, func():
			GameConfig.set_meta("futebol_settings", {"duration": 180})
			_wipe_to("res://game/soccer/soccer.tscn"))
	_sport_choose.set_meta("focus", first)

func _sport_card(row: HBoxContainer, title: String, art: Texture2D, accent: Color,
		callback: Callable) -> Button:
	var button := Button.new()
	button.tooltip_text = title
	VISUAL.button(button, "secondary", accent)
	button.custom_minimum_size = Vector2(286, 245)
	button.pressed.connect(callback)
	row.add_child(button)
	var image := TextureRect.new()
	image.texture = art
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.offset_left = 12
	image.offset_top = 12
	image.offset_right = -12
	image.offset_bottom = -64
	var label := VISUAL.label(title, 34, accent, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -62
	label.offset_bottom = -6
	return button

func _enter_menu() -> void:
	Engine.set_meta("recanto_entered", true)
	_show(_main_menu)

func _show(page: Control) -> void:
	if page == _visible_page or (_page_blocker != null and _page_blocker.visible):
		return
	if _page_blocker == null or _visible_page == null:
		_apply_page(page)
		return
	_page_blocker.show()
	get_viewport().gui_release_focus()
	var back := _is_parent_page(_visible_page, page)
	# Swap pages at full opacity so layout changes stay out of view.
	move_child(_curtain, get_child_count() - 1)
	FX.play(self, FX.SFX_BACK if back else FX.SFX_PRESS, -16.0)
	var cover := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cover.tween_property(_curtain, "progress", 1.0, 0.18).from(0.0)
	await cover.finished
	_apply_page(page, false)
	var reveal := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	reveal.tween_property(_curtain, "progress", 2.0, 0.24)
	await reveal.finished
	_curtain.progress = 0.0
	_page_blocker.hide()
	_focus_page(page)


func _is_parent_page(from: Control, to: Control) -> bool:
	match from:
		_main_menu: return to == _home
		_sport_choose, _system, _controls, _wardrobe_page: return to == _main_menu
		_basketball_modes, _tennis_modes, _volleyball_modes: return to == _sport_choose
		_basketball_page, _basketball_join: return to == _basketball_modes
		_volleyball_setup, _volleyball_join: return to == _volleyball_modes
		_tennis_setup, _tennis_join: return to == _tennis_modes
	return false


func _apply_page(page: Control, focus := true) -> void:
	if _visible_page == _wardrobe_page and page != _wardrobe_page and _wardrobe != null:
		_wardrobe.call("close_section")
	_visible_page = page
	for candidate in _pages:
		candidate.visible = candidate == page
	var tennis := page in [_tennis_modes, _tennis_setup, _tennis_join]
	var volleyball := page in [_volleyball_setup, _volleyball_modes, _volleyball_join]
	var basketball := page in [_basketball_page, _basketball_modes, _basketball_join]
	_header_back.visible = page not in [_home, _main_menu]
	_player_chip.visible = page != _home
	if _visible_page != null and is_inside_tree():
		_player_chip.refresh()
		if page == _main_menu:
			_daily.refresh()
	_pick_page_music(page)
	_backdrop.texture = _basketball_map_art if page == _basketball_page else (TENNIS_ART if tennis else BASKET_ART)
	if volleyball:
		_backdrop.texture = VOLLEYBALL_ART
	_backdrop.modulate = Color.WHITE if page == _home else Color("#69718c")
	_shade.texture = _gradient(PackedColorArray([
		Color("#14172b"), Color("#14172bd9"), Color("#14172b45"), Color("#14172b10"),
	]) if page == _home else PackedColorArray([
		Color("#14172bf0"), Color("#14172ba5"), Color("#14172ba5"), Color("#14172bf0"),
	]))
	if focus:
		_focus_page(page)


func _focus_page(page: Control) -> void:
	var target := page.get_meta("focus") as Control if page.has_meta("focus") else null
	if target == null and page.has_meta("content"):
		for button in _box(page).find_children("*", "Button", true, false):
			if button.is_visible_in_tree() and not button.disabled:
				target = button
				break
	if target != null:
		target.grab_focus.call_deferred()

func _navigate_back() -> void:
	match _visible_page:
		_main_menu: _show(_home)
		_sport_choose, _system, _controls, _wardrobe_page: _show(_main_menu)
		_basketball_modes, _tennis_modes, _volleyball_modes: _show(_sport_choose)
		_basketball_page, _basketball_join: _show(_basketball_modes)
		_volleyball_setup, _volleyball_join: _show(_volleyball_modes)
		_tennis_setup, _tennis_join: _show(_tennis_modes)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _visible_page != _home:
		_navigate_back()
		get_viewport().set_input_as_handled()

func _hero_head(box: VBoxContainer, title: String) -> void:
	box.add_child(VISUAL.label(title.to_upper(), 50, VISUAL.CREAM, VISUAL.DISPLAY))

func _menu_btn(title: String, kind: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	VISUAL.button(button, kind)
	button.pressed.connect(callback)
	return button

func _prepare_pointer(node: Node) -> void:
	if not is_ancestor_of(node):
		return
	if node is BaseButton or node is TabBar:
		node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _action_icon(button: Button, icon_name: String, dark: bool, pixels: int) -> void:
	button.icon = UiStyle.icon(icon_name, not dark, dark)
	button.add_theme_constant_override("icon_max_width", pixels)
	button.add_theme_constant_override("h_separation", 12)


func _mode_tile(parent: VBoxContainer, title: String, icon_name: String, accent: Color,
		callback: Callable, hint: String) -> Button:
	var tile := Button.new()
	tile.text = title.to_upper()
	tile.tooltip_text = hint
	tile.custom_minimum_size = Vector2(248, 82)
	FX.sport_button(tile, accent, 29)
	_action_icon(tile, icon_name, true, 36)
	tile.pressed.connect(callback)
	parent.add_child(tile)
	return tile


func _mode_groups(page: Control, sport: String) -> Array[VBoxContainer]:
	var box := _box(page)
	var title := VISUAL.label(sport.to_upper(), 58, VISUAL.CREAM, VISUAL.DISPLAY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	box.add_child(row)
	var groups: Array[VBoxContainer] = []
	for caption in ["NA QUADRA", "REDE LOCAL"]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 12)
		column.add_child(VISUAL.label(caption, 17, VISUAL.MUTED, VISUAL.NUMBERS))
		row.add_child(column)
		groups.append(column)
	return groups


func _join_page(page: Control, callback: Callable, with_port := false) -> LineEdit:
	var box := _box(page)
	_hero_head(box, "Entrar na LAN")
	var address := LineEdit.new()
	address.placeholder_text = "IP do anfitrião"
	address.custom_minimum_size.y = 44
	box.add_child(address)
	var port: SpinBox
	if with_port:
		port = SpinBox.new()
		port.min_value = 1024
		port.max_value = 65535
		port.value = 7827
		port.prefix = "UDP "
		box.add_child(port)
	var submit := func():
		var ip := address.text.strip_edges()
		if not ip.is_empty():
			callback.call(ip, int(port.value) if port != null else 0)
	var connect_button := _menu_btn("Entrar", "primary", submit)
	_action_icon(connect_button, "right", true, 24)
	connect_button.disabled = true
	address.text_changed.connect(func(value): connect_button.disabled = value.strip_edges().is_empty())
	address.text_submitted.connect(func(_value): submit.call())
	box.add_child(connect_button)
	page.set_meta("focus", address)
	return address

func _wipe_to(scene: String) -> void:
	GameConfig.goto_scene(scene)



func _build_tennis_pages() -> void:
	_tennis_modes = _page(false, 36)
	var groups := _mode_groups(_tennis_modes, "Tênis")
	var local := _mode_tile(groups[0], "Partida local", "gamepad", VISUAL.MINT,
		_open_tennis_setup.bind("local"), "Jogue contra a CPU ou em dupla no mesmo computador.")
	_mode_tile(groups[1], "Hospedar LAN", "multiplayer", VISUAL.LAVENDER,
		_open_tennis_setup.bind("host"), "Abra uma sala privada na rede local ou VPN.")
	_mode_tile(groups[1], "Entrar na LAN", "right", VISUAL.YELLOW,
		func(): _show(_tennis_join), "Conecte-se pelo IP do anfitrião.")
	_tennis_modes.set_meta("focus", local)

	_tennis_setup = _page()
	_tennis_setup_panel = preload("res://game/ui/recanto/tennis_setup.gd").new()
	_box(_tennis_setup).add_child(_tennis_setup_panel)
	_tennis_setup_panel.connect("play_requested", _launch_tennis)

	_tennis_join = _page()
	_join_page(_tennis_join, func(address: String, port: int):
		_launch_tennis({"kind": "join", "address": address, "port": port}), true)

func _build_volleyball_modes() -> void:
	_volleyball_modes = _page(false, 36)
	var groups := _mode_groups(_volleyball_modes, "Vôlei")
	var open_setup := func(network: String):
		_volleyball_network = network
		_volleyball_play.text = "Criar sala" if network == "host" else "Jogar"
		_show(_volleyball_setup)
	_mode_tile(groups[0], "Partida local", "gamepad", VISUAL.MINT,
		open_setup.bind(""), "Jogue contra a CPU.")
	_mode_tile(groups[1], "Hospedar LAN", "multiplayer", VISUAL.LAVENDER,
		open_setup.bind("host"), "Abra uma sala na rede local ou VPN; vagas livres ficam com bots.")
	_volleyball_join = _page()
	_mode_tile(groups[1], "Entrar na LAN", "right", VISUAL.YELLOW,
		func(): _show(_volleyball_join), "Conecte-se pelo IP do anfitrião.")
	_join_page(_volleyball_join, func(address: String, _port: int):
		GameConfig.set_meta("volleyball_lan", {"network": "join", "address": address})
		_wipe_to("res://game/volleyball/lan_session.tscn"))

func _build_volleyball_setup() -> void:
	var box := _box(_volleyball_setup)
	_hero_head(box, "Vôlei")
	var names: Array = VOLLEYBALL.VENUES.map(func(venue: Array): return venue[0])
	var map := CHOICES.add_to(box, "Quadra", names, "")
	var row := HBoxContainer.new()
	box.add_child(row)
	var format := CHOICES.add_to(row, "Equipes", ["2 × 2", "3 × 3"], "multiplayer")
	format.select(1)
	var points := CHOICES.add_to(row, "Pontos", ["7", "15", "25"], "target")
	points.select(1)
	map.item_selected.connect(func(index: int):
		if index == 4:
			format.select(0)
		format.set_disabled(index == 4))
	# The bots of each team: up to 2 allies and 3 rivals (3 × 3), one less
	# each in 2 × 2. "Aleatório" draws a bot not picked elsewhere.
	var allies := _bot_pickers(box, "Aliados", 2, VISUAL.MINT, ["Hian"])
	var rivals := _bot_pickers(box, "Adversários", 3, VISUAL.CORAL, [])
	var fit_teams := func():
		var size := format.selected + 2
		for i in allies.size():
			allies[i].visible = i < size - 1
		for i in rivals.size():
			rivals[i].visible = i < size
	format.item_selected.connect(func(_index: int): fit_teams.call())
	map.item_selected.connect(func(_index: int): fit_teams.call())
	fit_teams.call()
	var pick := func(pickers: Array) -> Array:
		return pickers.filter(func(p: OptionButton): return p.visible).map(
			func(p: OptionButton): return String(p.get_item_metadata(p.selected)))
	var play := _menu_btn("Jogar", "primary", func():
		GameConfig.set_meta("recanto_volleyball", {
			"map": map.selected,
			"team_size": format.selected + 2,
			"points": [7, 15, 25][points.selected],
			"allies": pick.call(allies),
			"rivals": pick.call(rivals),
		})
		if _volleyball_network == "host":
			GameConfig.set_meta("volleyball_lan", {"network": "host"})
			_wipe_to("res://game/volleyball/lan_session.tscn")
		else:
			GameConfig.goto_scene("res://game/volleyball/volleyball.tscn"))
	_action_icon(play, "right", true, 22)
	_volleyball_play = play
	box.add_child(play)


## A row titled [param title] with [param count] bot pickers ("Aleatório"
## or a named bot, its traits as the tooltip); [param picks] preselects the
## first ones. Returns the pickers.
func _bot_pickers(box: VBoxContainer, title: String, count: int, accent: Color, picks: Array) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var label := VISUAL.label(title, 17, accent)
	label.custom_minimum_size.x = 120
	row.add_child(label)
	var pickers: Array = []
	for i in count:
		var picker := OptionButton.new()
		picker.custom_minimum_size.x = 190
		picker.add_item(VOLLEYBALL.RANDOM)
		picker.set_item_metadata(0, VOLLEYBALL.RANDOM)
		picker.set_item_tooltip(0, "Um bot sorteado entre os que não foram escolhidos")
		for name in VOLLEYBALL.BOTS:
			picker.add_item(name)
			var index := picker.item_count - 1
			picker.set_item_metadata(index, name)
			picker.set_item_tooltip(index, "%s: %s" % [name, VOLLEYBALL.describe(name)])
		picker.select(VOLLEYBALL.BOTS.keys().find(picks[i]) + 1 if i < picks.size() else 0)
		picker.tooltip_text = "Escolha o bot desta vaga"
		row.add_child(picker)
		pickers.append(picker)
	return pickers


func _open_tennis_setup(kind: String) -> void:
	_tennis_setup_panel.call("open", kind)
	_show(_tennis_setup)

func _launch_tennis(options: Dictionary) -> void:
	GameConfig.set_meta("tennis_entry", options)
	GameConfig.goto_scene("res://game/tennis/tennis.tscn")

var _basketball_map_art: Texture2D
var _basketball_map: CHOICES.Options
var _basketball_side: CHOICES.Options
var _basketball_rules: CHOICES.Options
var _basketball_format: CHOICES.Options
var _basketball_roster: HBoxContainer
var _basketball_result_panel: VBoxContainer
var _basketball_selects: Array[OptionButton] = []
var _basketball_ip: LineEdit
var _basketball_network := ""
var _basketball_play: Button
var _basketball_practice: Button
var _basketball_title: Label
const BASKETBALL_BOTS = preload("res://game/basketball/basketball.gd").BOT_NAMES
const BASKETBALL_PREVIEWS := [
	"res://game/basketball/previews/basketball.jpg",
	"res://game/basketball/previews/jungle.jpg",
	"res://game/basketball/previews/space.jpg",
]

func _build_basketball_page() -> void:
	var page := _box(_basketball_page)
	_basketball_page.add_theme_constant_override("margin_top", 88)
	_basketball_page.add_theme_constant_override("margin_bottom", 70)
	page.custom_minimum_size.x = 525
	page.add_theme_constant_override("separation", 7)
	_basketball_title = VISUAL.label("BASQUETE", 48, VISUAL.CREAM, VISUAL.DISPLAY)
	page.add_child(_basketball_title)
	_basketball_map = CHOICES.add_to(page, "Quadra", ["Urbana", "Selva", "Órbita"], "")
	for index in BASKETBALL_PREVIEWS.size():
		var map_button := _basketball_map.option(index)
		map_button.icon = load(BASKETBALL_PREVIEWS[index]) as Texture2D
		map_button.add_theme_constant_override("icon_max_width", 64)
	_basketball_map.item_selected.connect(_basketball_preview)
	var grid := GridContainer.new()
	grid.columns = 2
	page.add_child(grid)
	_basketball_format = CHOICES.add_to(grid, "Equipes", ["1 × 1", "2 × 2", "3 × 3"], "")
	_basketball_format.select(1)
	_basketball_side = CHOICES.add_to(grid, "Seu lado", ["Casa", "Visitante"], "singleplayer", [VISUAL.CORAL, VISUAL.MINT])
	_basketball_rules = CHOICES.add_to(page, "Fim da partida", ["11 pts", "3 min", "5 min", "10 min"], "target")
	_basketball_format.item_selected.connect(func(_index): _basketball_rebuild_roster())
	_basketball_side.item_selected.connect(func(_index): _basketball_rebuild_roster())
	var roster_toggle := _menu_btn("Escalação", "secondary", func(): _basketball_roster.visible = not _basketball_roster.visible)
	_action_icon(roster_toggle, "multiplayer", false, 24)
	roster_toggle.tooltip_text = "Escolha os bots de cada equipe."
	page.add_child(roster_toggle)
	_basketball_roster = HBoxContainer.new()
	_basketball_roster.hide()
	_basketball_roster.add_theme_constant_override("separation", 8)
	page.add_child(_basketball_roster)
	_basketball_rebuild_roster()
	var actions := HBoxContainer.new()
	page.add_child(actions)
	_basketball_play = _menu_btn("Jogar", "primary", func(): _basketball_launch(_basketball_network))
	_action_icon(_basketball_play, "right", true, 22)
	_basketball_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_basketball_play)
	_basketball_practice = _menu_btn("Treino", "secondary", _basketball_launch.bind("", true))
	_action_icon(_basketball_practice, "target", false, 22)
	actions.add_child(_basketball_practice)
	_basketball_result_panel = VBoxContainer.new()
	_basketball_result_panel.add_theme_constant_override("separation", 6)
	page.add_child(_basketball_result_panel)
	_basketball_preview(0)

func _build_basketball_modes() -> void:
	var groups := _mode_groups(_basketball_modes, "Basquete")
	var local := _mode_tile(groups[0], "Partida local", "gamepad", VISUAL.YELLOW,
		_open_basketball_setup.bind(""), "Escolha a quadra, as equipes e as regras.")
	_mode_tile(groups[0], "Treino", "target", VISUAL.CORAL,
		_basketball_launch.bind("", true), "Pratique arremessos sem bots.")
	_mode_tile(groups[1], "Hospedar LAN", "multiplayer", VISUAL.LAVENDER,
		_open_basketball_setup.bind("host"), "Abra uma sala privada na rede local ou VPN.")
	_mode_tile(groups[1], "Entrar na LAN", "right", VISUAL.MINT,
		func(): _show(_basketball_join), "Conecte-se pelo IP do anfitrião.")
	_basketball_modes.set_meta("focus", local)
	_basketball_join = _page()
	_basketball_ip = _join_page(_basketball_join, func(_address: String, _port: int):
		_basketball_launch("join"))

func _open_basketball_setup(network: String) -> void:
	_basketball_network = network
	var host := network == "host"
	_basketball_title.text = "CRIAR SALA  ·  BASQUETE" if host else "PARTIDA LOCAL  ·  BASQUETE"
	_basketball_play.text = "Criar sala" if host else "Jogar"
	_basketball_practice.visible = not host
	_show(_basketball_page)


func _restore_basketball() -> void:
	var result: String = GameConfig.get_meta("basketball_return")
	GameConfig.remove_meta("basketball_return")
	var settings: Dictionary = GameConfig.get_meta("basketball_settings", {})
	var previous_teams: Array = settings.get("teams", [])
	_basketball_side.select(int(previous_teams[0]) if not previous_teams.is_empty() else 0)
	_basketball_format.select(int(settings.get("size", 2)) - 1)
	_basketball_rules.select(maxi(0, [0, 180, 300, 600].find(int(settings.get("duration", 0)))))
	_basketball_rebuild_roster()
	for index in BASKETBALL_ARENAS.size():
		if Stage.info(BASKETBALL_ARENAS[index]).venue == settings.get("scene", ""):
			_basketball_map.select(index)
			_basketball_preview(index)
			break
	var bots: Array = settings.get("bots", [])
	for index in mini(bots.size(), _basketball_selects.size()):
		var choice: int = BASKETBALL_BOTS.find(bots[index])
		if choice >= 0 and not _basketball_selects[index].disabled:
			_basketball_selects[index].select(choice)
	for child in _basketball_result_panel.get_children():
		_basketball_result_panel.remove_child(child)
		child.queue_free()
	var summary := Label.new()
	summary.text = "Placar final  " + result
	_basketball_result_panel.add_child(summary)
	var actions := HBoxContainer.new()
	_basketball_result_panel.add_child(actions)
	actions.add_child(_menu_btn("Nova partida", "primary", func(): _basketball_launch(String(settings.get("network", "")))))
	actions.add_child(_menu_btn("Voltar ao menu", "secondary", func(): _show(_main_menu)))
	_open_basketball_setup("host" if settings.get("network", "") == "host" else "")

func _basketball_preview(index: int) -> void:
	_basketball_map_art = load(BASKETBALL_PREVIEWS[index]) as Texture2D
	if _visible_page == _basketball_page:
		_backdrop.texture = _basketball_map_art

func _basketball_rebuild_roster() -> void:
	var previous: Array[int] = []
	for select in _basketball_selects:
		previous.append(select.selected)
	for child in _basketball_roster.get_children():
		_basketball_roster.remove_child(child)
		child.queue_free()
	_basketball_selects.clear()
	var size := _basketball_format.selected + 1
	_basketball_selects.resize(size * 2)
	for team in range(2):
		var team_card := PanelContainer.new()
		team_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accent := VISUAL.CORAL if team == 0 else VISUAL.MINT
		var team_style := VISUAL.surface(VISUAL.NIGHT, 12, 12, accent)
		team_card.add_theme_stylebox_override("panel", team_style)
		_basketball_roster.add_child(team_card)
		var team_column := VBoxContainer.new()
		team_column.add_theme_constant_override("separation", 6)
		team_card.add_child(team_column)
		var title := VISUAL.label("CASA" if team == 0 else "VISITANTE", 28, accent, VISUAL.DISPLAY)
		team_column.add_child(title)
		for slot in range(size):
			var seat := HBoxContainer.new()
			seat.add_theme_constant_override("separation", 6)
			team_column.add_child(seat)
			var select := OptionButton.new()
			select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for bot_name in BASKETBALL_BOTS:
				select.add_item(bot_name)
			if team == _basketball_side.selected and slot == 0:
				select.add_item("Você")
				select.select(select.item_count - 1)
				select.disabled = true
			seat.add_child(select)
			var index := team * size + slot
			if slot == 0 and _basketball_side.selected == 1:
				index = (1 - team) * size
			if not select.disabled and index < previous.size() and previous[index] < BASKETBALL_BOTS.size():
				select.select(previous[index])
			_basketball_selects[index] = select

func _basketball_launch(network: String, practice := false) -> void:
	var address := _basketball_ip.text.strip_edges()
	if network == "join" and address.is_empty():
		_basketball_ip.grab_focus()
		return
	var bots: Array[String] = []
	for select in _basketball_selects:
		bots.append(select.get_item_text(select.selected))
	var scene: String = Stage.info(BASKETBALL_ARENAS[_basketball_map.selected]).venue
	var teams: Array[int] = []
	var size := _basketball_format.selected + 1
	for index in size * 2:
		teams.append(0 if index < size else 1)
	if _basketball_side.selected == 1:
		teams[0] = 1
		teams[size] = 0
	GameConfig.set_meta("basketball_settings", {"teams": teams,
		"duration": [0, 180, 300, 600][_basketball_rules.selected], "scene": scene, "size": _basketball_format.selected + 1, "bots": bots,
		"home": _basketball_format.selected + 1, "away": _basketball_format.selected + 1,
		"network": network, "address": address, "practice": practice})
	_wipe_to(scene if network.is_empty() else "res://game/basketball/basketball_session.tscn")

