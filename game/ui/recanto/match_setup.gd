extends VBoxContainer
## "Nova partida": the one setup page of every sport (basquete, tenis, volei,
## futebol, golfe, sinuca). The sport's choices on top, then the seats: each
## one a card with a portrait (you, the people of the online group, or a
## friend bot); an empty seat takes a bot with a click. Play starts a local
## match, a match for the online group (the leader hosts it over Steam, the
## group follows) or a LAN room; joining a LAN room by IP sits under
## "Mais opções". The match reads the same GameConfig metas as before
## (basketball_settings, tennis_entry, recanto_volleyball, futebol_settings,
## golfe_settings, sinuca_settings).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const TRANSPORT := preload("res://game/net/sport_transport.gd")
const CHOICES := preload("res://game/ui/recanto/choice_buttons.gd")
const PORTRAIT := preload("res://game/avatar/athlete_portrait.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const CATALOG := preload("res://game/volleyball/catalog.gd")
const SOCCER := preload("res://game/soccer/regras_futebol.gd")
const GOLF := preload("res://game/golf/golfe_config.gd")
const FRIENDS := preload("res://game/core/bots_amigos.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
const TENNIS_SETUP := preload("res://game/tennis/setup_page.gd")

const TITLES := {"basquete": "Basquete", "tenis": "Tênis", "volei": "Vôlei",
	"futebol": "Futebol", "golfe": "Golfe", "sinuca": "Sinuca"}
const SPORT_ACCENTS := {
	"basquete": Color("#ff6b35"),
	"tenis": Color("#d4ee3b"),
	"volei": Color("#38bdf8"),
	"futebol": Color("#00e599"),
	"golfe": Color("#4ade80"),
	"sinuca": Color("#facc15"),
}
const BASKETBALL_ARENAS := ["basketball_2v2", "basketball_jungle", "basketball_space"]
## Basketball's "any bot" name (basketball_session.gd).
const BASKETBALL_ANY := "Automático"
const GOLF_COLORS := [VISUAL.GOLF, VISUAL.YELLOW, VISUAL.LAVENDER, VISUAL.CORAL]
## Saved choices and bots of each sport, across matches.
const MEMORY_KEY := "recanto_match_setup"
const SEAT_SIZE := Vector2(102, 124)
const SEAT_SIZE_COMPACT := Vector2(78, 108)

## Sport shown ("basquete", "tenis", …).
var sport := ""
## "local", "group" (the online group, hosted by its leader) or "host" (LAN room).
var network := "local"

var _title: Label
var _accent_bar: ColorRect
var _mode: Label
var _mode_dot: ColorRect
var _options: VBoxContainer
var _choices := {}
var _sections := {}
var _seats: HBoxContainer
var _hint: Label
var _play: Button
var _practice: Button
var _group_invite: Button
var _group_copy: Button
var _lan_host: CheckButton
var _lan_ip_hint: Label
var _ip: LineEdit
var _port: SpinBox
var _more: VBoxContainer
var _notice: Label
## Bot of each seat ("team:slot" -> name, "" for an empty seat), for the
## current network: local matches and online rooms keep their own picks.
var _bots := {}
var _bots_by_mode := {"local": {}, "online": {}}
var _members: Array = []
var _members_key := 0
var _refresh_clock := 0.0
var _more_toggle: Button
## Group member viewing the leader's setup (read-only, with "Pronto").
var guest := false
## Dev capture helper: allows previewing leader group mode without Steam.
var _preview_group := false
## Seats of the group's members on the leader's page ("team:slot" -> Steam id).
var _assign := {}
## The leader's setup as last read (guest) or published (leader).
var _setup_text := ""
## Leader: the last seat request seen from each member (Steam id -> request),
## so each request moves the member once (Net.sports_group_request_seat).
var _seat_requests := {}

## A group member left the leader's setup (it was closed by the leader).
signal guest_closed

func _ready() -> void:
	custom_minimum_size.x = 700
	add_theme_constant_override("separation", 10)
	# Broadcast-style editorial header: mode kicker with accent dot + huge sport title.
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	add_child(head)
	var kicker := HBoxContainer.new()
	kicker.add_theme_constant_override("separation", 8)
	kicker.alignment = BoxContainer.ALIGNMENT_BEGIN
	head.add_child(kicker)
	_mode_dot = ColorRect.new()
	_mode_dot.custom_minimum_size = Vector2(8, 8)
	_mode_dot.size_flags_vertical = SIZE_SHRINK_CENTER
	_mode_dot.color = VISUAL.MINT
	kicker.add_child(_mode_dot)
	_mode = VISUAL.label("PARTIDA LOCAL", 13, Color(VISUAL.CREAM, 0.7), VISUAL.NUMBERS)
	kicker.add_child(_mode)
	_title = VISUAL.label("NOVA PARTIDA", 50, VISUAL.CREAM, VISUAL.DISPLAY)
	_title.add_theme_color_override("font_shadow_color", Color(Color.BLACK, 0.38))
	_title.add_theme_constant_override("shadow_offset_y", 1)
	head.add_child(_title)
	_accent_bar = ColorRect.new()
	_accent_bar.custom_minimum_size = Vector2(64, 4)
	_accent_bar.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_accent_bar.color = VISUAL.MINT
	head.add_child(_accent_bar)
	# Match rules sheet: clean typographic rows with segmented rails (no nested cards).
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 5)
	add_child(_options)
	var seats_head := HBoxContainer.new()
	add_child(seats_head)
	seats_head.add_child(VISUAL.label("ESCALAÇÃO", 13, Color(VISUAL.CREAM, 0.62), VISUAL.BODY_BOLD))
	_hint = VISUAL.label("", 13, Color(VISUAL.CREAM, 0.55))
	_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	seats_head.add_child(_hint)
	_seats = HBoxContainer.new()
	_seats.add_theme_constant_override("separation", 14)
	_seats.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_seats)
	# Action bar: secondary utilities on the left, bold Jogar CTA on the right.
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	add_child(actions)
	var more_toggle := Button.new()
	_more_toggle = more_toggle
	more_toggle.text = "Rede LAN ▾"
	_style_ghost(more_toggle, VISUAL.MUTED)
	FX.juice(more_toggle, 1.02)
	actions.add_child(more_toggle)
	_group_invite = Button.new()
	_group_invite.text = "+ Convidar"
	_group_invite.tooltip_text = "Convide amigos do Steam para este grupo sem sair desta tela."
	_style_ghost(_group_invite, VISUAL.MINT)
	FX.juice(_group_invite, 1.02)
	_group_invite.pressed.connect(func():
		if Net.sports_group_id == 0:
			return
		if not Net.invite_sports_group():
			TRANSPORT.show_friends_popup(self, _group_invite, func(friend_id: int):
				if Net.invite_sports_group_friend(friend_id):
					TRANSPORT.flash_button(_group_invite, "Convite enviado ✓", "+ Convidar", VISUAL.MINT)
				else:
					TRANSPORT.flash_button(_group_invite, "Falha ao convidar", "+ Convidar", VISUAL.CORAL)))
	_group_invite.hide()
	actions.add_child(_group_invite)
	_group_copy = Button.new()
	_group_copy.text = "Copiar código"
	_group_copy.tooltip_text = "Copia o código do grupo para enviar a um amigo."
	_style_ghost(_group_copy, VISUAL.YELLOW)
	FX.juice(_group_copy, 1.02)
	_group_copy.pressed.connect(func():
		if Net.sports_group_id == 0:
			return
		DisplayServer.clipboard_set(str(Net.sports_group_id))
		TRANSPORT.flash_button(_group_copy, "Código copiado ✓", "Copiar código", VISUAL.MINT))
	_group_copy.hide()
	actions.add_child(_group_copy)
	_practice = Button.new()
	_practice.text = "Treino"
	_style_ghost(_practice, VISUAL.CREAM)
	FX.juice(_practice, 1.02)
	_practice.tooltip_text = "Pratique arremessos sem bots."
	_practice.pressed.connect(_start.bind(true))
	actions.add_child(_practice)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(spacer)
	_play = Button.new()
	_style_cta(_play, VISUAL.MINT)
	FX.juice(_play, 1.03)
	_play.icon = UiStyle.icon("right", false, true)
	_play.add_theme_constant_override("icon_max_width", 20)
	_play.custom_minimum_size = Vector2(220, 48)
	_play.pressed.connect(func():
		if guest:
			_toggle_ready()
		else:
			_start())
	actions.add_child(_play)
	_more = VBoxContainer.new()
	_more.add_theme_constant_override("separation", 6)
	_more.hide()
	add_child(_more)
	more_toggle.pressed.connect(func():
		_more.visible = not _more.visible
		more_toggle.text = "Rede LAN ▴" if _more.visible else "Rede LAN ▾"
		if _more.visible:
			_lan_host.grab_focus.call_deferred())
	_more.add_child(VISUAL.label("REDE LOCAL (LAN / VPN)", 13, VISUAL.MUTED, VISUAL.NUMBERS))
	_lan_host = CheckButton.new()
	_lan_host.text = "Hospedar uma sala na rede local em vez de jogar aqui"
	_lan_host.toggled.connect(func(_on: bool): _fit())
	_more.add_child(_lan_host)
	_lan_ip_hint = VISUAL.label("", 13, VISUAL.MINT)
	_lan_ip_hint.hide()
	_more.add_child(_lan_ip_hint)
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	_more.add_child(join_row)
	_ip = LineEdit.new()
	_ip.placeholder_text = "IP do anfitrião (ex.: 192.168.0.10)"
	_ip.size_flags_horizontal = SIZE_EXPAND_FILL
	_ip.text_submitted.connect(func(_text: String): _join_lan())
	join_row.add_child(_ip)
	_port = SpinBox.new()
	_port.min_value = 1024
	_port.max_value = 65535
	_port.value = 7827
	_port.prefix = "UDP "
	join_row.add_child(_port)
	var join := Button.new()
	join.text = "Entrar na LAN"
	_style_ghost(join, VISUAL.MINT)
	FX.juice(join, 1.02)
	join.pressed.connect(_join_lan)
	join_row.add_child(join)
	_notice = VISUAL.label("", 14, VISUAL.YELLOW)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.hide()
	add_child(_notice)

