extends Node
## Futebol on LAN (game/soccer/LAN.md): a room hosted by one player, the
## others joining by IP. Lobby with seats and Pronto, then the host plays
## the match (soccer.gd) and sends snapshots; guests send their buttons.
## Own multiplayer root, like volleyball and tennis: never the Net singleton.
##
## GameConfig meta "futebol_lan": {network: "host"|"join", address, port};
## the host's rules come from "futebol_settings" (regras_futebol.gd).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const GROUP_LOADING := preload("res://game/net/group_loading.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const RULES := preload("res://game/soccer/regras_futebol.gd")
const STATE := preload("res://game/soccer/estado_lan_futebol.gd")
const SOCCER_SCENE := preload("res://game/soccer/soccer.tscn")
const VERSUS := preload("res://game/ui/recanto/versus_intro.gd")
const PORT := 7829
const PROTOCOL := 1

var api := SceneMultiplayer.new()
var peer: MultiplayerPeer
var steam_room := false
var hosting := false
var started := false
var connected := false
var generation := 0
var local_seat := -1
var court: Node3D
var settings: Dictionary = {}
var players: Dictionary = {} # peer -> {seat, name, look, ready}
var loaded: Dictionary = {}
var inputs: Dictionary = {}
var input_times: Dictionary = {}
var transitions: Dictionary = {}
var input_sequences: Dictionary = {}
var sequence := 0
var snapshot_sequence := 0
var received_sequence := -1
var snapshots_received := 0
var snapshot_parts: Dictionary = {}
var last_buttons: Array = []
var input_left := 0.0
var snapshot_left := 0.0
var connect_left := 0.0
var loading_left := 0.0
var snapshot_age := 0.0
var lobby_screen: Control
var status: Label
var roster: VBoxContainer
var start_button: Button
var ready_button: Button
## Integration harness (tools/verificar_futebol_lan.gd): replaces the keys.
var test_input: Dictionary = {}
## Olympiad match (game/net/olimpiada_lan.gd, design/olimpiada.md):
## {name: this computer's olympiad id; host also seats: {id: seat} of
## the people, expected: ids of the guests to wait for}. Seats are fixed, nobody
## marks Pronto, and the host starts when everyone is in (or after
## OLIMP_WAIT seconds: the missing seats are played by bots).
var olimp: Dictionary = {}
var _olimp_wait := 0.0
const OLIMP_WAIT := 45.0

func _ready() -> void:
	get_tree().set_multiplayer(api, get_path())
	api.connected_to_server.connect(_connected)
	api.connection_failed.connect(func(): _failed("Não foi possível conectar. Confira o IP e a rede/VPN."))
	api.server_disconnected.connect(func(): _failed("O anfitrião encerrou a sala."))
	api.peer_disconnected.connect(_peer_left)
	var options: Dictionary = GameConfig.get_meta("futebol_lan", {})
	GameConfig.remove_meta("futebol_lan")
	settings = RULES.normalize(GameConfig.get_meta("futebol_settings", {}))
	hosting = options.get("network", "host") == "host"
	olimp = options.get("olimpiada", {})
	steam_room = bool(options.get("steam", false))
	_build_ui()
	if not olimp.is_empty():
		_open_group_loading()
	var port := clampi(int(options.get("port", PORT)), 1024, 65535)
	var transport := preload("res://game/net/sport_transport.gd").open(self, options, hosting, port, RULES.open_seats(int(settings.size)).size() - 1, 3, 3)
	peer = transport.peer
	var error := int(transport.error)
	if hosting:
		var seat := int(olimp.seats[olimp.name]) if not olimp.is_empty() else _seat_of_you()
		players[1] = {"seat": seat, "name": _my_name(), "look": LOOK.local_look(), "ready": true}
		local_seat = seat
	if error != OK:
		_failed("Falha ao abrir a conexão (%d). A porta pode estar em uso." % error)
		return
	api.multiplayer_peer = peer
	connected = hosting
	_refresh_lobby()
	if hosting and not olimp.is_empty():
		_olimp_opened.call_deferred()

## The name this computer plays under: its olympiad id, or the profile's.
func _my_name() -> String:
	return String(olimp.get("name", VERSUS.player_name()))

## Olympiad host: the room is open, so the olympiad sends the others
## here; with nobody to wait for, the match starts now.
func _olimp_opened() -> void:
	var room := get_tree().root.get_node_or_null("OlimpiadaLan")
	if room != null:
		room.call("sport_room_open", "futebol")
	_olimp_try_start()

