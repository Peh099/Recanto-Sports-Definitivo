extends Node

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const GROUP_LOADING := preload("res://game/net/group_loading.gd")
## Host-authoritative ENet LAN. Only input intentions travel from clients.
const AVATAR_LOOK := preload("res://game/avatar/avatar_look.gd")

const PROTOCOL := 13
const SNAPSHOT_INTERVAL := 1.0 / 30.0
const INPUT_INTERVAL := 1.0 / 60.0
const DEFAULT_PORT := 7827
const CHOICES := preload("res://game/ui/recanto/choice_buttons.gd")
const SETUP_PAGE = preload("res://game/tennis/setup_page.gd")
var court: Node
var api := SceneMultiplayer.new()
var peer: MultiplayerPeer
var steam_room := false
var public_room := false
var sports_group := false
var steam_host_id := 0
var room_title: Label
var steam_invites: HBoxContainer
var active := false
var hosting := false
var connected := false
var started := false
var local_slot := 0
var seats: Dictionary = {}
var names: Dictionary = {}
var looks: Dictionary = {}
var bot_looks: Dictionary = {}
var ready_peers: Dictionary = {}
var moves: Dictionary = {}
var move_times: Dictionary = {}
var slow_inputs: Dictionary = {}
var command_seen: Dictionary = {}
var held_keys: Dictionary = {}
var sequence := 0
var command_sequence := 0
var received_sequence := -1
var match_id := 0
var settings: Dictionary = {}
var slot_types := [0, 0, 1, 1] # 0 reserved human, 1 bot; alternating teams.
var target_positions: Array = []
var target_ball := Vector3.ZERO
var snapshot_age := 0.0
var smash_contact_frame := -1
var roll_visuals: Dictionary = {}
var last_ball := Vector3.ZERO
var update_clock := 0.0
var connect_clock := 0.0
var last_error := ""
var snapshots_received := 0
var last_hit_sound := -1
var last_point_sound := -1
var commands_received := 0
var auto_test := false
var test_action_clock := 0.0
var test_dash_sent := false
var test_dash_actors: Dictionary = {}
var test_started := 0
var test_finishing := false
var dropped_clients := 0
var test_acks := {}
var test_report_path := ""
var panel: PanelContainer
var status: Label
var connection: HBoxContainer
var connection_actions: HBoxContainer
var host_options: VBoxContainer
var team_row: HBoxContainer
var court_banner: PanelContainer
var team_frame: PanelContainer
var teams: Array[TeamCard] = []
var displayed_rosters := [[], []]
var waiting: Label
var player_name: LineEdit
var address: LineEdit
var port: SpinBox
var format_choice: CHOICES.Options
var rules: CHOICES.Options
var length: CHOICES.Options
var cpu: CHOICES.Options
var fill_bots: CheckButton
var replace_bot: CheckButton
var create_button: Button
var join_button: Button
var start_button: Button
var ready_button: Button
var leave_button: Button
## Olympiad match (game/net/olimpiada_lan.gd, design/olimpiada.md):
## {name: this computer's olympiad id; host also seats: {id: slot} of
## the people, expected: ids of the guests to wait for}. Slots are fixed,
## nobody marks ready, the bots keep the names of the olympiad's friend
## bots, and the host starts when everyone is in (or after OLIMP_WAIT seconds:
## the missing slots are played by bots).
var olimp: Dictionary = {}
var _olimp_wait := 0.0
const OLIMP_WAIT := 45.0

func _ready() -> void:
	get_tree().set_multiplayer(api, get_path())
	api.peer_disconnected.connect(_peer_left)
	api.connected_to_server.connect(_connected)
	api.connection_failed.connect(func(): _failed("Não foi possível conectar. Confira IP e porta do anfitrião."))
	api.server_disconnected.connect(_server_lost)
	_build_ui()
	_cli.call_deferred()