## Shows [param id]'s setup with the choices played last time.
func open(id: String) -> void:
	if guest:
		guest = false
		_setup_text = ""
	_store()
	_open_sport(id)
	var saved: Dictionary = _memory().get(sport, {})
	for key in saved.get("choices", {}):
		if _choices.has(key):
			(_choices[key] as CHOICES.Options).select(int(saved.choices[key]))
	var by_mode: Variant = saved.get("bots", {})
	_bots_by_mode = {"local": {}, "online": {}}
	if by_mode is Dictionary:
		for mode in _bots_by_mode:
			if by_mode.get(mode) is Dictionary:
				_bots_by_mode[mode] = (by_mode[mode] as Dictionary).duplicate()
	_members = _group_members()
	_members_key = _members_hash(_members)
	_assign = {}
	_seat_requests = {}
	for member in _members:
		_seat_requests[str(member.id)] = String(member.get("seat", ""))
	_fit()

## A group member enters the leader's [param setup] (Net.group_setup()):
## the same page, read-only, with "Pronto".
func open_guest(setup: Dictionary) -> void:
	guest = true
	_setup_text = ""
	Net.sports_group_ready(false)
	_members = _group_members()
	_members_key = _members_hash(_members)
	_follow_setup(setup)

## Leader leaves the page: the group's copy of it goes away.
func close() -> void:
	if not guest and Net.owns_sports_group():
		Net.publish_group_setup({})
	_setup_text = ""

## Guest leaves the leader's setup: clears Pronto so the leader sees it right away.
func close_guest() -> void:
	if guest:
		Net.sports_group_ready(false)
		guest = false
	_setup_text = ""

func _open_sport(id: String) -> void:
	sport = id
	_set_notice("")
	_lan_host.set_pressed_no_signal(false)
	_more.hide()
	_more_toggle.text = "Rede LAN ▾"
	_port.visible = sport == "tenis"
	_build_options()

## The button that takes the focus when the page opens (never a disabled one).
func focus_target() -> Control:
	if _play != null and _play.visible and not _play.disabled:
		return _play
	for container in [_seats, _options]:
		if container == null:
			continue
		for button in container.find_children("*", "Button", true, false):
			var b := button as Button
			if b.visible and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
				return b
	if _group_invite != null and _group_invite.visible and not _group_invite.disabled:
		return _group_invite
	return _play

func _sport_accent() -> Color:
	return SPORT_ACCENTS.get(sport, VISUAL.MINT)

func _set_notice(text: String, color := VISUAL.YELLOW) -> void:
	_notice.text = text
	_notice.visible = not text.is_empty()
	_notice.add_theme_color_override("font_color", color)

static func _style_cta(control: Button, accent: Color) -> void:
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := StyleBoxFlat.new()
	normal.bg_color = accent
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	normal.shadow_color = Color(Color.BLACK, 0.25)
	normal.shadow_size = 4
	normal.shadow_offset = Vector2(0, 2)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent.lightened(0.10)
	hover.shadow_color = Color(Color.BLACK, 0.32)
	hover.shadow_size = 5
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.12)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(VISUAL.PANEL, 0.6)
	disabled.shadow_size = 0
	control.add_theme_stylebox_override("normal", normal)
	control.add_theme_stylebox_override("hover", hover)
	control.add_theme_stylebox_override("pressed", pressed)
	control.add_theme_stylebox_override("hover_pressed", pressed)
	control.add_theme_stylebox_override("disabled", disabled)
	control.add_theme_stylebox_override("focus", VISUAL.focus())
	control.add_theme_font_override("font", VISUAL.DISPLAY)
	control.add_theme_font_size_override("font_size", 22)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(state, VISUAL.NIGHT)
	control.add_theme_color_override("font_disabled_color", VISUAL.MUTED)

static func _style_ghost(control: Button, accent: Color) -> void:
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.custom_minimum_size.y = 42
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(VISUAL.NIGHT, 0.58)
	normal.border_color = Color(accent, 0.35)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(VISUAL.HOVER_BG, 0.85)
	hover.border_color = Color(accent, 0.80)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(VISUAL.PRESSED_BG, 0.92)
	pressed.border_color = accent
	control.add_theme_stylebox_override("normal", normal)
	control.add_theme_stylebox_override("hover", hover)
	control.add_theme_stylebox_override("pressed", pressed)
	control.add_theme_stylebox_override("hover_pressed", pressed)
	control.add_theme_stylebox_override("disabled", normal)
	control.add_theme_stylebox_override("focus", VISUAL.focus())
	control.add_theme_font_override("font", VISUAL.BODY_BOLD)
	control.add_theme_font_size_override("font_size", 15)
	var ink := VISUAL.CREAM if accent == VISUAL.MUTED else accent.lightened(0.25)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(state, ink)
	control.add_theme_color_override("font_disabled_color", VISUAL.MUTED)

func _local_player_name() -> String:
	var net_name := Net.local_display_name().strip_edges()
	if not net_name.is_empty() and net_name.to_lower() != "you":
		return net_name
	var store := get_tree().root.get_node_or_null("ProfileStore") if is_inside_tree() else null
	var profile: Variant = store.call("active") if store != null else null
	var prof_name := String(profile.name).strip_edges() if profile != null else ""
	return prof_name if not prof_name.is_empty() else "Você"

func _human_names_lower() -> Array:
	var out: Array = []
	for member in _members:
		var n := String(member.get("name", "")).strip_edges().to_lower()
		if not n.is_empty():
			out.append(n)
	return out

