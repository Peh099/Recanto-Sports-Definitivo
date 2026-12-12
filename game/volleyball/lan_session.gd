extends Node
## Separate multiplayer root, like tennis: never takes over the legacy Net singleton.
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const GROUP_LOADING := preload("res://game/net/group_loading.gd")
const MATCH := preload("res://game/volleyball/match.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const STATE := preload("res://game/volleyball/lan_state.gd")
const PORT := 7828
const PROTOCOL := 1
const BUTTONS := ["jump", "hit", "set", "block"]
## Bytes of one snapshot piece: a compact snapshot fits one Steam/UDP packet.
const PIECE := 1180
var api := SceneMultiplayer.new()
var peer: MultiplayerPeer
var team_cards: Array[TeamCard] = []
var steam_room := false
var hosting := false
var started := false
var connected := false
var generation := 0
var local_slot := 0
var court: Node3D
var settings: Dictionary = {}
var players: Dictionary = {} # peer -> {slot, name, look, ready}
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
var commands_received := 0
var last_buttons: Array = []
var input_left := 0.0
var snapshot_left := 0.0
var connect_left := 0.0
var loading_left := 0.0
var snapshot_age := 0.0
var targets: Array = []
var ball_target := Vector3.ZERO
## Host: Caos hazard pieces as last sent (path -> [transform, visible]); only
## the changed ones go out, on a reliable channel, 15 times a second.
var _chaos_sent := {}
## Pieces that moved lately -> checks they are still sent in (_send_chaos).
var _chaos_recent := {}
## Seconds between two Caos checks, and how many checks carry a moved piece.
const CHAOS_CHECK := 0.5
const CHAOS_REPEAT := 3
var _chaos_left := 0.0
var _chaos_replay := false
## Host: the replayed hazard pieces as last sent (path -> [global transform,
## visible]), starting from the live ones the guests already show.
var _replay_sent := {}
## Guest: its own athlete moved here at once from its input (a copy of its
## body), then pulled to where the host says it was for the input it last
## processed ("acks" in the snapshot).
var _shadow: RefCounted
var _shadow_history := {}
const SHADOW_SNAP := 2.5
var lobby_screen: Control
var status: Label
var roster: VBoxContainer
var start_button: Button
var ready_button: Button
var test_input: Dictionary = {} # Integration harness, never sent as authoritative state.
## Olympiad match (game/net/olimpiada_lan.gd, design/olimpiada.md):
## {name: this computer's olympiad id; host also seats: {id: slot} of
## the people, expected: ids of the guests to wait for}. Slots are fixed,
## nobody marks Pronto, and the host starts when everyone is in (or after
## OLIMP_WAIT seconds: the missing slots are played by bots).
var olimp: Dictionary = {}
var _olimp_wait := 0.0
const OLIMP_WAIT := 45.0

func _ready() -> void:
	get_tree().set_multiplayer(api, get_path())
	api.connected_to_server.connect(_connected)
	api.connection_failed.connect(func(): _failed("Não foi possível conectar. Confira o IP e a rede/VPN."))
	api.server_disconnected.connect(func(): _failed("O anfitrião encerrou a sala."))
	api.peer_disconnected.connect(_peer_left)
	api.peer_connected.connect(_keep_snapshots)
	var options: Dictionary = GameConfig.get_meta("volleyball_lan", {})
	GameConfig.remove_meta("volleyball_lan")
	settings = GameConfig.get_meta("recanto_volleyball", {}).duplicate(true)
	settings.team_size = clampi(int(settings.get("team_size", 3)), 1, 3)
	settings.map = clampi(int(settings.get("map", 0)), 0, MATCH.TABLE.VENUES.size() - 1)
	settings.chaos = MATCH.TABLE.chaos(settings)
	if MATCH.TABLE.venue(int(settings.map)).get("beach_wind", false):
		settings.team_size = 2
	hosting = options.get("network", "host") == "host"
	olimp = options.get("olimpiada", {})
	steam_room = bool(options.get("steam", false))
	_build_ui()
	if not olimp.is_empty():
		_open_group_loading()
	var port := clampi(int(options.get("port", PORT)), 1024, 65535)
	var transport := preload("res://game/net/sport_transport.gd").open(self, options, hosting, port, int(settings.team_size) * 2 - 1, 3, 2)
	peer = transport.peer
	var error := int(transport.error)
	if hosting:
		var slot := int(olimp.seats[olimp.name]) if not olimp.is_empty() else 0
		players[1] = {"slot": slot, "name": _my_name(), "look": LOOK.local_look(), "ready": true}
		local_slot = slot
	if error != OK:
		_failed("Falha ao abrir a conexão (%d). A porta pode estar em uso." % error)
		return
	api.multiplayer_peer = peer
	connected = hosting
	_refresh_lobby()
	if hosting and not olimp.is_empty():
		_olimp_opened.call_deferred()

## Host on ENet: the snapshots (unreliable, ~1 KB at 30 a second) are not
## thrown away by ENet's throttle. Otherwise a burst of reliable Caos hazard
## pieces (~900 at the start and after each replay) raised the round trip and
## ENet dropped most snapshots for a second (tools/verificar_volei_lan.gd
## --volei-caos: continuous_snapshots / replay_sync failed 3 times in 4).
func _keep_snapshots(id: int) -> void:
	if hosting and peer is ENetMultiplayerPeer:
		var remote := (peer as ENetMultiplayerPeer).get_peer(id)
		if remote != null:
			remote.throttle_configure(5000, 2, 0)

## The name this computer plays under: its olympiad id, or the profile's.
func _my_name() -> String:
	return String(olimp.get("name", Net.local_display_name()))

## Olympiad host: the room is open, so the olympiad sends the others
## here; with nobody to wait for, the match starts now.
func _olimp_opened() -> void:
	var room := get_tree().root.get_node_or_null("OlimpiadaLan")
	if room != null:
		room.call("sport_room_open", "volei")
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
	panel.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 20, 24, VISUAL.LAVENDER))
	panel.custom_minimum_size.x = 650
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(VISUAL.label("VÔLEI ONLINE" if steam_room else "VÔLEI LAN", 40, VISUAL.CREAM, VISUAL.DISPLAY))
	if steam_room and hosting:
		box.add_child(VISUAL.label("Código Steam • %d" % Net.my_steam_id(), 18, VISUAL.MINT))
		preload("res://game/net/sport_transport.gd").add_invite_controls(box)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)
	roster = VBoxContainer.new()
	box.add_child(roster)
	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 8)
	roster.add_child(team_row)
	for team in 2:
		var card := TeamCard.new()
		card.recanto_colors = true
		card.setup(1 if team == 0 else -1)
		card.join_pressed.connect(_choose_team.bind(team))
		team_row.add_child(card)
		team_cards.append(card)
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
	status.text = "%s · %d × %d · %d conectados\n%s" % [_venue_title(),
		settings.team_size, settings.team_size, players.size(),
		("Convide jogadores e escolha um lado." if steam_room else "Compartilhe seu IP da rede/VPN. Escolha uma vaga; as outras serão bots.") if hosting else "Escolha uma vaga e marque Pronto. Aguardando o anfitrião."]
	if not connected:
		status.text = "Conectando ao vôlei LAN…"
	elif not olimp.is_empty():
		status.text = ("Grupo online" if olimp.get("group", false) else "Olimpíada") + " · %s · %d × %d\nEntrando na partida… quem não chegar joga com um bot." % [
			_venue_title(), settings.team_size, settings.team_size]
	var all_ready := true
	for player in players.values():
		all_ready = all_ready and bool(player.ready)
	start_button.disabled = not connected or not all_ready or court != null
	var mine: Dictionary = players.get(api.get_unique_id(), {}) if connected else {}
	ready_button.text = "Cancelar pronto" if mine.get("ready", false) else "Pronto"
	var size := int(settings.team_size)
	for team in 2:
		var entries: Array = []
		var available := false
		for slot in range(team * size, (team + 1) * size):
			var occupant: Dictionary = {}
			var peer_id := 0
			for id in players:
				if int(players[id].slot) == slot:
					occupant = players[id]
					peer_id = int(id)
					break
			if occupant.is_empty():
				available = true
				entries.append({"kind": "cpu", "name": "Bot"})
			else:
				entries.append({"kind": "human", "name": occupant.name,
					"cfg": {"sports_avatar": occupant.look}, "host": peer_id == 1,
					"you": peer_id == api.get_unique_id()})
		team_cards[team].set_roster(entries, size, false)
		team_cards[team].set_selected(int(mine.get("slot", -1)) / size == team and not mine.is_empty(),
			connected and court == null, "full" if not available else "")
		team_cards[team].join_button().text = "Escolher lado" if available else "Equipe cheia"

