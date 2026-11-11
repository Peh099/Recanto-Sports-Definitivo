extends Control

const BASKETBALL_ARENAS := ["basketball_2v2", "basketball_jungle", "basketball_space"]
var _root: Control
var _home: Control
var _sport_choose: Control
var _basketball_page: Control
var _basketball_modes: Control
var _tennis_modes: Control
var _tennis_setup: Control
var _tennis_join: Control
var _tennis_setup_panel: LobbyPanel
var pages: Array[Control] = []

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = self
	_sport_choose = _page(false)
	_home = _sport_choose
	_hero_head(_box(_sport_choose), "Basquete e Tênis")
	_box(_sport_choose).add_child(_menu_btn("Basquete", "primary", func(): _show(_basketball_modes)))
	_box(_sport_choose).add_child(_menu_btn("Tênis", "primary", func(): _show(_tennis_modes)))
	_box(_sport_choose).add_child(_menu_btn("Personalizar atleta", "secondary",
		_wipe_to.bind("res://game/avatar/wardrobe.tscn")))
	_build_tennis_pages()
	_basketball_page = _page()
	_build_basketball_page()
	_basketball_modes = _page()
	_build_basketball_modes()
	_show(_sport_choose)
	if GameConfig.has_meta("basketball_return"):
		_restore_basketball()
	elif GameConfig.has_meta("tennis_return"):
		GameConfig.remove_meta("tennis_return")
		_show(_tennis_modes)

func _page(_framed := true) -> MarginContainer:
	var page := MarginContainer.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		page.add_theme_constant_override("margin_" + side, 24)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(center)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.custom_minimum_size.x = 420
	content.add_theme_constant_override("separation", 10)
	center.add_child(content)
	page.set_meta("content", content)
	pages.append(page)
	return page

func _box(page: Control) -> VBoxContainer:
	return page.get_meta("content") as VBoxContainer

func _show(page: Control) -> void:
	for candidate in pages:
		candidate.visible = candidate == page
	if _basketball_backdrop != null:
		_basketball_backdrop.visible = page == _basketball_page

func _hero_head(box: VBoxContainer, title: String) -> void:
	var label := Label.new()
	label.text = title
	UiStyle.style_label(label, "title")
	box.add_child(label)

func _menu_btn(title: String, kind: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	UiStyle.style_button(button, kind, 16)
	button.pressed.connect(callback)
	return button

func _card_btn(_icon: String, title: String, _description: String, kind: String, callback: Callable) -> Button:
	return _menu_btn(title, kind, callback)

func _back_row(box: VBoxContainer, callback: Callable) -> void:
	box.add_child(_menu_btn("Voltar", "secondary", callback))

func _wipe_to(scene: String) -> void:
	GameConfig.goto_scene(scene)

func _build_tennis_pages() -> void:
	_tennis_modes = _page(false)
	var modes := _box(_tennis_modes)
	_hero_head(modes, "Tênis")
	modes.add_child(_card_btn("singleplayer", "standard", MenuCopy.sub("local_standard"), "primary", _open_tennis_setup.bind("local")))
	modes.add_child(_card_btn("multiplayer", "host private LAN / VPN", MenuCopy.sub("host_lan"), "info", _open_tennis_setup.bind("host")))
	modes.add_child(_card_btn("share1", "join private LAN / VPN", MenuCopy.sub("join_lan"), "info", func(): _show(_tennis_join)))
	_back_row(modes, func(): _show(_sport_choose))

	_tennis_setup = _page()
	_tennis_setup.add_theme_constant_override("margin_top", 88)
	_tennis_setup.add_theme_constant_override("margin_bottom", 76)
	var setup_center := _tennis_setup.get_child(0) as VBoxContainer
	var setup_scroll := ScrollContainer.new()
	setup_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	setup_scroll.follow_focus = true
	_tennis_setup.add_child(setup_scroll)
	setup_center.reparent(setup_scroll, false)
	_tennis_setup_panel = preload("res://game/tennis/setup_page.gd").new()
	_box(_tennis_setup).add_child(_tennis_setup_panel)
	_tennis_setup_panel.back_pressed.connect(func(): _show(_tennis_modes))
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

var _basketball_backdrop: TextureRect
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
	_basketball_backdrop = TextureRect.new()
	_root.add_child(_basketball_backdrop)
	_root.move_child(_basketball_backdrop, _basketball_page.get_index())
	_basketball_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_basketball_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_basketball_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_basketball_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_basketball_backdrop.modulate = Color(0.49, 0.55, 0.62, 1.0)
	_basketball_backdrop.hide()
	var page := _box(_basketball_page)
	_basketball_page.add_theme_constant_override("margin_top", 88)
	_basketball_page.add_theme_constant_override("margin_bottom", 70)
	page.custom_minimum_size.x = 525
	page.add_theme_constant_override("separation", 7)
	_hero_head(page, "Basquete")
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
	var mouse_row := HBoxContainer.new()
	page.add_child(mouse_row)
	var mouse_label := Label.new()
	mouse_row.add_child(mouse_label)
	var sensitivity := HSlider.new()
	sensitivity.min_value = 0.10
	sensitivity.max_value = 3.0
	sensitivity.step = 0.05
	sensitivity.value = GameConfig.basketball_mouse_sensitivity
	sensitivity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_row.add_child(sensitivity)
	mouse_label.text = "Sensibilidade do mouse  %.2f×" % sensitivity.value
	sensitivity.value_changed.connect(func(value: float):
		GameConfig.basketball_mouse_sensitivity = value
		mouse_label.text = "Sensibilidade do mouse  %.2f×" % value
		GameConfig.save_settings())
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
	page.add_child(_card_btn("singleplayer", "Partida local", "", "primary", func(): _show(_basketball_page)))
	page.add_child(_card_btn("multiplayer", "Hospedar LAN", "", "info", _basketball_launch.bind("host")))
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
	actions.add_child(_menu_btn("Voltar ao menu", "secondary", func(): _show(_home)))
	_show(_basketball_page)

func _basketball_preview(index: int) -> void:
	_basketball_backdrop.texture = load(BASKETBALL_PREVIEWS[index]) as Texture2D

func _basketball_rebuild_roster() -> void:
	for child in _basketball_roster.get_children():
		_basketball_roster.remove_child(child)
		child.queue_free()
	_basketball_selects.clear()
	var size := _basketball_format.selected + 1
	for team in range(2):
		var team_card := PanelContainer.new()
		team_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var team_style := StyleBoxFlat.new()
		team_style.bg_color = Color("#32b978" if team == 0 else "#d94f9e", 0.92)
		team_style.set_corner_radius_all(12)
		team_style.set_content_margin_all(8)
		team_card.add_theme_stylebox_override("panel", team_style)
		_basketball_roster.add_child(team_card)
		var team_column := VBoxContainer.new()
		team_column.add_theme_constant_override("separation", 6)
		team_card.add_child(team_column)
		var title := Label.new()
		title.text = "Casa" if team == 0 else "Visitante"
		UiStyle.style_label(title, "title", Color.WHITE)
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