static func _local_lan_ip() -> String:
	for addr in IP.get_local_addresses():
		var a := String(addr)
		if a.begins_with("192.168.") or a.begins_with("10."):
			return a
		if a.begins_with("172."):
			var parts := a.split(".")
			if parts.size() >= 2:
				var second := int(parts[1])
				if second >= 16 and second <= 31:
					return a
	return "127.0.0.1"

func _process(delta: float) -> void:
	if not is_visible_in_tree() or sport.is_empty():
		return
	_refresh_clock -= delta
	if _refresh_clock > 0.0:
		return
	_refresh_clock = 0.5
	if guest:
		var setup := Net.group_setup()
		if setup.is_empty() or Net.sports_group_id == 0:
			guest = false
			_setup_text = ""
			guest_closed.emit()
			return
		if JSON.stringify(setup) != _setup_text:
			_follow_setup(setup)
			return
	var members := _group_members()
	var key := _members_hash(members)
	if key != _members_key:
		_members_key = key
		_members = members
		_fit()

## Who is in the group and who is ready, as one number.
func _members_hash(members: Array) -> int:
	return hash(members.map(func(m): return [m.id, m.ready, m.owner, m.get("seat", "")]))

## Guest: shows the leader's [param setup]. A new setup (another sport or a
## changed choice) asks everyone for "Pronto" again.
func _follow_setup(setup: Dictionary) -> void:
	var text := JSON.stringify(setup)
	if text == _setup_text:
		return
	var first := _setup_text.is_empty()
	# Seats moving (setup "assign") keep everyone's Pronto; new rules clear it.
	var rules_changed := first or _rules_text(setup) != _rules_text(JSON.parse_string(_setup_text) if _setup_text.begins_with("{") else {})
	_setup_text = text
	if String(setup.get("sport", "")) != sport or first:
		_open_sport(String(setup.get("sport", "")))
	for key in (setup.get("choices", {}) as Dictionary):
		if _choices.has(key):
			(_choices[key] as CHOICES.Options).select(int(setup.choices[key]))
	_bots_by_mode = {"local": {}, "online": (setup.get("bots", {}) as Dictionary).duplicate()}
	_assign = (setup.get("assign", {}) as Dictionary).duplicate()
	if not first and rules_changed:
		Net.sports_group_ready(false)
	_fit()

## The setup without its seats: what a member said Pronto to.
static func _rules_text(setup: Variant) -> String:
	if not setup is Dictionary:
		return ""
	var rules := (setup as Dictionary).duplicate()
	rules.erase("assign")
	return JSON.stringify(rules)

## Guest: marks or clears "Pronto" on the group.
func _toggle_ready() -> void:
	var mine := _members.filter(func(m): return int(m.id) == Net.my_steam_id())
	var ready := not mine.is_empty() and bool(mine[0].ready)
	Net.sports_group_ready(not ready)
	_refresh_clock = 0.0

## Leader: the setup the group sees (sport, choices, bots, member seats).
func _publish() -> void:
	if guest or not Net.owns_sports_group():
		return
	if network != "group":
		if not _setup_text.is_empty():
			Net.publish_group_setup({})
			_setup_text = ""
		return
	var choices := {}
	for key in _choices:
		choices[key] = (_choices[key] as CHOICES.Options).selected
	var setup := {"sport": sport, "choices": choices, "bots": _bots_by_mode.online, "assign": _assign}
	_setup_text = JSON.stringify(setup)
	Net.publish_group_setup(setup)

# ------------------------------------------------------------------ choices ---

func _build_options() -> void:
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	_choices.clear()
	_sections.clear()
	var accent := _sport_accent()
	var side: Array[Color] = [VISUAL.CORAL, VISUAL.MINT]
	var chaos_colors: Array[Color] = [accent, VISUAL.CORAL]
	match sport:
		"basquete":
			_choice("quadra", "Quadra", ["Urbana", "Selva", "Órbita"], 0)
			_choice("formato", "Equipes", ["1 × 1", "2 × 2", "3 × 3"], 1)
			_choice("lado", "Seu lado", ["Casa", "Visitante"], 0, "", side)
			_choice("fim", "Fim da partida", ["11 pts", "3 min", "5 min", "10 min"], 0)
			# Basquete Caos (design/gdd/basquete-caos.md), also on the LAN.
			var chaos := _choice("modo", "Modo", ["Normal", "Caos"], 0, "", chaos_colors)
			chaos.tooltip_text = "Caos: especiais (Z / R) que enchem jogando bem, uma carta maluca a cada 4 cestas e eventos da quadra. No Caos, \"11 pts\" vira 21 pontos."
		"tenis":
			_choice("formato", "Equipes", ["1 × 1", "2 × 2"], 0)
			_choice("lado", "Seu lado", ["Casa", "Visitante"], 0, "", side)
			var length := _choice("duracao", "Duração", ["1 set", "Melhor de 3", "Torneio"], 0)
			for index in TENNIS_SETUP.DURATION_DETAILS.size():
				length.option(index).tooltip_text = TENNIS_SETUP.DURATION_DETAILS[index]
			_choice("regras", "Regras", ["Especiais", "Simples"], 0)
			_choice("nivel", "Nível dos bots", ["Iniciante", "Normal", "Difícil"], 1, "", [VISUAL.GOLF, VISUAL.YELLOW, VISUAL.CORAL])
			_choice("jogadores", "Neste PC", ["Só eu", "2 jogadores"], 0)
		"volei":
			_choice("quadra", "Quadra", CATALOG.VENUES.map(func(venue: Array): return venue[0]), 0)
			_choice("formato", "Equipes", ["2 × 2", "3 × 3"], 1)
			_choice("pontos", "Pontos", ["7", "15", "25"], 1)
			# Online only: a local match always puts you at home (match.gd).
			_choice("lado", "Seu lado", ["Casa", "Visitante"], 0, "", side)
			# Modo Caos (design/gdd/volei-caos.md) on any venue.
			var chaos := _choice("modo", "Modo", ["Normal", "Caos"], 0, "", chaos_colors)
			chaos.tooltip_text = "Caos: eventos na quadra (avião, buraco, gelo, onda, tornado…) e os especiais Superataque e Superdefesa, que enchem com toques limpos."
		"futebol":
			_choice("campo", "Campo", SOCCER.map_names(), 0)
			_choice("formato", "Equipes", SOCCER.SIZE_LABELS, SOCCER.SIZES.find(4))
			_choice("lado", "Seu lado", ["Casa", "Visitante"], 0, "", side)
			var chaos := _choice("modo", "Modo", ["Normal", "Caos"], 0, "", chaos_colors)
			chaos.tooltip_text = "Caos: caixas de poder pelo campo e um especial que enche com gols, assistências, roubadas e chutes."
			_choice("fim", "Fim da partida", ["Por tempo", "Por gols"], 0)
			_choice("tempo", "Tempo de jogo", SOCCER.DURATION_LABELS)
			_choice("gols", "Primeiro a", SOCCER.GOAL_LABELS, 1)
		"golfe":
			var courses: Array = []
			for i in GOLF.COURSE.course_count():
				courses.append(GOLF.COURSE.course_name(i))
			_choice("campo", "Campo", courses, 0)
			var chaos := _choice("modo", "Modo", ["Normal", "Caos"], 0, "", chaos_colors)
			chaos.tooltip_text = "Caos: cartas malucas, caixas de poderes, especial Terremoto e opção do modo Corrida."
			var race := _choice("formato", "Formato do Caos", ["Tacadas", "Corrida"], 0)
			race.tooltip_text = "Corrida (exclusivo do Caos): suba montanhas separadas por pontes/jumps, ande pelo mapa, pegue armas e atrapalhe os rivais antes do tempo acabar."
			_choice("buracos", "Buracos", ["3 buracos", "Campo inteiro"], 0)
		"sinuca":
			var size := _choice("formato", "Equipes", ["1 × 1", "2 × 2"], 0)
			size.tooltip_text = "Em duplas, os parceiros alternam a cada tacada."
			# Online only: a local match always puts you on the first team (billiards.gd).
			_choice("lado", "Seu lado", ["Casa", "Visitante"], 0, "", side)
			var seats := _choice("jogadores", "Neste PC", ["Contra bots", "Revezar"], 0)
			seats.tooltip_text = "Revezar: pessoas no mesmo aparelho passam o controle a cada vez."

