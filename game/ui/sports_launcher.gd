extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const BASKET_ART := preload("res://game/ui/recanto/basquete.png")
const TENNIS_ART := preload("res://game/ui/recanto/tenis.png")
const WARDROBE := preload("res://game/avatar/wardrobe.tscn")
const HUB_SETTINGS := preload("res://game/ui/recanto/hub_settings.gd")
const RAIL_EDGE := 248
const BASKETBALL_ARENAS := ["basketball_2v2", "basketball_jungle", "basketball_space"]

var _home: Control
var _sport_choose: Control
var _basketball_page: Control
var _basketball_modes: Control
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
var _wardrobe: Control
var _wardrobe_section := 0
var _header_nav: HBoxContainer
var _rail: PanelContainer
var _rail_buttons: Array[Button] = []
var _account_buttons: Array[Button] = []
var _header_back: Button
var _pages: Array[Control] = []

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = VISUAL.build()
	_build_background()
	_build_header()
	_build_rail()
	_home = _page(false, false)
	_system = _page()
	_controls = _page()
	HUB_SETTINGS.system(_box(_system))
	HUB_SETTINGS.controls(_box(_controls))
	_wardrobe_page = _page_margin(true)
	_pages.append(_wardrobe_page)
	_sport_choose = _page(false)
	_build_opening()
	_build_sport_cards()
	_build_tennis_pages()
	_basketball_page = _page()
	_build_basketball_page()
	_basketball_modes = _page()
	_build_basketball_modes()
	_show(_system if Engine.has_meta("recanto_entered") else _home)
	if GameConfig.has_meta("basketball_return"):
		_restore_basketball()
	elif GameConfig.has_meta("tennis_return"):
		GameConfig.remove_meta("tennis_return")
		_show(_tennis_modes)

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
	top.add_theme_stylebox_override("panel", VISUAL.surface(Color("#14172bf5"), 0, 16, Color.TRANSPARENT))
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
	_header_nav = HBoxContainer.new()
	row.add_child(_header_nav)
	for entry in [["Inventário", 1], ["Loja", 2], ["Perfil", 0]]:
		var button := _menu_btn(entry[0], "secondary", _open_wardrobe.bind(entry[1]))
		_header_nav.add_child(button)
		_account_buttons.append(button)
	var right_space := Control.new()
	right_space.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(right_space)
	_header_back = _menu_btn("‹  Voltar", "secondary", _navigate_back)
	row.add_child(_header_back)

func _build_rail() -> void:
	_rail = PanelContainer.new()
	_rail.add_theme_stylebox_override("panel", VISUAL.surface(Color(VISUAL.NIGHT, 0.93), 20, 14))
	add_child(_rail)
	_rail.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	_rail.offset_left = 22
	_rail.offset_right = RAIL_EDGE - 12
	_rail.offset_top = 122
	var links := VBoxContainer.new()
	links.add_theme_constant_override("separation", 9)
	_rail.add_child(links)
	for entry in [["Jogar  →", _play_menu], ["Sistema", _show_system], ["Controles", _show_controls]]:
		var button := _menu_btn(entry[0], "secondary", entry[1])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		links.add_child(button)
		_rail_buttons.append(button)
	links.add_child(HSeparator.new())
	var exit := _menu_btn("Sair", "secondary", get_tree().quit)
	exit.alignment = HORIZONTAL_ALIGNMENT_LEFT
	links.add_child(exit)

func _play_menu() -> void:
	_show(_sport_choose)

func _show_system() -> void:
	_show(_system)

func _show_controls() -> void:
	_show(_controls)

func _open_wardrobe(index: int) -> void:
	_wardrobe_section = index
	if _wardrobe == null:
		_wardrobe = WARDROBE.instantiate()
		_wardrobe.set("embedded", true)
		_wardrobe_page.add_child(_wardrobe)
	_wardrobe.call("open_section", index)
	_show(_wardrobe_page)

func _page_margin(with_rail: bool) -> MarginContainer:
	var page := MarginContainer.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("margin_top", 99)
	page.add_theme_constant_override("margin_bottom", 26)
	page.add_theme_constant_override("margin_right", 28)
	page.add_theme_constant_override("margin_left", RAIL_EDGE if with_rail else 28)
	return page

func _page(framed := true, with_rail := true) -> MarginContainer:
	var page := _page_margin(with_rail)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	page.add_child(scroll)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.size_flags_vertical = SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(center)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_theme_constant_override("separation", 12)
	if framed:
		var panel := PanelContainer.new()
		panel.custom_minimum_size.x = 560
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		center.add_child(panel)
		panel.add_child(content)
	else:
		center.add_child(content)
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
	var first := _sport_card(cards, "BASQUETE", "Partida local, treino ou LAN", BASKET_ART,
		VISUAL.CORAL, func(): _show(_basketball_modes))
	_sport_card(cards, "TÊNIS", "Partida local ou LAN", TENNIS_ART,
		VISUAL.MINT, func(): _show(_tennis_modes))
	_sport_choose.set_meta("focus", first)