## Olympiad host: starts once every expected guest is in.
func _olimp_try_start() -> void:
	if not hosting or olimp.is_empty() or court != null:
		return
	var inside: Array = players.values().map(func(p): return String(p.name))
	for id in olimp.get("expected", []):
		if String(id) not in inside:
			return
	_host_start()

func is_host() -> bool:
	return hosting

## The host's seat from the setup page (the "Você" of the line-up).
func _seat_of_you() -> int:
	var size := int(settings.size)
	for team in 2:
		var at: int = (settings.roster[team] as Array).find(RULES.YOU)
		if at > 0:
			return team * size + at
	return RULES.own_slot(size)


# ------------------------------------------------------------------- lobby ---
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	lobby_screen = Control.new()
	lobby_screen.theme = VISUAL.build()
	layer.add_child(lobby_screen)
	lobby_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = VISUAL.NIGHT
	lobby_screen.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	lobby_screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 20, 24, VISUAL.YELLOW))
	panel.custom_minimum_size.x = 650
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(VISUAL.label("FUTEBOL ONLINE" if steam_room else "FUTEBOL LAN", 40, VISUAL.CREAM, VISUAL.DISPLAY))
	if steam_room and hosting:
		box.add_child(VISUAL.label("Código Steam • %d" % Net.my_steam_id(), 18, VISUAL.MINT))
		preload("res://game/net/sport_transport.gd").add_invite_controls(box)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)
	roster = VBoxContainer.new()
	box.add_child(roster)
	ready_button = _button(box, "Pronto", _toggle_ready)
	ready_button.visible = not hosting and olimp.is_empty()
	start_button = _button(box, "Iniciar partida", _host_start)
	start_button.visible = hosting and olimp.is_empty()
	_leave_button = _button(box, "Voltar ao menu", func(): GameConfig.goto_scene("res://game/ui/menu.tscn"))

## B on the gamepad in the lobby: the focus goes to "Voltar ao menu" (A
## leaves), so B alone never drops the room by accident.
var _leave_button: Button

func _unhandled_input(event: InputEvent) -> void:
	if lobby_screen != null and lobby_screen.visible and event.is_action_pressed("ui_cancel") and _leave_button != null:
		_leave_button.grab_focus()
		get_viewport().set_input_as_handled()

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	VISUAL.button(button)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _refresh_lobby() -> void:
	# The seat buttons are rebuilt: a gamepad keeps its place in the list.
	var focused := roster.get_viewport().gui_get_focus_owner() if roster.is_inside_tree() else null
	var keep := focused.get_index() if focused != null and focused.get_parent() == roster else -1
	for child in roster.get_children():
		roster.remove_child(child)
		child.queue_free()
	if keep >= 0:
		(func():
			if keep < roster.get_child_count():
				(roster.get_child(keep) as Control).grab_focus()).call_deferred()
	var size := int(settings.size)
	status.text = "%d × %d · %s%s · %d conectados\n%s" % [size, size, RULES.goal_line(settings),
		" · Futebol Caos" if bool(settings.get("chaos", false)) else "", players.size(),
		"Compartilhe seu IP da rede/VPN (porta UDP %d). Vagas livres e goleiros ficam com bots." % PORT if hosting
		else "Escolha uma vaga e marque Pronto. Aguardando o anfitrião."]
	if not connected:
		status.text = "Conectando ao futebol LAN…"
	elif not olimp.is_empty():
		status.text = ("Grupo online" if olimp.get("group", false) else "Olimpíada") + " · %d × %d · %s\nEntrando na partida… quem não chegar joga com um bot." % [size, size, RULES.goal_line(settings)]
	var all_ready := true
	for player in players.values():
		all_ready = all_ready and bool(player.ready)
	start_button.disabled = not connected or not all_ready or court != null
	var mine: Dictionary = players.get(api.get_unique_id(), {}) if connected else {}
	ready_button.text = "Cancelar pronto" if mine.get("ready", false) else "Pronto"
	for seat in RULES.open_seats(size):
		var occupant: Dictionary = {}
		for player in players.values():
			if int(player.seat) == seat:
				occupant = player
		var team := RULES.seat_team(seat, size)
		var title := "%s · linha %d: %s" % ["CASA" if team == 0 else "VISITANTE", seat % size,
			"Bot" if occupant.is_empty() else String(occupant.name) + (" ✓" if occupant.ready else " · aguardando")]
		var button := _button(roster, title, _choose_seat.bind(seat))
		if not occupant.is_empty():
			preload("res://game/avatar/athlete_portrait.gd").set_button_icon(button, occupant.get("look", {}))
		button.disabled = not connected or (not occupant.is_empty() and seat != int(mine.get("seat", -1)))
		if seat == int(mine.get("seat", -1)):
			button.text += " · Você"