func _build_ui() -> void:
	var center := CenterContainer.new()
	court.menu.get_parent().add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	panel.custom_minimum_size.x = 530
	center.add_child(panel)
	panel.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 24, 12, VISUAL.MINT))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 16, 8))
	panel.add_child(inner)
	inner.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	room_title = VISUAL.label("TÊNIS LAN", 44, VISUAL.MINT, VISUAL.DISPLAY)
	box.add_child(room_title)
	steam_invites = preload("res://game/net/sport_transport.gd").add_invite_controls(box)
	steam_invites.hide()
	status = _caption(box, "", 15)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	connection = HBoxContainer.new()
	box.add_child(connection)
	player_name = LineEdit.new()
	player_name.text = "Jogador"
	player_name.placeholder_text = "Seu nome"
	player_name.max_length = 24
	player_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connection.add_child(player_name)
	address = LineEdit.new()
	address.placeholder_text = "IP do anfitrião"
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connection.add_child(address)
	port = SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = DEFAULT_PORT
	port.tooltip_text = "Porta UDP da sala"
	connection.add_child(port)
	connection_actions = HBoxContainer.new()
	box.add_child(connection_actions)
	create_button = _lobby_button(connection_actions, "Criar sala", host_room)
	join_button = _lobby_button(connection_actions, "Entrar por IP", join_room, "secondary")
	host_options = VBoxContainer.new()
	box.add_child(host_options)
	var choices := GridContainer.new()
	choices.columns = 2
	host_options.add_child(choices)
	format_choice = CHOICES.add_to(choices, "Equipes", ["1 × 1", "2 × 2"], "")
	format_choice.item_selected.connect(_format_changed)
	rules = CHOICES.add_to(choices, "Regras", ["Especiais", "Simples"], "")
	length = CHOICES.add_to(choices, "Duração", ["1 set", "Melhor de 3", "Torneio"], "")
	for index in SETUP_PAGE.DURATION_DETAILS.size():
		length.option(index).tooltip_text = SETUP_PAGE.DURATION_DETAILS[index]
	cpu = CHOICES.add_to(choices, "Nível dos bots", ["Iniciante", "Normal", "Difícil"], "")
	cpu.select(1)
	for option in [rules, length, cpu]:
		option.item_selected.connect(func(_value): _broadcast_lobby())
	var bot_options := HBoxContainer.new()
	host_options.add_child(bot_options)
	fill_bots = _toggle(bot_options, "Preencher com bots", false)
	replace_bot = _toggle(bot_options, "Bot se alguém cair", true)
	court_banner = SETUP_PAGE.court_banner()
	box.add_child(court_banner)
	team_frame = PanelContainer.new()
	var border := UiStyle.flat_box(UiStyle.INK, TeamCard.RADIUS + 3)
	border.set_content_margin_all(3)
	team_frame.add_theme_stylebox_override("panel", border)
	box.add_child(team_frame)
	team_row = HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 0)
	team_frame.add_child(team_row)
	for team in range(2):
		var card := TeamCard.new()
		card.recanto_colors = true
		card.setup(1 if team == 0 else -1)
		card.join_pressed.connect(_choose_team.bind(team))
		team_row.add_child(card)
		teams.append(card)
	box.move_child(host_options, -1)
	waiting = _caption(box, "", 15)
	waiting.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var actions := HBoxContainer.new()
	box.add_child(actions)
	ready_button = _lobby_button(actions, "Estou pronto", _toggle_ready)
	start_button = _lobby_button(actions, "Iniciar partida", host_start)
	leave_button = _lobby_button(actions, "Voltar", func():
		close_session()
		panel.hide()
		court._back()
	, "secondary")
	panel.hide()
	_refresh_lobby()
	court._wire_focus(panel)

func _caption(parent: Node, value: String, font_size: int) -> Label:
	var label: Label = court._label(parent, value, font_size)
	label.add_theme_color_override("font_color", VISUAL.CREAM)
	return label

func _toggle(parent: Node, title: String, value: bool) -> CheckButton:
	var button := CheckButton.new()
	button.text = title
	button.button_pressed = value
	button.add_theme_font_size_override("font_size", 14)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, VISUAL.CREAM)
	button.add_theme_color_override("font_disabled_color", VISUAL.MUTED)
	button.toggled.connect(func(_value): _broadcast_lobby())
	parent.add_child(button)
	return button

func _lobby_button(parent: Node, title: String, callback: Callable, kind := "primary") -> Button:
	var button: Button = court._button(parent, title, callback)
	button.custom_minimum_size.y = 34
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VISUAL.button(button, kind)
	return button

func open_lobby() -> void:
	court.menu.hide()
	panel.show()
	_refresh_lobby()
	court._update_hud()
	focus_default()

func enter_from_menu(options: Dictionary) -> void:
	steam_room = bool(options.get("steam", false))
	public_room = bool(options.get("public_room", false))
	sports_group = bool(options.get("sports_group", false))
	steam_host_id = int(options.get("steam_host_id", 0))
	room_title.text = "TÊNIS ONLINE" if steam_room else "TÊNIS LAN"
	open_lobby()
	olimp = options.get("olimpiada", {})
	if not olimp.is_empty():
		player_name.text = String(olimp.name)
		# Group / olympiad: no room screen, a loading screen until the match is on.
		panel.hide()
		GROUP_LOADING.attach(self, "tenis", func(): return started, _loading_text)
	if options.kind == "host":
		format_choice.select(1 if int(options.count) == 4 else 0)
		length.select(int(options.length))
		rules.select(int(options.simple))
		cpu.select(int(options.difficulty))
		fill_bots.set_pressed_no_signal(bool(options.fill_bots) or not olimp.is_empty())
		if not olimp.is_empty():
			replace_bot.set_pressed_no_signal(true)
		var preview_bots: Array = options.get("bots", [])
		for slot in range(preview_bots.size()):
			bot_looks[slot] = preview_bots[slot]
		host_room()
		if olimp.is_empty():
			_choose_team(int(options.team))
		else:
			# Olympiad: the host's slot from the draw; the others are told to come.
			local_slot = int(olimp.seats[olimp.name])
			seats[1] = local_slot
			_broadcast_lobby()
			var room := get_tree().root.get_node_or_null("OlimpiadaLan")
			if room != null:
				room.call("sport_room_open", "tenis")
			_olimp_try_start()
	elif steam_room:
		join_room()
	else:
		address.text = String(options.address)
		port.value = int(options.port)
		join_room()

## Olympiad host: starts once every expected guest is in.
func _olimp_try_start() -> void:
	if not hosting or olimp.is_empty() or started:
		return
	var inside: Array = names.values().map(func(n): return String(n))
	for id in olimp.get("expected", []):
		if String(id) not in inside:
			return
	host_start()

func lobby_visible() -> bool:
	return is_instance_valid(panel) and panel.visible

func focus_default() -> void:
	for button in [start_button, ready_button, teams[0].join_button(), teams[1].join_button(), create_button, join_button, leave_button]:
		if button.is_visible_in_tree() and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
			button.grab_focus()
			return

func _format_changed(index: int) -> void:
	if started: return
	var count := (index + 1) * 2
	if active and seats.size() > count:
		format_choice.select(int(settings.count) / 2 - 1)
		status.text = "Ainda há pessoas demais para o formato 1v1."
		return
	settings["count"] = count
	for id in seats:
		if int(seats[id]) >= count:
			seats[id] = -1
			ready_peers[id] = false
	local_slot = int(seats.get(1, -1))
	_broadcast_lobby()

