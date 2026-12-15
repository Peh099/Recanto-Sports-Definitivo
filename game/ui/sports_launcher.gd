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
const GOLF_GREEN := VISUAL.GOLF
## Sports shown as "EM BREVE": the card and the Olympiad button are there but
## cannot be played (golf, 2026-12-12, until it is reworked).
const COMING_SOON := ["golfe"]
const FRIENDS := preload("res://game/core/bots_amigos.gd")
const WARDROBE := preload("res://game/avatar/wardrobe.tscn")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const LOJA := preload("res://game/avatar/loja_ui.gd")
const HUB_SETTINGS := preload("res://game/ui/recanto/hub_settings.gd")
const CHOICES := preload("res://game/ui/recanto/choice_buttons.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const TRANSPORT := preload("res://game/net/sport_transport.gd")
const PAD_KEYBOARD := preload("res://game/ui/style/pad_keyboard.gd")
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
## The "Nova partida" page of every sport (match_setup.gd).
var _match_page: Control
var _match_setup: VBoxContainer
## Online group docks (home and main menu) and their refresh.
var _group_bars: Array[PanelContainer] = []
var _group_refresh := 0.0
var _group_bar_state := 0
var _group_retry_at := 0
var _group_code_feedback := ""
var _group_code_feedback_ok := false
var _group_leave_armed := false
var _group_kick_armed_id := 0
var _group_arm_seq := 0
## JOGAR on the main menu (waits for the leader in a group).
var _play_button: Button
var _play_pulse: Tween
var _olimp_card_desc: Label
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
	_build_match_page()
	_build_olympiad_pages()
	move_child(_header, get_child_count() - 1)
	_show(_main_menu if Engine.has_meta("recanto_entered") else _home)
	if GameConfig.has_meta("olimpiada_em_partida"):
		_olimp_return()
	else:
		# Back from a match: its sport's page, with the choices played.
		for entry in [["basketball_return", "basquete"], ["futebol_return", "futebol"],
				["golfe_return", "golfe"], ["tennis_return", "tenis"],
				["sinuca_return", "sinuca"], ["volei_return", "volei"]]:
			if GameConfig.has_meta(entry[0]):
				GameConfig.remove_meta(entry[0])
				_open_match(entry[1])
				break
	_ensure_group()
	_fit_play_button()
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
	if "--dev-capture" in LaunchGate.dev_args() and DisplayServer.get_name() != "headless":
		_capture_dev_menu.call_deferred()

func _capture_dev_menu() -> void:
	print("[dev] menu pronto; aguardando a renderização do quadro")
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TEMP").path_join("recanto-dev-menu.png")
	var result := frame.save_png(path)
	print("[dev] captura: ", path, " (", error_string(result), ")")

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
	var bar := VISUAL.surface(Color(VISUAL.NIGHT, 0.86), 0, 10, Color(VISUAL.ACTION, 0.55))
	bar.set_border_width_all(0)
	bar.border_width_bottom = 2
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
	var sb := VISUAL.surface(Color(VISUAL.PANEL, 0.78), 10, 5, VISUAL.GLASS_EDGE)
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
	FX.sport_button(play, VISUAL.ACTION, 66)
	_action_icon(play, "right", true, 46)
	play.custom_minimum_size = Vector2(624, 104)
	play.size_flags_horizontal = SIZE_FILL
	play.pressed.connect(_on_play_pressed)
	_play_button = play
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
		["INVENTÁRIO", "menuGrid", VISUAL.CYAN, true, _open_wardrobe.bind(1)],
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
	_add_group_bar(content)
	_main_menu.set_meta("focus", play)

func _process(delta: float) -> void:
	if _group_bars.is_empty():
		return
	_group_refresh -= delta
	if _group_refresh > 0.0:
		return
	_group_refresh = 1.0
	_ensure_group()
	_refresh_group_bars()
	_follow_leader()

# -------------------------------------------------------------- grupo online ---
# The online group (net.gd "sports group", a Steam lobby): it opens on its own
# when the game starts, with this player as its leader. Invites and codes
# bring friends in; only the leader picks the next match (JOGAR), and the
# group follows it into the sport's room.

## True when the online group is offered (--dev builds with the Steam transport).
func _online_group() -> bool:
	return "--dev" in OS.get_cmdline_user_args() and Net.steam_transport_available()

## Opens this player's own group when it is in none (retried every 10 s).
func _ensure_group() -> void:
	if not _online_group() or Net.sports_group_id != 0 or Net.sports_group_pending or Net.active:
		return
	if Time.get_ticks_msec() < _group_retry_at:
		return
	_group_retry_at = Time.get_ticks_msec() + 10000
	Net.create_sports_group()

## Outside a group, or as its leader, this player picks the match.
func _can_pick_match() -> bool:
	return Net.sports_group_id == 0 or Net.owns_sports_group()

func _on_play_pressed() -> void:
	if _can_pick_match():
		_show(_play_choose)
	elif not Net.group_setup().is_empty():
		_open_guest(Net.group_setup())

## The leader's setup this member left with Voltar: not reopened on its own
## until the leader changes it.
var _declined_setup := ""

## A member follows the leader into its "Nova partida" page, and back out when
## the leader closes it.
func _follow_leader() -> void:
	if Net.sports_group_id == 0 or Net.owns_sports_group():
		return
	var setup := Net.group_setup()
	var text := JSON.stringify(setup) if not setup.is_empty() else ""
	if text.is_empty():
		_declined_setup = ""
		return
	var watching: bool = _visible_page == _match_page and bool(_match_setup.get("guest"))
	if not watching and text != _declined_setup and _visible_page != _wardrobe_page:
		_open_guest(setup)

## Opens the leader's [param setup] read-only (match_setup.gd guest mode).
func _open_guest(setup: Dictionary) -> void:
	_declined_setup = ""
	_match_setup.call("open_guest", setup)
	if _visible_page == _match_page:
		_apply_page(_match_page)
	else:
		_show(_match_page)

## JOGAR waits for the leader on the other members of a group.
func _fit_play_button() -> void:
	if _play_button == null:
		return
	var leader := _can_pick_match()
	var setup := Net.group_setup() if not leader else {}
	var open_setup := not leader and not setup.is_empty()
	if leader:
		_play_button.text = "JOGAR"
		FX.sport_button(_play_button, VISUAL.ACTION, 66, true)
		_action_icon(_play_button, "right", true, 46)
		_play_button.disabled = false
		_play_button.tooltip_text = ""
		_pulse(_play_button)
	elif open_setup:
		var sport_id := String(setup.get("sport", ""))
		var sport_title := String(MATCH_SETUP.TITLES.get(sport_id, "")).to_upper()
		_play_button.text = "PARTIDA  ·  %s" % sport_title if not sport_title.is_empty() else "PARTIDA DO LÍDER"
		FX.sport_button(_play_button, VISUAL.MINT, 44, true)
		_action_icon(_play_button, "right", true, 34)
		_play_button.disabled = false
		_play_button.tooltip_text = "O líder abriu uma partida. Clique para ver as regras e marcar Pronto."
		_pulse(_play_button)
	else:
		_play_button.text = "AGUARDANDO O LÍDER"
		FX.sport_button(_play_button, VISUAL.MUTED, 36, false)
		_play_button.icon = null
		_play_button.disabled = true
		_play_button.tooltip_text = "Só o líder do grupo (★) cria a próxima partida; você entra nela junto."
		_stop_pulse()
		if _play_button.has_focus() and _visible_page == _main_menu:
			_focus_page(_main_menu)

## A styled online group dock (members with portraits, invite, code) under [param parent].
func _add_group_bar(parent: Container) -> void:
	if not _online_group():
		return
	var dock := _new_group_dock()
	parent.add_child(dock)
	_group_bars.append(dock)
	_group_bar_state = 0

func _new_group_dock() -> PanelContainer:
	var dock := PanelContainer.new()
	dock.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var surface := VISUAL.glass(16, 12, Color(VISUAL.MINT, 0.55), 0.82)
	surface.content_margin_left = 14
	surface.content_margin_right = 14
	surface.shadow_color = Color(Color.BLACK, 0.35)
	surface.shadow_size = 8
	surface.shadow_offset = Vector2(0, 3)
	dock.add_theme_stylebox_override("panel", surface)
	return dock

func _is_typing_group_code() -> bool:
	if PAD_KEYBOARD.is_open():
		return true
	if not is_inside_tree():
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if not (focused is LineEdit):
		return false
	for bar in _group_bars:
		if is_instance_valid(bar) and bar.is_ancestor_of(focused):
			return true
	return false

func _refresh_group_bars() -> void:
	if _is_typing_group_code():
		return
	var members: Array = Net.sports_group_members() if Net.sports_group_id != 0 else []
	var setup := Net.group_setup()
	var state := hash([Net.sports_group_id, Net.sports_group_pending, members,
		Net.owns_sports_group(), setup, _group_code_feedback, _group_code_feedback_ok,
		_group_leave_armed, _group_kick_armed_id])
	if state == _group_bar_state:
		return
	_group_bar_state = state
	var keep_action := ""
	var keep_bar: PanelContainer = null
	if is_inside_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and focused.has_meta("bar_action"):
			for bar in _group_bars:
				if is_instance_valid(bar) and bar.is_ancestor_of(focused):
					keep_action = String(focused.get_meta("bar_action"))
					keep_bar = bar
					break
	var is_leader := Net.owns_sports_group()
	for bar in _group_bars:
		if is_instance_valid(bar):
			_fill_group_bar(bar, members, Net.sports_group_id, Net.sports_group_pending, is_leader, setup)
			if bar == keep_bar and not keep_action.is_empty():
				for ctrl in bar.find_children("*", "Control", true, false):
					if ctrl.has_meta("bar_action") and String(ctrl.get_meta("bar_action")) == keep_action:
						var target_ctrl := ctrl as Control
						(func():
							if is_instance_valid(target_ctrl) and target_ctrl.is_inside_tree() and target_ctrl.is_visible_in_tree():
								target_ctrl.grab_focus()).call_deferred()
						break
	_fit_play_button()

func _arm_group_confirm(leave: bool, kick_id := 0, tip := "") -> void:
	_group_leave_armed = leave
	_group_kick_armed_id = kick_id
	if not tip.is_empty():
		_group_code_feedback = tip
		_group_code_feedback_ok = false
	_group_arm_seq += 1
	var seq := _group_arm_seq
	_group_bar_state = 0
	var tree := get_tree()
	if tree == null:
		return
	tree.create_timer(4.0).timeout.connect(func():
		if _group_arm_seq != seq:
			return
		_group_leave_armed = false
		_group_kick_armed_id = 0
		if _group_code_feedback == tip:
			_group_code_feedback = ""
		_group_bar_state = 0)

func _fill_group_bar(bar: PanelContainer, members: Array, group_id: int,
		pending: bool, leader: bool, setup: Dictionary) -> void:
	for child in bar.get_children():
		bar.remove_child(child)
		child.queue_free()
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	bar.add_child(stack)
	# Top header: status dot, title, role/occupancy badge and active match shortcut.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	stack.add_child(head)
	var dot_color := VISUAL.MINT if group_id != 0 else (VISUAL.YELLOW if pending else VISUAL.CORAL)
	var dot := VISUAL.label("●", 13, dot_color, VISUAL.DISPLAY)
	dot.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(dot)
	var title := VISUAL.label("GRUPO ONLINE", 15, VISUAL.MINT if group_id != 0 else VISUAL.MUTED, VISUAL.NUMBERS)
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(title)
	var role_text := ""
	if group_id == 0:
		role_text = "Abrindo…" if pending else "Indisponível"
	else:
		var owner_name := ""
		for m in members:
			if bool(m.get("owner", false)):
				owner_name = String(m.get("name", ""))
				break
		var who := "Você é o líder ★" if leader else ("Líder: %s ★" % owner_name if not owner_name.is_empty() else "Membro")
		role_text = "%d/6  ·  %s" % [members.size(), who]
	var meta := VISUAL.label(role_text, 14, VISUAL.MUTED)
	meta.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(meta)
	if group_id != 0 and not leader and not setup.is_empty():
		var head_spacer := Control.new()
		head_spacer.size_flags_horizontal = SIZE_EXPAND_FILL
		head.add_child(head_spacer)
		var sport_id := String(setup.get("sport", ""))
		var sport_name := String(MATCH_SETUP.TITLES.get(sport_id, "Partida"))
		var go := _dock_btn("Ver partida · %s →" % sport_name, "primary", VISUAL.MINT, func():
			if not Net.group_setup().is_empty():
				_open_guest(Net.group_setup()))
		go.custom_minimum_size.y = 32
		go.set_meta("bar_action", "open_setup")
		head.add_child(go)
	if group_id == 0:
		var offline_row := HBoxContainer.new()
		offline_row.add_theme_constant_override("separation", 10)
		stack.add_child(offline_row)
		var waiting := VISUAL.label("Abrindo grupo online…" if pending else "Grupo online indisponível no momento.", 15, VISUAL.MUTED)
		waiting.size_flags_vertical = SIZE_SHRINK_CENTER
		offline_row.add_child(waiting)
		_add_code_entry(offline_row)
		_add_group_feedback(stack)
		return
	# Main dock row: member bubbles on the left, compact actions on the right.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	stack.add_child(body)
	var bubbles := HBoxContainer.new()
	bubbles.add_theme_constant_override("separation", 8)
	body.add_child(bubbles)
	for member in members:
		bubbles.add_child(_group_bubble(member, leader))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.size_flags_vertical = SIZE_SHRINK_CENTER
	body.add_child(actions)
	var invite := _dock_btn("+ Convidar", "secondary", VISUAL.MINT, func(): pass)
	invite.tooltip_text = "Abre a lista de amigos do Steam para convidar ao grupo."
	invite.set_meta("bar_action", "invite")
	invite.pressed.connect(func():
		if not Net.invite_sports_group():
			_show_group_invites(invite))
	actions.add_child(invite)
	var copy := _dock_btn("Copiar código", "secondary", VISUAL.YELLOW, func(): pass)
	copy.tooltip_text = "Copia o código do grupo para seu amigo colar em \"Entrar\"."
	copy.set_meta("bar_action", "copy")
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(str(Net.sports_group_id))
		TRANSPORT.flash_button(copy, "Código copiado ✓", "Copiar código", VISUAL.MINT))
	actions.add_child(copy)
	if members.size() > 1:
		var leave_text := "Confirmar saída?" if _group_leave_armed else "Sair do grupo"
		var leave_accent := VISUAL.CORAL if _group_leave_armed else VISUAL.MUTED
		var leave := _dock_btn(leave_text, "secondary", leave_accent, func():
			if not _group_leave_armed:
				_arm_group_confirm(true, 0, "Clique novamente em \"Confirmar saída?\" para sair do grupo.")
				return
			_group_leave_armed = false
			_group_kick_armed_id = 0
			_group_code_feedback = ""
			Net.leave_sports_group()
			_group_retry_at = 0
			_group_bar_state = 0)
		leave.set_meta("bar_action", "leave")
		actions.add_child(leave)
	else:
		_add_code_entry(actions)
	_add_group_feedback(stack)

