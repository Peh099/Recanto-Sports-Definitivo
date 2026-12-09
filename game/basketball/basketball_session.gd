extends Node

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const GROUP_LOADING := preload("res://game/net/group_loading.gd")
const PORT := 7826
var peer: MultiplayerPeer
var seats: Dictionary = {}
var peer_looks: Dictionary = {}
const COURT_SCRIPT = preload("res://game/basketball/basketball.gd")
var inputs: Dictionary = {}
var local_slot: int = 0
var hosting := false
var court: Node
var _court_loading := false
var settings: Dictionary
var status: Label
var format_picker: OptionButton
var duration_picker: OptionButton
## Normal or Caos (design/gdd/basquete-caos.md, fase 3), chosen by the host.
var mode_picker: OptionButton
var lobby: LobbyPanel
const ARENAS := ["basketball_2v2", "basketball_jungle", "basketball_space"]
var lobby_screen: Control
var backdrop: TextureRect
var result_label: Label
var generation := 0
var player_names: Dictionary = {}
const BOT_NAMES = preload("res://game/basketball/basketball.gd").BOT_NAMES
var sync_left := 0.0
## True while a match is on the court (tools/verificar_olimpiada_lan.gd).
var started := false
## Olympiad match (game/net/olimpiada_lan.gd, design/olimpiada.md):
## {name: this computer's olympiad id; host also seats: {id: slot} of
## the people, expected: ids of the guests to wait for}. A guest's slot is
## given when its name arrives ("identity"); the host starts when everyone is
## in (or after OLIMP_WAIT seconds: the missing slots are played by bots). Who
## comes back during the match goes straight onto the court.
var olimp: Dictionary = {}
var _olimp_waiting: Dictionary = {}
var _olimp_wait := 0.0
const OLIMP_WAIT := 45.0