func _choice(key: String, title: String, labels: Array, default := 0, _icon := "",
		accents: Array[Color] = []) -> CHOICES.Options:
	var resolved: Array[Color] = accents
	if resolved.is_empty():
		var tint := _sport_accent()
		resolved = []
		for _i in labels.size():
			resolved.append(tint)
	var letters := 0
	for text in labels:
		letters += String(text).length()
	var font_px := 13 if letters > 44 else 15
	var options := CHOICES.add_row_to(_options, title, labels, resolved, font_px)
	options.select(default)
	options.item_selected.connect(func(_index: int): _fit())
	_choices[key] = options
	_sections[key] = options.get_parent().get_parent().get_parent() as Control
	return options

func _pick(key: String) -> int:
	return (_choices[key] as CHOICES.Options).selected if _choices.has(key) else 0

func _section(key: String) -> Control:
	return _sections[key] as Control

# -------------------------------------------------------------------- seats ---

## Team cards of the sport: {title, accent, seats: [{key, role, you, p2}]}.
func _layout() -> Array:
	var teams: Array = []
	if sport == "golfe":
		var seats: Array = []
		for slot in 4:
			seats.append({"key": "0:%d" % slot, "role": "" if slot == 0 else "Rival %d" % slot,
				"you": slot == 0, "p2": false, "accent": GOLF_COLORS[slot]})
		return [{"title": "NO CAMPO", "accent": VISUAL.GOLF, "seats": seats}]
	var size := _team_size()
	var mine := _pick("lado") if _side_choice() else 0
	var own_slot := SOCCER.own_slot(size) if sport == "futebol" else 0
	var second := sport == "tenis" and _local() and _pick("jogadores") == 1
	for team in 2:
		var accent: Color = VISUAL.CORAL if team == 0 else VISUAL.MINT
		var seats: Array = []
		for slot in size:
			var role := ""
			if sport == "futebol":
				role = "Goleiro" if slot == 0 else "Linha"
			elif sport == "sinuca":
				role = ("Parceiro" if slot > 0 else "") if team == mine else "Rival"
			var you := team == mine and slot == own_slot
			seats.append({"key": "%d:%d" % [team, slot], "role": role, "you": you,
				"p2": second and team != mine and slot == 0, "accent": accent})
		teams.append({"title": "CASA" if team == 0 else "VISITANTE", "accent": accent, "seats": seats})
	return teams

## True when "Seu lado" counts: always where the sport has it, online only
## in vôlei and sinuca (their local matches put you on the first team).
func _side_choice() -> bool:
	return _choices.has("lado") and (sport not in ["volei", "sinuca"] or not _local())

func _team_size() -> int:
	match sport:
		"basquete": return _pick("formato") + 1
		"tenis", "sinuca": return _pick("formato") + 1
		"volei": return 2 if _pick("quadra") == 4 else _pick("formato") + 2
		"futebol": return SOCCER.SIZES[_pick("formato")]
	return 1

## Who sits where: "you", "p2", "member" (with its member dict), "bot" (name) or "empty".
func _occupants() -> Dictionary:
	var result := {}
	var free: Array = []
	var layout := _layout()
	if guest:
		# The leader's page: its owner in the "you" seat, the members where the
		# leader put them (setup "assign"), its bots in the rest.
		var by_id := {}
		for member in _members:
			by_id[str(member.id)] = member
		var leader: Array = _members.filter(func(m): return bool(m.owner))
		for team in layout:
			for seat in team.seats:
				var placed := String(_assign.get(seat.key, ""))
				if seat.you and not leader.is_empty():
					result[seat.key] = {"kind": "member", "member": leader[0]}
				elif by_id.has(placed):
					result[seat.key] = {"kind": "member", "member": by_id[placed]}
				else:
					var bot := String(_bots.get(seat.key, ""))
					result[seat.key] = {"kind": "bot", "name": bot} if FRIENDS.is_friend(bot) else {"kind": "empty"}
		return result
	# Members go to the rivals' first seats first, then the rest, slot by slot
	# (in futebol never in goal while a field seat is free).
	var order: Array = []
	for team in layout:
		for seat in team.seats:
			if seat.you:
				result[seat.key] = {"kind": "you"}
			elif seat.p2:
				result[seat.key] = {"kind": "p2"}
			else:
				order.append(seat.key)
	var rank := func(key: String) -> int:
		var slot := int(key.get_slice(":", 1))
		return 99 if sport == "futebol" and slot == 0 else slot
	order.sort_custom(func(a: String, b: String):
		var sa: int = rank.call(a)
		var sb: int = rank.call(b)
		return sa < sb if sa != sb else a.get_slice(":", 0) > b.get_slice(":", 0))
	_assign = _place_members(order) if network == "group" else {}
	var by_id := {}
	for member in _members:
		by_id[str(member.id)] = member
	for key in order:
		if _assign.has(key):
			result[key] = {"kind": "member", "member": by_id[_assign[key]]}
		else:
			free.append(key)
	var used: Array = []
	var human_names := _human_names_lower()
	for key in free:
		var bot := String(_bots.get(key, ""))
		if bot in used or bot.to_lower() in human_names:
			bot = ""
			if not _local() and _bots.has(key):
				_bots[key] = ""
		if bot.is_empty() and _local() and (sport != "golfe" or key == "0:1"):
			bot = _free_bot(used, human_names)
			_bots[key] = bot
		if bot.is_empty():
			result[key] = {"kind": "empty"}
		else:
			used.append(bot)
			result[key] = {"kind": "bot", "name": bot}
	return result

## Leader: the seat of each member ("team:slot" -> Steam id as text) among
## [param order] (the seats people may take, in fill order). A member keeps
## its seat; a seat request (a member clicked an empty seat) moves it there
## when nobody and no bot is in it; a newcomer takes the first empty seat
## (or, with none, the first seat of a bot, which then leaves).
func _place_members(order: Array) -> Dictionary:
	var others := _members.filter(func(m): return int(m.id) != Net.my_steam_id())
	var placed := {}
	for key in _assign:
		var id := String(_assign[key])
		if key in order and not placed.has(key) and id not in placed.values() \
				and others.any(func(m): return str(m.id) == id):
			placed[key] = id
	var has_bot := func(key: String) -> bool:
		return FRIENDS.is_friend(String(_bots.get(key, "")))
	for member in others:
		var id := str(member.id)
		var request := String(member.get("seat", ""))
		if request.is_empty() or request == String(_seat_requests.get(id, "")):
			continue
		_seat_requests[id] = request
		var target := request.get_slice("|", 0)
		if target in order and not placed.has(target) and not has_bot.call(target):
			var current: Variant = placed.find_key(id)
			if current != null:
				placed.erase(current)
			placed[target] = id
	for member in others:
		var id := str(member.id)
		if id in placed.values():
			continue
		var seat := ""
		for key in order:
			if not placed.has(key) and not has_bot.call(key):
				seat = key
				break
		if seat.is_empty():
			for key in order:
				if not placed.has(key):
					seat = key
					break
		if seat.is_empty():
			break
		placed[seat] = id
	return placed

func _free_bot(used: Array, blocked_lower: Array = []) -> String:
	var names: Array = FRIENDS.STYLES.keys().filter(func(n):
		return n not in used and n not in _bots.values() and String(n).to_lower() not in blocked_lower)
	if names.is_empty():
		names = FRIENDS.STYLES.keys().filter(func(n):
			return n not in used and String(n).to_lower() not in blocked_lower)
	if names.is_empty():
		names = FRIENDS.STYLES.keys().filter(func(n): return n not in used)
	return String(names.pick_random()) if not names.is_empty() else ""

func _local() -> bool:
	return network == "local"