func _connected() -> void:
	connected = true
	_register.rpc_id(1, PROTOCOL, _my_name(), LOOK.local_look())

@rpc("any_peer", "call_remote", "reliable", 0)
func _register(protocol: int, player_name: String, appearance: Dictionary) -> void:
	var id := api.get_remote_sender_id()
	if not hosting or players.has(id):
		return
	var seats := RULES.open_seats(int(settings.size))
	if protocol != PROTOCOL or court != null or players.size() >= seats.size():
		_rejected.rpc_id(id, "Sala cheia, em partida ou com versão incompatível.")
		return
	var used: Array = players.values().map(func(p): return int(p.seat))
	if not olimp.is_empty():
		# Olympiad: the seat the draw gave this person, already ready.
		var fixed := int(olimp.seats.get(player_name, -1))
		if fixed < 0 or fixed in used:
			_rejected.rpc_id(id, "Você não tem vaga nesta partida da olimpíada.")
			return
		players[id] = {"seat": fixed, "name": player_name, "look": LOOK.clean(appearance), "ready": true}
		_broadcast_lobby()
		_olimp_try_start()
		return
	# The first guest goes to the other team's forward.
	var size := int(settings.size)
	var host_team := RULES.seat_team(int(players[1].seat), size)
	var seat := (1 - host_team) * size + RULES.own_slot(size)
	if seat in used:
		for candidate in seats:
			if candidate not in used:
				seat = candidate
				break
	players[id] = {"seat": seat, "name": player_name.strip_edges().left(24), "look": LOOK.clean(appearance), "ready": false}
	_broadcast_lobby()

@rpc("authority", "call_remote", "reliable", 0)
func _rejected(reason: String) -> void:
	_failed(reason)

func _broadcast_lobby() -> void:
	_lobby.rpc(settings, players)
	_refresh_lobby()

@rpc("authority", "call_remote", "reliable", 0)
func _lobby(config: Dictionary, roster_data: Dictionary) -> void:
	settings = RULES.normalize(config)
	players = roster_data
	if players.has(api.get_unique_id()):
		local_seat = int(players[api.get_unique_id()].seat)
	_refresh_lobby()

func _choose_seat(seat: int) -> void:
	if not olimp.is_empty():
		return
	if hosting:
		_change_seat(1, seat)
	else:
		_seat_request.rpc_id(1, seat)

@rpc("any_peer", "call_remote", "reliable", 0)
func _seat_request(seat: int) -> void:
	if hosting:
		_change_seat(api.get_remote_sender_id(), seat)

func _change_seat(id: int, seat: int) -> void:
	if court != null or not players.has(id) or seat not in RULES.open_seats(int(settings.size)):
		return
	for player in players.values():
		if int(player.seat) == seat:
			return
	players[id].seat = seat
	players[id].ready = id == 1
	local_seat = int(players[1].seat)
	_broadcast_lobby()

func _toggle_ready() -> void:
	if connected and not hosting:
		_ready_request.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable", 0)
func _ready_request() -> void:
	var id := api.get_remote_sender_id()
	if hosting and court == null and players.has(id):
		players[id].ready = not players[id].ready
		_broadcast_lobby()


# ------------------------------------------------------------------- match ---
func _host_start() -> void:
	if not hosting or court != null:
		return
	for player in players.values():
		if not player.ready:
			return
	if steam_room:
		Net.mark_sport_room_started()
	generation += 1
	var size := int(settings.size)
	var people := {}
	for player in players.values():
		people[int(player.seat)] = {"name": player.name, "look": player.look}
	var config := settings.duplicate(true)
	config.roster = RULES.with_people(settings.roster, people.keys(), size)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	config.lineup = RULES.resolve_names(config.roster, rng)
	config.people = people
	_new_court(config, int(players[1].seat))
	loaded = {1: true}
	for id in players:
		if int(id) != 1:
			_begin.rpc_id(int(id), config, generation, int(players[id].seat))
	loading_left = 0.0
	_try_go()

