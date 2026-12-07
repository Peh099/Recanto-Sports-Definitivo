extends Control

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
## Every sport's art is its own arena shot from the game
## (tools/captura_fundos_esportes.gd, game/data/fundos_esportes.json): the
## cards show it, the backgrounds show it with the player's avatar drawn live
## in it (atleta_no_fundo.gd). docs/identidade-visual, "Fundos de quadra".
const FIGURE := preload("res://game/ui/recanto/atleta_no_fundo.gd")
var BASKET_ART: Texture2D = FIGURE.background("basquete")
var TENNIS_ART: Texture2D = FIGURE.background("tenis")
var VOLLEYBALL_ART: Texture2D = FIGURE.background("volei")
var SOCCER_ART: Texture2D = FIGURE.background("futebol")
var GOLF_ART: Texture2D = FIGURE.background("golfe")
var SINUCA_ART: Texture2D = FIGURE.background("sinuca")
## The player's avatar in the arena of the page shown (atleta_no_fundo.gd).
var _figure_view: SubViewport
## The basketball court picked on its page (0 is the Rio street court, the
## one the basketball background shows).
var _basketball_map_index := 0
const GOLF_GREEN := Color("#8fdc6a")
const FRIENDS := preload("res://game/core/bots_amigos.gd")
const WARDROBE := preload("res://game/avatar/wardrobe.tscn")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const LOJA := preload("res://game/avatar/loja_ui.gd")
const HUB_SETTINGS := preload("res://game/ui/recanto/hub_settings.gd")
const CHOICES := preload("res://game/ui/recanto/choice_buttons.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const WIDGETS := preload("res://game/ui/recanto/progress_widgets.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const VOLLEYBALL := preload("res://game/volleyball/catalog.gd")
const SOCCER := preload("res://game/soccer/regras_futebol.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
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
var _soccer_modes: Control
var _soccer_setup: Control
var _soccer_join: Control
## "" local, "host" for a LAN room.
var _soccer_network := ""
var _soccer_title: Label
var _soccer_play: Button
var _visible_page: Control
## Background art with a slow zoom and drift, crossfading between pages (menu_fx.gd).
var _backdrop: FX.LiveBackdrop
var _shade: TextureRect
## How much a page other than the home dims the backdrop: the art alone, and
## the art with the player standing in it.
const PAGE_DIM := Color("#c0c4d4")
const PAGE_DIM_AVATAR := Color("#dfe1ea")
var _system: Control
var _controls: Control
var _wardrobe_page: MarginContainer
## Section open on the wardrobe page: 0 profile, 1 inventory, 2 shop.
var _wardrobe_section := 0
var _wardrobe: Control
var _header_back: Button
var _player_chip: WIDGETS.PlayerChip
var _daily: WIDGETS.DailyCard
var _quit_armed := false
var _quit_btn: Button
var _quit_timer: Timer
var _pages: Array[Control] = []
var _page_blocker: Control
var _curtain: FX.Curtain
var _radio_bar: PanelContainer
var _radio_label: Label
var _radio_next: Button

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
	_play_choose = _page(false)
	_build_opening()
	_build_main_menu()
	_build_sport_cards()
	_build_play_choose()
	_build_tennis_pages()
	_basketball_page = _page()
	_build_basketball_page()
	_basketball_modes = _page(false, 36)
	_build_basketball_modes()
	_volleyball_setup = _page()
	_build_volleyball_setup()
	_build_volleyball_modes()
	_build_soccer_pages()
	_build_golf_pages()
	_build_sinuca_pages()
	_build_olympiad_pages()
	move_child(_header, get_child_count() - 1)
	_show(_main_menu if Engine.has_meta("recanto_entered") else _home)
	if GameConfig.has_meta("olimpiada_em_partida"):
		_olimp_return()
	elif GameConfig.has_meta("basketball_return"):
		_restore_basketball()
	elif GameConfig.has_meta("futebol_return"):
		GameConfig.remove_meta("futebol_return")
		_soccer_restore(GameConfig.get_meta("futebol_settings", {}))
		_open_soccer_setup("")
	elif GameConfig.has_meta("golfe_return"):
		GameConfig.remove_meta("golfe_return")
		_golf_restore(GameConfig.get_meta("golfe_settings", {}))
		_open_golf_setup("")
	elif GameConfig.has_meta("tennis_return"):
		GameConfig.remove_meta("tennis_return")
		_show(_tennis_modes)
	elif GameConfig.has_meta("sinuca_return"):
		GameConfig.remove_meta("sinuca_return")
		_sinuca_restore(GameConfig.get_meta("sinuca_settings", {}))
		_open_sinuca_setup("")
	elif GameConfig.has_meta("volei_return"):
		GameConfig.remove_meta("volei_return")
		_show(_volleyball_setup)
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
	_refresh_radio(MusicManager.current_track_meta())
	if GameConfig.has_meta("recanto_reward"):
		_celebrate_reward.call_deferred(GameConfig.get_meta("recanto_reward"))
		GameConfig.remove_meta("recanto_reward")
	# Warm up the 3D athlete rig and top store icons on background threads while on the main menu.
	LOOK.preload_body_async()
	LOJA.preload_icons_async(16)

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
	_backdrop = FX.LiveBackdrop.new()
	_background_layer(_backdrop)
	_shade = TextureRect.new()
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_layer(_shade)
	# Specks of light drifting up in front of the art, behind the pages.
	_background_layer(FX.Motes.new())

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
	row.add_theme_constant_override("separation", 14)
	top.add_child(row)
	_header_back = _text_option("Voltar", _navigate_back, 22)
	_action_icon(_header_back, "left", false, 18)
	_header_back.custom_minimum_size.x = 112
	row.add_child(_header_back)
	row.add_child(_brand_mark(46))
	var logo := VISUAL.label("RECANTO SPORTS", 30, VISUAL.CREAM, VISUAL.DISPLAY)
	row.add_child(logo)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(spacer)
	_build_radio_bar(row)
	_player_chip = WIDGETS.PlayerChip.new()
	row.add_child(_player_chip)


func _build_radio_bar(parent: Control) -> void:
	_radio_bar = PanelContainer.new()
	_radio_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := VISUAL.surface(Color("#1d223bd9"), 12, 5, Color(VISUAL.LINE, 0.72))
	sb.content_margin_left = 11
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_radio_bar.add_theme_stylebox_override("panel", sb)
	parent.add_child(_radio_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_radio_bar.add_child(row)
	var note := VISUAL.label("♪", 14, VISUAL.MINT, VISUAL.DISPLAY)
	row.add_child(note)
	_radio_label = VISUAL.label("Baile no Ritmo · Funk · Baile", 12, VISUAL.CREAM)
	row.add_child(_radio_label)
	_radio_next = Button.new()
	_radio_next.text = "⏭"
	_radio_next.tooltip_text = "Próxima música"
	_radio_next.custom_minimum_size = Vector2(26, 22)
	_radio_next.focus_mode = Control.FOCUS_NONE
	VISUAL.button(_radio_next, "secondary", VISUAL.MINT, false)
	_radio_next.add_theme_font_size_override("font_size", 11)
	_radio_next.pressed.connect(func():
		FX.play(self, FX.SFX_PRESS, -14.0)
		MusicManager.next_track())
	row.add_child(_radio_next)
	if not MusicManager.track_changed.is_connected(_refresh_radio):
		MusicManager.track_changed.connect(_refresh_radio)


func _refresh_radio(meta: Dictionary) -> void:
	if _radio_bar == null or not is_instance_valid(_radio_bar):
		return
	var title := String(meta.get("title", ""))
	if title.is_empty():
		_radio_bar.visible = false
		return
	var style := String(meta.get("style", ""))
	_radio_label.text = "%s · %s" % [title, style] if not style.is_empty() else title
	_radio_next.visible = MusicManager.can_skip()
	_radio_bar.visible = _visible_page != _home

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
	var menu_stack := VBoxContainer.new()
	menu_stack.add_theme_constant_override("separation", 14)
	menu_stack.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.add_child(menu_stack)
	var play := Button.new()
	play.text = "JOGAR"
	FX.sport_button(play, VISUAL.YELLOW, 66)
	_action_icon(play, "right", true, 46)
	play.custom_minimum_size = Vector2(624, 104)
	play.size_flags_horizontal = SIZE_FILL
	play.pressed.connect(func(): _show(_play_choose))
	menu_stack.add_child(play)
	_pulse(play)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	menu_stack.add_child(grid)
	_quit_armed = false
	_quit_timer = Timer.new()
	_quit_timer.one_shot = true
	_quit_timer.wait_time = 4.0
	_quit_timer.timeout.connect(_reset_quit)
	_main_menu.add_child(_quit_timer)
	_main_menu.visibility_changed.connect(func():
		if not _main_menu.visible:
			_reset_quit())
	for entry in [
		["LOJA", "shoppingCart", VISUAL.CORAL, true, _open_wardrobe.bind(2)],
		["INVENTÁRIO", "menuGrid", VISUAL.MINT, true, _open_wardrobe.bind(1)],
		["PERFIL", "singleplayer", VISUAL.LAVENDER, true, _open_wardrobe.bind(0)],
		["SISTEMA", "gear", VISUAL.MUTED, false, func(): _show(_system)],
		["CONTROLES", "gamepad", VISUAL.MUTED, false, func(): _show(_controls)],
		["SAIR", "exitRight", VISUAL.MUTED, false, _on_quit_pressed],
	]:
		var tile := Button.new()
		tile.text = entry[0]
		FX.sport_button(tile, entry[2], 27, entry[3])
		_action_icon(tile, entry[1], entry[3], 22)
		tile.custom_minimum_size = Vector2(200, 58)
		tile.pressed.connect(entry[4])
		if entry[0] == "SAIR":
			_quit_btn = tile
		else:
			tile.pressed.connect(_reset_quit)
		grid.add_child(tile)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	layout.add_child(spacer)
	_daily = WIDGETS.DailyCard.new()
	_daily.size_flags_vertical = SIZE_SHRINK_CENTER
	_daily.claimed.connect(_on_daily_claimed)
	layout.add_child(_daily)
	_main_menu.set_meta("focus", play)

## Two-click quit confirmation on the main menu (resets on navigation or after 4 s).
func _on_quit_pressed() -> void:
	if _quit_armed:
		if _quit_timer != null:
			_quit_timer.stop()
		get_tree().quit()
		return
	_quit_armed = true
	if _quit_btn != null:
		_quit_btn.text = "CONFIRMAR?"
		FX.sport_button(_quit_btn, VISUAL.CORAL, 24, false)
	if _quit_timer != null:
		_quit_timer.start()

func _reset_quit() -> void:
	if not _quit_armed:
		return
	_quit_armed = false
	if _quit_timer != null:
		_quit_timer.stop()
	if _quit_btn != null:
		_quit_btn.text = "SAIR"
		FX.sport_button(_quit_btn, VISUAL.MUTED, 27, false)

## Slow glow pulse that keeps the main call to action alive.
func _pulse(button: Button) -> void:
	var glow := button.create_tween().set_loops()
	glow.tween_property(button, "self_modulate", Color(1.12, 1.08, 0.95), 0.7).set_trans(Tween.TRANS_SINE)
	glow.tween_property(button, "self_modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)

func _text_option(title: String, action: Callable, pixels: int, tint := VISUAL.CREAM) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = pixels + 8
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus_box := StyleBoxFlat.new()
	focus_box.draw_center = false
	focus_box.border_color = VISUAL.LAVENDER
	focus_box.set_border_width_all(3)
	focus_box.set_corner_radius_all(10)
	focus_box.set_content_margin_all(4)
	button.add_theme_stylebox_override("focus", focus_box)
	button.add_theme_font_override("font", VISUAL.DISPLAY)
	button.add_theme_font_size_override("font_size", VISUAL.fit_size(pixels, VISUAL.DISPLAY))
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
		_wardrobe.set("initial_section", index)
		_wardrobe_page.add_child(_wardrobe)
		# Spending in the shop updates the header's credits right away.
		_wardrobe.connect("credits_changed", func(_credits: int): _player_chip.roll_credits())
		_wardrobe.connect("profile_renamed", func(_name: String): _player_chip.refresh())
	_wardrobe.call("open_section", index)
	_wardrobe_section = index
	var switching := _visible_page == _wardrobe_page
	_show(_wardrobe_page)
	if switching:
		_wardrobe.call_deferred("focus_default")
	# Already on the page (switching section): pick the music now.
	_pick_page_music(_wardrobe_page)

## Shop, inventory and profile play the soundtrack playlist; the rest of the
## menu plays the main menu funk/phonk playlist.
func _pick_page_music(page: Control) -> void:
	if page == _wardrobe_page:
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

## Width of a sport's card on the choice screen (px).
const SPORT_CARD_WIDTH := 282

func _build_sport_cards() -> void:
	var content := _box(_sport_choose)
	var heading := VISUAL.label("ESCOLHA O ESPORTE", 58, VISUAL.CREAM, VISUAL.DISPLAY)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(heading)
	var cards := GridContainer.new()
	cards.add_theme_constant_override("h_separation", 16)
	cards.add_theme_constant_override("v_separation", 16)
	content.add_child(cards)
	# Keep a 3 × 2 grid, with fewer columns only on very narrow windows.
	var fit_cards := func(): cards.columns = clampi(floori((get_viewport_rect().size.x - 40) / (SPORT_CARD_WIDTH + 16)), 1, 3)
	resized.connect(fit_cards)
	fit_cards.call()
	var first := _sport_card(cards, "BASQUETE", BASKET_ART,
		VISUAL.CORAL, func(): _show(_basketball_modes))
	_sport_card(cards, "TÊNIS", TENNIS_ART,
		VISUAL.MINT, func(): _show(_tennis_modes))
	_sport_card(cards, "VÔLEI", VOLLEYBALL_ART,
		VISUAL.LAVENDER, func(): _show(_volleyball_modes))
	_sport_card(cards, "FUTEBOL", SOCCER_ART,
		VISUAL.YELLOW, func(): _show(_soccer_modes))
	_sport_card(cards, "SINUCA", SINUCA_ART,
		VISUAL.MINT, func(): _show(_sinuca_modes))
	_sport_card(cards, "GOLFE", GOLF_ART,
		GOLF_GREEN, func(): _show(_golf_modes))
	_sport_choose.set_meta("focus", first)

const OW := preload("res://game/ui/recanto/olimpiada_widgets.gd")
## What JOGAR opens: an Olympiad (several sports, one medal table) or a
## single sport (the sport cards).
var _play_choose: Control

## Art of each sport, by olimpiada.gd id (cards of the Olympiad panel).
func _sport_art(sport: String) -> Texture2D:
	match sport:
		"tenis": return TENNIS_ART
		"volei": return VOLLEYBALL_ART
		"futebol": return SOCCER_ART
		"sinuca": return SINUCA_ART
		"golfe": return GOLF_ART
	return BASKET_ART

func _build_play_choose() -> void:
	var content := _box(_play_choose)
	var title := VISUAL.label("COMO VOCÊ QUER JOGAR?", 58, VISUAL.CREAM, VISUAL.DISPLAY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	content.add_child(row)
	var olympiad := _play_card(row, "OLIMPÍADA", "Vários esportes, uma tabela de medalhas.\nContra os bots ou com amigos na rede.",
		VISUAL.YELLOW, _open_olympiad)
	var emblem := OW.Emblem.new(132.0)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	olympiad.get_meta("art").add_child(emblem)
	FX.living_art(olympiad, emblem, 1.12)
	FX.tilt(olympiad)
	var single := _play_card(row, "ESPORTE INDIVIDUAL", "Uma partida de um esporte só,\ndo seu jeito.",
		VISUAL.MINT, func(): _show(_sport_choose))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = MOUSE_FILTER_IGNORE
	for sport in OLIMP.SPORTS:
		var thumb := TextureRect.new()
		thumb.texture = _sport_art(sport)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.custom_minimum_size = Vector2(92, 54)
		thumb.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		thumb.mouse_filter = MOUSE_FILTER_IGNORE
		grid.add_child(thumb)
	single.get_meta("art").add_child(grid)
	FX.living_art(single, grid, 1.06)
	FX.tilt(single)
	_play_choose.set_meta("focus", olympiad)

## A big choice card of the JOGAR page: a picture area (meta "art"), the title,
## the description; the whole card is the button.
func _play_card(row: Container, title: String, description: String, accent: Color, callback: Callable) -> Button:
	var button := Button.new()
	VISUAL.button(button, "secondary", accent)
	button.custom_minimum_size = Vector2(400, 330)
	button.pressed.connect(callback)
	row.add_child(button)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 22
	column.offset_right = -22
	column.offset_top = 18
	column.offset_bottom = -18
	var art := CenterContainer.new()
	art.custom_minimum_size.y = 148
	art.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(art)
	button.set_meta("art", art)
	var name := VISUAL.label(title, 38, accent, VISUAL.DISPLAY)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(name)
	var text := VISUAL.label(description, 17, VISUAL.MUTED)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(text)
	return button

func _sport_card(row: Container, title: String, art: Texture2D, accent: Color,
		callback: Callable) -> Button:
	var button := Button.new()
	button.tooltip_text = title
	VISUAL.button(button, "secondary", accent)
	button.custom_minimum_size = Vector2(SPORT_CARD_WIDTH, 216)
	button.pressed.connect(callback)
	row.add_child(button)
	# The art breathes and zooms on hover inside a frame that clips it.
	var frame := Control.new()
	frame.clip_contents = true
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 12
	frame.offset_top = 12
	frame.offset_right = -12
	frame.offset_bottom = -64
	var image := TextureRect.new()
	image.texture = art
	image.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FX.living_art(button, image)
	FX.tilt(button)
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
	# Coming back to this page, the gamepad lands on the button it left from.
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and _visible_page.is_ancestor_of(focused):
		_visible_page.set_meta("last_focus", focused)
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
		_play_choose, _system, _controls, _wardrobe_page: return to == _main_menu
		_sport_choose, _olimp_setup, _olimp_panel: return to == _play_choose
		_basketball_modes, _tennis_modes, _volleyball_modes, _soccer_modes, _golf_modes, _sinuca_modes: return to == _sport_choose
		_sinuca_setup, _sinuca_join: return to == _sinuca_modes
		_golf_setup, _golf_join: return to == _golf_modes
		_basketball_page, _basketball_join: return to == _basketball_modes
		_soccer_setup, _soccer_join: return to == _soccer_modes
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
	if _radio_bar != null:
		_radio_bar.visible = page != _home and not MusicManager.current_track_meta().is_empty()
	if _visible_page != null and is_inside_tree():
		_player_chip.refresh()
		if page == _main_menu:
			_daily.refresh()
	_pick_page_music(page)
	# One texture change per page: the backdrop crossfades from the old art.
	# Each sport's pages show its arena with the player in it; the other
	# pages the basketball court. The other basketball courts keep their own
	# previews (another camera: no avatar over them).
	var sport := "tenis" if tennis else ("volei" if volleyball else "basquete")
	if page in [_soccer_modes, _soccer_setup, _soccer_join]:
		sport = "futebol"
	if page in [_sinuca_modes, _sinuca_setup, _sinuca_join]:
		sport = "sinuca"
	if page in [_golf_modes, _golf_setup, _golf_join]:
		sport = "golfe"
	var art: Texture2D = FIGURE.background(sport)
	# The avatar stands in its sport's pages (room on the right); the main
	# menus keep their panels there, so they show the court alone.
	var with_avatar := tennis or volleyball or basketball or sport in ["futebol", "golfe", "sinuca"]
	if page == _basketball_page and _basketball_map_index != 0:
		art = _basketball_map_art
		with_avatar = false
	_backdrop.texture = art
	_show_figure(sport if with_avatar else "")
	# Pages dim the art a little (less where the player stands in it); the
	# shade darkens the edges, where the text is, and leaves the middle lit.
	_backdrop.modulate = Color.WHITE if page == _home else (PAGE_DIM_AVATAR if with_avatar else PAGE_DIM)
	# The page's items come in one after the other.
	if page.has_meta("content"):
		FX.stagger_in(_box(page))
	_shade.texture = _gradient(PackedColorArray([
		Color("#14172b"), Color("#14172bd9"), Color("#14172b45"), Color("#14172b10"),
	]) if page == _home else PackedColorArray([
		Color("#14172bd8"), Color("#14172b70"), Color("#14172b48"), Color("#14172ba8"),
	]))
	if focus:
		_focus_page(page)


func _focus_page(page: Control) -> void:
	if page == _wardrobe_page and _wardrobe != null:
		_wardrobe.call_deferred("focus_default")
		return
	var target := page.get_meta("focus") as Control if page.has_meta("focus") else null
	var last: Variant = page.get_meta("last_focus") if page.has_meta("last_focus") else null
	if last is Control and is_instance_valid(last) and (last as Control).is_visible_in_tree():
		target = last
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
		_play_choose, _system, _controls, _wardrobe_page: _show(_main_menu)
		_sport_choose, _olimp_setup, _olimp_panel: _show(_play_choose)
		_basketball_modes, _tennis_modes, _volleyball_modes, _soccer_modes, _golf_modes, _sinuca_modes: _show(_sport_choose)
		_sinuca_setup, _sinuca_join: _show(_sinuca_modes)
		_golf_setup, _golf_join: _show(_golf_modes)
		_basketball_page, _basketball_join: _show(_basketball_modes)
		_soccer_setup, _soccer_join: _show(_soccer_modes)
		_volleyball_setup, _volleyball_join: _show(_volleyball_modes)
		_tennis_setup, _tennis_join: _show(_tennis_modes)

func _unhandled_input(event: InputEvent) -> void:
	# LB / RB: previous / next section of the wardrobe (profile, inventory, shop).
	if _visible_page == _wardrobe_page and event is InputEventJoypadButton and event.pressed \
			and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		if _wardrobe != null and not _wardrobe.find_children("*", "CanvasLayer", true, false).is_empty():
			return
		var step := 1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
		_open_wardrobe(posmod(_wardrobe_section + step, 3))
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			focused.release_focus()
			get_viewport().set_input_as_handled()
			return
		if _visible_page != _home and _visible_page != _main_menu:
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
	if "--dev" in OS.get_cmdline_user_args():
		_mode_tile(groups[0], "Laboratório de movimentos", "gamepad", VISUAL.LAVENDER,
			func(): _wipe_to("res://tools/tennis_animation_viewer.tscn"),
			"Ferramenta de desenvolvimento: articulações e quadros.")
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
	var local := _mode_tile(groups[0], "Partida local", "gamepad", VISUAL.MINT,
		open_setup.bind(""), "Jogue contra a CPU.")
	_mode_tile(groups[1], "Hospedar LAN", "multiplayer", VISUAL.LAVENDER,
		open_setup.bind("host"), "Abra uma sala na rede local ou VPN; vagas livres ficam com bots.")
	_volleyball_join = _page()
	_mode_tile(groups[1], "Entrar na LAN", "right", VISUAL.YELLOW,
		func(): _show(_volleyball_join), "Conecte-se pelo IP do anfitrião.")
	_volleyball_modes.set_meta("focus", local)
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
	# Modo Caos (design/gdd/volei-caos.md) on any venue, as in soccer and golf.
	var style := CHOICES.add_to(row, "Modo", ["Normal", "Caos"], "", [VISUAL.LAVENDER, VISUAL.CORAL])
	style.tooltip_text = "Caos: eventos na quadra (avião, buraco, gelo, onda, tornado…) e os especiais Superataque e Superdefesa, que enchem com toques limpos."
	# The beach (the last venue) is 2 × 2 only.
	var beach := names.size() - 1
	map.item_selected.connect(func(index: int):
		if index == beach:
			format.select(0)
		format.set_disabled(index == beach))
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
			"chaos": style.selected == 1,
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
## Normal | Caos (design/gdd/basquete-caos.md; local matches only for now).
var _basketball_style: CHOICES.Options
var _basketball_format: CHOICES.Options
var _basketball_roster: HBoxContainer
var _basketball_result_panel: VBoxContainer
var _basketball_selects: Array[OptionButton] = []
var _basketball_ip: LineEdit
var _basketball_network := ""
var _basketball_play: Button
var _basketball_practice: Button
var _basketball_title: Label
const BASKETBALL_BOTS := ["Automático", "Luis", "Hian", "Anderson", "Edinho", "Gilvam", "Marcos", "Samuel", "Pedro"]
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
	var rules_row := GridContainer.new()
	rules_row.columns = 2
	page.add_child(rules_row)
	_basketball_rules = CHOICES.add_to(rules_row, "Fim da partida", ["11 pts", "3 min", "5 min", "10 min"], "target")
	_basketball_style = CHOICES.add_to(rules_row, "Modo", ["Normal", "Caos"], "", [VISUAL.YELLOW, VISUAL.CORAL])
	_basketball_style.tooltip_text = "Caos: especiais (Z / R) que enchem jogando bem, e uma carta maluca a cada 4 cestas (Lua, Aro gigante, Bola quente…). No Caos, \"11 pts\" vira 21 pontos."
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
	# The Caos is local only in fase 1 (the LAN room keeps the normal game).
	_basketball_style.visible = not host
	_show(_basketball_page)


func _restore_basketball() -> void:
	var result: String = GameConfig.get_meta("basketball_return")
	GameConfig.remove_meta("basketball_return")
	var settings: Dictionary = GameConfig.get_meta("basketball_settings", {})
	var previous_teams: Array = settings.get("teams", [])
	_basketball_side.select(int(previous_teams[0]) if not previous_teams.is_empty() else 0)
	_basketball_format.select(int(settings.get("size", 2)) - 1)
	_basketball_rules.select(maxi(0, [0, 180, 300, 600].find(int(settings.get("duration", 0)))))
	_basketball_style.select(1 if settings.get("chaos", false) is bool and bool(settings.get("chaos", false)) else 0)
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
	_basketball_result_panel.hide()
	_open_basketball_setup("host" if settings.get("network", "") == "host" else "")

func _basketball_preview(index: int) -> void:
	_basketball_map_index = index
	_basketball_map_art = load(BASKETBALL_PREVIEWS[index]) as Texture2D
	if _visible_page == _basketball_page:
		_backdrop.texture = FIGURE.background("basquete") if index == 0 else _basketball_map_art
		_show_figure("basquete" if index == 0 else "")

## The player's avatar over the background, in [param sport]'s arena ("": none).
func _show_figure(sport: String) -> void:
	if _figure_view == null:
		_figure_view = FIGURE.new()
		add_child(_figure_view)
	_figure_view.show_sport(sport)
	_backdrop.figure = _figure_view.get_texture() if sport != "" else null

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
		"network": network, "address": address, "practice": practice,
		"chaos": network.is_empty() and not practice and _basketball_style.selected == 1})
	_wipe_to(scene if network.is_empty() else "res://game/basketball/basketball_session.tscn")



# ------------------------------------------------------------------ futebol ---
var _soccer_size: CHOICES.Options
var _soccer_side: CHOICES.Options
var _soccer_mode: CHOICES.Options
var _soccer_duration: CHOICES.Options
var _soccer_goals: CHOICES.Options
## Normal or Futebol Caos (game/soccer/caos_futebol.gd).
var _soccer_style: CHOICES.Options
var _soccer_roster: HBoxContainer
## Bot pickers by team, keeper first; the player's seat holds null.
var _soccer_pickers: Array = [[], []]
## Last pick of every seat ("team:slot" -> name), kept across roster rebuilds.
var _soccer_picks := {}

## Modes page (local match, host or join a LAN room, game/soccer/LAN.md)
## and setup page: teams, side, end of the match by time or by goals and
## the line-ups.
func _build_soccer_pages() -> void:
	_soccer_modes = _page(false, 36)
	var groups := _mode_groups(_soccer_modes, "Futebol")
	var local := _mode_tile(groups[0], "Partida local", "gamepad", VISUAL.YELLOW,
		_open_soccer_setup.bind(""), "Escolha as equipes, o fim da partida e a escalação.")
	_mode_tile(groups[1], "Hospedar LAN", "multiplayer", VISUAL.LAVENDER,
		_open_soccer_setup.bind("host"), "Abra uma sala na rede local ou VPN; vagas livres e goleiros ficam com bots.")
	_mode_tile(groups[1], "Entrar na LAN", "right", VISUAL.MINT,
		func(): _show(_soccer_join), "Conecte-se pelo IP do anfitrião.")
	_soccer_modes.set_meta("focus", local)
	_soccer_join = _page()
	_join_page(_soccer_join, func(address: String, _port: int):
		GameConfig.set_meta("futebol_lan", {"network": "join", "address": address})
		_wipe_to("res://game/soccer/lan_futebol.tscn"))

	_soccer_setup = _page()
	var page := _box(_soccer_setup)
	_soccer_setup.add_theme_constant_override("margin_top", 88)
	_soccer_setup.add_theme_constant_override("margin_bottom", 40)
	# Wide enough for three choices a row (the Caos mode joins the first),
	# so the 4x4 page still fits without scrolling.
	page.custom_minimum_size.x = 940
	page.add_theme_constant_override("separation", 7)
	_soccer_title = VISUAL.label("PARTIDA LOCAL  ·  FUTEBOL", 44, VISUAL.CREAM, VISUAL.DISPLAY)
	page.add_child(_soccer_title)
	var grid := GridContainer.new()
	grid.columns = 3
	page.add_child(grid)
	_soccer_size = CHOICES.add_to(grid, "Equipes", SOCCER.SIZE_LABELS, "multiplayer")
	_soccer_size.select(SOCCER.SIZES.find(4))
	_soccer_side = CHOICES.add_to(grid, "Seu lado", ["Casa", "Visitante"], "singleplayer", [VISUAL.CORAL, VISUAL.MINT])
	_soccer_style = CHOICES.add_to(grid, "Modo", ["Normal", "Caos"], "", [VISUAL.YELLOW, VISUAL.CORAL])
	_soccer_style.tooltip_text = "Caos: caixas de poder pelo campo (congelar, super chute que queima, velocidade, drible, mãos gigantes) e um especial que enche com gols, assistências, roubadas e chutes."
	_soccer_mode = CHOICES.add_to(grid, "Fim da partida", ["Por tempo", "Por gols"], "target")
	_soccer_duration = CHOICES.add_to(grid, "Tempo de jogo", SOCCER.DURATION_LABELS, "")
	_soccer_goals = CHOICES.add_to(grid, "Primeiro a (até %d min)" % (SOCCER.GOALS_TIME_LIMIT / 60), SOCCER.GOAL_LABELS, "")
	_soccer_goals.select(1)
	_soccer_mode.item_selected.connect(func(_index: int): _soccer_fit_mode())
	_soccer_size.item_selected.connect(func(_index: int): _soccer_rebuild_roster())
	_soccer_side.item_selected.connect(func(_index: int): _soccer_rebuild_roster())
	page.add_child(VISUAL.label("ESCALAÇÃO", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	_soccer_roster = HBoxContainer.new()
	_soccer_roster.add_theme_constant_override("separation", 8)
	page.add_child(_soccer_roster)
	_soccer_rebuild_roster()
	_soccer_fit_mode()
	var play := _menu_btn("Jogar", "primary", _soccer_launch)
	_action_icon(play, "right", true, 22)
	page.add_child(play)
	_soccer_play = play
	_soccer_setup.set_meta("focus", play)

## The setup page for a local match ([param network] "") or a LAN room ("host").
func _open_soccer_setup(network: String) -> void:
	_soccer_network = network
	var host := network == "host"
	_soccer_title.text = "CRIAR SALA  ·  FUTEBOL" if host else "PARTIDA LOCAL  ·  FUTEBOL"
	_soccer_play.text = "Criar sala" if host else "Jogar"
	_show(_soccer_setup)

## Shows the time choice or the goals choice, as the end of the match says.
func _soccer_fit_mode() -> void:
	var by_goals := _soccer_mode.selected == 1
	_soccer_section(_soccer_duration).visible = not by_goals
	_soccer_section(_soccer_goals).visible = by_goals

func _soccer_section(options: CHOICES.Options) -> Control:
	return options.get_parent().get_parent() as Control

## One card per team: the keeper and the outfield players, each seat a bot
## picker ("Aleatório" or a named bot, its style as the tooltip); the
## player's seat is fixed.
func _soccer_rebuild_roster() -> void:
	_soccer_store_picks()
	for child in _soccer_roster.get_children():
		_soccer_roster.remove_child(child)
		child.queue_free()
	var size: int = SOCCER.SIZES[_soccer_size.selected]
	var own := SOCCER.own_slot(size)
	_soccer_pickers = [[], []]
	for team in 2:
		var accent := VISUAL.CORAL if team == 0 else VISUAL.MINT
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.NIGHT, 12, 12, accent))
		_soccer_roster.add_child(card)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		card.add_child(column)
		column.add_child(VISUAL.label("CASA" if team == 0 else "VISITANTE", 28, accent, VISUAL.DISPLAY))
		for slot in size:
			var seat := HBoxContainer.new()
			seat.add_theme_constant_override("separation", 8)
			column.add_child(seat)
			var role := VISUAL.label("Goleiro" if slot == 0 else "Linha", 15, VISUAL.MUTED)
			role.custom_minimum_size.x = 64
			seat.add_child(role)
			var picker := OptionButton.new()
			picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			seat.add_child(picker)
			if team == _soccer_side.selected and slot == own:
				picker.add_item(SOCCER.YOU)
				picker.disabled = true
				picker.tooltip_text = "Você joga aqui; durante a partida o controle passa para quem recebe a bola. Na LAN, cada um escolhe a vaga na sala; as vagas sem gente ficam com estes bots."
				_soccer_pickers[team].append(null)
				continue
			picker.add_item(SOCCER.RANDOM)
			picker.set_item_tooltip(0, "Um bot sorteado entre os que não foram escolhidos")
			for bot in SOCCER.BOTS:
				picker.add_item(bot)
				picker.set_item_tooltip(picker.item_count - 1, "%s: %s · %s" % [bot, ATTR.style_name(SOCCER.BOTS[bot]), VOLLEYBALL.describe(bot)])
			var previous := String(_soccer_picks.get("%d:%d" % [team, slot], SOCCER.RANDOM))
			picker.select(maxi(0, SOCCER.BOTS.keys().find(previous) + 1))
			picker.tooltip_text = "Escolha o bot desta vaga"
			_soccer_pickers[team].append(picker)

func _soccer_store_picks() -> void:
	for team in _soccer_pickers.size():
		for slot in _soccer_pickers[team].size():
			var picker: OptionButton = _soccer_pickers[team][slot]
			if picker != null:
				_soccer_picks["%d:%d" % [team, slot]] = picker.get_item_text(picker.selected)

## The choices on the page, as futebol_settings (regras_futebol.gd).
func _soccer_settings() -> Dictionary:
	var roster: Array = [[], []]
	for team in 2:
		for picker in _soccer_pickers[team]:
			roster[team].append(SOCCER.YOU if picker == null else (picker as OptionButton).get_item_text((picker as OptionButton).selected))
	return SOCCER.normalize({
		"size": SOCCER.SIZES[_soccer_size.selected],
		"side": _soccer_side.selected,
		"mode": "gols" if _soccer_mode.selected == 1 else "tempo",
		"duration": SOCCER.DURATIONS[_soccer_duration.selected],
		"goals": SOCCER.GOAL_TARGETS[_soccer_goals.selected],
		"roster": roster,
		"chaos": _soccer_style.selected == 1,
	})

func _soccer_launch() -> void:
	GameConfig.set_meta("futebol_settings", _soccer_settings())
	if _soccer_network == "host":
		GameConfig.set_meta("futebol_lan", {"network": "host"})
		_wipe_to("res://game/soccer/lan_futebol.tscn")
	else:
		_wipe_to("res://game/soccer/soccer.tscn")

## Back from a match: the page shows the choices that were played.
func _soccer_restore(previous: Dictionary) -> void:
	var settings := SOCCER.normalize(previous)
	_soccer_size.select(SOCCER.SIZES.find(settings.size))
	_soccer_side.select(settings.side)
	_soccer_mode.select(1 if settings.mode == "gols" else 0)
	_soccer_duration.select(maxi(0, SOCCER.DURATIONS.find(settings.duration)))
	_soccer_goals.select(maxi(0, SOCCER.GOAL_TARGETS.find(settings.goals)))
	_soccer_style.select(1 if settings.chaos else 0)
	_soccer_picks.clear()
	for team in 2:
		for slot in settings.roster[team].size():
			_soccer_picks["%d:%d" % [team, slot]] = settings.roster[team][slot]
	_soccer_pickers = [[], []]
	_soccer_rebuild_roster()
	_soccer_fit_mode()


# -------------------------------------------------------------------- golfe ---
const GOLF := preload("res://game/golf/golfe_config.gd")
var _golf_modes: Control
var _golf_setup: Control
var _golf_join: Control
var _golf_title: Label
var _golf_play: Button
var _golf_network := ""
var _golf_course: CHOICES.Options
var _golf_holes: CHOICES.Options
var _golf_count: CHOICES.Options
var _golf_mode: CHOICES.Options
var _golf_format: CHOICES.Options
var _golf_rivals: VBoxContainer
var _golf_pickers: Array[OptionButton] = []
var _golf_picks: Array = ["Aleatório", "Aleatório", "Aleatório"]

## Modes page (a local round, host or join a LAN room, game/golf/LAN.md)
## and the setup page: 3 or 9 holes, 1 to 3 friend bots. Settings:
## golfe_settings {rivals, holes} (golfe.gd normalize()).
func _build_golf_pages() -> void:
	_golf_modes = _page(false, 36)
	var groups := _mode_groups(_golf_modes, "Golfe")
	var local := _mode_tile(groups[0], "Partida local", "gamepad", GOLF_GREEN,
		_open_golf_setup.bind(""), "Morro ou Orla do Recanto, contra até 3 amigos bots.")
	_mode_tile(groups[1], "Hospedar LAN", "multiplayer", VISUAL.LAVENDER,
		_open_golf_setup.bind("host"), "Abra uma sala na rede local ou VPN; vagas livres ficam com amigos bots.")
	_mode_tile(groups[1], "Entrar na LAN", "right", VISUAL.MINT,
		func(): _show(_golf_join), "Conecte-se pelo IP do anfitrião.")
	_golf_modes.set_meta("focus", local)
	_golf_join = _page()
	_join_page(_golf_join, func(address: String, _port: int):
		GameConfig.set_meta("golfe_lan", {"network": "join", "address": address})
		_wipe_to("res://game/golf/lan_golfe.tscn"))

	_golf_setup = _page()
	var page := _box(_golf_setup)
	page.custom_minimum_size.x = 640
	page.add_theme_constant_override("separation", 10)
	_golf_title = VISUAL.label("PARTIDA LOCAL  ·  GOLFE", 44, VISUAL.CREAM, VISUAL.DISPLAY)
	page.add_child(_golf_title)
	page.add_child(VISUAL.label("Jogo por tacadas  ·  obstáculos no caminho", 18, VISUAL.MUTED, VISUAL.NUMBERS))
	var courses: Array = []
	for i in GOLF.COURSE.course_count():
		courses.append(GOLF.COURSE.course_name(i))
	_golf_course = CHOICES.add_to(page, "Campo", courses, "")
	_golf_course.item_selected.connect(func(_index: int): _golf_fit_holes())
	# Golfe Caos (design/gdd/golfe-caos.md), local or LAN; side by side with
	# the format (so the page still fits without scrolling).
	var styles := GridContainer.new()
	styles.columns = 2
	page.add_child(styles)
	_golf_mode = CHOICES.add_to(styles, "Modo", ["Normal", "Caos"], "", [GOLF_GREEN, VISUAL.CORAL])
	_golf_mode.tooltip_text = "Caos: uma carta maluca por buraco, bolas que se empurram e o Terremoto."
	# Corrida: everyone plays at once, points by order into the cup.
	_golf_format = CHOICES.add_to(styles, "Formato", ["Tacadas", "Corrida"], "", [GOLF_GREEN, VISUAL.MINT])
	_golf_format.tooltip_text = "Corrida: todos jogam ao mesmo tempo; quem acerta o buraco primeiro ganha mais pontos."
	var grid := GridContainer.new()
	grid.columns = 2
	page.add_child(grid)
	_golf_holes = CHOICES.add_to(grid, "Buracos", ["3 buracos", "Campo inteiro"], "target")
	_golf_count = CHOICES.add_to(grid, "Adversários", ["1", "2", "3"], "multiplayer")
	_golf_count.item_selected.connect(func(_index: int): _golf_rebuild_rivals())
	page.add_child(VISUAL.label("RIVAIS", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	_golf_rivals = VBoxContainer.new()
	_golf_rivals.add_theme_constant_override("separation", 6)
	page.add_child(_golf_rivals)
	_golf_rebuild_rivals()
	_golf_fit_holes()
	var play := _menu_btn("Jogar", "primary", _golf_launch)
	_action_icon(play, "right", true, 22)
	page.add_child(play)
	_golf_play = play
	_golf_setup.set_meta("focus", play)

## The setup page for a local round ([param network] "") or a LAN room ("host").
func _open_golf_setup(network: String) -> void:
	_golf_network = network
	var host := network == "host"
	_golf_title.text = "CRIAR SALA  ·  GOLFE" if host else "PARTIDA LOCAL  ·  GOLFE"
	_golf_play.text = "Criar sala" if host else "Jogar"
	_show(_golf_setup)

## "Campo inteiro" names how many holes the chosen course has.
func _golf_fit_holes() -> void:
	var course: Array = GOLF.COURSE.COURSES[_golf_course.selected].holes
	_golf_holes.option(1).text = "Campo inteiro (%d)" % course.size()

## One friend-bot picker per rival seat, keeping what was chosen.
func _golf_rebuild_rivals() -> void:
	for k in _golf_pickers.size():
		_golf_picks[k] = _golf_pickers[k].get_item_text(_golf_pickers[k].selected)
	for child in _golf_rivals.get_children():
		_golf_rivals.remove_child(child)
		child.queue_free()
	_golf_pickers.clear()
	for k in _golf_count.selected + 1:
		var picker := OptionButton.new()
		picker.custom_minimum_size.y = 40
		picker.add_item(GOLF.RANDOM)
		picker.set_item_tooltip(0, "Um amigo sorteado entre os que não foram escolhidos")
		for bot in FRIENDS.STYLES:
			picker.add_item(bot)
			picker.set_item_tooltip(picker.item_count - 1, "%s: %s · %s" % [bot, ATTR.style_name(FRIENDS.STYLES[bot]), VOLLEYBALL.describe(bot)])
		picker.tooltip_text = "Rival %d" % (k + 1)
		for i in picker.item_count:
			if picker.get_item_text(i) == String(_golf_picks[k]):
				picker.select(i)
		_golf_rivals.add_child(picker)
		_golf_pickers.append(picker)

func _golf_settings() -> Dictionary:
	var rivals: Array = []
	for picker in _golf_pickers:
		rivals.append(picker.get_item_text(picker.selected))
	return GOLF.normalize({"rivals": rivals, "holes": GOLF.ROUNDS[_golf_holes.selected], "course": _golf_course.selected,
		"chaos": _golf_mode.selected == 1, "race": _golf_format.selected == 1})

func _golf_launch() -> void:
	GameConfig.set_meta("golfe_settings", _golf_settings())
	if _golf_network == "host":
		GameConfig.set_meta("golfe_lan", {"network": "host"})
		_wipe_to("res://game/golf/lan_golfe.tscn")
	else:
		_wipe_to("res://game/golf/golfe.tscn")

## Back from a match: the page shows the choices that were played.
func _golf_restore(previous: Dictionary) -> void:
	var settings := GOLF.normalize(previous)
	_golf_course.select(int(settings.course))
	_golf_holes.select(maxi(0, GOLF.ROUNDS.find(int(settings.holes))))
	_golf_mode.select(1 if bool(settings.get("chaos", false)) else 0)
	_golf_format.select(1 if bool(settings.get("race", false)) else 0)
	_golf_fit_holes()
	for k in settings.rivals.size():
		_golf_picks[k] = settings.rivals[k]
	_golf_pickers.clear()
	_golf_count.select(settings.rivals.size() - 1)
	_golf_rebuild_rivals()



# ------------------------------------------------------------------ sinuca ---
# Same pages as the other sports: modes (local / host / join), the setup of
# a local match or LAN room, and the join page. The match reads GameConfig
# meta "sinuca_settings" (game/billiards/billiards.gd).
var _sinuca_modes: Control
var _sinuca_setup: Control
var _sinuca_join: Control
var _sinuca_title: Label
var _sinuca_play: Button
var _sinuca_network := ""
var _sinuca_size: CHOICES.Options
var _sinuca_seats: CHOICES.Options
var _sinuca_rivals: VBoxContainer
var _sinuca_pickers: Array[OptionButton] = []
var _sinuca_picks: Array = ["Luis", "Hian", "Edinho"]

func _build_sinuca_pages() -> void:
	_sinuca_modes = _page(false, 36)
	var groups := _mode_groups(_sinuca_modes, "Sinuca")
	var local := _mode_tile(groups[0], "Partida local", "gamepad", VISUAL.MINT,
		_open_sinuca_setup.bind(""), "Bola 8 contra amigos bots, ou revezando no mesmo aparelho.")
	_mode_tile(groups[1], "Hospedar LAN", "multiplayer", VISUAL.LAVENDER,
		_open_sinuca_setup.bind("host"), "Abra uma mesa na rede local ou VPN (UDP 27648); vagas livres ficam com bots.")
	_mode_tile(groups[1], "Entrar na LAN", "right", VISUAL.MINT,
		func(): _show(_sinuca_join), "Conecte-se pelo IP do anfitrião.")
	_sinuca_modes.set_meta("focus", local)
	_sinuca_join = _page()
	_join_page(_sinuca_join, func(address: String, _port: int):
		GameConfig.set_meta("sinuca_settings", {"size": 1, "hotseat": false, "network": "join", "address": address, "roster": []})
		_wipe_to("res://game/billiards/billiards.tscn"))

	_sinuca_setup = _page()
	var page := _box(_sinuca_setup)
	page.custom_minimum_size.x = 640
	page.add_theme_constant_override("separation", 10)
	_sinuca_title = VISUAL.label("PARTIDA LOCAL  ·  SINUCA", 44, VISUAL.CREAM, VISUAL.DISPLAY)
	page.add_child(_sinuca_title)
	page.add_child(VISUAL.label("Bola 8  ·  lisas contra listradas, a 8 por último", 18, VISUAL.MUTED, VISUAL.NUMBERS))
	var grid := GridContainer.new()
	grid.columns = 2
	page.add_child(grid)
	_sinuca_size = CHOICES.add_to(grid, "Equipes", ["1 × 1", "2 × 2"], "multiplayer")
	_sinuca_size.tooltip_text = "Em duplas, os parceiros alternam a cada tacada."
	_sinuca_size.item_selected.connect(func(_index: int): _sinuca_rebuild_rivals())
	_sinuca_seats = CHOICES.add_to(grid, "Jogadores", ["Contra bots", "Revezar"], "gamepad", [VISUAL.MINT, VISUAL.YELLOW])
	_sinuca_seats.tooltip_text = "Revezar: pessoas no mesmo aparelho passam o controle a cada vez."
	page.add_child(VISUAL.label("NA MESA", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	_sinuca_rivals = VBoxContainer.new()
	_sinuca_rivals.add_theme_constant_override("separation", 6)
	page.add_child(_sinuca_rivals)
	_sinuca_rebuild_rivals()
	var play := _menu_btn("Jogar", "primary", _sinuca_launch)
	_action_icon(play, "right", true, 22)
	page.add_child(play)
	_sinuca_play = play
	_sinuca_setup.set_meta("focus", play)

## The setup page for a local match ([param network] "") or a LAN room ("host").
func _open_sinuca_setup(network: String) -> void:
	_sinuca_network = network
	var host := network == "host"
	_sinuca_title.text = "CRIAR SALA  ·  SINUCA" if host else "PARTIDA LOCAL  ·  SINUCA"
	_sinuca_play.text = "Criar sala" if host else "Jogar"
	var seats_box := _sinuca_seats.get_parent().get_parent()
	if seats_box is Control:
		seats_box.visible = not host
	else:
		_sinuca_seats.visible = not host
	_show(_sinuca_setup)

## One friend-bot picker per seat after yours (1 × 1: the rival; 2 × 2:
## partner and two rivals), keeping what was chosen.
func _sinuca_rebuild_rivals() -> void:
	for k in _sinuca_pickers.size():
		_sinuca_picks[k] = _sinuca_pickers[k].get_item_text(_sinuca_pickers[k].selected)
	for child in _sinuca_rivals.get_children():
		_sinuca_rivals.remove_child(child)
		child.queue_free()
	_sinuca_pickers.clear()
	var seats := (_sinuca_size.selected + 1) * 2
	for k in seats - 1:
		var seat := k + 1
		var picker := OptionButton.new()
		picker.custom_minimum_size.y = 40
		for bot in VOLLEYBALL.BOTS:
			picker.add_item(bot)
			if FRIENDS.STYLES.has(bot):
				picker.set_item_tooltip(picker.item_count - 1, "%s: %s" % [bot, ATTR.style_name(FRIENDS.STYLES[bot])])
		picker.tooltip_text = "%s · equipe %d" % ["Parceiro" if seat % 2 == 0 else "Rival", seat % 2 + 1]
		for i in picker.item_count:
			if picker.get_item_text(i) == String(_sinuca_picks[k]):
				picker.select(i)
		_sinuca_rivals.add_child(picker)
		_sinuca_pickers.append(picker)

func _sinuca_settings() -> Dictionary:
	var roster: Array[String] = ["Você"]
	for picker in _sinuca_pickers:
		roster.append(picker.get_item_text(picker.selected))
	return {"size": _sinuca_size.selected + 1, "hotseat": _sinuca_network.is_empty() and _sinuca_seats.selected == 1,
		"network": _sinuca_network, "address": "", "roster": roster}

func _sinuca_launch() -> void:
	GameConfig.set_meta("sinuca_settings", _sinuca_settings())
	_wipe_to("res://game/billiards/billiards.tscn")

## Back from a match: the page shows the choices that were played.
func _sinuca_restore(previous: Dictionary) -> void:
	_sinuca_size.select(clampi(int(previous.get("size", 1)) - 1, 0, 1))
	_sinuca_seats.select(1 if bool(previous.get("hotseat", false)) else 0)
	var roster: Array = previous.get("roster", [])
	for k in mini(roster.size() - 1, _sinuca_picks.size()):
		_sinuca_picks[k] = roster[k + 1]
	_sinuca_pickers.clear()
	_sinuca_rebuild_rivals()

# --------------------------------------------------------------- olimpíada ---
# Olympiad mode (design/olimpiada.md): the setup page picks the friend
# bots and the sports; the panel shows the standings, the next sport's teams
# and its own settings, and launches it. The state lives in GameConfig meta
# "olimpiada" (olimpiada.gd); "olimpiada_em_partida" marks a match started
# from the panel, so coming back to the menu reopens it.
const OLIMP := preload("res://game/core/olimpiada.gd")
var _olimp_setup: Control
var _olimp_panel: Control
var _olimp_count: CHOICES.Options
var _olimp_bots: HBoxContainer
var _olimp_bot_pickers: Array[OptionButton] = []
var _olimp_sport_buttons := {}
## Sports ticked on the setup page, in play order.
var _olimp_order: Array = []
var _olimp_start: Button
var _olimp_resume: VBoxContainer
var _olimp_quit_armed := false

func _build_olympiad_pages() -> void:
	_olimp_setup = _page()
	var page := _box(_olimp_setup)
	page.custom_minimum_size.x = 680
	page.add_theme_constant_override("separation", 10)
	page.add_child(OW.header("Vários esportes · pontos e medalhas pela colocação em cada um"))
	_olimp_resume = VBoxContainer.new()
	_olimp_resume.add_theme_constant_override("separation", 6)
	page.add_child(_olimp_resume)
	_olimp_count = CHOICES.add_to(page, "Participantes (você + bots)", ["2", "3", "4"], "multiplayer")
	_olimp_count.select(2)
	_olimp_count.item_selected.connect(func(_index: int): _olimp_rebuild_bots())
	page.add_child(VISUAL.label("ADVERSÁRIOS", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	_olimp_bots = HBoxContainer.new()
	_olimp_bots.add_theme_constant_override("separation", 8)
	page.add_child(_olimp_bots)
	_olimp_rebuild_bots()
	page.add_child(VISUAL.label("ESPORTES  ·  NA ORDEM EM QUE VOCÊ MARCAR", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	page.add_child(grid)
	for sport in OLIMP.SPORTS:
		var button := Button.new()
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(200, 46)
		button.toggled.connect(func(on: bool): _olimp_toggle_sport(sport, on))
		grid.add_child(button)
		_olimp_sport_buttons[sport] = button
	_olimp_start = _menu_btn("Iniciar olimpíada", "primary", _olimp_begin)
	_action_icon(_olimp_start, "right", true, 22)
	page.add_child(_olimp_start)
	# LAN (fase 2): host a olympiad room, or join one by IP.
	page.add_child(VISUAL.label("COM AMIGOS NA REDE LOCAL", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	var lan_row := HBoxContainer.new()
	lan_row.add_theme_constant_override("separation", 8)
	page.add_child(lan_row)
	_olimp_host_button = _menu_btn("Hospedar sala", "secondary", _olimp_toggle_host)
	_action_icon(_olimp_host_button, "multiplayer", false, 20)
	lan_row.add_child(_olimp_host_button)
	_olimp_ip = LineEdit.new()
	_olimp_ip.placeholder_text = "IP do anfitrião"
	_olimp_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_olimp_ip.text_submitted.connect(func(_text: String): _olimp_join())
	lan_row.add_child(_olimp_ip)
	var join := _menu_btn("Entrar na sala", "secondary", _olimp_join)
	_action_icon(join, "right", false, 20)
	lan_row.add_child(join)
	_olimp_lan_status = VISUAL.label("", 16, VISUAL.MINT)
	_olimp_lan_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_olimp_lan_status)
	for sport in OLIMP.SPORTS:
		_olimp_sport_buttons[sport].button_pressed = true
	_olimp_fit_sports()
	_olimp_setup.set_meta("focus", _olimp_start)
	_olimp_panel = _page()
	var room := LAN_ROOM.room()
	if room != null:
		_olimp_watch(room)

const LAN_ROOM := preload("res://game/net/olimpiada_lan.gd")
var _olimp_host_button: Button
var _olimp_ip: LineEdit
var _olimp_lan_status: Label

## The olympiad room (game/net/olimpiada_lan.gd), or null.
func _olimp_room() -> Node:
	return LAN_ROOM.room()

## True on a guest of a LAN olympiad (it only watches the panel).
func _olimp_guest() -> bool:
	var room := _olimp_room()
	return room != null and not bool(room.hosting)

## This computer's olympiad id: its name in the LAN room, else "Você".
func _olimp_me(state: Dictionary) -> String:
	var room := _olimp_room()
	return String(room.me) if room != null else String(state.get("me", OLIMP.YOU))

## Opens the running olympiad, or the setup page when there is none.
func _open_olympiad() -> void:
	var state: Dictionary = GameConfig.get_meta("olimpiada", {})
	if not state.is_empty() or _olimp_guest():
		_olimp_refresh_panel()
		_show(_olimp_panel)
		return
	_olimp_fit_resume()
	_olimp_fit_lan()
	_show(_olimp_setup)

func _olimp_toggle_host() -> void:
	if _olimp_room() != null:
		LAN_ROOM.close_room()
		_olimp_fit_lan.call_deferred()
		return
	_olimp_watch(LAN_ROOM.open(true))
	_olimp_fit_lan.call_deferred()

func _olimp_join() -> void:
	var address := _olimp_ip.text.strip_edges()
	if address.is_empty():
		_olimp_ip.grab_focus()
		return
	_olimp_watch(LAN_ROOM.open(false, address))
	_olimp_lan_status.text = "Conectando a %s…" % address
	_olimp_refresh_panel()
	_show(_olimp_panel)

## Follows the room: refreshes the visible olympiad page when people or
## the table change, and goes back to the setup page if the room closes.
func _olimp_watch(room: Node) -> void:
	# Methods, not lambdas: the connections go away with this menu.
	room.connect("changed", _olimp_room_changed)
	room.connect("closed", _olimp_room_closed)

## Both pages are rebuilt, shown or not: a change can arrive in the middle of
## a page transition, when neither is the visible page yet.
func _olimp_room_changed() -> void:
	_olimp_fit_lan()
	_olimp_refresh_panel()
	if _visible_page == _olimp_panel:
		_focus_page(_olimp_panel)

func _olimp_room_closed(reason: String) -> void:
	_olimp_fit_lan.call_deferred()
	_olimp_lan_status.text = reason
	if _visible_page == _olimp_panel:
		_show(_olimp_setup)

## The LAN line of the setup page and the sports a LAN olympiad can play.
func _olimp_fit_lan() -> void:
	if GameConfig.has_meta("olimpiada_aviso"):
		_olimp_lan_status.text = String(GameConfig.get_meta("olimpiada_aviso"))
		GameConfig.remove_meta("olimpiada_aviso")
	var room := _olimp_room()
	var hosting := room != null and bool(room.hosting)
	_olimp_host_button.text = "Fechar sala" if hosting else "Hospedar sala"
	if hosting:
		_olimp_lan_status.text = "Sala aberta (porta UDP %d). Conectados: %s." % [LAN_ROOM.PORT, ", ".join(room.call("connected_names"))]
		if OLIMP.LAN_SPORTS.size() < OLIMP.SPORTS.size():
			_olimp_lan_status.text += "\nNa rede, por enquanto: %s." % ", ".join(OLIMP.LAN_SPORTS.map(func(s): return OLIMP.SPORT_NAMES[s]))
	for sport in OLIMP.SPORTS:
		var button: Button = _olimp_sport_buttons[sport]
		var allowed: bool = not hosting or sport in OLIMP.LAN_SPORTS
		if not allowed and button.button_pressed:
			button.button_pressed = false
		button.disabled = not allowed

## Back from a match started on the panel (finished or abandoned).
func _olimp_return() -> void:
	GameConfig.remove_meta("olimpiada_em_partida")
	for key in ["basketball_return", "futebol_return", "golfe_return", "tennis_return", "sinuca_return"]:
		if GameConfig.has_meta(key):
			GameConfig.remove_meta(key)
	var state: Dictionary = GameConfig.get_meta("olimpiada", {})
	if state.is_empty():
		return
	state.playing = ""
	OLIMP.save(state)
	_olimp_refresh_panel()
	_show(_olimp_panel)

## "Retomar" for a saved olympiad that is not over.
func _olimp_fit_resume() -> void:
	for child in _olimp_resume.get_children():
		child.queue_free()
	var saved := OLIMP.load_saved()
	if saved.is_empty() or OLIMP.is_finished(saved):
		return
	var line := "Olimpíada salva  ·  esporte %d de %d  ·  próximo: %s" % [int(saved.current) + 1,
		saved.sports.size(), OLIMP.SPORT_NAMES.get(OLIMP.next_sport(saved), "")]
	_olimp_resume.add_child(VISUAL.label(line, 18, VISUAL.YELLOW))
	var resume := _menu_btn("Retomar olimpíada", "secondary", func():
		saved.playing = ""
		GameConfig.set_meta("olimpiada", saved)
		_olimp_refresh_panel()
		_show(_olimp_panel))
	_action_icon(resume, "right", false, 20)
	_olimp_resume.add_child(resume)

func _olimp_rebuild_bots() -> void:
	var previous: Array = _olimp_bot_pickers.map(func(p: OptionButton): return p.get_item_text(p.selected))
	for child in _olimp_bots.get_children():
		_olimp_bots.remove_child(child)
		child.queue_free()
	_olimp_bot_pickers.clear()
	var friends: Array = FRIENDS.STYLES.keys()
	for k in _olimp_count.selected + 1:
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.add_item(VOLLEYBALL.RANDOM)
		picker.set_item_tooltip(0, "Um amigo sorteado entre os que não foram escolhidos")
		for bot in friends:
			picker.add_item(bot)
			picker.set_item_tooltip(picker.item_count - 1, "%s: %s" % [bot, ATTR.style_name(FRIENDS.STYLES[bot])])
		picker.select(friends.find(previous[k]) + 1 if k < previous.size() else 0)
		picker.tooltip_text = "Adversário %d" % (k + 1)
		_olimp_bots.add_child(picker)
		_olimp_bot_pickers.append(picker)

func _olimp_toggle_sport(sport: String, on: bool) -> void:
	_olimp_order.erase(sport)
	if on:
		_olimp_order.append(sport)
	_olimp_fit_sports()

## Each sport button shows its place in the order; Iniciar needs one sport.
func _olimp_fit_sports() -> void:
	for sport in OLIMP.SPORTS:
		var button: Button = _olimp_sport_buttons[sport]
		var at := _olimp_order.find(sport)
		button.text = ("%dº  " % (at + 1) if at >= 0 else "") + String(OLIMP.SPORT_NAMES[sport]).to_upper()
		VISUAL.button(button, "primary" if at >= 0 else "secondary", VISUAL.YELLOW, false)
	if _olimp_start != null:
		_olimp_start.disabled = _olimp_order.is_empty()

## The friend bots chosen ("Aleatório" draws one not picked; a repeated pick
## draws another), the player first.
func _olimp_participants() -> Array:
	var picked: Array = []
	for picker in _olimp_bot_pickers:
		var name := picker.get_item_text(picker.selected)
		picked.append(name if FRIENDS.is_friend(name) and name not in picked else VOLLEYBALL.RANDOM)
	var free: Array = OLIMP.shuffled(FRIENDS.STYLES.keys().filter(func(n): return n not in picked), randi())
	for i in picked.size():
		if picked[i] == VOLLEYBALL.RANDOM:
			picked[i] = free.pop_back()
	return [OLIMP.YOU] + picked

func _olimp_begin() -> void:
	var participants := _olimp_participants()
	var room := _olimp_room()
	var state: Dictionary
	if room != null and bool(room.hosting):
		# LAN: the people in the room, then friend bots up to the chosen count.
		var humans: Array = room.call("connected_names")
		var count := mini(maxi(participants.size(), humans.size()), LAN_ROOM.MAX_PEOPLE)
		participants = humans + participants.slice(1, 1 + count - humans.size())
		var sports := OLIMP.playable(_olimp_order, true)
		if not OLIMP.can_start(OLIMP.tuning(), participants, sports):
			return
		state = OLIMP.create(participants, sports, 1, randi() % 1000000000, String(room.me), humans)
	else:
		if not OLIMP.can_start(OLIMP.tuning(), participants, _olimp_order):
			return
		state = OLIMP.create(participants, _olimp_order, 1, randi() % 1000000000)
	GameConfig.set_meta("olimpiada", state)
	OLIMP.save(state)
	if room != null:
		room.call("push_state")
	_olimp_refresh_panel()
	_show(_olimp_panel)

## Settings of each sport on the panel: [key, title, labels].
func _olimp_specs(sport: String) -> Array:
	match sport:
		"basquete":
			return [["quadra", "Quadra", ["Urbana", "Selva", "Órbita"]], ["modo", "Modo", ["Normal", "Caos"]],
				["fim", "Fim da partida", ["11 pts", "3 min", "5 min", "10 min"]]]
		"tenis":
			return [["regras", "Regras", ["Especiais", "Simples"]], ["duracao", "Duração", ["1 set", "Melhor de 3", "Torneio"]]]
		"volei":
			return [["quadra", "Quadra", VOLLEYBALL.VENUES.map(func(venue: Array): return venue[0])], ["modo", "Modo", ["Normal", "Caos"]],
				["pontos", "Pontos", ["7", "15", "25"]]]
		"futebol":
			return [["fim", "Fim da partida", ["Por tempo", "Por gols"]], ["tempo", "Tempo de jogo", SOCCER.DURATION_LABELS],
				["gols", "Primeiro a (por gols)", SOCCER.GOAL_LABELS]]
		"golfe":
			var courses: Array = []
			for i in GOLF.COURSE.course_count():
				courses.append(GOLF.COURSE.course_name(i))
			return [["campo", "Campo", courses], ["modo", "Modo", ["Normal", "Caos"]],
				["formato", "Formato", ["Tacadas", "Corrida"]], ["buracos", "Buracos", ["3 buracos", "Campo inteiro"]]]
	return []

## A sport setting chosen on the panel (defaults as the sport's own page).
func _olimp_pick(state: Dictionary, sport: String, key: String) -> int:
	var defaults := {"volei:pontos": 1, "futebol:gols": 1}
	return int(state.settings.get(sport, {}).get(key, defaults.get(sport + ":" + key, 0)))

func _olimp_name(id: String) -> String:
	return "Bot extra" if id == OLIMP.FILL else id

## Rebuilds the panel from the olympiad in GameConfig meta "olimpiada".
func _olimp_refresh_panel() -> void:
	var box := _box(_olimp_panel)
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	_olimp_quit_armed = false
	var state: Dictionary = GameConfig.get_meta("olimpiada", {})
	var room := _olimp_room()
	var guest := _olimp_guest()
	box.custom_minimum_size.x = 760
	box.add_theme_constant_override("separation", 10)
	if state.is_empty():
		if guest:
			_olimp_guest_waiting(box, room)
		return
	var finished := OLIMP.is_finished(state)
	box.add_child(OW.header("ENCERRADA" if finished else "ESPORTE %d DE %d" % [int(state.current) + 1, state.sports.size()]))
	if room != null:
		box.add_child(VISUAL.label(_olimp_people_line(state, room), 16, VISUAL.MINT))
	var table := OLIMP.standings(state.participants, state.results)
	# Side by side, so the panel fits a 720p window: during the Olympiad the
	# table and the sport cards; at the end the podium and the table.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	if finished:
		box.custom_minimum_size.x = 960
		var champion: String = table[0].id
		var alone: bool = table.size() < 2 or int(table[1].position) > 1
		var title := VISUAL.label("CAMPEÃO: %s" % champion.to_upper() if alone else "EMPATE NO TOPO", 34, OW.GOLD, VISUAL.DISPLAY)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
		box.add_child(top)
		# The podium rises (and the champion gets confetti) the first time only.
		var key := "%d:%d" % [int(state.seed), state.results.size()]
		var celebrate: bool = GameConfig.get_meta("olimpiada_podio", "") != key and not FX.calm()
		GameConfig.set_meta("olimpiada_podio", key)
		var stage := OW.podium(table, func(id): return _olimp_shown_name(state, String(id)), OLIMP.points_text, celebrate)
		top.add_child(stage)
		top.add_child(_olimp_table(state, table))
		if celebrate:
			_olimp_confetti.call_deferred(stage.get_meta("champion"))
		box.add_child(_olimp_sport_cards(state, state.sports.size()))
		var done := HBoxContainer.new()
		done.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(done)
		var again := _menu_btn("Nova olimpíada", "primary", func():
			_olimp_close()
			_olimp_fit_resume()
			_olimp_fit_lan()
			_show(_olimp_setup))
		again.visible = not guest
		done.add_child(again)
		var leave := _menu_btn("Sair" if guest else "Voltar ao menu", "secondary", func():
			_olimp_close()
			_show(_main_menu))
		done.add_child(leave)
		_olimp_panel.set_meta("focus", leave if guest else again)
		return
	box.custom_minimum_size.x = 820
	box.add_child(top)
	top.add_child(_olimp_table(state, table))
	top.add_child(_olimp_sport_cards(state, 3))
	var sport := OLIMP.next_sport(state)
	var next := HBoxContainer.new()
	next.add_theme_constant_override("separation", 16)
	box.add_child(next)
	next.add_child(VISUAL.label("PRÓXIMO  ·  %s" % String(OLIMP.SPORT_NAMES[sport]).to_upper(), 28, VISUAL.YELLOW, VISUAL.DISPLAY))
	var played := OLIMP.next_lineup(state)
	var lineup: Label
	if played.has("teams"):
		var names: Array = played.teams.map(func(team: Array): return ", ".join(team.map(func(id): return _olimp_name(String(id)))))
		lineup = VISUAL.label("Casa: %s   ×   Visitante: %s" % names, 18, VISUAL.CREAM)
	else:
		lineup = VISUAL.label("Golfistas: %s" % ", ".join(played.golfers), 18, VISUAL.CREAM)
	lineup.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next.add_child(lineup)
	if sport == "sinuca":
		box.add_child(VISUAL.label("Regras de bar, como na partida normal de sinuca", 16, VISUAL.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28 if guest else 4)
	box.add_child(grid)
	for spec in _olimp_specs(sport):
		var key: String = spec[0]
		if sport == "futebol":
			var end_mode := _olimp_pick(state, "futebol", "fim")
			if (key == "tempo" and end_mode != 0) or (key == "gols" and end_mode != 1):
				continue
		if guest:
			# Guests read the host's choices; only the host changes them.
			var labels: Array = spec[2]
			var chosen := clampi(_olimp_pick(state, sport, key), 0, labels.size() - 1)
			grid.add_child(VISUAL.label("%s:  %s" % [String(spec[1]), String(labels[chosen])], 18, VISUAL.CREAM))
			continue
		var options := CHOICES.add_to(grid, spec[1], spec[2], "")
		options.select(_olimp_pick(state, sport, key))
		options.item_selected.connect(func(index: int):
			if not state.settings.has(sport):
				state.settings[sport] = {}
			state.settings[sport][key] = index
			OLIMP.save(state)
			if room != null:
				room.call("push_state")
			if sport == "futebol" and key == "fim":
				_olimp_refresh_panel.call_deferred())
	if guest:
		box.add_child(VISUAL.label("O anfitrião escolhe as regras e inicia cada esporte; seu jogo entra sozinho na partida.", 16, VISUAL.MUTED))
		var leave := _menu_btn("Sair da olimpíada", "secondary", func():
			_olimp_close()
			_show(_main_menu))
		box.add_child(leave)
		_olimp_panel.set_meta("focus", leave)
		return
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	var play := _menu_btn("Jogar  ·  %s" % OLIMP.SPORT_NAMES[sport], "primary", _olimp_launch)
	_action_icon(play, "right", true, 22)
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(play)
	var quit := Button.new()
	quit.text = "Abandonar"
	VISUAL.button(quit, "secondary")
	quit.pressed.connect(func():
		if not _olimp_quit_armed:
			_olimp_quit_armed = true
			quit.text = "Confirmar abandono"
			return
		_olimp_close()
		_show(_main_menu))
	actions.add_child(quit)
	_olimp_panel.set_meta("focus", play)

## An athlete as the tables show it: its id, with "· você" on LAN for this computer.
func _olimp_shown_name(state: Dictionary, id: String) -> String:
	return id + (" · você" if _olimp_room() != null and id == _olimp_me(state) else "")

## Overall standings: position, athlete, points, points of the last sport and
## the medals (gold, silver, bronze: 1st, 2nd and 3rd places of each sport).
func _olimp_table(state: Dictionary, table: Array) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.NIGHT.lightened(0.04), 14, 12))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	frame.add_child(grid)
	for title in ["#", "ATLETA", "PTS", "ÚLTIMO", "MEDALHAS"]:
		grid.add_child(VISUAL.label(title, 14, VISUAL.MUTED, VISUAL.NUMBERS))
	var last: Dictionary = state.results[-1].ranks if not state.results.is_empty() else {}
	var me := _olimp_me(state)
	var rows := {}
	for entry in table:
		var tint := VISUAL.YELLOW if entry.id == me else VISUAL.CREAM
		var place := int(entry.position)
		var place_tint: Color = OW.MEDALS[place - 1] if not state.results.is_empty() and place <= 3 else tint
		grid.add_child(VISUAL.label("–" if state.results.is_empty() else "%dº" % place, 24, place_tint, VISUAL.DISPLAY))
		var name := VISUAL.label(_olimp_shown_name(state, entry.id), 24, tint, VISUAL.DISPLAY)
		name.custom_minimum_size.x = 150
		grid.add_child(name)
		var points := VISUAL.label(OLIMP.points_text(entry.points), 24, tint, VISUAL.NUMBERS)
		# Fixed width: counting up never moves the medals beside it.
		points.custom_minimum_size.x = 54
		grid.add_child(points)
		var gained: Variant = last.get(entry.id)
		grid.add_child(VISUAL.label("+" + OLIMP.points_text(float(gained.points)) if gained is Dictionary else "", 18, VISUAL.MINT, VISUAL.NUMBERS))
		var medals := OW.medal_row(entry.places)
		grid.add_child(medals)
		rows[entry.id] = {"points": points, "medals": medals.get_children(), "total": float(entry.points)}
	# Deferred: the table has to be in the tree for its tweens.
	_olimp_celebrate_result.call_deferred(state, rows)
	return frame

## Confetti over the champion's block once the podium has risen (OW.podium).
func _olimp_confetti(column: Control) -> void:
	await get_tree().create_timer(2.8).timeout
	if not is_instance_valid(column) or not column.is_visible_in_tree():
		return
	FX.confetti(self, column.global_position - global_position + Vector2(column.size.x * 0.5, column.size.y * 0.35), 120, 720.0)
	FX.play(self, FX.SFX_SUCCESS, -6.0)

## After a sport's result (once per result, also across scene changes: GameConfig
## meta "olimpiada_visto"), each athlete's points count up from the old total
## and the medal they just won jumps in. [param rows]: {id: {points, medals, total}}.
func _olimp_celebrate_result(state: Dictionary, rows: Dictionary) -> void:
	var seen: Dictionary = GameConfig.get_meta("olimpiada_visto", {})
	var count: int = state.results.size()
	var fresh: bool = int(seen.get("seed", -1)) == int(state.seed) and count > int(seen.get("results", count))
	var before: Dictionary = seen.get("points", {})
	var totals := {}
	for id in rows:
		totals[id] = rows[id].total
	GameConfig.set_meta("olimpiada_visto", {"seed": int(state.seed), "results": count, "points": totals})
	if not fresh or FX.calm():
		return
	var last: Dictionary = state.results[-1].ranks
	var index := 0
	for id in rows:
		var row: Dictionary = rows[id]
		# Long enough for the loading cover and the page curtain to clear.
		var delay := 0.9 + index * 0.12
		index += 1
		var label: Label = row.points
		var old := float(before.get(id, row.total))
		label.text = OLIMP.points_text(old)
		var tween := label.create_tween()
		tween.tween_interval(delay)
		tween.tween_method(func(v: float): label.text = OLIMP.points_text(snappedf(v, 0.1)), old, float(row.total), 0.7)\
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func(): label.text = OLIMP.points_text(row.total))
		var mine: Variant = last.get(id)
		if mine is Dictionary and int(mine.place) <= 3:
			var medal: OW.Medal = row.medals[int(mine.place) - 1]
			var won := medal.count
			medal.set_count(won - 1)
			var bump := label.create_tween()
			bump.tween_interval(delay + 0.35)
			bump.tween_callback(func():
				medal.set_count(won)
				medal.pop())

## The sports in order as cards with their art: played (with your points),
## next (highlighted) and still to come (dimmed).
func _olimp_sport_cards(state: Dictionary, columns: int) -> Control:
	var row := GridContainer.new()
	row.columns = maxi(1, columns)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	var me := _olimp_me(state)
	for i in state.sports.size():
		var sport := String(state.sports[i])
		var accent: Color = OW.STRIPES[maxi(0, OLIMP.SPORTS.find(sport))]
		var status := "later"
		var detail := ""
		if i < state.results.size():
			status = "done"
			var mine: Variant = state.results[i].ranks.get(me)
			detail = "+" + (OLIMP.points_text(float(mine.points)) if mine is Dictionary else "0")
		elif i == int(state.current):
			status = "next"
		row.add_child(OW.sport_card(String(OLIMP.SPORT_NAMES.get(sport, sport)), _sport_art(sport), accent, status, detail))
	return row

## Who is in the room, and the people whose seat a bot plays while they are out.
func _olimp_people_line(state: Dictionary, room: Node) -> String:
	var inside: Array = room.call("connected_names")
	var out: Array = state.get("humans", []).filter(func(id): return id not in inside)
	var line := "Na sala: %s" % ", ".join(inside)
	if not out.is_empty():
		line += "   ·   Fora (um bot joga por eles): %s" % ", ".join(out)
	return line

## A guest before the host starts the olympiad.
func _olimp_guest_waiting(box: VBoxContainer, room: Node) -> void:
	box.add_child(OW.header("SALA NA REDE LOCAL"))
	var joined := bool(room.connected)
	box.add_child(VISUAL.label("Conectado à sala" if joined else "Conectando à sala de %s…" % String(room.address), 22, VISUAL.YELLOW, VISUAL.DISPLAY))
	if joined:
		box.add_child(VISUAL.label("Você entrou como %s. Na sala: %s." % [String(room.me), ", ".join(room.call("connected_names"))], 18, VISUAL.CREAM))
		box.add_child(VISUAL.label("Aguardando o anfitrião escolher os esportes e iniciar a olimpíada.", 16, VISUAL.MUTED))
	var leave := _menu_btn("Sair da sala", "secondary", func():
		_olimp_close()
		_show(_play_choose))
	box.add_child(leave)
	_olimp_panel.set_meta("focus", leave)

## Ends the running olympiad (or, on a guest, leaves it) and forgets its
## save; a LAN room closes with it.
func _olimp_close() -> void:
	var lan := _olimp_room() != null
	LAN_ROOM.close_room()
	if GameConfig.has_meta("olimpiada"):
		GameConfig.remove_meta("olimpiada")
	if not lan:
		OLIMP.clear_saved()

## Starts the next sport with its lineup and the panel's settings.
func _olimp_launch() -> void:
	var state: Dictionary = GameConfig.get_meta("olimpiada", {})
	var sport := OLIMP.next_sport(state)
	if sport.is_empty():
		return
	var played := OLIMP.next_lineup(state)
	var pick := func(key: String) -> int: return _olimp_pick(state, sport, key)
	state.playing = sport
	OLIMP.save(state)
	GameConfig.set_meta("olimpiada_em_partida", true)
	var room := _olimp_room()
	if room != null:
		match sport:
			"futebol": _olimp_soccer_lan(state, room, played, pick)
			"golfe": _olimp_golf_lan(state, room, played, pick)
			"volei": _olimp_volleyball_lan(state, room, played, pick)
			"tenis": _olimp_tennis_lan(state, room, played, pick)
			"basquete": _olimp_basketball_lan(state, room, played, pick)
			"sinuca": _olimp_billiards_lan(state, room, played)
		return
	match sport:
		"basquete": _olimp_basketball(played, pick)
		"tenis": _olimp_tennis(played, pick)
		"volei": _olimp_volleyball(played, pick)
		"futebol": _olimp_soccer(played, pick)
		"sinuca": _olimp_billiards(played)
		"golfe": _olimp_golf(played, pick)

## basketball_settings with slot 0 the player (as _basketball_launch).
func _olimp_basketball(played: Dictionary, pick: Callable) -> void:
	var size: int = played.teams[0].size()
	var bots: Array[String] = []
	var teams: Array[int] = []
	for team in 2:
		for id in played.teams[team]:
			bots.append(String(BASKETBALL_BOTS[0]) if id == OLIMP.FILL else String(id))
			teams.append(team)
	var you := bots.find(OLIMP.YOU)
	bots[you] = bots[0]
	bots[0] = OLIMP.YOU
	var you_team := teams[you]
	teams[you] = teams[0]
	teams[0] = you_team
	var scene: String = Stage.info(BASKETBALL_ARENAS[pick.call("quadra")]).venue
	GameConfig.set_meta("basketball_settings", {"teams": teams, "duration": [0, 180, 300, 600][pick.call("fim")],
		"scene": scene, "size": size, "bots": bots, "home": size, "away": size, "network": "", "address": "", "practice": false,
		"chaos": pick.call("modo") == 1})
	_wipe_to(scene)

## tennis_entry: slot i plays for team i % 2, the player in slot 0 or 1.
func _olimp_tennis(played: Dictionary, pick: Callable) -> void:
	var seats := OLIMP.seats(played)
	var you_team: int = seats.you_team
	var count: int = played.teams[0].size() * 2
	var names := {you_team: OLIMP.YOU, 1 - you_team: seats.rivals[0]}
	if count == 4:
		names[you_team + 2] = seats.mates[0]
		names[3 - you_team] = seats.rivals[1]
	var bots: Array[Dictionary] = []
	for slot in 4:
		var look: Dictionary = GameConfig.bot_character(slot % 2, slot).to_dict()
		var id := String(names.get(slot, OLIMP.FILL))
		look["name"] = "" if id in [OLIMP.FILL, OLIMP.YOU] else id
		bots.append(look)
	_launch_tennis({"kind": "local", "team": you_team, "count": count, "length": pick.call("duracao"),
		"simple": pick.call("regras"), "difficulty": 1, "local_two": false, "fill_bots": false, "bots": bots})

func _olimp_volleyball(played: Dictionary, pick: Callable) -> void:
	var seats := OLIMP.seats(played)
	var bot := func(id): return VOLLEYBALL.RANDOM if id == OLIMP.FILL else String(id)
	GameConfig.set_meta("recanto_volleyball", {"map": pick.call("quadra"), "team_size": played.teams[0].size(),
		"points": [7, 15, 25][pick.call("pontos")], "chaos": pick.call("modo") == 1, "allies": seats.mates.map(bot), "rivals": seats.rivals.map(bot)})
	GameConfig.goto_scene("res://game/volleyball/volleyball.tscn")

## futebol_settings: the player in the forward's seat, slot 0 the keeper.
func _olimp_soccer(played: Dictionary, pick: Callable) -> void:
	var seats := OLIMP.seats(played)
	var size: int = played.teams[0].size()
	var bot := func(id): return SOCCER.RANDOM if id == OLIMP.FILL else String(id)
	var roster: Array = [[], []]
	var mates: Array = seats.mates.map(bot)
	for slot in size:
		roster[seats.you_team].append(SOCCER.YOU if slot == SOCCER.own_slot(size) else mates.pop_front())
	roster[1 - seats.you_team] = seats.rivals.map(bot)
	GameConfig.set_meta("futebol_settings", SOCCER.normalize({"size": size, "side": seats.you_team,
		"mode": "gols" if pick.call("fim") == 1 else "tempo", "duration": SOCCER.DURATIONS[pick.call("tempo")],
		"goals": SOCCER.GOAL_TARGETS[pick.call("gols")], "roster": roster}))
	_wipe_to("res://game/soccer/soccer.tscn")

## sinuca_settings: slot i plays for team i % 2 and the player is slot 0.
func _olimp_billiards(played: Dictionary) -> void:
	var seats := OLIMP.seats(played)
	var spare: Array = VOLLEYBALL.BOTS.keys().filter(func(n): return n not in played.teams[0] and n not in played.teams[1])
	var bot := func(id): return spare.pop_front() if id == OLIMP.FILL else String(id)
	var roster: Array = [OLIMP.YOU, bot.call(seats.rivals[0])]
	if played.teams[0].size() == 2:
		roster.append(bot.call(seats.mates[0]))
		roster.append(bot.call(seats.rivals[1]))
	GameConfig.set_meta("sinuca_settings", {"size": played.teams[0].size(), "hotseat": false, "network": "", "address": "", "roster": roster})
	GameConfig.goto_scene("res://game/billiards/billiards.tscn")

## The olympiad part of a sport room's LAN options (host): this
## computer's id, the people's seats and the guests to wait for (those in the
## olympiad room now; a missing person's seat is played by a bot).
func _olimp_room_options(state: Dictionary, room: Node, seats: Dictionary) -> Dictionary:
	var inside: Array = room.call("connected_names")
	var expected: Array = state.humans.filter(func(id): return id != room.me and id in inside)
	return {"name": String(room.me), "seats": seats, "expected": expected}

## Soccer room as host: people never in goal (olimpiada.gd soccer_seats);
## the friend bots of the olympiad in their seats, the rest drawn.
func _olimp_soccer_lan(state: Dictionary, room: Node, played: Dictionary, pick: Callable) -> void:
	var humans: Array = state.humans
	var seats := OLIMP.soccer_seats(played, humans)
	var size: int = played.teams[0].size()
	var roster: Array = [[], []]
	for team in 2:
		for slot in size:
			roster[team].append(SOCCER.RANDOM)
	for id in seats:
		var seat: int = seats[id]
		roster[seat / size][seat % size] = SOCCER.YOU if id == room.me else (SOCCER.RANDOM if id in humans else id)
	var mine: int = seats[room.me]
	GameConfig.set_meta("futebol_settings", SOCCER.normalize({"size": size, "side": mine / size,
		"mode": "gols" if pick.call("fim") == 1 else "tempo", "duration": SOCCER.DURATIONS[pick.call("tempo")],
		"goals": SOCCER.GOAL_TARGETS[pick.call("gols")], "roster": roster}))
	var people := {}
	for id in humans:
		people[id] = seats[id]
	GameConfig.set_meta("futebol_lan", {"network": "host", "olimpiada": _olimp_room_options(state, room, people)})
	_wipe_to("res://game/soccer/lan_futebol.tscn")

## Golf room as host: the host in seat 0, then the draw's order; people's
## seats are open for them, the friend bots play their own.
func _olimp_golf_lan(state: Dictionary, room: Node, played: Dictionary, pick: Callable) -> void:
	var humans: Array = state.humans
	var order: Array = [room.me] + played.golfers.filter(func(id): return id != room.me)
	var rivals: Array = order.slice(1).map(func(id): return GOLF.RANDOM if id in humans else id)
	GameConfig.set_meta("golfe_settings", GOLF.normalize({"rivals": rivals, "holes": GOLF.ROUNDS[pick.call("buracos")],
		"course": pick.call("campo"), "chaos": pick.call("modo") == 1, "race": pick.call("formato") == 1}))
	var seats := {}
	for i in order.size():
		seats[order[i]] = i
	GameConfig.set_meta("golfe_lan", {"network": "host", "olimpiada": _olimp_room_options(state, room, seats)})
	_wipe_to("res://game/golf/lan_golfe.tscn")

## Billiards room as host (billiards.gd): slot i plays for team i % 2 with
## the host in slot 0 (its team is the table's team 0, as _olimp_billiards);
## a person's slot carries their name, so the CPU plays it under that name
## until they come in.
func _olimp_billiards_lan(state: Dictionary, room: Node, played: Dictionary) -> void:
	var humans: Array = state.humans
	var seats := OLIMP.seats(played, String(room.me))
	var spare: Array = VOLLEYBALL.BOTS.keys().filter(func(n): return n not in played.teams[0] and n not in played.teams[1])
	var title := func(id): return spare.pop_front() if id == OLIMP.FILL else String(id)
	var roster: Array = [String(room.me), title.call(seats.rivals[0])]
	if played.teams[0].size() == 2:
		roster.append(title.call(seats.mates[0]))
		roster.append(title.call(seats.rivals[1]))
	var people := {}
	for slot in roster.size():
		if roster[slot] in humans:
			people[roster[slot]] = slot
	GameConfig.set_meta("sinuca_settings", {"size": played.teams[0].size(), "hotseat": false, "network": "host",
		"address": "", "roster": roster, "olimpiada": _olimp_room_options(state, room, people)})
	GameConfig.goto_scene("res://game/billiards/billiards.tscn")

## Basketball room as host (basketball_session.gd): the host in slot 0 (as
## _olimp_basketball), the friend bots of the olympiad by name, people's
## slots "Automático" until they come in.
func _olimp_basketball_lan(state: Dictionary, room: Node, played: Dictionary, pick: Callable) -> void:
	var humans: Array = state.humans
	var size: int = played.teams[0].size()
	var ids: Array = []
	var teams: Array[int] = []
	for team in 2:
		for id in played.teams[team]:
			ids.append(String(id))
			teams.append(team)
	var you := ids.find(String(room.me))
	ids[you] = ids[0]
	ids[0] = String(room.me)
	var you_team := teams[you]
	teams[you] = teams[0]
	teams[0] = you_team
	var bots: Array[String] = []
	var people := {}
	for slot in ids.size():
		var id: String = ids[slot]
		bots.append(String(BASKETBALL_BOTS[0]) if id == OLIMP.FILL or id in humans else id)
		if id in humans:
			people[id] = slot
	var scene: String = Stage.info(BASKETBALL_ARENAS[pick.call("quadra")]).venue
	GameConfig.set_meta("basketball_settings", {"teams": teams, "duration": [0, 180, 300, 600][pick.call("fim")],
		"scene": scene, "size": size, "bots": bots, "home": size, "away": size, "network": "host", "address": "",
		"practice": false, "olimpiada": _olimp_room_options(state, room, people)})
	_wipe_to("res://game/basketball/basketball_session.tscn")

## Tennis room as host (it lives in tennis.tscn, lan_session.gd): slot i plays
## for team i % 2, the host in slot 0 or 1; every slot's preview look carries
## its olympiad bot's name, and people's slots are open for them.
func _olimp_tennis_lan(state: Dictionary, room: Node, played: Dictionary, pick: Callable) -> void:
	var humans: Array = state.humans
	var seats := OLIMP.seats(played, String(room.me))
	var you_team: int = seats.you_team
	var count: int = played.teams[0].size() * 2
	var ids := {you_team: String(room.me), 1 - you_team: String(seats.rivals[0])}
	if count == 4:
		ids[you_team + 2] = String(seats.mates[0])
		ids[3 - you_team] = String(seats.rivals[1])
	var bots: Array[Dictionary] = []
	var people := {}
	for slot in 4:
		var look: Dictionary = GameConfig.bot_character(slot % 2, slot).to_dict()
		var id := String(ids.get(slot, OLIMP.FILL))
		look["name"] = "" if id == OLIMP.FILL or id in humans else id
		bots.append(look)
		if id in humans:
			people[id] = slot
	_launch_tennis({"kind": "host", "team": you_team, "count": count, "length": pick.call("duracao"),
		"simple": pick.call("regras"), "difficulty": 1, "local_two": false, "fill_bots": true, "bots": bots,
		"olimpiada": _olimp_room_options(state, room, people)})

## Volleyball room as host: the host's team is CASA with the host in slot 0,
## its teammates the "allies" and the other team the "rivals" (match.gd
## _build_seats); people's slots are open for them, friend bots play their own.
func _olimp_volleyball_lan(state: Dictionary, room: Node, played: Dictionary, pick: Callable) -> void:
	var humans: Array = state.humans
	var seats := OLIMP.seats(played, String(room.me))
	var size: int = played.teams[0].size()
	var bot := func(id): return VOLLEYBALL.RANDOM if id == OLIMP.FILL or id in humans else String(id)
	GameConfig.set_meta("recanto_volleyball", {"map": pick.call("quadra"), "team_size": size,
		"points": [7, 15, 25][pick.call("pontos")], "chaos": pick.call("modo") == 1, "allies": seats.mates.map(bot), "rivals": seats.rivals.map(bot)})
	var slots := {String(room.me): 0}
	for i in seats.mates.size():
		slots[String(seats.mates[i])] = 1 + i
	for i in seats.rivals.size():
		slots[String(seats.rivals[i])] = size + i
	var people := {}
	for id in humans:
		people[id] = slots[id]
	GameConfig.set_meta("volleyball_lan", {"network": "host", "olimpiada": _olimp_room_options(state, room, people)})
	_wipe_to("res://game/volleyball/lan_session.tscn")

func _olimp_golf(played: Dictionary, pick: Callable) -> void:
	var rivals: Array = played.golfers.filter(func(id): return id != OLIMP.YOU)
	GameConfig.set_meta("golfe_settings", GOLF.normalize({"rivals": rivals, "holes": GOLF.ROUNDS[pick.call("buracos")],
		"course": pick.call("campo"), "chaos": pick.call("modo") == 1, "race": pick.call("formato") == 1}))
	_wipe_to("res://game/golf/golfe.tscn")