## Fits the page to the choices and the group: network, visible choices, seats.
func _fit() -> void:
	var in_group := _members.size() > 1 and (Net.owns_sports_group() or _preview_group)
	if guest:
		network = "guest"
	else:
		network = "host" if _lan_host.button_pressed else ("group" if in_group else "local")
	_bots = _bots_by_mode["local" if _local() else "online"]
	var accent := _sport_accent()
	_title.text = String(TITLES.get(sport, "Nova Partida")).to_upper()
	_accent_bar.color = accent
	match network:
		"group":
			_mode.text = "GRUPO ONLINE  ·  %d JOGADORES" % _members.size()
			_mode.add_theme_color_override("font_color", VISUAL.MINT)
			_mode_dot.color = VISUAL.MINT
		"guest":
			_mode.text = "GRUPO ONLINE  ·  O LÍDER ESCOLHE"
			_mode.add_theme_color_override("font_color", VISUAL.LAVENDER)
			_mode_dot.color = VISUAL.LAVENDER
		"host":
			_mode.text = "SALA NA REDE LOCAL"
			_mode.add_theme_color_override("font_color", VISUAL.YELLOW)
			_mode_dot.color = VISUAL.YELLOW
		_:
			_mode.text = "NOVA PARTIDA  ·  LOCAL"
			_mode.add_theme_color_override("font_color", Color(VISUAL.CREAM, 0.68))
			_mode_dot.color = accent
	for key in _choices:
		(_choices[key] as CHOICES.Options).set_locked(guest)
	_more_toggle.visible = not guest and network != "group"
	var show_group_actions := not guest and network == "group"
	_group_invite.visible = show_group_actions
	_group_copy.visible = show_group_actions
	if guest or network == "group":
		_more.hide()
		_more_toggle.text = "Rede LAN ▾"
	_lan_ip_hint.visible = _lan_host.button_pressed
	if _lan_ip_hint.visible:
		_lan_ip_hint.text = "Seu IP na rede local: %s  (compartilhe com quem for entrar)" % _local_lan_ip()
	if _choices.has("jogadores"):
		_section("jogadores").visible = _local()
	if _choices.has("lado"):
		_section("lado").visible = _side_choice()
	if sport == "futebol":
		_section("tempo").visible = _pick("fim") == 0
		_section("gols").visible = _pick("fim") == 1
	if sport == "volei":
		# The beach (the last venue) is 2 × 2 only.
		(_choices.formato as CHOICES.Options).set_disabled(not guest and _pick("quadra") == CATALOG.VENUES.size() - 1)
	if sport == "golfe":
		var course: Array = GOLF.COURSE.COURSES[_pick("campo")].holes
		(_choices.buracos as CHOICES.Options).option(1).text = "Campo inteiro (%d)" % course.size()
		_section("formato").visible = _pick("modo") == 1
	if guest:
		_hint.text = "O líder define as regras e os bots · clique numa vaga livre para trocar de lugar."
	elif sport == "sinuca" and _pick("jogadores") == 1:
		_hint.text = "Revezar: cada vaga é uma pessoa neste aparelho."
	elif network == "local":
		_hint.text = "Clique em um bot para trocar."
	else:
		_hint.text = "Clique em uma vaga vazia ou bot para escolher."
	_practice.visible = sport in ["basquete", "futebol"] and _local()
	_practice.tooltip_text = "Treine passes e chutes só com o seu time, sem adversários." if sport == "futebol" \
		else "Pratique arremessos sem bots."
	_play.text = {"group": "Começar partida", "host": "Criar sala LAN"}.get(network, "Jogar")
	_rebuild_seats()
	_fit_group_play()
	if not guest:
		_store()
		_publish()

## In a group: the leader starts once every member marked Pronto; a member's
## button marks or clears it.
func _fit_group_play() -> void:
	if network == "guest":
		var mine := _members.filter(func(m): return int(m.id) == Net.my_steam_id())
		var ready := not mine.is_empty() and bool(mine[0].ready)
		if ready:
			_style_ghost(_play, VISUAL.MINT)
			_play.custom_minimum_size = Vector2(220, 48)
			_play.icon = null
			_play.text = "Pronto ✓  ·  Cancelar"
			_set_notice("Você está pronto! Aguardando o líder começar.", VISUAL.MINT)
		else:
			_style_cta(_play, VISUAL.YELLOW)
			_play.icon = UiStyle.icon("right", false, true)
			_play.text = "Marcar pronto"
			_set_notice("Confira as regras e marque Pronto quando quiser jogar.", VISUAL.MUTED)
		_play.disabled = false
	elif network == "group":
		_style_cta(_play, VISUAL.YELLOW)
		_play.icon = UiStyle.icon("right", false, true)
		var waiting: Array = _members.filter(func(m): return not bool(m.owner) and not bool(m.ready)).map(func(m): return String(m.name))
		_play.disabled = not waiting.is_empty()
		if waiting.is_empty():
			_set_notice("Todos prontos! Pode começar a partida.", VISUAL.MINT)
		else:
			_set_notice("Aguardando ficarem prontos: %s" % ", ".join(waiting), VISUAL.YELLOW)
	else:
		_style_cta(_play, _sport_accent())
		_play.icon = UiStyle.icon("right", false, true)
		if _notice.text.begins_with("Você está pronto") or _notice.text.begins_with("Confira as regras") \
				or _notice.text.begins_with("Todos prontos") or _notice.text.begins_with("Aguardando ficarem"):
			_set_notice("")

func _rebuild_seats() -> void:
	var keep_key := ""
	if is_inside_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and _seats.is_ancestor_of(focused) and focused.has_meta("seat_key"):
			keep_key = String(focused.get_meta("seat_key"))
	for child in _seats.get_children():
		_seats.remove_child(child)
		child.queue_free()
	var occupants := _occupants()
	var teams := _layout()
	var total_seats := 0
	for team in teams:
		total_seats += (team.seats as Array).size()
	var compact := total_seats > 6
	var bot_seats := 0
	var restore_card: Button = null
	for team_idx in teams.size():
		if team_idx > 0:
			var vs := VISUAL.label("VS", 20, Color(VISUAL.CREAM, 0.32), VISUAL.DISPLAY)
			vs.size_flags_vertical = SIZE_SHRINK_CENTER
			vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vs.custom_minimum_size.x = 26
			_seats.add_child(vs)
		var team: Dictionary = teams[team_idx]
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		_seats.add_child(column)
		# Clean team header: sharp colored bar + bold uppercase team tag (no outer dark card).
		var tag := HBoxContainer.new()
		tag.add_theme_constant_override("separation", 6)
		column.add_child(tag)
		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(14, 3)
		bar.size_flags_vertical = SIZE_SHRINK_CENTER
		bar.color = team.accent
		tag.add_child(bar)
		var title := VISUAL.label(team.title, 13, team.accent, VISUAL.DISPLAY)
		tag.add_child(title)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6 if compact else 8)
		column.add_child(row)
		for seat in team.seats:
			var who: Dictionary = occupants[seat.key]
			if who.kind == "bot":
				bot_seats += 1
			var seat_btn := _seat_card(seat, who, compact)
			seat_btn.set_meta("seat_key", String(seat.key))
			if not keep_key.is_empty() and String(seat.key) == keep_key and seat_btn.focus_mode != Control.FOCUS_NONE:
				restore_card = seat_btn
			row.add_child(seat_btn)
	if restore_card != null:
		(func():
			if is_instance_valid(restore_card) and restore_card.is_inside_tree() and restore_card.is_visible_in_tree():
				restore_card.grab_focus()).call_deferred()
	_play.disabled = sport == "golfe" and network == "local" and bot_seats == 0
	if _play.disabled:
		_set_notice("Chame ao menos um rival para jogar.", VISUAL.YELLOW)
	elif _notice.text == "Chame ao menos um rival para jogar.":
		_set_notice("")