func _new_court(config: Dictionary, seat: int) -> void:
	court = SOCCER_SCENE.instantiate()
	court.name = "Campo"
	court.lan = self
	court.local_seat = seat
	court.preset_settings = config.duplicate(true)
	add_child(court)
	local_seat = seat
	lobby_screen.hide()

## "Jogar de novo" on the host's result screen: same people, new match.
func restart_match() -> void:
	if not hosting or court == null or court.state != "over":
		return
	_reset_match.rpc(generation)
	_clear_court()
	_host_start()

@rpc("authority", "call_remote", "reliable", 0)
func _reset_match(match_id: int) -> void:
	if match_id == generation:
		_clear_court()

func _clear_court() -> void:
	started = false
	if is_instance_valid(court):
		remove_child(court)
		court.queue_free()
	court = null
	inputs.clear()
	input_times.clear()
	transitions.clear()
	input_sequences.clear()
	snapshot_parts.clear()
	loaded.clear()
	last_buttons.clear()
	sequence = 0
	snapshot_sequence = 0
	received_sequence = -1
	snapshots_received = 0
	snapshot_age = 0.0

@rpc("authority", "call_remote", "reliable", 0)
func _begin(config: Dictionary, match_id: int, seat: int) -> void:
	if court != null:
		return
	generation = match_id
	_new_court(config, seat)
	_loaded.rpc_id(1, generation)

@rpc("any_peer", "call_remote", "reliable", 0)
func _loaded(match_id: int) -> void:
	var id := api.get_remote_sender_id()
	if hosting and match_id == generation and players.has(id):
		loaded[id] = true
		_try_go()

func _try_go() -> void:
	for id in players:
		if not loaded.has(id):
			return
	started = true
	_go.rpc(generation)
	court._present_match()

@rpc("authority", "call_remote", "reliable", 0)
func _go(match_id: int) -> void:
	if match_id == generation and court != null:
		started = true
		court._present_match()

func _process(delta: float) -> void:
	if not connected:
		connect_left += delta
		if connect_left > 12.0 and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
			_failed("Tempo de conexão esgotado. Confira o IP e a rede/VPN.")
		return
	if court == null:
		if hosting and not olimp.is_empty():
			_olimp_wait += delta
			if _olimp_wait > OLIMP_WAIT:
				_host_start()
		return
	if not started:
		loading_left += delta
		if hosting and loading_left > 30.0:
			for id in players.keys():
				if not loaded.has(id):
					peer.disconnect_peer(int(id))
					_peer_left(int(id))
		return
	if hosting:
		snapshot_left -= delta
		if snapshot_left <= 0.0:
			snapshot_left = 1.0 / 30.0
			snapshot_sequence += 1
			var payload := var_to_bytes(STATE.pack(court)).compress(FileAccess.COMPRESSION_GZIP)
			var count := ceili(float(payload.size()) / 1000.0)
			for index in count:
				_snapshot_piece.rpc(generation, snapshot_sequence, index, count, payload.slice(index * 1000, (index + 1) * 1000))
	else:
		input_left -= delta
		if input_left <= 0.0:
			input_left = 1.0 / 60.0
			var data: Dictionary = test_input.duplicate(true)
			if data.is_empty():
				data = {} if court.pause_menu != null and court.pause_menu.is_open() else court.capture_input()
			sequence += 1
			var buttons: Array = STATE.BUTTONS.map(func(key): return bool(data.get(key, false)))
			if buttons != last_buttons:
				_input_edge.rpc_id(1, generation, sequence, data)
				last_buttons = buttons
			else:
				_receive_input.rpc_id(1, generation, sequence, data)
		snapshot_age += delta
		if snapshot_age > 10.0:
			_failed("O anfitrião parou de responder.")


# ------------------------------------------------------------------ inputs ---
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _receive_input(match_id: int, seq: int, data: Dictionary) -> void:
	_accept_input(api.get_remote_sender_id(), match_id, seq, data, false)

@rpc("any_peer", "call_remote", "reliable", 2)
func _input_edge(match_id: int, seq: int, data: Dictionary) -> void:
	_accept_input(api.get_remote_sender_id(), match_id, seq, data, true)