func _new_peer(server: bool) -> int:
	if peer != null: peer.close()
	peer = null
	var options := {"steam": steam_room, "steam_host_id": steam_host_id, "public_room": public_room,
		"sports_group": sports_group,
		"address": address.text.strip_edges()}
	var connection_result := preload("res://game/net/sport_transport.gd").open(
		self, options, server, int(port.value), 3, 3, 1)
	peer = connection_result.peer
	var error := int(connection_result.error)
	if error != OK: return error
	api.multiplayer_peer = peer
	return OK

func host_room() -> void:
	if active: return
	last_error = ""
	settings = {"count":2 if format_choice.selected == 0 else 4, "simple":rules.selected, "length":length.selected, "difficulty":cpu.selected, "replace_bot":replace_bot.button_pressed}
	var error := _new_peer(true)
	if error != OK:
		status.text = ("Não foi possível hospedar pelo Steam (%d)." % error) if steam_room else ("Não foi possível abrir a porta UDP %d (erro %d)." % [port.value,error])
		return
	active = true
	hosting = true
	connected = true
	local_slot = 0
	seats = {1:0}
	names = {1: _clean_name(player_name.text)}
	looks = {1: _local_look()}
	for slot in range(4):
		if not bot_looks.has(slot):
			bot_looks[slot] = GameConfig.bot_character(slot % 2, slot).to_dict()
	ready_peers = {1:true}
	slot_types = [0, 0, 0, 0]
	_broadcast_lobby()
	focus_default()

func join_room() -> void:
	if active: return
	if not steam_room and address.text.strip_edges().is_empty():
		status.text = "Informe o IP do PC que criou a sala."
		return
	last_error = ""
	var error := _new_peer(false)
	if error != OK:
		status.text = "Falha ao criar conexão (%d)." % error
		return
	active = true
	hosting = false
	connected = false
	connect_clock = 0
	status.text = "Conectando…"
	_refresh_lobby()

func _clean_name(value: String) -> String:
	value = value.strip_edges().replace("\n"," ").replace("\r"," ")
	return value.left(24) if not value.is_empty() else "Jogador"

func _local_look() -> Dictionary:
	var appearance := GameConfig.character.to_dict() if GameConfig.character != null else {}
	appearance["sports_avatar"] = AVATAR_LOOK.local_look()
	return appearance

func _connected() -> void:
	connected = true
	_hello.rpc_id(1, PROTOCOL-1 if "--lan-wrong-version" in OS.get_cmdline_user_args() else PROTOCOL, _clean_name(player_name.text), _local_look())

@rpc("any_peer", "call_remote", "reliable", 2)
func _hello(protocol: int, nickname: String, appearance: Dictionary) -> void:
	if not hosting: return
	var sender := api.get_remote_sender_id()
	if seats.has(sender): return
	if protocol != PROTOCOL or started:
		_rejected.rpc_id(sender, "Versão incompatível." if protocol != PROTOCOL else "A partida já começou.")
		_disconnect_later(sender)
		return
	if seats.size() >= int(settings.count):
		_rejected.rpc_id(sender, "Sala cheia.")
		_disconnect_later(sender)
		return
	if not olimp.is_empty():
		# Olympiad: the slot the draw gave this person, already ready.
		var fixed := int(olimp.seats.get(_clean_name(nickname), -1))
		if fixed < 0 or fixed in seats.values():
			_rejected.rpc_id(sender, "Você não tem vaga nesta partida da olimpíada.")
			_disconnect_later(sender)
			return
		seats[sender] = fixed
		names[sender] = _clean_name(nickname)
		looks[sender] = appearance if var_to_bytes(appearance).size() < 12000 else {}
		ready_peers[sender] = true
		_broadcast_lobby()
		_olimp_try_start()
		return
	seats[sender] = -1
	names[sender] = _clean_name(nickname)
	looks[sender] = appearance if var_to_bytes(appearance).size() < 12000 else {}
	ready_peers[sender] = false
	_broadcast_lobby()

func _disconnect_later(id: int) -> void:
	var room_peer := peer
	await get_tree().create_timer(0.2).timeout
	if peer == room_peer and active: peer.disconnect_peer(id)

@rpc("authority", "call_remote", "reliable", 2)
func _rejected(reason: String) -> void:
	last_error = reason
	status.text = reason

func _lobby_data() -> Dictionary:
	settings["simple"] = rules.selected
	settings["length"] = length.selected
	settings["difficulty"] = cpu.selected
	settings["replace_bot"] = replace_bot.button_pressed
	settings["fill_bots"] = fill_bots.button_pressed
	return {"settings":settings, "slots":slot_types, "seats":seats, "names":names, "looks":looks, "bots":bot_looks, "ready":ready_peers}

func _broadcast_lobby() -> void:
	var data := _lobby_data() if hosting and active else {}
	_refresh_lobby()
	if not data.is_empty():
		for id in _accepted_guests(): _lobby_state.rpc_id(id, data)

func _accepted_guests() -> Array[int]:
	var guests: Array[int] = []
	for id in api.get_peers():
		if seats.has(id): guests.append(id)
	return guests

