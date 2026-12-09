extends Node
## Golfe on LAN (game/golf/LAN.md): a room hosted by one player, the others
## joining by IP. Lobby with seats and Pronto, then the host plays the round
## (golfe.gd) and sends its state (estado_lan_golfe.gd) ~20 times a second;
## guests send their stick and presses. Own multiplayer root, like futebol,
## vôlei and tênis: never the Net singleton.
##
## GameConfig meta "golfe_lan": {network: "host"|"join", address, port}; the
## host's round comes from "golfe_settings" (golfe.gd normalize()): its holes
## and as many seats as golfers (you + rivals); seats nobody takes are the
## host's friend bots.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const GROUP_LOADING := preload("res://game/net/group_loading.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const FRIENDS := preload("res://game/core/bots_amigos.gd")
const STATE := preload("res://game/golf/estado_lan_golfe.gd")
const GOLF_SCENE := preload("res://game/golf/golfe.tscn")
const GOLF := preload("res://game/golf/golfe.gd")
const VERSUS := preload("res://game/ui/recanto/versus_intro.gd")
const PORT := 7830
const PROTOCOL := 1
const SNAPSHOT_RATE := 20.0

var api := SceneMultiplayer.new()
var peer: MultiplayerPeer
var steam_room := false
var hosting := false
var started := false
var connected := false
var generation := 0
var local_seat := 0
var course: Node3D
var settings: Dictionary = {}
var players: Dictionary = {} # peer -> {seat, name, look, ready}
var loaded: Dictionary = {}
var inputs: Dictionary = {}
var input_times: Dictionary = {}
var sequence := 0
var snapshot_sequence := 0
var received_sequence := -1
var snapshots_received := 0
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
var _leave_button: Button
## Integration harness (tools/verificar_golfe_lan.gd): replaces the stick.
var test_input: Dictionary = {}
## Olympiad round (game/net/olimpiada_lan.gd, design/olimpiada.md):
## {name: this computer's olympiad id; host also seats: {id: seat} of
## every participant, expected: ids of the guests to wait for}. Seats are
## fixed, nobody marks Pronto, and the host starts when everyone is in (or
## after OLIMP_WAIT seconds: the missing golfers are played by bots).
var olimp: Dictionary = {}
var _olimp_wait := 0.0
const OLIMP_WAIT := 45.0

func _ready() -> void:
	get_tree().set_multiplayer(api, get_path())
	api.connected_to_server.connect(_connected)
	api.connection_failed.connect(func(): _failed("Não foi possível conectar. Confira o IP e a rede/VPN."))
	api.server_disconnected.connect(func(): _failed("O anfitrião encerrou a sala."))
	api.peer_disconnected.connect(_peer_left)
	var options: Dictionary = GameConfig.get_meta("golfe_lan", {})
	GameConfig.remove_meta("golfe_lan")
	settings = GOLF.normalize(GameConfig.get_meta("golfe_settings", {}))
	hosting = options.get("network", "host") == "host"
	olimp = options.get("olimpiada", {})
	steam_room = bool(options.get("steam", false))
	_build_ui()
	if not olimp.is_empty():
		_open_group_loading()
	var port := clampi(int(options.get("port", PORT)), 1024, 65535)
	var transport := preload("res://game/net/sport_transport.gd").open(self, options, hosting, port, seat_count() - 1, 3, 4)
	peer = transport.peer
	var error := int(transport.error)
	if hosting:
		var seat := int(olimp.seats[olimp.name]) if not olimp.is_empty() else 0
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

## Olympiad id of the golfer in [param seat] ("" outside a olympiad):
## a missing person's seat keeps their id while a bot plays it.
func olimp_id_of(seat: int) -> String:
	for id in olimp.get("seats", {}):
		if int(olimp.seats[id]) == seat:
			return String(id)
	return ""