func _accept_input(id: int, match_id: int, seq: int, data: Dictionary, edge: bool) -> void:
	if not hosting or not started or match_id != generation or not players.has(id):
		return
	var clean := STATE.clean_input(data)
	# Reliable presses have their own sequence, so a movement packet arriving
	# first cannot swallow a short press and release.
	var key := str(id) + ("edge" if edge else "move")
	if seq <= int(input_sequences.get(key, -1)):
		return
	input_sequences[key] = seq
	var seat := int(players[id].seat)
	if edge:
		var queue: Array = transitions.get(seat, [])
		if queue.size() < 120:
			queue.append(clean)
		transitions[seat] = queue
	else:
		# Held buttons only change through the reliable stream.
		for button in STATE.BUTTONS:
			clean[button] = inputs.get(seat, {}).get(button, false)
		inputs[seat] = clean
	input_times[seat] = Time.get_ticks_msec()

## What the guest in [param seat] holds now (soccer.gd asks every frame).
func input_for(seat: int) -> Dictionary:
	if Time.get_ticks_msec() - int(input_times.get(seat, 0)) > 600:
		inputs.erase(seat)
		transitions.erase(seat)
		return {}
	var queue: Array = transitions.get(seat, [])
	if not queue.is_empty():
		inputs[seat] = queue.pop_front()
	return inputs.get(seat, {})


# --------------------------------------------------------------- snapshots ---
@rpc("authority", "call_remote", "unreliable", 1)
func _snapshot_piece(match_id: int, seq: int, index: int, count: int, payload: PackedByteArray) -> void:
	if hosting or match_id != generation or seq <= received_sequence or count < 1 or count > 64 or index < 0 or index >= count or payload.size() > 1000:
		return
	if not snapshot_parts.has(seq):
		snapshot_parts[seq] = {"count": count, "pieces": {}}
	var frame: Dictionary = snapshot_parts[seq]
	if int(frame.count) != count:
		return
	frame.pieces[index] = payload
	if frame.pieces.size() == count:
		var joined := PackedByteArray()
		for i in count:
			joined.append_array(frame.pieces[i])
		_snapshot(match_id, seq, joined)
	for old in snapshot_parts.keys():
		if int(old) <= received_sequence or int(old) < seq - 2:
			snapshot_parts.erase(old)

func _snapshot(match_id: int, seq: int, payload: PackedByteArray) -> void:
	if hosting or court == null or match_id != generation or seq <= received_sequence:
		return
	var decoded: Variant = bytes_to_var(payload.decompress_dynamic(256 * 1024, FileAccess.COMPRESSION_GZIP))
	if not decoded is Dictionary:
		return
	received_sequence = seq
	snapshots_received += 1
	snapshot_age = 0.0
	court.apply_snapshot(decoded)

func broadcast_event(kind: String, args: Array) -> void:
	if hosting and started:
		_event.rpc(generation, kind, args)

@rpc("authority", "call_remote", "reliable", 0)
func _event(match_id: int, kind: String, args: Array) -> void:
	if court != null and match_id == generation and kind in ["sound", "message", "goal", "trigger"]:
		court.network_event(kind, args)


# ------------------------------------------------------------------ leaving ---
func _peer_left(id: int) -> void:
	if not hosting or not players.has(id):
		return
	var seat := int(players[id].seat)
	players.erase(id)
	inputs.erase(seat)
	input_times.erase(seat)
	transitions.erase(seat)
	if court != null:
		# A bot takes over the athlete.
		court.drop_person(seat)
		if not started:
			_try_go()
	else:
		_broadcast_lobby()

func _failed(reason: String) -> void:
	started = false
	connected = false
	if peer != null: peer.close()
	if is_instance_valid(court):
		court.queue_free()
		court = null
	lobby_screen.show()
	status.text = reason
	start_button.disabled = true
	ready_button.disabled = true

func _exit_tree() -> void:
	started = false
	if peer != null: peer.close()

## Group / olympiad: no room screen, a loading screen until the match is on.
func _open_group_loading() -> void:
	lobby_screen.hide()
	GROUP_LOADING.attach(self, "futebol", func(): return started, _loading_text)

## The loading screen's line: who is in, or what went wrong.
func _loading_text() -> String:
	var text := String(status.text)
	if not (text.begins_with("Grupo online") or text.begins_with("Olimpíada") or text.begins_with("Conectando")):
		return text
	if hosting:
		return "%d de %d jogadores conectados" % [players.size(), maxi(1, (olimp.get("seats", {}) as Dictionary).size())]
	return "Conectando à partida do líder…"