@rpc("authority", "call_remote", "reliable", 2)
func _lobby_state(data: Dictionary) -> void:
	if hosting: return
	settings = data.settings
	slot_types = data.slots
	seats = data.seats
	names = data.names
	looks = data.looks
	bot_looks = data.bots
	ready_peers = data.ready
	var my_id := api.get_unique_id()
	if not seats.has(my_id): return
	var first_update := not team_frame.visible
	var previous_slot := local_slot
	local_slot = int(seats[my_id])
	_refresh_lobby()
	if (first_update or previous_slot != local_slot) and lobby_visible():
		focus_default()
	if auto_test and not started:
		if local_slot < 0:
			var first_team := 0 if int(seats[1]) % 2 == 1 else 1
			_choose_team(first_team if _available_slot(first_team) >= 0 else 1 - first_team)
		elif not bool(ready_peers.get(my_id, false)):
			_set_ready.rpc_id(1, true)

func _available_slot(team: int) -> int:
	for slot in range(team, int(settings.get("count", 2)), 2):
		if slot not in seats.values(): return slot
	return -1

func _peer_at(slot: int) -> int:
	return int(seats.find_key(slot)) if slot in seats.values() else 0

func _choose_team(team: int) -> void:
	if hosting:
		_assign_team(1, team)
	elif active and connected:
		_pick_team.rpc_id(1, team)

@rpc("any_peer", "call_remote", "reliable", 2)
func _pick_team(team: int) -> void:
	if hosting: _assign_team(api.get_remote_sender_id(), team)

func _assign_team(id: int, team: int) -> void:
	if not active or started or not seats.has(id) or team < 0 or team > 1:
		return
	var current := int(seats[id])
	if current >= 0 and current % 2 == team:
		return
	var slot := _available_slot(team)
	if slot >= 0:
		seats[id] = slot
		ready_peers[id] = id == 1
		if id == 1: local_slot = slot
	_broadcast_lobby()

func _refresh_lobby() -> void:
	if not is_instance_valid(status): return
	var my_id := api.get_unique_id()
	var in_room := active and seats.has(my_id)
	steam_invites.visible = steam_room and hosting and in_room and not started
	var count := int(settings.get("count", 2))
	connection.visible = not in_room and not steam_room
	connection_actions.visible = not in_room and not steam_room
	host_options.visible = in_room and hosting
	court_banner.visible = in_room
	team_frame.visible = in_room
	var frame_style := VISUAL.surface(VISUAL.PANEL, 24, 12, VISUAL.MINT)
	frame_style.set_content_margin_all(10 if in_room else 0)
	panel.add_theme_stylebox_override("panel", frame_style)
	waiting.visible = in_room
	create_button.disabled = active
	join_button.disabled = active
	player_name.editable = not active
	address.editable = not active
	port.editable = not active
	ready_button.visible = in_room and not hosting and not started
	ready_button.disabled = local_slot < 0
	ready_button.text = "Cancelar pronto" if bool(ready_peers.get(my_id, false)) else "Estou pronto"
	start_button.visible = in_room and hosting
	start_button.disabled = not _can_start()
	leave_button.text = "Sair da sala" if active else "Voltar"
	format_choice.set_disabled(started)
	for option in [rules, length, cpu]:
		option.set_disabled(started)
	fill_bots.disabled = started
	replace_bot.disabled = started
	if not in_room:
		if not active: status.text = "Volte ao menu para conectar novamente." if steam_room else "Crie uma sala ou entre pelo IP do anfitrião."
		return
	var bots_enabled := fill_bots.button_pressed if hosting else bool(settings.get("fill_bots", false))
	var portraits := DisplayServer.get_name() != "headless"
	for team in range(2):
		var entries: Array = []
		for slot in range(team, count, 2):
			var id := _peer_at(slot)
			if id != 0:
				entries.append({"kind": "human", "name": names.get(id, "Jogador"), "cfg": looks.get(id, {}) if portraits else {}, "host": id == 1, "you": id == my_id})
			elif bots_enabled or (started and slot_types[slot] == 1):
				entries.append({"kind": "cpu", "name": "Bot", "cfg": bot_looks.get(slot, {}) if portraits else {}, "diff": int(settings.get("difficulty", cpu.selected))})
			else:
				entries.append({"kind": "empty"})
		var card := teams[team]
		if entries != displayed_rosters[team]:
			displayed_rosters[team] = entries
			card.set_roster(entries, count / 2, false)
		card.set_selected(local_slot >= 0 and local_slot % 2 == team, not started, "full" if _available_slot(team) < 0 else "")
		card.join_button().text = "Equipe cheia" if _available_slot(team) < 0 else "Escolher lado"
	var unassigned := PackedStringArray()
	var not_ready := PackedStringArray()
	for id in seats:
		if int(seats[id]) < 0: unassigned.append(String(names[id]))
		elif not ready_peers.get(id, false): not_ready.append(String(names[id]))
	if not unassigned.is_empty():
		waiting.text = "Escolhendo lado: " + ", ".join(unassigned)
	elif not not_ready.is_empty():
		waiting.text = "Aguardando: " + ", ".join(not_ready)
	else:
		waiting.text = "%dv%d · %s" % [count / 2, count / 2, "vagas livres viram bots" if bots_enabled else "somente pessoas"]
	if hosting:
		var addresses := PackedStringArray()
		for ip in IP.get_local_addresses():
			if ":" not in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
				addresses.append(ip)
		status.text = ("Código do anfitrião • %d" % Net.my_steam_id()) if steam_room else ("IP %s   ·   UDP %d" % [", ".join(addresses), port.value])
	else:
		status.text = "Escolha seu lado e marque pronto." if not started else "Partida em andamento."

func _can_start() -> bool:
	if not hosting or not active: return false
	for id in seats:
		if int(seats[id]) < 0 or not bool(ready_peers.get(id, false)): return false
	for slot in range(int(settings.get("count", 2))):
		if _peer_at(slot) == 0 and not (slot_types[slot] == 1 if started else fill_bots.button_pressed):
			return false
	return true