## Olympiad host: the room is open, so the olympiad sends the others
## here; with nobody to wait for, the round starts now.
func _olimp_opened() -> void:
	var room := get_tree().root.get_node_or_null("OlimpiadaLan")
	if room != null:
		room.call("sport_room_open", "golfe")
	_olimp_try_start()

## Olympiad host: starts once every expected guest is in.
func _olimp_try_start() -> void:
	if not hosting or olimp.is_empty() or course != null:
		return
	var inside: Array = players.values().map(func(p): return String(p.name))
	for id in olimp.get("expected", []):
		if String(id) not in inside:
			return
	_host_start()

func is_host() -> bool:
	return hosting

## Golfers in the round: the host and its rivals' seats.
func seat_count() -> int:
	return (settings.rivals as Array).size() + 1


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
	panel.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 20, 24, GOLF.GOLF_GREEN))
	panel.custom_minimum_size.x = 620
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(VISUAL.label("GOLFE ONLINE" if steam_room else "GOLFE LAN", 40, VISUAL.CREAM, VISUAL.DISPLAY))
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
	var holes := mini(int(settings.holes), (GOLF.COURSE.COURSES[int(settings.course)].holes as Array).size())
	status.text = "%s · %s · %d conectados\n%s" % [GOLF.COURSE.course_name(int(settings.course)), "1 buraco" if holes == 1 else "%d buracos" % holes, players.size(),
		"Compartilhe seu IP da rede/VPN (porta UDP %d). Vagas livres ficam com amigos bots." % PORT if hosting
		else "Escolha uma vaga e marque Pronto. Aguardando o anfitrião."]
	if not connected:
		status.text = "Conectando ao golfe LAN…"
	elif not olimp.is_empty():
		status.text = ("Grupo online" if olimp.get("group", false) else "Olimpíada") + " · %s\nEntrando na partida… quem não chegar joga com um bot." % GOLF.COURSE.course_name(int(settings.course))
	var all_ready := true
	for player in players.values():
		all_ready = all_ready and bool(player.ready)
	start_button.disabled = not connected or not all_ready or course != null
	var mine: Dictionary = players.get(api.get_unique_id(), {}) if connected else {}
	ready_button.text = "Cancelar pronto" if mine.get("ready", false) else "Pronto"
	for seat in seat_count():
		var occupant: Dictionary = {}
		for player in players.values():
			if int(player.seat) == seat:
				occupant = player
		var bot := String(settings.rivals[seat - 1]) if seat > 0 else GOLF.RANDOM
		var title := "Golfista %d: %s" % [seat + 1,
			("Bot (%s)" % bot) if occupant.is_empty() else String(occupant.name) + (" ✓" if occupant.ready else " · aguardando")]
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
	if protocol != PROTOCOL or course != null or players.size() >= seat_count():
		_rejected.rpc_id(id, "Sala cheia, em partida ou com versão incompatível.")
		return
	var used: Array = players.values().map(func(p): return int(p.seat))
	if not olimp.is_empty():
		# Olympiad: the seat the draw gave this person, already ready.
		var fixed := int(olimp.seats.get(player_name, -1))
		if fixed < 0 or fixed in used:
			_rejected.rpc_id(id, "Você não tem vaga nesta rodada da olimpíada.")
			return
		players[id] = {"seat": fixed, "name": player_name, "look": LOOK.clean(appearance), "ready": true}
		_broadcast_lobby()
		_olimp_try_start()
		return
	var seat := 0
	for candidate in seat_count():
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
	settings = GOLF.normalize(config)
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
	if course != null or not players.has(id) or seat < 0 or seat >= seat_count():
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
	if hosting and course == null and players.has(id):
		players[id].ready = not players[id].ready
		_broadcast_lobby()