func _choose_team(team: int) -> void:
	var size := int(settings.team_size)
	for slot in range(team * size, (team + 1) * size):
		var occupied := false
		for player in players.values():
			if int(player.slot) == slot:
				occupied = true
				break
		if not occupied:
			_choose_slot(slot)
			return

func _connected() -> void:
	connected = true
	_register.rpc_id(1, PROTOCOL, _my_name(), LOOK.local_look())

@rpc("any_peer", "call_remote", "reliable", 0)
func _register(protocol: int, player_name: String, appearance: Dictionary) -> void:
	var id := api.get_remote_sender_id()
	if not hosting or players.has(id):
		return
	if protocol != PROTOCOL or court != null or players.size() >= int(settings.team_size) * 2:
		_rejected.rpc_id(id, "Sala cheia, em partida ou com versão incompatível.")
		return
	var used: Array = players.values().map(func(p): return int(p.slot))
	if not olimp.is_empty():
		# Olympiad: the slot the draw gave this person, already ready.
		var fixed := int(olimp.seats.get(player_name, -1))
		if fixed < 0 or fixed in used:
			_rejected.rpc_id(id, "Você não tem vaga nesta partida da olimpíada.")
			return
		players[id] = {"slot": fixed, "name": player_name, "look": LOOK.clean(appearance), "ready": true}
		_broadcast_lobby()
		_olimp_try_start()
		return
	# Prefer the opposing team for the first guest.
	var slot := int(settings.team_size)
	if slot in used:
		for candidate in int(settings.team_size) * 2:
			if candidate not in used:
				slot = candidate
				break
	players[id] = {"slot": slot, "name": player_name.strip_edges().left(24), "look": LOOK.clean(appearance), "ready": false}
	_broadcast_lobby()