func _toggle_ready() -> void:
	if connected and local_slot >= 0:
		_set_ready.rpc_id(1, not bool(ready_peers.get(api.get_unique_id(), false)))

@rpc("any_peer", "call_remote", "reliable", 2)
func _set_ready(value: bool) -> void:
	var sender := api.get_remote_sender_id()
	if hosting and not started and int(seats.get(sender, -1)) >= 0:
		ready_peers[sender] = value
		_broadcast_lobby()

func host_start() -> void:
	if not _can_start(): return
	if steam_room:
		Net.mark_sport_room_started()
	settings = _lobby_data().settings
	var match_looks := {}
	for slot in range(int(settings.count)):
		var id := _peer_at(slot)
		slot_types[slot] = 1 if id == 0 else 0
		var appearance: Dictionary = looks.get(id, {})
		match_looks[slot] = appearance if not appearance.is_empty() else bot_looks[slot]
	match_id += 1
	var data := {"settings":settings, "slots":slot_types, "seats":seats, "names":names, "match_looks":match_looks, "match":match_id}
	for id in _accepted_guests(): _begin_match.rpc_id(id, data)
	_begin_match(data)

@rpc("authority", "call_remote", "reliable", 2)
func _begin_match(data: Dictionary) -> void:
	settings = data.settings
	slot_types = data.slots
	seats = data.seats
	names = data.names
	var match_looks: Dictionary = data.match_looks
	match_id = int(data.match)
	local_slot = int(seats.get(api.get_unique_id(),0))
	started = true
	test_started = Time.get_ticks_msec()
	received_sequence = -1
	smash_contact_frame = -1
	moves.clear()
	held_keys.clear()
	court._prepare_players(int(settings.count))
	court.rules_choice.select(int(settings.simple))
	court.length_choice.select(int(settings.length))
	court.cpu_choice.select(int(settings.difficulty))
	court.lan_bootstrap = true
	court._start_match()
	court.lan_bootstrap = false
	for slot in range(court.player_count):
		court.actor_tags[slot].text = _actor_name(slot)
		if match_looks.has(slot):
			var cfg := CharacterConfig.from_dict(match_looks[slot])
			court._set_special_style(slot, cfg)
			var appearance: Variant = match_looks[slot].get("sports_avatar")
			if appearance is Dictionary:
				AVATAR_LOOK.replace(court.rigs[slot], appearance)
				court._set_arm_look(slot, appearance)
	panel.hide()
	court.menu.hide()
	# A olympiad match is played once; its panel picks the next sport.
	court.play_button.disabled = not hosting or not olimp.is_empty()
	court.play_button.text = ("VOLTE AO MENU DO GRUPO" if olimp.get("group", false) else "PARTIDA DO OLIMPÍADA") if not olimp.is_empty() else ("REINICIAR PARTIDA LAN" if hosting else "REINÍCIO PELO ANFITRIÃO")
	court._update_camera(0.0)
	target_positions.clear()
	roll_visuals.clear()
	target_ball = court.ball.position
	# The LAN looks (and their athlete cards) are in place only now.
	court._build_athlete_attrs()
	court._present_match()
	print("TENNIS_LAN_STARTED ", api.get_unique_id(), " slot=", local_slot, " players=", court.player_count, " match=", match_id)

func _actor_name(slot: int) -> String:
	var bot := "Bot"
	# A olympiad bot keeps its friend's name (the host's preview looks).
	var preview: Variant = bot_looks.get(slot, {})
	if not olimp.is_empty() and preview is Dictionary and not String(preview.get("name", "")).is_empty():
		bot = String(preview.name)
	var label := String(names.get(_peer_at(slot), bot if is_bot(slot) else "Vaga livre"))
	return label + (" • VOCÊ" if slot == local_slot else "")

func is_bot(slot: int) -> bool:
	return slot_types[slot] == 1 and slot not in seats.values()

func move_for(slot: int) -> Vector2:
	var value: Vector2 = (_test_move() if auto_test else court._local_move(0)) if slot == local_slot else moves.get(slot,Vector2.ZERO)
	return value * court._side(slot)

func slow_for(slot: int) -> bool:
	return court._local_slow(0) if slot == local_slot else bool(slow_inputs.get(slot,false))

func send_action(kind: int, down: bool, powerful: bool) -> void:
	_send_command({"kind":"shot","shot":kind,"down":down,"power":powerful,"direction":court._local_move(0) * court._side(local_slot)})

func send_stick(direction: Vector2) -> void:
	_send_command({"kind":"stick","direction":direction.limit_length()})

func send_pause(value: bool) -> void:
	_send_command({"kind":"pause","value":value})

func request_restart() -> void:
	if not hosting:
		court._message("SÓ O ANFITRIÃO PODE REINICIAR A PARTIDA")
		return
	host_start()

func _send_command(data: Dictionary) -> void:
	if not started: return
	command_sequence += 1
	if hosting: _apply_command(local_slot,data)
	else: _command.rpc_id(1,match_id,command_sequence,data)

@rpc("any_peer", "call_remote", "reliable", 2)
func _command(game: int, seq: int, data: Dictionary) -> void:
	var sender := api.get_remote_sender_id()
	if not hosting or not started or game != match_id or not seats.has(sender): return
	if seq <= int(command_seen.get(sender,-1)): return
	command_seen[sender] = seq
	commands_received += 1
	_apply_command(int(seats[sender]),data)