func _sport_card(row: HBoxContainer, title: String, details: String, art: Texture2D, accent: Color,
		callback: Callable) -> Button:
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 326
	var style := VISUAL.surface(VISUAL.PANEL, 24, 16, accent)
	style.border_width_top = 4
	card.add_theme_stylebox_override("panel", style)
	row.add_child(card)
	var column := VBoxContainer.new()
	card.add_child(column)
	var image := TextureRect.new()
	image.texture = art
	image.custom_minimum_size.y = 170
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(image)
	column.add_child(VISUAL.label(title, 42, accent, VISUAL.DISPLAY))
	column.add_child(VISUAL.label(details, 17, VISUAL.MUTED))
	var button := _menu_btn("Jogar " + title.to_lower() + "  →", "primary", callback)
	column.add_child(button)
	return button

func _enter_menu() -> void:
	Engine.set_meta("recanto_entered", true)
	_show(_system)

func _show(page: Control) -> void:
	if _visible_page == _wardrobe_page and page != _wardrobe_page and _wardrobe != null:
		_wardrobe.call("close_section")
	_visible_page = page
	for candidate in _pages:
		candidate.visible = candidate == page
	var tennis := page in [_tennis_modes, _tennis_setup, _tennis_join]
	var basketball := page in [_basketball_page, _basketball_modes]
	var inside := page != _home
	_rail.visible = inside
	_header_nav.visible = inside
	_header_back.visible = inside
	var play := page == _sport_choose or tennis or basketball
	for index in _rail_buttons.size():
		var active: bool = [play, page == _system, page == _controls][index]
		VISUAL.button(_rail_buttons[index], "primary" if active else "secondary")
	for index in _account_buttons.size():
		var active: bool = page == _wardrobe_page and [1, 2, 0][index] == _wardrobe_section
		VISUAL.button(_account_buttons[index], "primary" if active else "secondary", VISUAL.LAVENDER)
	_backdrop.texture = _basketball_map_art if page == _basketball_page else (TENNIS_ART if tennis else BASKET_ART)
	_backdrop.modulate = Color.WHITE if page == _home else Color("#69718c")
	_shade.texture = _gradient(PackedColorArray([
		Color("#14172b"), Color("#14172bd9"), Color("#14172b45"), Color("#14172b10"),
	]) if page == _home else PackedColorArray([
		Color("#14172bf0"), Color("#14172ba5"), Color("#14172ba5"), Color("#14172bf0"),
	]))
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
		_system: _show(_home)
		_sport_choose, _controls, _wardrobe_page: _show(_system)
		_basketball_modes, _tennis_modes: _show(_sport_choose)
		_basketball_page: _show(_basketball_modes)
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

func _card_btn(title: String, description: String, kind: String, callback: Callable) -> Control:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	var button := _menu_btn(title, kind, callback)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	group.add_child(button)
	group.add_child(VISUAL.label(description, 15, VISUAL.MUTED))
	return group

func _back_row(box: VBoxContainer, callback: Callable) -> void:
	box.add_child(_menu_btn("Voltar", "secondary", callback))

func _wipe_to(scene: String) -> void:
	GameConfig.goto_scene(scene)



func _build_tennis_pages() -> void:
	_tennis_modes = _page()
	var modes := _box(_tennis_modes)
	_hero_head(modes, "Tênis")
	modes.add_child(_card_btn("Partida local", "Jogue contra a CPU ou em dupla no mesmo computador.", "primary", _open_tennis_setup.bind("local")))
	modes.add_child(_card_btn("Hospedar LAN", "Abra uma sala privada pela rede local ou VPN.", "info", _open_tennis_setup.bind("host")))
	modes.add_child(_card_btn("Entrar na LAN", "Conecte-se a uma sala pelo endereço do anfitrião.", "info", func(): _show(_tennis_join)))
	_back_row(modes, func(): _show(_sport_choose))

	_tennis_setup = _page()
	_tennis_setup_panel = preload("res://game/ui/recanto/tennis_setup.gd").new()
	_box(_tennis_setup).add_child(_tennis_setup_panel)
	_tennis_setup_panel.connect("play_requested", _launch_tennis)

	_tennis_join = _page()
	var join := _box(_tennis_join)
	_hero_head(join, "Entrar no tênis LAN")
	var address := LineEdit.new()
	address.placeholder_text = "IP do anfitrião"
	address.custom_minimum_size.y = 38
	join.add_child(address)
	var port := SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = 7827
	port.prefix = "UDP "
	join.add_child(port)
	var connect_btn := _menu_btn("Entrar", "primary", func():
		_launch_tennis({"kind": "join", "address": address.text.strip_edges(), "port": int(port.value)}))
	connect_btn.disabled = true
	address.text_changed.connect(func(value): connect_btn.disabled = value.strip_edges().is_empty())
	join.add_child(connect_btn)
	_back_row(join, func(): _show(_tennis_modes))