@rpc("authority", "call_remote", "reliable", 0)
func _rejected(reason: String) -> void:
	_failed(reason)

func _broadcast_lobby() -> void:
	_lobby.rpc(settings, players)
	_refresh_lobby()

@rpc("authority", "call_remote", "reliable", 0)
func _lobby(config: Dictionary, roster_data: Dictionary) -> void:
	settings = config
	players = roster_data
	if players.has(api.get_unique_id()):
		local_slot = int(players[api.get_unique_id()].slot)
	_refresh_lobby()

func _choose_slot(slot: int) -> void:
	if not olimp.is_empty():
		return
	if hosting:
		_change_slot(1, slot)
	else:
		_slot_request.rpc_id(1, slot)

@rpc("any_peer", "call_remote", "reliable", 0)
func _slot_request(slot: int) -> void:
	if hosting:
		_change_slot(api.get_remote_sender_id(), slot)

func _change_slot(id: int, slot: int) -> void:
	if court != null or not players.has(id) or slot < 0 or slot >= int(settings.team_size) * 2:
		return
	for player in players.values():
		if int(player.slot) == slot:
			return
	players[id].slot = slot
	players[id].ready = id == 1
	local_slot = int(players[1].slot)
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

func _host_start() -> void:
	if not hosting or court != null:
		return
	for player in players.values():
		if not player.ready:
			return
	if steam_room:
		Net.mark_sport_room_started()
	generation += 1
	settings.erase("lineup")
	settings.humans = {}
	for player in players.values():
		settings.humans[int(player.slot)] = player.duplicate(true)
	_new_court(settings, local_slot)
	settings.lineup = court.seats.map(func(s): return s.name)
	loaded = {1: true}
	for id in players:
		if int(id) != 1:
			_begin.rpc_id(int(id), settings, generation, int(players[id].slot))
	loading_left = 0.0
	_try_go()