func _apply_command(slot: int, data: Dictionary) -> void:
	match String(data.get("kind","")):
		"shot":
			var shot := int(data.get("shot",-1))
			if shot < 0 or shot > 7: return
			if court.pause and bool(data.get("down",false)): return
			if not held_keys.has(slot): held_keys[slot] = {}
			if bool(data.get("down",false)):
				if shot < 5: held_keys[slot][shot] = true
				if shot == 7:
					var direction: Variant = data.get("direction", Vector2.ZERO)
					if direction is Vector2 and direction.is_finite():
						court._trick(slot, direction.limit_length())
						if auto_test and court.trick_left[slot] > 0:
							test_dash_actors[slot] = true
				else:
					court._press(slot,shot,bool(data.get("power",false)))
			else: held_keys[slot].erase(shot)
			court.held[slot] = not held_keys[slot].is_empty()
		"stick":
			var direction: Variant = data.get("direction")
			if direction is Vector2 and direction.is_finite() and not court.pause:
				court._stick_trick(slot,direction.limit_length()*court._side(slot))
		"pause":
			if not bool(data.get("value",false)) and not _can_start():
				court._message("PREENCHA A VAGA DESCONECTADA E REINICIE A PARTIDA")
				return
			court._set_pause_open(bool(data.get("value",false)))

@rpc("any_peer", "call_remote", "unreliable_ordered", 0)
func _movement(game: int, direction: Vector2, slow: bool) -> void:
	var sender := api.get_remote_sender_id()
	if not hosting or not started or game != match_id or not seats.has(sender) or not direction.is_finite(): return
	var slot := int(seats[sender])
	moves[slot] = direction.limit_length()
	slow_inputs[slot] = slow
	move_times[slot] = Time.get_ticks_msec()

func _process(delta: float) -> void:
	if not active: return
	if not hosting and not connected:
		connect_clock += delta
		if connect_clock > 10: _failed("Tempo esgotado. Confira IP, porta e se os PCs estão na mesma rede.")
		return
	if not started:
		if auto_test and hosting and seats.size() > 1 and _can_start(): host_start()
		if hosting and not olimp.is_empty():
			_olimp_wait += delta
			if _olimp_wait > OLIMP_WAIT:
				host_start()
		return
	if test_finishing: return
	if auto_test:
		if hosting and "--lan-host-drop" in OS.get_cmdline_user_args() and Time.get_ticks_msec()-test_started > 4000:
			_test_drop()
			return
		if not hosting and "--lan-drop" in OS.get_cmdline_user_args() and Time.get_ticks_msec()-test_started > 4000:
			_test_drop()
			return
		_test_commands(delta)
		if hosting and Time.get_ticks_msec()-test_started > 10000:
			test_finishing = true
			court.pause = true
			var final_state: Dictionary = court._lan_snapshot()
			for id in _accepted_guests(): _test_finish.rpc_id(id, final_state)
			if seats.size() == 1:
				_save_test_report()
				get_tree().quit()
			return
	update_clock += delta
	var interval := SNAPSHOT_INTERVAL if hosting else INPUT_INTERVAL
	if update_clock < interval: return
	update_clock = fmod(update_clock, interval)
	if hosting:
		for slot in move_times:
			if Time.get_ticks_msec()-int(move_times[slot]) > 350:
				moves[slot] = Vector2.ZERO
				slow_inputs[slot] = false
				court.held[slot] = false
		sequence += 1
		var payload := var_to_bytes(court._lan_snapshot()).compress(FileAccess.COMPRESSION_GZIP)
		for id in _accepted_guests(): _snapshot.rpc_id(id, match_id, sequence, payload)
	else:
		_movement.rpc_id(1,match_id,_test_move() if auto_test else court._local_move(0),false if auto_test else court._local_slow(0))

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snapshot(game: int, seq: int, payload: PackedByteArray) -> void:
	if hosting or not started or game != match_id or seq <= received_sequence: return
	if payload.size() > 16000: return
	var decoded: Variant = bytes_to_var(payload.decompress_dynamic(64000,FileAccess.COMPRESSION_GZIP))
	if not decoded is Dictionary: return
	var data: Dictionary = decoded
	if not data.has_all(["positions","ball","hit_serial","point_serial","energy","state"]): return
	if not data.positions is Array or data.positions.size() != court.player_count: return
	if not data.ball is Vector3 or not data.ball.is_finite(): return
	received_sequence = seq
	snapshots_received += 1
	snapshot_age = 0.0
	target_positions = data.positions
	target_ball = data.ball
	court._apply_lan_snapshot(data)
	if last_hit_sound >= 0 and int(data.hit_serial) > last_hit_sound: court._play(court.sound_hit)
	if last_point_sound >= 0 and int(data.point_serial) > last_point_sound: court._play(court.sound_point)
	last_hit_sound = int(data.hit_serial)
	last_point_sound = int(data.point_serial)

func notify_trick(actor: int, right: bool, duration: float) -> void:
	for id in _accepted_guests():
		_receive_trick_animation.rpc_id(id, match_id, actor, right, duration)

@rpc("authority", "call_remote", "reliable", 2)
func _receive_trick_animation(game: int, actor: int, right: bool, duration: float) -> void:
	if hosting or not started or game != match_id or actor < 0 or actor >= court.player_count:
		return
	roll_visuals[actor] = {
		"expires": Time.get_ticks_msec() + roundi(duration * 1000.0),
		"action": "dive_r" if right else "dive_l",
	}

func _client_animation(actor: int) -> String:
	if court.state == "rally" and court.zone_owner < 0 and roll_visuals.has(actor):
		var roll: Dictionary = roll_visuals[actor]
		if Time.get_ticks_msec() < int(roll.expires):
			return String(roll.action)
		roll_visuals.erase(actor)
	return court._athlete_animation(actor)