func _seat_card(seat: Dictionary, who: Dictionary, compact := false) -> Button:
	var accent: Color = seat.accent
	var shown := ""
	var role := String(seat.role)
	var role_color := VISUAL.MUTED
	var look := {}
	var tip := ""
	var interactive := false
	var ready_highlight := false
	match String(who.kind):
		"you":
			shown = _local_player_name() if network == "group" else "Você"
			role = "★ Líder do grupo" if network == "group" else (role if not role.is_empty() and sport == "futebol" else "Seu lugar")
			role_color = VISUAL.YELLOW if network == "group" else VISUAL.MUTED
			look = LOOK.local_look()
		"p2":
			shown = "Jogador 2"
			role = "Neste computador"
		"member":
			var member: Dictionary = who.member
			var me := int(member.id) == Net.my_steam_id()
			shown = "Você" if me else String(member.name)
			if bool(member.owner):
				role = "★ Líder do grupo"
				role_color = VISUAL.YELLOW
			elif bool(member.ready):
				role = "Pronto ✓"
				role_color = VISUAL.MINT
				ready_highlight = true
			else:
				role = "Aguardando…"
				role_color = VISUAL.YELLOW
			look = member.get("look", {})
		"bot":
			shown = String(who.name)
			role = "Bot · " + ATTR.style_name(FRIENDS.STYLES[shown]) if role.is_empty() else role + " · bot"
			look = CATALOG.bot_look(shown, accent)
			interactive = not guest
			tip = "%s: %s · %s%s" % [shown, ATTR.style_name(FRIENDS.STYLES[shown]), CATALOG.describe(shown),
				"" if guest else "\nClique para trocar."]
		"empty":
			shown = "Vaga livre" if guest else "+ Bot"
			role = "Clique para ir" if guest else ("Vaga livre" if role.is_empty() else role + " · livre")
			interactive = true
			tip = "Vaga livre: clique para trocar para esta vaga (um bot a ocupa se ficar livre)." if guest \
				else "Vaga livre. Clique para chamar um bot%s." % ("" if _local() else "; sem bot, um amigo pode ocupá-la")
	var card := seat_card(shown, role, look, accent, who.kind == "empty", role_color, interactive, ready_highlight,
		guest and who.kind != "empty", compact)
	card.tooltip_text = tip
	if interactive and guest:
		card.pressed.connect(_request_seat.bind(String(seat.key)))
	elif interactive:
		card.pressed.connect(_choose_bot.bind(card, String(seat.key), accent, who.kind == "bot"))
	return card

## Guest: asks the leader to move this player to the empty seat [param key].
func _request_seat(key: String) -> void:
	Net.sports_group_request_seat(key)
	_set_notice("Trocando de vaga…", VISUAL.MINT)
	_refresh_clock = 0.0

## A seat card: crisp top-bar athletic card with a round portrait of [param look]
## (a big "+" when [param empty] and editable), name and short role line. Shared with the Olympiad.
static func seat_card(shown: String, role: String, look: Dictionary, accent: Color,
		empty := false, role_color := VISUAL.MUTED, interactive := true,
		ready_highlight := false, guest_empty := false, compact := false) -> Button:
	var card := Button.new()
	var card_size := SEAT_SIZE_COMPACT if compact else SEAT_SIZE
	card.custom_minimum_size = card_size
	var top_tint := VISUAL.MINT if ready_highlight else accent
	var base := StyleBoxFlat.new()
	base.bg_color = Color(VISUAL.NIGHT, 0.80 if not empty else 0.56)
	base.border_color = top_tint if (ready_highlight or not empty) else Color(top_tint, 0.45)
	base.border_width_top = 3
	base.border_width_left = 0
	base.border_width_right = 0
	base.border_width_bottom = 0
	base.set_corner_radius_all(6)
	base.corner_radius_top_left = 4
	base.corner_radius_top_right = 4
	base.set_content_margin_all(4)
	if ready_highlight:
		# "Pronto" reads from the mint top bar and ring, not from a glow.
		base.border_width_top = 4
	if interactive:
		card.focus_mode = Control.FOCUS_ALL
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var hover := base.duplicate() as StyleBoxFlat
		hover.bg_color = Color(VISUAL.HOVER_BG, 0.90)
		hover.border_color = top_tint.lightened(0.18)
		hover.shadow_color = Color(Color.BLACK, 0.30)
		hover.shadow_size = 5
		var pressed := base.duplicate() as StyleBoxFlat
		pressed.bg_color = Color(VISUAL.PRESSED_BG, 0.95)
		pressed.border_color = top_tint
		card.add_theme_stylebox_override("normal", base)
		card.add_theme_stylebox_override("hover", hover)
		card.add_theme_stylebox_override("pressed", pressed)
		card.add_theme_stylebox_override("hover_pressed", pressed)
		card.add_theme_stylebox_override("disabled", base)
		card.add_theme_stylebox_override("focus", VISUAL.focus())
		FX.juice(card, 1.03)
	else:
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			card.add_theme_stylebox_override(state, base)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_top = 8
	column.offset_bottom = -6
	var avatar_px := 50 if compact else 64
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ring_color := VISUAL.MINT if ready_highlight else (Color(accent, 0.45) if empty and guest_empty else accent)
	var disc_fill := VISUAL.NIGHT.lerp(accent, 0.14) if empty and guest_empty else ring_color.darkened(0.62)
	var disc := VISUAL.surface(disc_fill, avatar_px / 2, 0, Color(ring_color, 0.75))
	disc.set_border_width_all(2 if ready_highlight else 1)
	frame.add_theme_stylebox_override("panel", disc)
	column.add_child(frame)
	if empty:
		var glyph := "BOT" if guest_empty else "+"
		var glyph_size := (16 if compact else 20) if guest_empty else (32 if compact else 40)
		var glyph_color := VISUAL.MUTED if guest_empty else accent
		var plus := VISUAL.label(glyph, glyph_size, glyph_color, VISUAL.DISPLAY)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.custom_minimum_size = Vector2(avatar_px, avatar_px)
		frame.add_child(plus)
	else:
		var face := TextureRect.new()
		face.custom_minimum_size = Vector2(avatar_px, avatar_px)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(face)
		if not look.is_empty():
			portrait(face, look)
	var role_face := VISUAL.BODY_BOLD if role_color != VISUAL.MUTED else VISUAL.BODY
	var name_px := 13 if compact else 15
	var role_px := 11 if compact else 12
	for line in [[shown, name_px, VISUAL.CREAM, VISUAL.DISPLAY], [role, role_px, role_color, role_face]]:
		var label := VISUAL.label(line[0], line[1], line[2], line[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.custom_minimum_size.x = card_size.x - 8
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(label)
	return card

## Draws [param look]'s portrait into [param face] when it is ready.
static func portrait(face: TextureRect, look: Dictionary) -> void:
	var texture := await PORTRAIT.render(look, face)
	if is_instance_valid(face) and texture != null:
		face.texture = texture

func _choose_bot(card: Button, key: String, accent: Color, has_bot: bool) -> void:
	var taken: Array = []
	for other in _bots:
		if other != key and not String(_bots[other]).is_empty():
			taken.append(_bots[other])
	var human_lower := _human_names_lower()
	for bot_name in FRIENDS.STYLES.keys():
		if String(bot_name).to_lower() in human_lower and bot_name not in taken:
			taken.append(bot_name)
	var optional := not _local() or (sport == "golfe" and key != "0:1")
	bot_picker(self, card, accent, String(_bots.get(key, "")), taken, has_bot and optional, func(bot: String):
		_bots[key] = bot
		_fit())

## The bot picker: a grid of the friends, each with its portrait, name and
## style ([param taken] greyed out, [param current] lit), plus "Deixar vaga
## livre" when [param allow_empty]. It opens below [param anchor], or above it
## when there is no room, always inside the window; [param on_pick] gets the
## name ("" for an empty seat). Shared with the Olympiad.
static func bot_picker(host: Node, anchor: Control, accent: Color, current: String, taken: Array,
		allow_empty: bool, on_pick: Callable) -> void:
	var popup := PopupPanel.new()
	popup.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 16, 12, accent))
	host.add_child(popup)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	popup.add_child(column)
	column.add_child(VISUAL.label("ESCOLHA O BOT", 17, VISUAL.CREAM, VISUAL.DISPLAY))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	var picked := [false]
	var pick := func(bot: String):
		picked[0] = true
		popup.hide()
		on_pick.call(bot)
	var first: Button
	for bot in FRIENDS.STYLES.keys():
		var option := Button.new()
		VISUAL.button(option, "primary" if bot == current else "secondary", accent, false)
		FX.juice(option, 1.03)
		option.custom_minimum_size = Vector2(132, 124)
		option.disabled = bot in taken
		option.tooltip_text = "%s: %s" % [bot, CATALOG.describe(bot)] if not option.disabled else "%s já está na partida." % bot
		option.pressed.connect(pick.bind(bot))
		grid.add_child(option)
		if first == null and not option.disabled:
			first = option
		var inner := VBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 0)
		option.add_child(inner)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var face := TextureRect.new()
		face.custom_minimum_size = Vector2(64, 64)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.modulate = Color(1, 1, 1, 0.35) if option.disabled else Color.WHITE
		inner.add_child(face)
		var ink: Color = VISUAL.NIGHT if bot == current else VISUAL.CREAM
		var title := VISUAL.label(bot, 17, ink, VISUAL.DISPLAY)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(title)
		var style := VISUAL.label(ATTR.style_name(FRIENDS.STYLES[bot]), 13, ink if bot == current else VISUAL.MUTED)
		style.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		style.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(style)
		portrait(face, CATALOG.bot_look(bot, accent))
	if allow_empty:
		var empty := Button.new()
		empty.text = "Deixar vaga livre"
		VISUAL.button(empty, "secondary", VISUAL.MUTED)
		FX.juice(empty, 1.03)
		empty.pressed.connect(pick.bind(""))
		column.add_child(empty)
	popup.popup_hide.connect(func():
		if not picked[0]:
			(func():
				if is_instance_valid(anchor) and anchor.is_inside_tree() and anchor.is_visible_in_tree():
					anchor.grab_focus()).call_deferred()
		popup.queue_free())
	# Fit inside the window: below the anchor, else above it.
	var window := anchor.get_viewport().get_visible_rect().size
	var wanted := column.get_combined_minimum_size() + Vector2(24, 24)
	var place := anchor.get_global_transform_with_canvas().origin
	var below := place.y + anchor.size.y + 6
	var y := below if below + wanted.y <= window.y else place.y - wanted.y - 6
	var x := clampf(place.x + anchor.size.x / 2 - wanted.x / 2, 8, maxf(8, window.x - wanted.x - 8))
	popup.popup(Rect2i(Vector2i(int(x), int(clampf(y, 8, maxf(8, window.y - wanted.y - 8)))), Vector2i(wanted)))
	if first != null:
		first.grab_focus.call_deferred()