func _new_court(config: Dictionary, slot: int) -> void:
	court = MATCH.new()
	court.name = "Court"
	court.lan = self
	court.local_id = slot
	court.match_settings = config.duplicate(true)
	add_child(court)
	local_slot = slot
	if hosting:
		court.fx.network_effect.connect(func(kind: String, args: Array): broadcast_event("fx:" + kind, args))
	else:
		court.fx.logging = false
	lobby_screen.hide()

func restart_match() -> void:
	if not hosting or court == null or court.phase != court.Phase.FINISHED:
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
	targets.clear()
	last_buttons.clear()
	sequence = 0
	snapshot_sequence = 0
	received_sequence = -1
	snapshots_received = 0
	snapshot_age = 0.0
	_chaos_sent.clear()
	_chaos_recent.clear()
	_replay_sent.clear()
	_chaos_replay = false
	_shadow = null
	_shadow_history.clear()

@rpc("authority", "call_remote", "reliable", 0)
func _begin(config: Dictionary, match_id: int, slot: int) -> void:
	if court != null:
		return
	generation = match_id
	settings = config
	_new_court(config, slot)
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
			var frame := STATE.pack(court)
			var acks := {}
			for id in players:
				acks[int(players[id].slot)] = maxi(int(input_sequences.get(str(id) + "move", -1)),
					int(input_sequences.get(str(id) + "edge", -1)))
			frame.acks = acks
			var payload := var_to_bytes(frame).compress(FileAccess.COMPRESSION_GZIP)
			var count := ceili(float(payload.size()) / float(PIECE))
			for index in count:
				_snapshot_piece.rpc(generation, snapshot_sequence, index, count, payload.slice(index * PIECE, (index + 1) * PIECE))
		_send_chaos(delta)
	else:
		input_left -= delta
		if input_left <= 0.0:
			input_left = 1.0 / 60.0
			var data: Dictionary = court.capture_lan_input() if test_input.is_empty() else test_input.duplicate(true)
			if court.paused:
				data = {}
			sequence += 1
			var buttons: Array = BUTTONS.map(func(key): return bool(data.get(key, false)))
			if buttons != last_buttons:
				_input_edge.rpc_id(1, generation, sequence, data)
				last_buttons = buttons
			else:
				_receive_input.rpc_id(1, generation, sequence, data)
			_predict(data, 1.0 / 60.0)
		snapshot_age += delta
		if snapshot_age > 10.0:
			_failed("O anfitrião parou de responder.")
			return
		var weight := 1.0 - exp(-delta * 24.0)
		for i in mini(targets.size(), court.seats.size()):
			var body: RefCounted = court.seats[i].body
			body.position = body.position.lerp(targets[i], weight) if body.position.distance_to(targets[i]) < 2.0 else targets[i]
		court.ball.position = court.ball.position.lerp(ball_target, weight) if court.ball.position.distance_to(ball_target) < 3.0 else ball_target
		# The guest's own athlete stands where its input already took it.
		if _shadow != null and local_slot < court.seats.size():
			var own: RefCounted = court.seats[local_slot].body
			own.position = Vector3(_shadow.position.x, own.position.y, _shadow.position.z)