func _ready() -> void:
	settings = GameConfig.get_meta("basketball_settings", {})
	hosting = settings.get("network", "") == "host"
	olimp = settings.get("olimpiada", {})
	var layer := CanvasLayer.new()
	add_child(layer)
	lobby_screen = Control.new()
	lobby_screen.theme = VISUAL.build()
	layer.add_child(lobby_screen)
	lobby_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = TextureRect.new()
	lobby_screen.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.modulate = Color(0.62, 0.67, 0.76)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lobby_screen.add_child(center)
	var frame := PanelContainer.new()
	center.add_child(frame)
	var panel := VISUAL.surface(VISUAL.NIGHT, 24, 18, VISUAL.CORAL)
	panel.set_content_margin_all(18)
	frame.add_theme_stylebox_override("panel", panel)
	UiBackdrop.doodles(frame, Color(1, 1, 1, 0.04))
	var card := PanelContainer.new()
	var card_style := VISUAL.surface(VISUAL.PANEL, 16, 16)
	card_style.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", card_style)
	frame.add_child(card)
	var content := VBoxContainer.new()
	card.add_child(content)
	status = Label.new()
	UiStyle.style_label(status, "small")
	content.add_child(status)
	if hosting and bool(settings.get("steam", false)):
		content.add_child(VISUAL.label("Código Steam • %d" % Net.my_steam_id(), 18, VISUAL.MINT))
		preload("res://game/net/sport_transport.gd").add_invite_controls(content)
	format_picker = OptionButton.new()
	for title in ["1 × 1", "2 × 2", "3 × 3"]:
		format_picker.add_item(title)
	format_picker.select(clampi(int(settings.get("size", 2)), 1, 3) - 1)
	format_picker.visible = hosting and olimp.is_empty()
	format_picker.item_selected.connect(_change_format)
	content.add_child(format_picker)
	duration_picker = OptionButton.new()
	for title in ["11 pontos", "3 minutos", "5 minutos", "10 minutos"]:
		duration_picker.add_item(title)
	duration_picker.select(maxi(0, [0, 180, 300, 600].find(int(settings.get("duration", 0)))))
	duration_picker.visible = hosting and olimp.is_empty()
	duration_picker.item_selected.connect(func(index: int): settings["duration"] = [0, 180, 300, 600][index])
	content.add_child(duration_picker)
	mode_picker = OptionButton.new()
	for title in ["Modo: Normal", "Modo: Caos"]:
		mode_picker.add_item(title)
	mode_picker.select(1 if settings.get("chaos", false) is bool and bool(settings.get("chaos", false)) else 0)
	mode_picker.visible = hosting and olimp.is_empty()
	mode_picker.tooltip_text = "Caos: especiais (Z / R), cartas e eventos da quadra. O anfitrião decide tudo."
	mode_picker.item_selected.connect(func(index: int): settings["chaos"] = index == 1)
	content.add_child(mode_picker)
	result_label = Label.new()
	result_label.hide()
	content.add_child(result_label)
	lobby = LobbyPanel.new()
	content.add_child(lobby)
	for team in [lobby.home, lobby.away]:
		team.recanto_colors = true
		team.setup(team.side)
	lobby.start_btn.text = "Iniciar partida"
	lobby.back_btn.text = "Voltar"
	VISUAL.button(lobby.start_btn, "primary")
	VISUAL.button(lobby.back_btn)
	lobby._title.add_theme_color_override("font_color", VISUAL.CREAM)
	lobby.back_pressed.connect(func(): GameConfig.goto_scene("res://game/ui/menu.tscn"))
	lobby.start_pressed.connect(_host_start)
	lobby.stage_changed.connect(_change_stage)
	lobby.cpu_pressed.connect(_choose_bot)
	lobby.cpu_reroll.connect(_cycle_bot)
	lobby.human_pressed.connect(_switch_guest)
	lobby.side_pressed.connect(_pick_my_side)
	_set_preview(String(settings.get("scene", "")))
	_rebuild_roster()
	status.text = "Conectando ao basquete LAN…  •  Esc para voltar"
	var transport := preload("res://game/net/sport_transport.gd").open(self, settings, hosting, PORT, 5, 0, 5)
	peer = transport.peer
	var result := int(transport.error)
	if result != OK:
		lobby.start_btn.hide()
		status.text = "Falha na conexão (%d). Esc para voltar." % result
		if not olimp.is_empty():
			_open_group_loading()
		return
	if hosting:
		player_names[0] = String(olimp.get("name", Net.local_display_name()))
		peer.peer_connected.connect(_assign_peer)
		peer.peer_disconnected.connect(_drop_peer)
		if result == OK:
			_update_lobby()
			if not olimp.is_empty():
				_olimp_opened.call_deferred()
	else:
		peer.peer_connected.connect(_announce_identity)
	if not olimp.is_empty():
		_open_group_loading()

## Group / olympiad: no room screen, a loading screen until the match is on.
func _open_group_loading() -> void:
	lobby_screen.hide()
	GROUP_LOADING.attach(self, "basquete", func(): return started, _loading_text)

## The loading screen's line: who is in, or what went wrong.
func _loading_text() -> String:
	var text := status.text
	if not (text.begins_with("Sala LAN") or text.begins_with("Conectando")):
		return text
	if hosting:
		return "%d de %d jogadores conectados" % [player_names.size(), maxi(1, (olimp.get("seats", {}) as Dictionary).size())]
	return "Conectando à partida do líder…"

## Olympiad host: the room is open, so the olympiad sends the others
## here; with nobody to wait for, the match starts now.
func _olimp_opened() -> void:
	var room := get_tree().root.get_node_or_null("OlimpiadaLan")
	if room != null:
		room.call("sport_room_open", "basquete")
	_olimp_try_start()

## Olympiad host: starts once every expected guest is in.
func _olimp_try_start() -> void:
	if not hosting or olimp.is_empty() or court != null or _court_loading or started:
		return
	var inside: Array = player_names.values().map(func(n): return String(n))
	for id in olimp.get("expected", []):
		if String(id) not in inside:
			return
	_host_start()