func render_client(delta: float) -> void:
	if target_positions.size() != court.player_count: return
	snapshot_age += delta
	var prior_contact: int = court._seen_forehand_serial
	var contact: Dictionary = court.forehand_contact_event
	var contact_actor := int(contact.get("actor", -1))
	var contact_serial := int(contact.get("serial", -1))
	var play_smash_contact: bool = court.state == "rally" and bool(contact.get("overhead", false)) and (
		contact_serial > prior_contact or (contact_serial == prior_contact and smash_contact_frame == Engine.get_process_frames()))
	var blend := 1.0 - exp(-delta * 48.0)
	var preview_lead: float = minf(snapshot_age, SNAPSHOT_INTERVAL) * court.special_slow_scale
	var preview_ball: Vector3 = target_ball + court.velocity * preview_lead + Vector3.DOWN * 0.5 * court.G * preview_lead * preview_lead
	for slot in range(court.player_count):
		var position_goal: Vector3 = target_positions[slot]
		var released_receiver: bool = court.zone_owner >= 0 and court.zone_phase == "windup" and court._team(slot) != court._team(court.zone_owner)
		var live_movement: bool = court.state == "rally" and not court.pause and (court.zone_owner < 0 or released_receiver)
		if slot == local_slot and live_movement and court.trick_left[slot] <= 0 and court.stun[slot] <= 0.0:
			var direction: Vector2 = (_test_move() if auto_test else court._local_move(0)) * court._side(slot)
			var speed: float = court.charge_movement_speed if court.charging[slot] else court.movement_speed
			var lead := minf(0.085, snapshot_age + 0.025)
			position_goal = court._bounded_position(slot, position_goal + Vector3(direction.x, 0, direction.y) * speed * lead)
		var athlete: Node3D = court.athletes[slot]
		var locked_receiver: bool = court._special_aim_locked() and court._team(slot) != court._team(court.zone_owner)
		athlete.position = position_goal if locked_receiver or athlete.position.distance_squared_to(position_goal) > 16.0 else athlete.position.lerp(position_goal, blend)
		var airborne := athlete.position.y > 0.06
		court.rigs[slot].drive(court.motion[slot].length(), not airborne, 0.0, _client_animation(slot))
		court._update_racket(slot, delta, play_smash_contact and slot == contact_actor, preview_ball)
	var ball_goal := target_ball
	var new_smash: bool = (
		court.state == "rally" and court._seen_forehand_serial > prior_contact
		and int(contact.get("serial", -1)) == court._seen_forehand_serial
		and bool(contact.get("overhead", false))
	)
	if new_smash:
		smash_contact_frame = Engine.get_process_frames()
	var smash_frame := new_smash or smash_contact_frame == Engine.get_process_frames()
	var smash_in_flight: bool = court.state == "rally" and bool(contact.get("overhead", false)) and int(contact.get("serial", -1)) == court._seen_forehand_serial
	if court.state == "rally" and court.zone_owner < 0 and not court.pause and target_ball.y > 0.4:
		var prediction_limit := SNAPSHOT_INTERVAL * (3.0 if smash_in_flight else 1.0)
		var lead: float = minf(snapshot_age, prediction_limit) * court.special_slow_scale
		ball_goal += court.velocity * lead + Vector3.DOWN * 0.5 * court.G * lead * lead
		ball_goal.y = maxf(ball_goal.y, court.R)
	if court.state == "serve":
		court._ball_to_server()
	elif smash_frame and contact.get("at", Vector3.INF) is Vector3 and contact.has("at"):
		# Keep both on the impact point if a rendered frame runs several physics steps.
		court.ball.global_position = contact.at
		court.ball.reset_physics_interpolation()
		if new_smash:
			# Discard the incoming trajectory before drawing the outgoing trail.
			court.trail_clock = 0.0
			for index in court.trail.size():
				court.trail_positions[index] = court.ball.position
				court.trail[index].position = court.ball.position
				court.trail[index].reset_physics_interpolation()
	elif smash_in_flight:
		# The newest snapshot may already be several steps beyond the impact.
		# Close that gap gradually while keeping the host's trajectory as the target.
		var max_step: float = maxf(court.velocity.length(), 1.0) * delta * 1.25
		# An arriving packet can be behind the last prediction along the flight path.
		var forward := Vector3(court.velocity.x, 0.0, court.velocity.z).normalized()
		var backward := minf(0.0, (ball_goal - court.ball.position).dot(forward))
		ball_goal -= forward * backward
		court.ball.position = court.ball.position.move_toward(ball_goal, max_step)
	else:
		court.ball.position = ball_goal if court.ball.position.distance_squared_to(ball_goal) > 16.0 else court.ball.position.lerp(ball_goal, blend)
	court.shadow.position = Vector3(court.ball.position.x, 0.045, court.ball.position.z)
	court._update_trail(delta)

func _peer_left(id: int) -> void:
	if not hosting or not seats.has(id) or test_finishing: return
	var slot := int(seats[id])
	dropped_clients += 1
	seats.erase(id)
	names.erase(id)
	looks.erase(id)
	ready_peers.erase(id)
	moves.erase(slot)
	move_times.erase(slot)
	slow_inputs.erase(slot)
	command_seen.erase(id)
	held_keys.erase(slot)
	if started:
		court.held[slot] = false
		if bool(settings.get("replace_bot",true)):
			slot_types[slot] = 1
			court.actor_tags[slot].text = "BOT " + str(slot+1)
			court._message("UM BOT ASSUMIU A VAGA DESCONECTADA")
			for guest in _accepted_guests(): _roster_changed.rpc_id(guest, seats, names, slot_types)
		else:
			court.pause = true
			court.menu.show()
			court.resume_button.grab_focus.call_deferred()
			court._message("JOGADOR DESCONECTOU • PARTIDA PAUSADA")
	_broadcast_lobby()