## Host: the Caos hazards play on every guest from their start event
## (broadcast_event "hazard") and animate there the same way from that
## moment, so their pieces are not streamed: a stream ~a few hundred ms old
## kept pulling the guests' smooth animation back (the Caos "lag"). Twice a
## second the pieces that moved lately go out as a check; a guest corrects
## only a piece that is clearly off twice in a row (chaos_rules.gd
## show_network_pieces). The first check only records how things are (both
## ends built the same court); a replay is paused and restored by the
## guests too (lan_state.gd), so nothing is resent after it.
func _send_chaos(delta: float) -> void:
	if court.chaos == null:
		return
	if court.replay.playing:
		_chaos_replay = true
		_send_replay_chaos(delta)
		return
	if _chaos_replay:
		_chaos_replay = false
		_replay_sent.clear()
	_chaos_left -= delta
	if _chaos_left > 0.0:
		return
	_chaos_left = CHAOS_CHECK
	var baseline := _chaos_sent.is_empty()
	var changed: Array = []
	for piece in court.chaos.network_pieces():
		var key := str(piece[0])
		var value := [piece[1], piece[2]]
		if _chaos_sent.get(key) != value:
			_chaos_sent[key] = value
			if not baseline:
				_chaos_recent[key] = CHAOS_REPEAT
		if _chaos_recent.has(key):
			changed.append(piece)
			_chaos_recent[key] = int(_chaos_recent[key]) - 1
			if int(_chaos_recent[key]) <= 0:
				_chaos_recent.erase(key)
	if not changed.is_empty():
		_chaos_pieces.rpc(generation, var_to_bytes(changed).compress(FileAccess.COMPRESSION_GZIP))

## Host, during a replay: the replayed hazard pieces that changed, reliable,
## 30 times a second (the replay frames carry none, lan_state.gd pack).
func _send_replay_chaos(delta: float) -> void:
	_chaos_left -= delta
	if _chaos_left > 0.0:
		return
	_chaos_left = 1.0 / 30.0
	var recorded: Array = (court.replay.current().get("extra", {}) as Dictionary).get("chaos", [])
	if recorded.is_empty():
		return
	if _replay_sent.is_empty():
		for piece in court.chaos.network_snapshot(court.chaos._live):
			_replay_sent[str(piece[0])] = [piece[1], piece[2]]
	var changed: Array = []
	for piece in court.chaos.network_snapshot(recorded):
		var key := str(piece[0])
		var value := [piece[1], piece[2]]
		if _replay_sent.get(key) != value:
			_replay_sent[key] = value
			changed.append(piece)
	if not changed.is_empty():
		_chaos_replay_pieces.rpc(generation, var_to_bytes(changed).compress(FileAccess.COMPRESSION_GZIP))

@rpc("authority", "call_remote", "reliable", 2)
func _chaos_replay_pieces(match_id: int, packed: PackedByteArray) -> void:
	if court == null or match_id != generation or court.chaos == null:
		return
	var pieces: Variant = bytes_to_var(packed.decompress_dynamic(4 * 1024 * 1024, FileAccess.COMPRESSION_GZIP))
	if pieces is Array:
		court.chaos.show_network_snapshot(pieces)

## Also while a guest still shows the replay's last frames: the full resend
## after a replay must not be lost.
@rpc("authority", "call_remote", "reliable", 2)
func _chaos_pieces(match_id: int, packed: PackedByteArray) -> void:
	if court == null or match_id != generation or court.chaos == null:
		return
	var pieces: Variant = bytes_to_var(packed.decompress_dynamic(4 * 1024 * 1024, FileAccess.COMPRESSION_GZIP))
	if pieces is Array:
		court.chaos.show_network_pieces(pieces)