# ------------------------------------------------------------------- round ---
## The round every computer builds the same: {holes, lineup (a name per
## seat: the people's, or the bot drawn for it), people {seat: {name, look}}}.
static func round_config(config: Dictionary, people: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var rivals: Array = config.rivals
	var count := rivals.size() + 1
	var lineup: Array = []
	var taken: Array = []
	for seat in count:
		var wanted := String(rivals[seat - 1]) if seat > 0 else GOLF.RANDOM
		if people.has(seat):
			lineup.append(String(people[seat].name))
		elif FRIENDS.is_friend(wanted) and wanted not in taken:
			lineup.append(wanted)
		else:
			lineup.append("")
		taken.append(lineup[seat])
	# "Aleatório" (and a repeated friend) draws someone not playing yet.
	for seat in count:
		if String(lineup[seat]).is_empty():
			var free: Array = FRIENDS.STYLES.keys().filter(func(n): return n not in lineup)
			lineup[seat] = String(free[rng.randi() % free.size()]) if not free.is_empty() else "Samuel"
	return {"holes": int(config.holes), "course": int(config.get("course", 0)), "chaos": bool(config.get("chaos", false)), "race": bool(config.get("race", false)),
		"lineup": lineup, "people": people}

func _host_start() -> void:
	if not hosting or course != null:
		return
	for player in players.values():
		if not player.ready:
			return
	if steam_room:
		Net.mark_sport_room_started()
	generation += 1
	var people := {}
	for player in players.values():
		people[int(player.seat)] = {"name": player.name, "look": player.look}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var config := round_config(settings, people, rng)
	_new_course(config, int(players[1].seat))
	loaded = {1: true}
	for id in players:
		if int(id) != 1:
			_begin.rpc_id(int(id), config, generation, int(players[id].seat))
	loading_left = 0.0
	_try_go()

func _new_course(config: Dictionary, seat: int) -> void:
	course = GOLF_SCENE.instantiate()
	course.name = "Campo"
	course.lan = self
	course.local_seat = seat
	course.preset_settings = config.duplicate(true)
	add_child(course)
	local_seat = seat
	lobby_screen.hide()

## "Jogar de novo" on the host's result screen: same people, new round.
func restart_match() -> void:
	if not hosting or course == null or course.state != "fim":
		return
	_reset_match.rpc(generation)
	_clear_course()
	_host_start()

@rpc("authority", "call_remote", "reliable", 0)
func _reset_match(match_id: int) -> void:
	if match_id == generation:
		_clear_course()

func _clear_course() -> void:
	started = false
	if is_instance_valid(course):
		remove_child(course)
		course.queue_free()
	course = null
	inputs.clear()
	input_times.clear()
	loaded.clear()
	sequence = 0
	snapshot_sequence = 0
	received_sequence = -1
	snapshots_received = 0
	snapshot_age = 0.0

@rpc("authority", "call_remote", "reliable", 0)
func _begin(config: Dictionary, match_id: int, seat: int) -> void:
	if course != null:
		return
	generation = match_id
	_new_course(config, seat)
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
	_present()

@rpc("authority", "call_remote", "reliable", 0)
func _go(match_id: int) -> void:
	if match_id == generation and course != null:
		started = true
		_present()

func _present() -> void:
	if DisplayServer.get_name() != "headless":
		course._present_match()

func _process(delta: float) -> void:
	if not connected:
		connect_left += delta
		if connect_left > 12.0 and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
			_failed("Tempo de conexão esgotado. Confira o IP e a rede/VPN.")
		return
	if course == null:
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
			snapshot_left = 1.0 / SNAPSHOT_RATE
			snapshot_sequence += 1
			var payload := var_to_bytes(STATE.pack(course)).compress(FileAccess.COMPRESSION_GZIP)
			_snapshot.rpc(generation, snapshot_sequence, payload)
	else:
		input_left -= delta
		if input_left <= 0.0:
			input_left = 1.0 / SNAPSHOT_RATE
			sequence += 1
			_receive_input.rpc_id(1, generation, sequence, _held_now())
		snapshot_age += delta
		if snapshot_age > 10.0:
			_failed("O anfitrião parou de responder.")

## This guest's stick, only while it is their turn (and not paused).
func _held_now() -> Dictionary:
	if not test_input.is_empty():
		return test_input.duplicate()
	var mine: bool = course.current == local_seat and not course.pause_menu.call("is_open") and not course.viewing
	return {"axis": course.KEYS.move("golfe") if mine else Vector2.ZERO}


# ------------------------------------------------------------------ inputs ---
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _receive_input(match_id: int, seq: int, data: Dictionary) -> void:
	var id := api.get_remote_sender_id()
	if not hosting or not started or match_id != generation or not players.has(id):
		return
	if seq <= int(players[id].get("sequence", -1)):
		return
	players[id]["sequence"] = seq
	var seat := int(players[id].seat)
	inputs[seat] = STATE.clean_input(data)
	input_times[seat] = Time.get_ticks_msec()

## A guest's press (golfe.gd local_press), with the meter as its screen
## showed it: sent reliably, in order.
func send_press(command: String, seen_mark: float) -> void:
	if not hosting and started and command in STATE.PRESSES:
		_press.rpc_id(1, generation, command, seen_mark)

@rpc("any_peer", "call_remote", "reliable", 2)
func _press(match_id: int, command: String, seen_mark: float) -> void:
	var id := api.get_remote_sender_id()
	if hosting and started and match_id == generation and players.has(id) and command in STATE.PRESSES:
		course.remote_press(int(players[id].seat), command, seen_mark if is_finite(seen_mark) else NAN)

## What the guest in [param seat] holds now (golfe.gd asks every frame).
func input_for(seat: int) -> Dictionary:
	if Time.get_ticks_msec() - int(input_times.get(seat, 0)) > 600:
		inputs.erase(seat)
		return {}
	return inputs.get(seat, {})


# ------------------------------------------------------------------- state ---
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snapshot(match_id: int, seq: int, payload: PackedByteArray) -> void:
	if hosting or course == null or match_id != generation or seq <= received_sequence or payload.size() > 16384:
		return
	var decoded: Variant = bytes_to_var(payload.decompress_dynamic(64 * 1024, FileAccess.COMPRESSION_GZIP))
	if not decoded is Dictionary:
		return
	received_sequence = seq
	snapshots_received += 1
	snapshot_age = 0.0
	STATE.apply(course, decoded)

func broadcast_event(kind: String, args: Array) -> void:
	if hosting and started:
		_event.rpc(generation, kind, args)

@rpc("authority", "call_remote", "reliable", 0)
func _event(match_id: int, kind: String, args: Array) -> void:
	if course != null and match_id == generation and ((kind in ["sound", "message", "terreno"] and args.size() == 3) or (kind == "terremoto" and args.size() == 1)):
		course.network_event(kind, args)


# ------------------------------------------------------------------ leaving ---
func _peer_left(id: int) -> void:
	if not hosting or not players.has(id):
		return
	var seat := int(players[id].seat)
	players.erase(id)
	inputs.erase(seat)
	input_times.erase(seat)
	if course != null:
		course.drop_person(seat)
		if not started:
			_try_go()
	else:
		_broadcast_lobby()

func _failed(reason: String) -> void:
	started = false
	connected = false
	if peer != null: peer.close()
	if is_instance_valid(course):
		course.queue_free()
		course = null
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
	GROUP_LOADING.attach(self, "golfe", func(): return started, _loading_text)

## The loading screen's line: who is in, or what went wrong.
func _loading_text() -> String:
	var text := String(status.text)
	if not (text.begins_with("Grupo online") or text.begins_with("Olimpíada") or text.begins_with("Conectando")):
		return text
	if hosting:
		return "%d de %d jogadores conectados" % [players.size(), maxi(1, (olimp.get("seats", {}) as Dictionary).size())]
	return "Conectando à partida do líder…"