func _open_tennis_setup(kind: String) -> void:
	_tennis_setup_panel.call("open", kind)
	_show(_tennis_setup)

func _launch_tennis(options: Dictionary) -> void:
	GameConfig.set_meta("tennis_entry", options)
	GameConfig.goto_scene("res://game/tennis/tennis.tscn")

var _basketball_map_art: Texture2D
var _basketball_map: OptionButton
var _basketball_side: OptionButton
var _basketball_rules: OptionButton
var _basketball_format: OptionButton
var _basketball_roster: HBoxContainer
var _basketball_result_panel: VBoxContainer
var _basketball_selects: Array[OptionButton] = []
var _basketball_ip: LineEdit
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
	_hero_head(page, "Configurar partida")
	var choices := HBoxContainer.new()
	page.add_child(choices)
	_basketball_map = OptionButton.new()
	_basketball_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for title in ["Quadra urbana", "Selva", "Órbita"]:
		_basketball_map.add_item(title)
	choices.add_child(_basketball_map)
	_basketball_map.item_selected.connect(_basketball_preview)
	_basketball_format = OptionButton.new()
	for title in ["1 × 1", "2 × 2", "3 × 3"]:
		_basketball_format.add_item(title)
	_basketball_format.select(1)
	choices.add_child(_basketball_format)
	_basketball_rules = OptionButton.new()
	for title in ["11 pontos", "3 minutos", "5 minutos", "10 minutos"]:
		_basketball_rules.add_item(title)
	page.add_child(_basketball_rules)
	_basketball_side = OptionButton.new()
	_basketball_side.add_item("Seu time: Casa")
	_basketball_side.add_item("Seu time: Visitante")
	page.add_child(_basketball_side)
	_basketball_format.item_selected.connect(func(_index): _basketball_rebuild_roster())
	_basketball_roster = HBoxContainer.new()
	_basketball_roster.add_theme_constant_override("separation", 8)
	page.add_child(_basketball_roster)
	_basketball_rebuild_roster()
	var actions := HBoxContainer.new()
	page.add_child(actions)
	actions.add_child(_menu_btn("Jogar local", "primary", _basketball_launch.bind("")))
	actions.add_child(_menu_btn("Treino de arremesso", "secondary", _basketball_launch.bind("", true)))
	_basketball_result_panel = VBoxContainer.new()
	_basketball_result_panel.add_theme_constant_override("separation", 6)
	page.add_child(_basketball_result_panel)
	_basketball_preview(0)
	_back_row(page, func(): _show(_basketball_modes))

func _build_basketball_modes() -> void:
	var page := _box(_basketball_modes)
	_hero_head(page, "Basquete")
	page.add_child(_card_btn("Partida local", "Escolha quadra, equipes e regras ou entre no treino.", "primary", func(): _show(_basketball_page)))
	page.add_child(_card_btn("Treino de arremesso", "Pratique arremessos sem bots.", "secondary", _basketball_launch.bind("", true)))
	page.add_child(_card_btn("Hospedar LAN", "Abra uma sala privada pela rede local ou VPN.", "info", _basketball_launch.bind("host")))
	var connect_row := HBoxContainer.new()
	page.add_child(connect_row)
	_basketball_ip = LineEdit.new()
	_basketball_ip.placeholder_text = "IP do anfitrião"
	_basketball_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connect_row.add_child(_basketball_ip)
	connect_row.add_child(_menu_btn("Entrar na LAN", "secondary", _basketball_launch.bind("join")))
	_back_row(page, func(): _show(_sport_choose))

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
	actions.add_child(_menu_btn("Voltar ao menu", "secondary", func(): _show(_sport_choose)))
	_show(_basketball_page)

func _basketball_preview(index: int) -> void:
	_basketball_map_art = load(BASKETBALL_PREVIEWS[index]) as Texture2D
	if _visible_page == _basketball_page:
		_backdrop.texture = _basketball_map_art

func _basketball_rebuild_roster() -> void:
	for child in _basketball_roster.get_children():
		_basketball_roster.remove_child(child)
		child.queue_free()
	_basketball_selects.clear()
	var size := _basketball_format.selected + 1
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
			if team == 0 and slot == 0:
				select.add_item("Você")
				select.select(select.item_count - 1)
				select.disabled = true
			seat.add_child(select)
			_basketball_selects.append(select)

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