## Guest: moves the copy of its own athlete by [param data] for [param dt]
## (the same body physics the host runs) and remembers where it got to.
func _predict(data: Dictionary, dt: float) -> void:
	if court == null or court.paused or court.replay.playing or local_slot >= court.seats.size():
		_shadow = null
		_shadow_history.clear()
		return
	var body: RefCounted = court.seats[local_slot].body
	if _shadow == null:
		_shadow = MATCH.BODY.new()
		STATE.apply_values(_shadow, STATE.values(body, STATE.cached_fields(body)), STATE.cached_fields(body))
	var clean := STATE.clean_input(data)
	var intent = MATCH.BODY.Intent.new()
	intent.move = clean.move
	intent.stick = clean.stick
	intent.sprint = clean.sprint
	intent.strafe = clean.strafe
	intent.jump_held = clean.jump
	intent.aim = clean.aim
	intent.lane = clean.stick.x
	intent.block_held = clean.block
	_shadow.step(dt, intent, float(MATCH.TUNING.get_section("atleta").gravidade))
	_shadow_history[sequence] = _shadow.position
	if _shadow_history.size() > 240:
		_shadow_history.erase(_shadow_history.keys()[0])

## Guest: a snapshot arrived. The host had its own athlete at [param server]
## after input [param ack]; the copy is moved by how far it was off then.
func _reconcile(server_body: RefCounted, ack: int) -> void:
	if _shadow == null:
		return
	var keys := STATE.cached_fields(server_body)
	var position: Vector3 = _shadow.position
	var velocity: Vector3 = _shadow.velocity
	# Everything but where it is and how it moves comes from the host.
	STATE.apply_values(_shadow, STATE.values(server_body, keys), keys)
	_shadow.position = position
	_shadow.velocity = velocity
	var then: Variant = _shadow_history.get(ack)
	for key in _shadow_history.keys():
		if int(key) <= ack:
			_shadow_history.erase(key)
	var error: Vector3 = server_body.position - (then if then is Vector3 else position)
	error.y = 0.0
	if error.length() > SHADOW_SNAP:
		_shadow.position = Vector3(server_body.position.x, _shadow.position.y, server_body.position.z)
		_shadow.velocity = server_body.velocity
		_shadow_history.clear()
	else:
		_shadow.position += error * 0.35
		for key in _shadow_history:
			_shadow_history[key] += error * 0.35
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
	# Reliable transitions have their own sequence, so an unreliable movement packet
	# arriving first cannot swallow a short press/release.
	var key := str(id) + ("edge" if edge else "move")
	if seq <= int(input_sequences.get(key, -1)):
		return
	input_sequences[key] = seq
	var slot := int(players[id].slot)
	if edge:
		var queue: Array = transitions.get(slot, [])
		if queue.size() < 120:
			queue.append(clean)
		transitions[slot] = queue
	else:
		# Held buttons are advanced only by the reliable stream.
		for button in BUTTONS:
			clean[button] = inputs.get(slot, {}).get(button, false)
		inputs[slot] = clean
	input_times[slot] = Time.get_ticks_msec()

func input_for(slot: int) -> Dictionary:
	if Time.get_ticks_msec() - int(input_times.get(slot, 0)) > 600:
		inputs.erase(slot)
		transitions.erase(slot)
		return {}
	var queue: Array = transitions.get(slot, [])
	if not queue.is_empty():
		inputs[slot] = queue.pop_front()
	return inputs.get(slot, {})

func request_command(kind: String, value := 0) -> void:
	if not started:
		return
	if hosting:
		court.apply_lan_command(local_slot, kind, value)
	else:
		_command.rpc_id(1, generation, kind, value)

@rpc("any_peer", "call_remote", "reliable", 2)
func _command(match_id: int, kind: String, value: int) -> void:
	var id := api.get_remote_sender_id()
	if hosting and started and match_id == generation and players.has(id):
		commands_received += 1
		court.apply_lan_command(int(players[id].slot), kind, value)