@rpc("authority", "call_remote", "reliable", 2)
func _roster_changed(new_seats: Dictionary, new_names: Dictionary, types: Array) -> void:
	seats = new_seats
	names = new_names
	slot_types = types
	for slot in range(court.player_count): court.actor_tags[slot].text = _actor_name(slot)

func _failed(reason: String) -> void:
	if last_error.is_empty(): last_error = reason
	close_session()
	court.menu.hide()
	panel.show()
	status.text = last_error if not last_error.is_empty() else reason
	focus_default()
	if auto_test and not test_finishing and "--lan-expect-loss" in OS.get_cmdline_user_args():
		test_finishing = true
		_save_test_report()
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()

func _server_lost() -> void:
	if not active: return
	_failed("O anfitrião desconectou. Crie outra sala ou conecte novamente.")

func close_session() -> void:
	if steam_room and hosting:
		Net.close_sport_room()
	active = false
	started = false
	hosting = false
	connected = false
	if peer != null: peer.close()
	api.multiplayer_peer = OfflineMultiplayerPeer.new()
	seats.clear()
	names.clear()
	looks.clear()
	bot_looks.clear()
	ready_peers.clear()
	settings.clear()
	local_slot = -1
	court.pause = false
	court.state = "setup"
	court.menu.show()
	court.play_button.disabled = false
	court.play_button.text = "JOGAR / NOVA PARTIDA"
	_refresh_lobby()

func _cli() -> void:
	var args := OS.get_cmdline_user_args()
	if "--lan-host" not in args and "--lan-join" not in args: return
	auto_test = "--lan-test" in args
	if "--lan-report" in args: test_report_path = args[args.find("--lan-report")+1]
	open_lobby()
	if "--lan-port" in args: port.value = int(args[args.find("--lan-port")+1])
	if "--lan-doubles" in args: format_choice.select(1)
	if "--lan-name" in args: player_name.text = args[args.find("--lan-name")+1]
	if "--lan-host" in args:
		fill_bots.button_pressed = "--lan-doubles" in args and "--lan-all-humans" not in args
		host_room()
		if "--lan-host-far" in args: _choose_team(1)
	else:
		address.text = args[args.find("--lan-join")+1]
		join_room()

func _exit_tree() -> void:
	if peer != null: peer.close()
	if get_tree() != null: get_tree().set_multiplayer(null,get_path())

func _test_move() -> Vector2:
	var now := float(Time.get_ticks_msec()-test_started)/1000.0
	return Vector2(sin(now*1.2+local_slot),cos(now*0.8+local_slot))*0.6

func _test_drop() -> void:
	test_finishing = true
	_save_test_report()
	close_session()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

func _test_commands(delta: float) -> void:
	test_action_clock -= delta
	if test_action_clock > 0: return
	test_action_clock = 0.12
	if court.state == "serve" and court.server == local_slot:
		send_action(0,true,false)
		send_action(0,false,false)
	elif court.state == "toss" and court.server == local_slot and court.toss > 0.55 and not court.serve_pending:
		send_action(0,true,false)
		send_action(0,false,false)
	elif court.state == "rally" and court.last_hit != local_slot%2:
		if not test_dash_sent:
			send_action(7, true, false)
			send_action(7, false, false)
			test_dash_sent = true
		send_action(0,true,false)
		send_action(0,false,false)

@rpc("authority", "call_remote", "reliable", 2)
func _test_finish(data: Dictionary) -> void:
	if not auto_test: return
	test_finishing = true
	court._apply_lan_snapshot(data)
	for i in range(court.player_count): court.athletes[i].position = data.positions[i]
	court.ball.position = data.ball
	_save_test_report()
	_test_ack.rpc_id(1)
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

@rpc("any_peer", "call_remote", "reliable", 2)
func _test_ack() -> void:
	if not hosting or not auto_test: return
	test_acks[api.get_remote_sender_id()] = true
	if test_acks.size() >= seats.size()-1:
		_save_test_report()
		await get_tree().create_timer(0.2).timeout
		get_tree().quit()

func _save_test_report() -> void:
	if test_report_path.is_empty(): return
	var positions: Array = []
	for actor in court.athletes: positions.append([snappedf(actor.position.x,0.001),snappedf(actor.position.z,0.001)])
	var core := {"points":court.points,"games":court.games,"sets":court.sets,"server":court.server,"energy":court.energy,"ball":[snappedf(court.ball.position.x,0.001),snappedf(court.ball.position.y,0.001),snappedf(court.ball.position.z,0.001)],"players":positions,"state":court.state}
	var file := FileAccess.open(test_report_path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"dash_sent":test_dash_sent,"dash_actors":test_dash_actors.keys(),"host":hosting,"slot":local_slot,"count":court.player_count,"peers":seats.size(),"snapshots":snapshots_received,"commands":commands_received,"dropped":dropped_clients,"bots":range(court.player_count).filter(func(slot): return is_bot(slot)),"state":core,"errors":last_error}))
	print("TENNIS_LAN_TEST ",JSON.stringify(core))

## The group loading screen's line: who is in, or what went wrong.
func _loading_text() -> String:
	if not last_error.is_empty():
		return last_error
	for word in GROUP_LOADING.FAILURE_WORDS:
		if word in status.text.to_lower():
			return status.text
	if hosting:
		return "%d de %d jogadores conectados" % [names.size(), maxi(1, (olimp.get("seats", {}) as Dictionary).size())]
	return "Conectando à partida do líder…"