# ----------------------------------------------------------------- memory ---

func _memory() -> Dictionary:
	return GameConfig.get_meta(MEMORY_KEY, {})

func _store() -> void:
	if sport.is_empty():
		return
	var memory := _memory()
	var choices := {}
	for key in _choices:
		choices[key] = (_choices[key] as CHOICES.Options).selected
	memory[sport] = {"choices": choices, "bots": _bots_by_mode.duplicate(true)}
	GameConfig.set_meta(MEMORY_KEY, memory)

func _group_members() -> Array:
	if Net.sports_group_id == 0:
		return []
	return Net.sports_group_members()

# ------------------------------------------------------------------ launch ---

## Name in seat [param key] for the match: the bot, or [param fallback] (a bot the
## match picks; on the network a person takes the seat first).
func _seat_name(occupants: Dictionary, key: String, fallback: String) -> String:
	var who: Dictionary = occupants.get(key, {"kind": "empty"})
	return String(who.name) if who.kind == "bot" else fallback

func _online_flags() -> Dictionary:
	var group := network == "group"
	return {"steam": group, "public_room": false, "sports_group": group}

## Group start: the name each member plays under (Steam id as text -> name,
## made unique), the leader's included.
func _group_names() -> Dictionary:
	var names := {}
	var taken: Array = []
	for member in _members:
		var base := String(member.name).strip_edges().left(20)
		if base.is_empty():
			base = "Jogador"
		var unique := base
		var count := 2
		while unique in taken:
			unique = "%s %d" % [base, count]
			count += 1
		taken.append(unique)
		names[str(member.id)] = unique
	return names

## The leader's name in [method _group_names].
func _group_me(names: Dictionary) -> String:
	return String(names.get(str(Net.my_steam_id()), Net.local_display_name()))

## Room options of a group match: the Steam room, plus every person's seat
## ([param slot_of]: seat key -> the sport's slot). The room seats them as
## the olympiad does: it starts once they are all in, with no waiting room.
func _group_flags(occupants: Dictionary, slot_of: Callable) -> Dictionary:
	var flags := _online_flags()
	if network != "group":
		return flags
	var names := _group_names()
	var me := _group_me(names)
	var seats := {}
	var expected: Array = []
	for key in occupants:
		var who: Dictionary = occupants[key]
		if who.kind == "you":
			seats[me] = int(slot_of.call(key))
		elif who.kind == "member":
			var person := String(names.get(str(who.member.id), ""))
			seats[person] = int(slot_of.call(key))
			expected.append(person)
	flags["olimpiada"] = {"name": me, "seats": seats, "expected": expected, "group": true}
	flags["group_names"] = names
	return flags

## Team seat key "team:slot" -> slot = team * size + slot (volleyball, futebol).
func _team_major(size: int) -> Callable:
	return func(key: String) -> int: return int(key.get_slice(":", 0)) * size + int(key.get_slice(":", 1))

## Seat key -> slot = slot * 2 + team (tennis, billiards: sides alternate).
func _side_major(key: String) -> int:
	return int(key.get_slice(":", 1)) * 2 + int(key.get_slice(":", 0))

func _start(practice := false) -> void:
	_store()
	var occupants := _occupants()
	var hosting := network != "local"
	var flags := _online_flags()
	match sport:
		"basquete": _start_basketball(occupants, hosting, flags, practice)
		"tenis": _start_tennis(occupants, hosting, flags)
		"volei": _start_volleyball(occupants, hosting, flags)
		"futebol": _start_soccer(occupants, hosting, flags, practice and not hosting)
		"golfe": _start_golf(occupants, hosting, flags)
		"sinuca": _start_billiards(occupants, hosting, flags)

## Slot 0 is the player; teams[i] says each slot's team (basketball_session.gd).
func _start_basketball(occupants: Dictionary, hosting: bool, flags: Dictionary, practice: bool) -> void:
	var size := _team_size()
	var side := _pick("lado")
	var teams: Array[int] = []
	for index in size * 2:
		teams.append(0 if index < size else 1)
	if side == 1:
		teams[0] = 1
		teams[size] = 0
	var bots: Array[String] = []
	var counters := [0, 0]
	var slots := {}
	for index in teams.size():
		var team: int = teams[index]
		var key := "%d:%d" % [team, counters[team]]
		counters[team] += 1
		slots[key] = index
		bots.append("Você" if index == 0 else _seat_name(occupants, key, BASKETBALL_ANY))
	flags = _group_flags(occupants, func(key: String) -> int: return int(slots.get(key, 0)))
	if flags.has("olimpiada"):
		bots[0] = String(flags.olimpiada.name)
	var scene: String = Stage.info(BASKETBALL_ARENAS[_pick("quadra")]).venue
	var network_name := "host" if hosting else ""
	var settings := {"teams": teams, "duration": [0, 180, 300, 600][_pick("fim")], "scene": scene,
		"size": size, "bots": bots, "home": size, "away": size, "network": network_name,
		"address": "", "practice": practice, "chaos": not practice and _pick("modo") == 1}
	settings.merge(flags)
	GameConfig.set_meta("basketball_settings", settings)
	GameConfig.goto_scene("res://game/basketball/basketball_session.tscn" if hosting else scene)