func _dock_btn(title: String, kind: String, accent: Color, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	VISUAL.button(button, kind, accent)
	button.custom_minimum_size.y = 40
	FX.juice(button, 1.03)
	button.pressed.connect(callback)
	return button

func _add_group_feedback(stack: VBoxContainer) -> void:
	if _group_code_feedback.is_empty():
		return
	var lbl := VISUAL.label(_group_code_feedback, 14, VISUAL.MINT if _group_code_feedback_ok else VISUAL.CORAL)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(lbl)

## "Código de um amigo" + Colar + Entrar: joins a friend's group (leaving this one).
func _add_code_entry(parent: Container) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(row)
	var code := LineEdit.new()
	code.placeholder_text = "Código de um amigo"
	code.custom_minimum_size = Vector2(182, 40)
	code.text_changed.connect(func(_t: String):
		if not _group_code_feedback.is_empty():
			_group_code_feedback = "")
	row.add_child(code)
	var enter := func(raw := ""):
		var text := (raw if not raw.is_empty() else code.text).strip_edges()
		if text.is_empty() or not text.is_valid_int():
			code.text = ""
			_group_code_feedback = "Código inválido. Informe apenas os números do grupo."
			_group_code_feedback_ok = false
			_group_bar_state = 0
			return
		if Net.join_by_code(text):
			code.text = ""
			_group_code_feedback = "Entrando no grupo…"
			_group_code_feedback_ok = true
			_group_bar_state = 0
		else:
			_group_code_feedback = "Não foi possível entrar com esse código."
			_group_code_feedback_ok = false
			_group_bar_state = 0
	code.text_submitted.connect(func(_text: String): enter.call())
	var paste := _dock_btn("Colar", "secondary", VISUAL.MUTED, func():
		var clip := DisplayServer.clipboard_get().strip_edges()
		if clip.is_empty():
			_group_code_feedback = "Área de transferência vazia."
			_group_code_feedback_ok = false
			_group_bar_state = 0
			return
		code.text = clip
		if clip.is_valid_int():
			enter.call(clip)
		else:
			_group_code_feedback = "O texto colado não é um código numérico de grupo."
			_group_code_feedback_ok = false
			_group_bar_state = 0)
	paste.tooltip_text = "Cola o código da área de transferência e entra no grupo."
	paste.set_meta("bar_action", "paste_code")
	row.add_child(paste)
	var go := _dock_btn("Entrar", "secondary", VISUAL.MINT, func(): enter.call())
	go.set_meta("bar_action", "join_code")
	row.add_child(go)

## One member of the group: a round avatar with the name under it; a golden ★
## badge on the leader; for the leader, a two-click ✕ on the others.
func _group_bubble(member: Dictionary, leader: bool) -> Control:
	var is_owner := bool(member.owner)
	var accent: Color = VISUAL.YELLOW if is_owner else VISUAL.MINT
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.custom_minimum_size.x = 76
	column.tooltip_text = "%s · líder do grupo: escolhe as partidas." % member.name if is_owner else "%s · no grupo." % member.name
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(60, 60)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_child(holder)
	var disc := Panel.new()
	var ring := VISUAL.surface(accent.darkened(0.55), 30, 0, accent)
	ring.set_border_width_all(3)
	disc.add_theme_stylebox_override("panel", ring)
	disc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(disc)
	disc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var face := TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var look: Variant = member.get("look", {})
	if look is Dictionary and not (look as Dictionary).is_empty():
		MATCH_SETUP.portrait(face, look)
	if is_owner:
		var badge := PanelContainer.new()
		var badge_sb := VISUAL.surface(VISUAL.YELLOW, 12, 0, VISUAL.NIGHT)
		badge_sb.set_border_width_all(2)
		badge.add_theme_stylebox_override("panel", badge_sb)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.custom_minimum_size = Vector2(24, 24)
		holder.add_child(badge)
		badge.size = Vector2(24, 24)
		badge.position = Vector2(40, -4)
		var star := VISUAL.label("★", 14, VISUAL.NIGHT, VISUAL.DISPLAY)
		star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(star)
	elif leader:
		var id := int(member.id)
		var armed := _group_kick_armed_id == id
		var remove := Button.new()
		remove.text = "?" if armed else "✕"
		remove.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var base_tint := VISUAL.YELLOW if armed else VISUAL.CORAL
		for state in [["normal", base_tint], ["hover", base_tint.lightened(0.2)], ["pressed", base_tint.darkened(0.2)], ["focus", base_tint.lightened(0.2)]]:
			var dot := VISUAL.surface(state[1], 12, 0, VISUAL.CREAM if state[0] == "focus" else VISUAL.NIGHT)
			dot.set_border_width_all(2)
			remove.add_theme_stylebox_override(state[0], dot)
		remove.add_theme_color_override("font_color", VISUAL.NIGHT)
		remove.add_theme_color_override("font_hover_color", VISUAL.NIGHT)
		remove.add_theme_color_override("font_focus_color", VISUAL.NIGHT)
		remove.custom_minimum_size = Vector2(24, 24)
		remove.add_theme_font_size_override("font_size", 13)
		remove.tooltip_text = "Clique novamente para confirmar remoção de %s" % member.name if armed else "Remover %s do grupo" % member.name
		remove.set_meta("bar_action", "kick_%d" % id)
		FX.juice(remove, 1.08)
		remove.pressed.connect(func():
			if _group_kick_armed_id != id:
				_arm_group_confirm(false, id, "Clique novamente em ? para remover %s do grupo." % member.name)
				return
			_group_kick_armed_id = 0
			_group_code_feedback = ""
			Net.remove_sports_group_member(id)
			_group_bar_state = 0)
		holder.add_child(remove)
		remove.size = Vector2(24, 24)
		remove.position = Vector2(40, -4)
	var title := VISUAL.label(String(member.name), 14, VISUAL.CREAM, VISUAL.DISPLAY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.custom_minimum_size.x = 76
	column.add_child(title)
	return column

func _show_group_invites(anchor: Control) -> void:
	TRANSPORT.show_friends_popup(self, anchor, func(friend_id: int):
		var ok := Net.invite_sports_group_friend(friend_id)
		if anchor is Button:
			TRANSPORT.flash_button(anchor as Button, "Convite enviado ✓" if ok else "Falha ao convidar", "+ Convidar", VISUAL.MINT if ok else VISUAL.CORAL))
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
	_stop_pulse()
	if button == null or not is_instance_valid(button):
		return
	var glow := button.create_tween().set_loops()
	glow.tween_property(button, "self_modulate", Color(1.12, 1.08, 0.95), 0.7).set_trans(Tween.TRANS_SINE)
	glow.tween_property(button, "self_modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)
	_play_pulse = glow

func _stop_pulse() -> void:
	if _play_pulse != null and _play_pulse.is_valid():
		_play_pulse.kill()
	_play_pulse = null
	if _play_button != null and is_instance_valid(_play_button):
		_play_button.self_modulate = Color.WHITE

func _text_option(title: String, action: Callable, pixels: int, tint := VISUAL.CREAM) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = pixels + 8
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus_box := StyleBoxFlat.new()
	focus_box.draw_center = false
	focus_box.border_color = VISUAL.FOCUS
	focus_box.set_border_width_all(2)
	focus_box.set_corner_radius_all(10)
	focus_box.set_content_margin_all(4)
	button.add_theme_stylebox_override("focus", focus_box)
	button.add_theme_font_override("font", VISUAL.DISPLAY)
	button.add_theme_font_size_override("font_size", VISUAL.fit_size(pixels, VISUAL.DISPLAY))
	button.add_theme_color_override("font_color", tint)
	button.add_theme_color_override("font_hover_color", VISUAL.ACTION)
	button.add_theme_color_override("font_pressed_color", VISUAL.CYAN)
	button.add_theme_color_override("font_focus_color", VISUAL.FOCUS)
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
		_wardrobe.connect("section_changed", func(section: int):
			_wardrobe_section = section
			if _visible_page == _wardrobe_page:
				_pick_page_music(_wardrobe_page)
		)
	_wardrobe.call("open_section", index)
	_wardrobe_section = index
	var switching := _visible_page == _wardrobe_page
	_show(_wardrobe_page)
	if switching:
		_wardrobe.call_deferred("focus_default")
	# Already on the page (switching section): pick the music now.
	_pick_page_music(_wardrobe_page)

## The shop has its own track; profile and inventory share the wardrobe playlist.
func _pick_page_music(page: Control) -> void:
	if page == _wardrobe_page:
		var track := "loja" if _wardrobe_section == 2 else "vestiario"
		if MusicManager.current() != track:
			MusicManager.play(track, 0.8)
	elif MusicManager.current() in ["vestiario", "loja"]:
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
		var surface := VISUAL.glass(16, 24)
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
	_add_group_bar(content)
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
		VISUAL.CORAL, _open_match.bind("basquete"))
	_sport_card(cards, "TÊNIS", TENNIS_ART,
		VISUAL.MINT, _open_match.bind("tenis"))
	_sport_card(cards, "VÔLEI", VOLLEYBALL_ART,
		VISUAL.LAVENDER, _open_match.bind("volei"))
	_sport_card(cards, "FUTEBOL", SOCCER_ART,
		VISUAL.YELLOW, _open_match.bind("futebol"))
	_sport_card(cards, "SINUCA", SINUCA_ART,
		VISUAL.CYAN, _open_match.bind("sinuca"))
	_sport_card(cards, "GOLFE", GOLF_ART,
		GOLF_GREEN, _open_match.bind("golfe"), "golfe" in COMING_SOON)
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
	if "--dev" in OS.get_cmdline_user_args() and not Net.steam_transport_available():
		var notice := PanelContainer.new()
		notice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var sb := VISUAL.surface(Color(VISUAL.PANEL, 0.92), 14, 10, Color(VISUAL.YELLOW, 0.7))
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		notice.add_theme_stylebox_override("panel", sb)
		content.add_child(notice)
		var nrow := HBoxContainer.new()
		nrow.add_theme_constant_override("separation", 10)
		notice.add_child(nrow)
		var badge := PanelContainer.new()
		var bsb := VISUAL.surface(VISUAL.YELLOW, 8, 4, VISUAL.YELLOW)
		bsb.content_margin_left = 8
		bsb.content_margin_right = 8
		badge.add_theme_stylebox_override("panel", bsb)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.add_child(VISUAL.label("ONLINE INDISPONÍVEL", 13, VISUAL.NIGHT, VISUAL.NUMBERS))
		nrow.add_child(badge)
		var msg := VISUAL.label("Ative a integração Steam para abrir grupos online. Local e LAN funcionam normalmente.", 15, VISUAL.CREAM)
		msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nrow.add_child(msg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	content.add_child(row)
	var olympiad := _play_card(row, "OLIMPÍADA", "Vários esportes, uma tabela de medalhas.\nContra os bots ou com amigos na rede.",
		VISUAL.YELLOW, _open_olympiad)
	_olimp_card_desc = olympiad.get_meta("desc") as Label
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
	button.set_meta("desc", text)
	return button

## A sport card. [param soon] = "EM BREVE": dimmed, with a badge, and it
## neither opens the match nor takes focus.
func _sport_card(row: Container, title: String, art: Texture2D, accent: Color,
		callback: Callable, soon := false) -> Button:
	var button := Button.new()
	button.tooltip_text = "%s · em breve" % title if soon else title
	VISUAL.button(button, "secondary", accent)
	button.custom_minimum_size = Vector2(SPORT_CARD_WIDTH, 216)
	button.pressed.connect(func():
		if soon or (Net.sports_group_id != 0 and not Net.owns_sports_group()):
			return
		callback.call())
	if soon:
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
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
	if soon:
		image.modulate = Color(0.45, 0.45, 0.5)
		label.modulate = Color(1, 1, 1, 0.55)
		var badge := VISUAL.label("EM BREVE", 30, VISUAL.NIGHT, VISUAL.DISPLAY)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		var plate := PanelContainer.new()
		var box := StyleBoxFlat.new()
		box.bg_color = VISUAL.YELLOW
		box.set_corner_radius_all(10)
		box.content_margin_left = 18
		box.content_margin_right = 18
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		plate.add_theme_stylebox_override("panel", box)
		plate.mouse_filter = MOUSE_FILTER_IGNORE
		plate.rotation_degrees = -6.0
		plate.add_child(badge)
		frame.add_child(plate)
		plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
		plate.grow_vertical = Control.GROW_DIRECTION_BOTH
		plate.resized.connect(func(): plate.pivot_offset = plate.size * 0.5)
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
		_match_page: return to == _sport_choose
	return false


func _apply_page(page: Control, focus := true) -> void:
	if _visible_page == _wardrobe_page and page != _wardrobe_page and _wardrobe != null:
		_wardrobe.call("close_section")
	_visible_page = page
	for candidate in _pages:
		candidate.visible = candidate == page
	var sport := String(_match_setup.get("sport")) if page == _match_page else ""
	_header_back.visible = page not in [_home, _main_menu]
	_player_chip.visible = page != _home
	if _radio_bar != null:
		_radio_bar.visible = page != _home and not MusicManager.current_track_meta().is_empty()
	if _visible_page != null and is_inside_tree():
		_player_chip.refresh()
		if page == _main_menu:
			_daily.refresh()
		elif page == _play_choose and _olimp_card_desc != null:
			var in_online_group := Net.sports_group_id != 0 and Net.sports_group_members().size() > 1
			_olimp_card_desc.text = "Vários esportes, uma tabela de medalhas.\nEm grupo online chega em breve (disponível local ou LAN)." if in_online_group else "Vários esportes, uma tabela de medalhas.\nContra os bots ou com amigos na rede."
	_pick_page_music(page)
	# One texture change per page: the backdrop crossfades from the old art.
	# The "Nova partida" page shows its sport's arena with the player in it;
	# the other pages the basketball court alone.
	var art: Texture2D = FIGURE.background(sport if not sport.is_empty() else "basquete")
	_backdrop.texture = art
	_show_figure(sport)
	var with_avatar := not sport.is_empty()
	# Pages dim the art a little (less where the player stands in it); the
	# shade darkens the edges, where the text is, and leaves the middle lit.
	_backdrop.modulate = Color.WHITE if page == _home else (PAGE_DIM_AVATAR if with_avatar else PAGE_DIM)
	# The page's items come in one after the other.
	if page.has_meta("content"):
		FX.stagger_in(_box(page))
	_shade.texture = _gradient(PackedColorArray([
		Color(VISUAL.NIGHT, 1.0), Color(VISUAL.NIGHT, 0.85), Color(VISUAL.NIGHT, 0.25), Color(VISUAL.NIGHT, 0.06),
	]) if page == _home else (PackedColorArray([
		Color(VISUAL.NIGHT, 0.92), Color(VISUAL.NIGHT, 0.82), Color(VISUAL.NIGHT, 0.34), Color(VISUAL.NIGHT, 0.04),
	]) if page == _match_page else PackedColorArray([
		Color(VISUAL.NIGHT, 0.86), Color(VISUAL.NIGHT, 0.44), Color(VISUAL.NIGHT, 0.28), Color(VISUAL.NIGHT, 0.68),
	])))
	if focus:
		_focus_page(page)


func _focus_page(page: Control) -> void:
	if page == _wardrobe_page and _wardrobe != null:
		_wardrobe.call_deferred("focus_default")
		return
	var target: Control = null
	if page == _match_page and _match_setup != null:
		target = _match_setup.call("focus_target") as Control
	else:
		target = page.get_meta("focus") as Control if page.has_meta("focus") else null
		var last: Variant = page.get_meta("last_focus") if page.has_meta("last_focus") else null
		if last is Control and is_instance_valid(last) and _can_focus_control(last as Control):
			target = last as Control
	if target != null and (not is_instance_valid(target) or not _can_focus_control(target)):
		target = null
	if target == null and page.has_meta("content"):
		for button in _box(page).find_children("*", "Button", true, false):
			if _can_focus_control(button as Control):
				target = button as Control
				break
	if target != null:
		target.grab_focus.call_deferred()

func _can_focus_control(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return false
	if ctrl.focus_mode == Control.FOCUS_NONE:
		return false
	if ctrl is BaseButton and (ctrl as BaseButton).disabled:
		return false
	return true

func _navigate_back() -> void:
	match _visible_page:
		_main_menu: _show(_home)
		_play_choose, _system, _controls, _wardrobe_page: _show(_main_menu)
		_sport_choose, _olimp_setup, _olimp_panel: _show(_play_choose)
		_match_page:
			if bool(_match_setup.get("guest")):
				_declined_setup = JSON.stringify(Net.group_setup())
				_match_setup.call("close_guest")
				_show(_main_menu)
			else:
				_match_setup.call("close")
				_show(_sport_choose)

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


func _wipe_to(scene: String) -> void:
	GameConfig.goto_scene(scene)


# ------------------------------------------------------------ nova partida ---
# Every sport opens the same "Nova partida" page (match_setup.gd): its
# choices, the seats with portraits (you, the group, friend bots) and Jogar;
# LAN by IP under "Mais opções". The Olympiad keeps its own pages below.
const MATCH_SETUP := preload("res://game/ui/recanto/match_setup.gd")
const PORTRAIT := preload("res://game/avatar/athlete_portrait.gd")
const BASKETBALL_BOTS := ["Automático", "Luis", "Hian", "Anderson", "Edinho", "Gilvam", "Marcos", "Samuel", "Pedro"]
const GOLF := preload("res://game/golf/golfe_config.gd")

func _build_match_page() -> void:
	_match_page = _page(false)
	(_match_page as MarginContainer).add_theme_constant_override("margin_left", 48)
	(_match_page as MarginContainer).add_theme_constant_override("margin_top", 84)
	(_match_page as MarginContainer).add_theme_constant_override("margin_bottom", 18)
	var content := _box(_match_page)
	content.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_match_setup = MATCH_SETUP.new()
	content.add_child(_match_setup)
	_match_setup.connect("guest_closed", func():
		if _visible_page == _match_page:
			_show(_main_menu))
	_match_page.set_meta("focus", _match_setup.call("focus_target"))

## Opens the "Nova partida" page of [param sport] (olimpiada.gd ids); in an
## online group only its leader opens it.
func _open_match(sport: String) -> void:
	if not _can_pick_match():
		return
	_match_setup.call("open", sport)
	if _visible_page == _match_page:
		_apply_page(_match_page)
	else:
		_show(_match_page)

## Starts a tennis match with [param options] (tennis.gd "tennis_entry"); the Olympiad's.
func _launch_tennis(options: Dictionary) -> void:
	GameConfig.set_meta("tennis_entry", options)
	GameConfig.goto_scene("res://game/tennis/tennis.tscn")

## The player's avatar over the background, in [param sport]'s arena ("": none).
func _show_figure(sport: String) -> void:
	if _figure_view == null:
		_figure_view = FIGURE.new()
		add_child(_figure_view)
	_figure_view.show_sport(sport)
	_backdrop.figure = _figure_view.get_texture() if sport != "" else null

# --------------------------------------------------------------- olimpíada ---
# Olympiad mode (design/olimpiada.md): the setup page picks the friend
# bots and the sports; the panel shows the standings, the next sport's teams
# and its own settings, and launches it. The state lives in GameConfig meta
# "olimpiada" (olimpiada.gd); "olimpiada_em_partida" marks a match started
# from the panel, so coming back to the menu reopens it.
const OLIMP := preload("res://game/core/olimpiada.gd")
var _olimp_setup: Control
var _olimp_panel: Control
var _olimp_bots: HBoxContainer
## The friend bots of the olympiad (1 to 3 names), after you.
var _olimp_bot_names: Array = []
var _olimp_sport_buttons := {}
## Sports ticked on the setup page, in play order.
var _olimp_order: Array = []
var _olimp_start: Button
var _olimp_resume: VBoxContainer
var _olimp_quit_armed := false

func _build_olympiad_pages() -> void:
	_olimp_setup = _page()
	var page := _box(_olimp_setup)
	page.custom_minimum_size.x = 760
	page.add_theme_constant_override("separation", 10)
	page.add_child(OW.header("Vários esportes · pontos e medalhas pela colocação em cada um"))
	_olimp_resume = VBoxContainer.new()
	_olimp_resume.add_theme_constant_override("separation", 6)
	page.add_child(_olimp_resume)
	# Players: you and 1 to 3 friend bots, as seat cards (match_setup.gd).
	var players_head := HBoxContainer.new()
	page.add_child(players_head)
	players_head.add_child(VISUAL.label("JOGADORES", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	var hint := VISUAL.label("Clique em um bot para trocar  ·  + chama mais um", 15, VISUAL.MUTED)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	players_head.add_child(hint)
	_olimp_bots = HBoxContainer.new()
	_olimp_bots.alignment = BoxContainer.ALIGNMENT_CENTER
	_olimp_bots.add_theme_constant_override("separation", 10)
	page.add_child(_olimp_bots)
	_olimp_bot_names = OLIMP.shuffled(FRIENDS.STYLES.keys(), randi()).slice(0, 3)
	_olimp_rebuild_bots()
	# Sports: one strip of toggles, numbered in the order they were ticked.
	var sports_head := HBoxContainer.new()
	page.add_child(sports_head)
	sports_head.add_child(VISUAL.label("ESPORTES", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	var order_hint := VISUAL.label("Jogados na ordem em que você marcar", 15, VISUAL.MUTED)
	order_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	order_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sports_head.add_child(order_hint)
	var strip := HFlowContainer.new()
	strip.alignment = FlowContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("h_separation", 8)
	strip.add_theme_constant_override("v_separation", 8)
	page.add_child(strip)
	for sport in OLIMP.SPORTS:
		var button := Button.new()
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(116, 42)
		button.toggled.connect(func(on: bool): _olimp_toggle_sport(sport, on))
		strip.add_child(button)
		_olimp_sport_buttons[sport] = button
	# Footer: LAN under "Mais opções", the start button on the right.
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	page.add_child(actions)
	var more_toggle := _menu_btn("Mais opções ▾", "secondary", func(): pass)
	actions.add_child(more_toggle)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(spacer)
	_olimp_start = _menu_btn("Iniciar olimpíada", "primary", _olimp_begin)
	_action_icon(_olimp_start, "right", true, 22)
	_olimp_start.custom_minimum_size = Vector2(240, 54)
	_olimp_start.add_theme_font_size_override("font_size", 22)
	actions.add_child(_olimp_start)
	var more := VBoxContainer.new()
	more.add_theme_constant_override("separation", 8)
	more.hide()
	page.add_child(more)
	more_toggle.pressed.connect(func():
		more.visible = not more.visible
		more_toggle.text = "Mais opções ▴" if more.visible else "Mais opções ▾")
	# LAN (fase 2): host a olympiad room, or join one by IP.
	more.add_child(VISUAL.label("COM AMIGOS NA REDE LOCAL", 17, VISUAL.MUTED, VISUAL.NUMBERS))
	var lan_row := HBoxContainer.new()
	lan_row.add_theme_constant_override("separation", 8)
	more.add_child(lan_row)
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
		var soon: bool = sport in COMING_SOON
		_olimp_sport_buttons[sport].button_pressed = not soon
		_olimp_sport_buttons[sport].disabled = soon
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
	# The online group's Olympiad comes in a later step: for now it is played
	# against bots here, or over the LAN room.
	if Net.sports_group_id != 0 and Net.sports_group_members().size() > 1:
		_olimp_lan_status.text = "Olimpíada online com o grupo chega em breve. Por enquanto: contra bots aqui ou pela sala na rede local."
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
		var allowed: bool = sport not in COMING_SOON and (not hosting or sport in OLIMP.LAN_SPORTS)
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

## The players row: you, each friend bot (click: swap or take out) and a "+"
## seat while there are fewer than four.
func _olimp_rebuild_bots() -> void:
	for child in _olimp_bots.get_children():
		_olimp_bots.remove_child(child)
		child.queue_free()
	var you := MATCH_SETUP.seat_card("Você", "Seu lugar", LOOK.local_look(), VISUAL.YELLOW, false, VISUAL.MUTED, false)
	_olimp_bots.add_child(you)
	var accents := [VISUAL.CORAL, VISUAL.MINT, VISUAL.LAVENDER]
	for k in _olimp_bot_names.size():
		var bot := String(_olimp_bot_names[k])
		var card := MATCH_SETUP.seat_card(bot, "Bot · " + ATTR.style_name(FRIENDS.STYLES[bot]),
			VOLLEYBALL.bot_look(bot, accents[k]), accents[k])
		card.tooltip_text = "%s: %s\nClique para trocar ou tirar." % [bot, VOLLEYBALL.describe(bot)]
		card.pressed.connect(_olimp_pick_bot.bind(card, k, accents[k]))
		_olimp_bots.add_child(card)
	if _olimp_bot_names.size() < 3:
		var accent: Color = accents[_olimp_bot_names.size()]
		var add := MATCH_SETUP.seat_card("+ Bot", "Vaga livre", {}, accent, true)
		add.tooltip_text = "Chame mais um adversário (até 4 participantes)."
		add.pressed.connect(_olimp_pick_bot.bind(add, _olimp_bot_names.size(), accent))
		_olimp_bots.add_child(add)

## Bot picker of olympiad seat [param k] (k == size: a new seat); a seat
## may be emptied while at least one rival is left.
func _olimp_pick_bot(card: Button, k: int, accent: Color) -> void:
	var current := String(_olimp_bot_names[k]) if k < _olimp_bot_names.size() else ""
	var taken := _olimp_bot_names.filter(func(n): return n != current)
	var can_empty := not current.is_empty() and _olimp_bot_names.size() > 1
	MATCH_SETUP.bot_picker(self, card, accent, current, taken, can_empty, func(bot: String):
		if bot.is_empty():
			_olimp_bot_names.remove_at(k)
		elif k < _olimp_bot_names.size():
			_olimp_bot_names[k] = bot
		else:
			_olimp_bot_names.append(bot)
		_olimp_rebuild_bots())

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
		button.text = ("%dº  " % (at + 1) if at >= 0 else "") + String(OLIMP.SPORT_NAMES[sport]).to_upper() + ("  ·  EM BREVE" if sport in COMING_SOON else "")
		VISUAL.button(button, "primary" if at >= 0 else "secondary", VISUAL.YELLOW, false)
	if _olimp_start != null:
		_olimp_start.disabled = _olimp_order.is_empty()

## The friend bots chosen ("Aleatório" draws one not picked; a repeated pick
## draws another), the player first.
func _olimp_participants() -> Array:
	var picked: Array = []
	for bot in _olimp_bot_names:
		picked.append(bot if FRIENDS.is_friend(bot) and bot not in picked else VOLLEYBALL.RANDOM)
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
			return [["campo", "Campo", courses], ["modo", "Modo", ["Normal", "Caos", "Caos Corrida"]],
				["buracos", "Buracos", ["3 buracos", "Campo inteiro"]]]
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
		"course": pick.call("campo"), "chaos": pick.call("modo") >= 1, "race": pick.call("modo") == 2}))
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
		"practice": false, "chaos": pick.call("modo") == 1, "olimpiada": _olimp_room_options(state, room, people)})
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
		"course": pick.call("campo"), "chaos": pick.call("modo") >= 1, "race": pick.call("modo") == 2}))
	_wipe_to("res://game/golf/golfe.tscn")