@rpc("authority", "call_remote", "unreliable", 1)
func _snapshot_piece(match_id: int, seq: int, index: int, count: int, payload: PackedByteArray) -> void:
	if hosting or match_id != generation or seq <= received_sequence or count < 1 or count > 256 or index < 0 or index >= count or payload.size() > PIECE:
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
	var decoded: Variant = bytes_to_var(payload.decompress_dynamic(2 * 1024 * 1024, FileAccess.COMPRESSION_GZIP))
	if not decoded is Dictionary:
		return
	received_sequence = seq
	snapshots_received += 1
	snapshot_age = 0.0
	var previous_positions: Array = court.seats.map(func(s): return s.body.position)
	var previous_ball: Vector3 = court.ball.position
	STATE.apply(court, decoded)
	if local_slot < court.seats.size():
		_reconcile(court.seats[local_slot].body, int((decoded.get("acks", {}) as Dictionary).get(local_slot, -1)))
	targets = court.seats.map(func(s): return s.body.position)
	ball_target = court.ball.position
	if snapshots_received > 1 and not court.replay.playing:
		for i in court.seats.size():
			court.seats[i].body.position = previous_positions[i]
		court.ball.position = previous_ball

func broadcast_event(kind: String, args: Array) -> void:
	if hosting and started:
		_event.rpc(generation, kind, args)

@rpc("authority", "call_remote", "reliable", 0)
func _event(match_id: int, kind: String, args: Array) -> void:
	if court == null or match_id != generation:
		return
	if kind in ["point", "banner", "land_marker", "combo", "contact_sound", "whistle", "callout"]:
		if kind == "callout":
			court.view.callout(court.seat_by_id(int(args[0])), int(args[1]))
		else:
			court.view.callv(kind, args)
	elif kind.begins_with("fx:"):
		var effect := kind.trim_prefix("fx:")
		if effect in ["ring", "marker", "burst", "big_spike", "impact", "floor_gust", "speed_lines", "shake"]:
			court.fx.callv(effect, args)
		elif effect == "spawn" and args[0] == "res://game/volleyball/venues/chaos_super_impact.gd":
			court.fx.spawn(load(args[0]), args[1])
	elif kind == "hazard" and court.chaos != null:
		court.chaos.show_network_event(args)

func _peer_left(id: int) -> void:
	if not hosting or not players.has(id):
		return
	var slot := int(players[id].slot)
	players.erase(id)
	inputs.erase(slot)
	input_times.erase(slot)
	transitions.erase(slot)
	if court != null:
		var seat = court.seat_by_id(slot)
		seat.controller = "bot"
		seat.name = MATCH.CATALOG.BOTS.keys()[slot % MATCH.CATALOG.BOTS.size()]
		seat.traits = MATCH.CATALOG.BOTS[seat.name]
		seat.body.is_bot = true
		seat.intent = MATCH.BODY.Intent.new()
		seat.holding_hit = false
		seat.holding_set = false
		seat.pending.clear()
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

## The venue's title, with " · Caos" when the room plays the Modo Caos.
func _venue_title() -> String:
	return String(MATCH.TABLE.venue(int(settings.get("map", 0))).title) + (" · Caos" if MATCH.TABLE.chaos(settings) else "")

## Group / olympiad: no room screen, a loading screen until the match is on.
func _open_group_loading() -> void:
	lobby_screen.hide()
	GROUP_LOADING.attach(self, "volei", func(): return started, _loading_text)

## The loading screen's line: who is in, or what went wrong.
func _loading_text() -> String:
	var text := String(status.text)
	if not (text.begins_with("Grupo online") or text.begins_with("Olimpíada") or text.begins_with("Conectando")):
		return text
	if hosting:
		return "%d de %d jogadores conectados" % [players.size(), maxi(1, (olimp.get("seats", {}) as Dictionary).size())]
	return "Conectando à partida do líder…"