## Tennis slots alternate sides: slot = seat * 2 + side (tennis.gd).
func _start_tennis(occupants: Dictionary, hosting: bool, flags: Dictionary) -> void:
	var size := _team_size()
	var names := {}
	var any_bot := false
	for side in 2:
		for seat in size:
			var key := "%d:%d" % [side, seat]
			if occupants.get(key, {}).get("kind") == "bot":
				names[seat * 2 + side] = String(occupants[key].name)
				any_bot = true
	var looks: Array[Dictionary] = []
	for slot in 4:
		looks.append(GameConfig.bot_character(slot % 2, slot).to_dict())
	var options := {"kind": "host" if hosting else "local", "team": _pick("lado"), "count": size * 2,
		"length": _pick("duracao"), "simple": _pick("regras"), "difficulty": _pick("nivel"),
		"local_two": not hosting and _pick("jogadores") == 1, "fill_bots": any_bot,
		"bots": looks, "bot_names": names}
	if hosting:
		options.merge(_group_flags(occupants, _side_major))
	GameConfig.set_meta("tennis_entry", options)
	GameConfig.goto_scene("res://game/tennis/tennis.tscn")

func _start_volleyball(occupants: Dictionary, hosting: bool, flags: Dictionary) -> void:
	var size := _team_size()
	var allies: Array = []
	var rivals: Array = []
	for slot in size:
		if slot > 0:
			allies.append(_seat_name(occupants, "0:%d" % slot, CATALOG.RANDOM))
		rivals.append(_seat_name(occupants, "1:%d" % slot, CATALOG.RANDOM))
	GameConfig.set_meta("recanto_volleyball", {"map": _pick("quadra"), "team_size": size,
		"points": [7, 15, 25][_pick("pontos")], "chaos": _pick("modo") == 1, "allies": allies, "rivals": rivals,
		"first": _seat_name(occupants, "0:0", CATALOG.RANDOM) if hosting else CATALOG.RANDOM})
	if hosting:
		var lan := {"network": "host"}
		lan.merge(_group_flags(occupants, _team_major(size)))
		GameConfig.set_meta("volleyball_lan", lan)
		GameConfig.goto_scene("res://game/volleyball/lan_session.tscn")
	else:
		GameConfig.goto_scene("res://game/volleyball/volleyball.tscn")

func _start_soccer(occupants: Dictionary, hosting: bool, flags: Dictionary, practice := false) -> void:
	var size := _team_size()
	var roster: Array = [[], []]
	for team in 2:
		for slot in size:
			var key := "%d:%d" % [team, slot]
			roster[team].append(SOCCER.YOU if occupants[key].kind == "you" else _seat_name(occupants, key, SOCCER.RANDOM))
	GameConfig.set_meta("futebol_settings", SOCCER.normalize({"map": _pick("campo"), "size": size, "side": _pick("lado"),
		"mode": "gols" if _pick("fim") == 1 else "tempo", "duration": SOCCER.DURATIONS[_pick("tempo")],
		"goals": SOCCER.GOAL_TARGETS[_pick("gols")], "roster": roster, "chaos": _pick("modo") == 1, "training": practice}))
	if hosting:
		var lan := {"network": "host"}
		lan.merge(_group_flags(occupants, _team_major(size)))
		GameConfig.set_meta("futebol_lan", lan)
		GameConfig.goto_scene("res://game/soccer/lan_futebol.tscn")
	else:
		GameConfig.goto_scene("res://game/soccer/soccer.tscn")

## Golf seats are the rivals: a bot by name, a friend of the group as "any"
## (the friend takes it in the room); empty seats are left out.
func _start_golf(occupants: Dictionary, hosting: bool, flags: Dictionary) -> void:
	var rivals: Array = []
	# Golfers in seat order: you in 0, then the filled seats (empty ones left out).
	var seat_of := {"0:0": 0}
	for slot in range(1, 4):
		var who: Dictionary = occupants["0:%d" % slot]
		if who.kind == "bot":
			rivals.append(String(who.name))
		elif who.kind == "member":
			rivals.append(GOLF.RANDOM)
		else:
			continue
		seat_of["0:%d" % slot] = rivals.size()
	var chaos_on := _pick("modo") == 1
	GameConfig.set_meta("golfe_settings", GOLF.normalize({"rivals": rivals,
		"holes": GOLF.ROUNDS[_pick("buracos")], "course": _pick("campo"),
		"chaos": chaos_on, "race": chaos_on and _pick("formato") == 1}))
	if hosting:
		var lan := {"network": "host"}
		lan.merge(_group_flags(occupants, func(key: String) -> int: return int(seat_of.get(key, 0))))
		GameConfig.set_meta("golfe_lan", lan)
		GameConfig.goto_scene("res://game/golf/lan_golfe.tscn")
	else:
		GameConfig.goto_scene("res://game/golf/golfe.tscn")

## Billiards roster: you first, then seat k on team k % 2 (billiards.gd).
func _start_billiards(occupants: Dictionary, hosting: bool, flags: Dictionary) -> void:
	var size := _team_size()
	var roster: Array[String] = ["Você"]
	var used: Array = []
	for who in occupants.values():
		if who.kind == "bot":
			used.append(who.name)
	flags = _group_flags(occupants, _side_major)
	var names := _group_names() if flags.has("olimpiada") else {}
	# Seat k is on team k % 2; online the leader may sit on either team.
	roster.clear()
	for k in size * 2:
		var key := "%d:%d" % [k % 2, k / 2]
		var who: Dictionary = occupants[key]
		var bot := _seat_name(occupants, key, "")
		if who.kind == "you":
			bot = String(flags.olimpiada.name) if flags.has("olimpiada") else "Você"
		elif who.kind == "member":
			bot = String(names.get(str(who.member.id), ""))
		if bot.is_empty():
			bot = _free_bot(used)
			used.append(bot)
		roster.append(bot)
	var settings := {"size": size, "hotseat": not hosting and _pick("jogadores") == 1,
		"network": "host" if hosting else "", "address": "", "roster": roster}
	settings.merge(flags)
	GameConfig.set_meta("sinuca_settings", settings)
	GameConfig.goto_scene("res://game/billiards/billiards.tscn")

func _join_lan() -> void:
	var address := _ip.text.strip_edges()
	if address.is_empty():
		_set_notice("Digite o IP do anfitrião para entrar na sala LAN.", VISUAL.CORAL)
		_ip.grab_focus()
		return
	match sport:
		"basquete":
			GameConfig.set_meta("basketball_settings", {"network": "join", "address": address,
				"teams": [0, 1], "size": 1, "bots": [], "duration": 0, "practice": false,
				"home": 1, "away": 1, "scene": Stage.info(BASKETBALL_ARENAS[0]).venue})
			GameConfig.goto_scene("res://game/basketball/basketball_session.tscn")
		"tenis":
			GameConfig.set_meta("tennis_entry", {"kind": "join", "address": address, "port": int(_port.value)})
			GameConfig.goto_scene("res://game/tennis/tennis.tscn")
		"volei":
			GameConfig.set_meta("volleyball_lan", {"network": "join", "address": address})
			GameConfig.goto_scene("res://game/volleyball/lan_session.tscn")
		"futebol":
			GameConfig.set_meta("futebol_lan", {"network": "join", "address": address})
			GameConfig.goto_scene("res://game/soccer/lan_futebol.tscn")
		"golfe":
			GameConfig.set_meta("golfe_lan", {"network": "join", "address": address})
			GameConfig.goto_scene("res://game/golf/lan_golfe.tscn")
		"sinuca":
			GameConfig.set_meta("sinuca_settings", {"size": 1, "hotseat": false, "network": "join",
				"address": address, "roster": []})
			GameConfig.goto_scene("res://game/billiards/billiards.tscn")