## Olympiad host: the slot the draw gave [param name], for peer [param id].
func _olimp_seat(id: int, name: String) -> void:
	_olimp_waiting.erase(id)
	var slot := int(olimp.seats.get(name, -1))
	if slot <= 0 or player_names.has(slot):
		_send(id, {"k": "full"}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
		return
	seats[id] = slot
	player_names[slot] = name
	if court == null:
		_update_lobby()
		_olimp_try_start()
	else:
		_send_start(id, slot)
		_sync_names()

func _start_court() -> bool:
	if _court_loading:
		return false
	_court_loading = true
	var cover := preload("res://game/ui/recanto/sports_showcase.gd").new()
	add_child(cover)
	var path: String = settings.get("scene", "res://game/basketball/basketball.tscn")
	var scene: PackedScene = await cover.load_destination(path)
	if scene == null:
		status.text = "Falha ao carregar a quadra."
		await cover.fade_out()
		cover.queue_free()
		_court_loading = false
		return false
	court = scene.instantiate()
	court.session = self
	court.match_settings = settings
	add_child(court)
	court.set_lan_names(player_names)
	started = true
	lobby_screen.hide()
	cover.show_progress(1.0)
	_reveal_court(cover)
	_court_loading = false
	return true


func _reveal_court(cover: CanvasLayer) -> void:
	await cover.fade_out()
	cover.queue_free()


func _set_preview(scene: String) -> void:
	var kind := scene.get_file().get_basename()
	if kind not in ["jungle", "space", "basketball"]:
		kind = "basketball"
	backdrop.texture = load("res://game/basketball/previews/%s.jpg" % kind) as Texture2D

func _update_lobby() -> void:
	var capacity: int = settings.get("home", 1) + settings.get("away", 1)
	status.text = "Sala LAN de basquete  ·  %d / %d conectados" % [seats.size() + 1, capacity]
	_rebuild_roster()
	var looks := {0: COURT_SCRIPT.profile_look()}
	for id in seats:
		looks[seats[id]] = peer_looks.get(id, {})
	for id in seats:
		_send(id, {"k": "waiting", "count": seats.size() + 1, "capacity": capacity, "slot": seats[id],
			"scene": settings.get("scene", ""), "size": settings.get("size", 2),
			"teams": settings.get("teams", []), "names": player_names, "bots": settings.bots, "looks": looks}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func _rebuild_roster() -> void:
	var size: int = settings.get("size", 2)
	var bots: Array = settings.get("bots", []).duplicate()
	while bots.size() < size * 2:
		bots.append("Automático")
	settings["bots"] = bots
	var entries := [[], []]
	for slot in range(size * 2):
		var team := _slot_team(slot)
		var cfg := GameConfig.bot_character(team, slot)
		var human := player_names.has(slot)
		var look: Dictionary = {}
		if human:
			look = settings.get("lobby_looks", {}).get(slot, {})
			if slot == local_slot:
				look = COURT_SCRIPT.profile_look()
			elif hosting:
				look = peer_looks.get(seats.find_key(slot), {})
			if look.get("cfg") is Dictionary:
				cfg = CharacterConfig.from_dict(look.cfg)
		else:
			COURT_SCRIPT.FRIEND_SKINS.apply(cfg, String(bots[slot]))
		entries[team].append({"kind": "human" if human else "cpu", "id": str(slot),
			"name": player_names.get(slot, bots[slot]), "you": slot == local_slot,
			"host": slot == 0, "cfg": cfg.to_dict()})
		if human and look.get("avatar") is Dictionary:
			entries[team][-1].cfg["sports_avatar"] = look.avatar
	var stage_id: String = ARENAS[0]
	for id in ARENAS:
		if Stage.info(id).venue == settings.get("scene", ""):
			stage_id = id
	# Olympiad: the draw made the teams; the match starts by itself.
	var open := olimp.is_empty()
	lobby.apply({"title": "Basquete LAN" if open else ("Basquete · Grupo online" if olimp.get("group", false) else "Basquete · Olimpíada"), "stage_ids": ARENAS, "stage": stage_id,
		"size": size, "home": entries[0], "away": entries[1],
		"my_side": 1 if _slot_team(local_slot) == 0 else -1, "side_editable": open,
		"editable": hosting and open, "can_start": hosting and open,
		"hint": "Aguardando o anfitrião iniciar…" if open else "Aguardando os jogadores entrarem; quem não chegar joga com um bot."})
	lobby.rules.hide()
	format_picker.disabled = not seats.is_empty()

func _change_format(index: int) -> void:
	if not hosting or not seats.is_empty():
		return
	var old_size := int(settings.get("size", 2))
	var old_bots: Array = settings.bots
	var size := index + 1
	var bots: Array = []
	for team in range(2):
		for slot in range(size):
			bots.append(old_bots[team * old_size + slot] if slot < old_size else "Automático")
	settings["size"] = size
	settings.erase("teams")
	settings["home"] = size
	settings["away"] = size
	settings["bots"] = bots
	_update_lobby()

func _change_stage(id: String) -> void:
	if hosting and id in ARENAS:
		settings["scene"] = Stage.info(id).venue
		_set_preview(settings.scene)
		_update_lobby()

func _choose_bot(id: String) -> void:
	if not hosting:
		return
	var slot := id.to_int()
	var popup := PopupMenu.new()
	lobby.add_child(popup)
	for bot in BOT_NAMES:
		popup.add_item(bot)
	popup.add_item("Trocar de time")
	popup.index_pressed.connect(func(index: int):
		if index == BOT_NAMES.size():
			var teams: Array = []
			for seat in int(settings.size) * 2:
				teams.append(_slot_team(seat))
			for other in teams.size():
				if teams[other] != teams[slot] and not player_names.has(other):
					var prior: int = teams[other]
					teams[other] = teams[slot]
					teams[slot] = prior
					break
			settings["teams"] = teams
		else:
			settings.bots[slot] = BOT_NAMES[index]
		_update_lobby())
	popup.popup_hide.connect(popup.queue_free)
	popup.position = Vector2i(DisplayServer.mouse_get_position())
	popup.popup()

func _cycle_bot(id: String) -> void:
	if not hosting:
		return
	var slot := id.to_int()
	settings.bots[slot] = BOT_NAMES[(BOT_NAMES.find(settings.bots[slot]) + 1) % BOT_NAMES.size()]
	_update_lobby()

func _slot_team(slot: int) -> int:
	var teams: Array = settings.get("teams", [])
	return int(teams[slot]) if slot < teams.size() else (0 if slot < int(settings.get("size", 2)) else 1)

func _pick_my_side(side: int) -> void:
	if side == 0:
		return
	var team := 0 if side == 1 else 1
	if hosting:
		_move_guest(team, 1)
	else:
		_send(1, {"k": "team", "team": team}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func _switch_guest(id: String) -> void:
	var slot := id.to_int()
	if not hosting:
		if slot == local_slot:
			_pick_my_side(-1 if _slot_team(slot) == 0 else 1)
		return
	var peer_id: Variant = 1 if slot == 0 else seats.find_key(slot)
	if peer_id != null:
		_move_guest(1 - _slot_team(slot), int(peer_id))

func _move_guest(team: int, id: int) -> void:
	if court != null or (id != 1 and not seats.has(id)) or team not in [0, 1]:
		return
	var slot: int = 0 if id == 1 else seats[id]
	if _slot_team(slot) == team:
		return
	var count := int(settings.get("size", 2)) * 2
	var teams: Array = []
	for index in count:
		teams.append(_slot_team(index))
	var swap := -1
	for other in count:
		if teams[other] == team and other != slot:
			if swap < 0 or not player_names.has(other):
				swap = other
	if swap >= 0:
		teams[swap] = teams[slot]
		teams[slot] = team
		settings["teams"] = teams
		_update_lobby()

func _return_to_lobby(final_score: Array) -> void:
	started = false
	remove_child(court)
	court.queue_free()
	court = null
	inputs.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	result_label.text = "%s VENCEU!   %02d × %02d" % ["CASA" if final_score[0] > final_score[1] else "VISITANTE", final_score[0], final_score[1]]
	UiStyle.style_label(result_label, "title", Color("#ffdd62"))
	result_label.add_theme_font_size_override("font_size", 30)
	result_label.show()
	lobby_screen.show()
	if hosting:
		_update_lobby()
	else:
		status.text = "Sala LAN de basquete\nAguardando o anfitrião iniciar novamente…"

## "Jogar de novo" on the host's end screen (fim_de_partida.gd): everyone back
## to the room's lobby with the same teams, where the host starts again.
func rematch() -> void:
	if not hosting or court == null:
		return
	var final_score: Array = court.score.duplicate()
	for id in seats:
		_send(id, {"k": "end", "score": final_score, "round": generation}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	_return_to_lobby(final_score)

func _host_start() -> void:
	if not hosting or court != null or _court_loading:
		return
	generation += 1
	if not await _start_court():
		return
	if bool(settings.get("steam", false)):
		Net.mark_sport_room_started()
	for id in seats:
		_send_start(id, seats[id])

func _send_start(id: int, slot: int) -> void:
	var config := settings.duplicate()
	config["looks"] = court.lan_looks
	_send(id, {"k": "start", "config": config, "slot": slot, "round": generation, "names": player_names}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func _assign_peer(id: int) -> void:
	if not olimp.is_empty():
		# Olympiad: the slot comes with the name (see "identity").
		_olimp_waiting[id] = true
		return
	var size: int = settings.get("size", 2)
	var chosen := -1
	var capacity: int = settings.get("home", 1) + settings.get("away", 1)
	if seats.size() + 1 >= capacity:
		_send(id, {"k": "full"}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
		return
	for team in range(2):
		var humans: int = settings.get("home", 1) if team == 0 else settings.get("away", 1)
		for offset in range(humans):
			var slot := team * size + offset
			if slot != 0 and not seats.values().has(slot):
				chosen = slot
				break
		if chosen >= 0:
			break
	if chosen < 0:
		for slot in range(1, size * 2):
			if not player_names.has(slot):
				chosen = slot
				break
	if chosen < 0:
		_send(id, {"k": "full"}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
		return
	seats[id] = chosen
	player_names[chosen] = "Convidado %d" % (chosen + 1)
	if court == null:
		_update_lobby()
	else:
		_send_start(id, chosen)
		_sync_names()

func _drop_peer(id: int) -> void:
	_olimp_waiting.erase(id)
	if seats.has(id):
		inputs.erase(seats[id])
		if court != null and court._riding_vine(seats[id]):
			court._release_vine(seats[id])
		player_names.erase(seats[id])
		seats.erase(id)
		peer_looks.erase(id)
		if court == null:
			_update_lobby()
		else:
			_sync_names()

func _announce_identity(id: int) -> void:
	if id == 1:
		_send(1, {"k": "identity", "name": String(olimp.get("name", Net.local_display_name())), "look": COURT_SCRIPT.profile_look()}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func _sync_names() -> void:
	if court != null:
		court.set_lan_names(player_names)
		_send(0, {"k": "names", "names": player_names}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)

## The guest asks for its special on [param key] (1 = Z, 2 = R); the host
## decides (caos_basquete_jogo.gd request).
func request_power(key: int) -> void:
	_send(1, {"k": "chaos_power", "key": key, "round": generation}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func request_catch() -> void:
	_send(1, {"k": "catch", "round": generation}, MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func broadcast_sound(sound: int, gain: float) -> void:
	if not seats.is_empty():
		_send(0, {"k": "sound", "sound": sound, "gain": gain, "round": generation},
			MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func _send(id: int, value: Dictionary, mode: MultiplayerPeer.TransferMode) -> void:
	peer.transfer_mode = mode
	peer.set_target_peer(id)
	# Deflated: a 2 × 2 state (~1.3 KB raw) then fits one Steam/UDP packet.
	peer.put_packet(var_to_bytes(value).compress(FileAccess.COMPRESSION_DEFLATE))

func _process(dt: float) -> void:
	if court == null and Input.is_action_just_pressed("ui_cancel"):
		GameConfig.goto_scene("res://game/ui/menu.tscn")
		return
	if hosting and not olimp.is_empty() and court == null and not _court_loading and generation == 0:
		_olimp_wait += dt
		if _olimp_wait > OLIMP_WAIT:
			_host_start()
	if peer == null: return
	if peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		if not hosting and court != null:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			GameConfig.goto_scene("res://game/ui/menu.tscn")
		elif not hosting and status.text.begins_with("Sala LAN"):
			status.text = "O anfitrião encerrou a sala."
		return
	peer.poll()
	while peer.get_available_packet_count() > 0:
		var sender := peer.get_packet_peer()
		var packet := peer.get_packet()
		if packet.size() > (8192 if hosting else 65536):
			continue
		var decoded: Variant = bytes_to_var(packet.decompress_dynamic(1024 * 1024, FileAccess.COMPRESSION_DEFLATE))
		if not decoded is Dictionary:
			continue
		var data: Dictionary = decoded
		match String(data.get("k", "")):
			"team":
				if hosting and seats.has(sender):
					_move_guest(int(data.get("team", 0)), sender)
			"identity":
				if hosting and _olimp_waiting.has(sender):
					var look: Variant = data.get("look")
					if look is Dictionary and look.get("cfg") is Dictionary:
						peer_looks[sender] = look
					_olimp_seat(sender, String(data.get("name", "")).strip_edges().left(24))
				elif hosting and seats.has(sender):
					var slot: int = seats[sender]
					var look: Variant = data.get("look")
					if look is Dictionary and look.get("cfg") is Dictionary:
						peer_looks[sender] = look
					var name := String(data.get("name", "")).strip_edges().left(24)
					if not name.is_empty():
						player_names[slot] = name
					if court == null:
						_update_lobby()
					else:
						_sync_names()
			"names":
				if not hosting and sender == 1 and court != null:
					player_names = data.names
					court.set_lan_names(player_names)
			"sound":
				if not hosting and sender == 1 and court != null and data.get("round", -1) == generation:
					court.play_lan_sound(data.sound, data.gain)
			"chaos_power":
				if hosting and court != null and court.chaos != null and seats.has(sender) and data.get("round", -1) == generation:
					court.chaos.request(seats[sender], clampi(int(data.get("key", 0)), 1, 2))
			"catch":
				if hosting and court != null and seats.has(sender) and data.get("round", -1) == generation:
					court.request_catch(seats[sender])
			"input":
				if hosting and court != null and seats.has(sender) and data.get("round", -1) == generation:
					inputs[seats[sender]] = data
			"waiting":
				if not hosting and sender == 1 and court == null:
					status.text = "Sala LAN de basquete  ·  %d / %d conectados\nAguardando o anfitrião iniciar…" % [data.count, data.capacity]
					local_slot = data.slot
					settings["size"] = data.size
					settings["teams"] = data.get("teams", [])
					settings["bots"] = data.bots
					settings["scene"] = data.scene
					settings["lobby_looks"] = data.get("looks", {})
					player_names = data.names
					_set_preview(data.scene)
					_rebuild_roster()
			"start":
				if not hosting and sender == 1 and court == null and not _court_loading:
					settings = data.config
					local_slot = data.slot
					generation = data.get("round", 0)
					player_names = data.get("names", {})
					_start_court()
			"end":
				if not hosting and sender == 1 and court != null and data.get("round", -1) == generation:
					_return_to_lobby(data.score)
			"state":
				if not hosting and sender == 1 and court != null and data.get("round", -1) == generation:
					court.apply_lan_state(data)
			"full":
				if not hosting and sender == 1:
					status.text = "Sala cheia. Esc para voltar."
	sync_left -= dt
	if sync_left > 0.0 or court == null:
		return
	sync_left = 0.033
	var data: Dictionary = court.lan_state() if hosting else court.lan_input()
	data["round"] = generation
	_send(0 if hosting else 1, data, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)

func _exit_tree() -> void:
	if peer != null: peer.close()
