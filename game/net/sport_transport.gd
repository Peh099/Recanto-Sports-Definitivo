extends RefCounted

const DESTINATIONS := {
	"sport_1": ["tennis_entry", "res://game/tennis/tennis.tscn"],
	"sport_2": ["volleyball_lan", "res://game/volleyball/lan_session.tscn"],
	"sport_3": ["futebol_lan", "res://game/soccer/lan_futebol.tscn"],
	"sport_4": ["golfe_lan", "res://game/golf/lan_golfe.tscn"],
	"sport_5": ["basketball_settings", "res://game/basketball/basketball_session.tscn"],
	"sport_6": ["sinuca_settings", "res://game/billiards/billiards.tscn"],
}

## [param extra] goes into the room's options too (a group member's seat).
static func join_invite(kind: String, host_id: int, extra: Dictionary = {}) -> bool:
	if not DESTINATIONS.has(kind) or not Net.steam_transport_available() or Net.active:
		return false
	if host_id <= 0 or host_id == Net.my_steam_id():
		return false
	var destination: Array = DESTINATIONS[kind]
	var options := {"network": "join", "kind": "join",
		"steam": true, "steam_host_id": host_id, "size": 1, "roster": []}
	options.merge(extra, true)
	GameConfig.set_meta(destination[0], options)
	GameConfig.goto_scene(destination[1])
	return true

static func room_kind(settings_key: String) -> String:
	for kind in DESTINATIONS:
		if DESTINATIONS[kind][0] == settings_key:
			return kind
	return ""

static func host_group_match(kind: String) -> bool:
	if not DESTINATIONS.has(kind) or not Net.owns_sports_group():
		return false
	var destination: Array = DESTINATIONS[kind]
	var options := {"network": "host", "kind": "host", "steam": true,
		"sports_group": true, "size": 1, "count": 2, "length": 0, "simple": 0,
		"difficulty": 1, "fill_bots": false, "team": 0, "roster": []}
	GameConfig.set_meta(destination[0], options)
	GameConfig.goto_scene(destination[1])
	return true

static func add_invite_controls(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var copy := Button.new()
	copy.text = "Copiar código"
	row.add_child(copy)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(str(Net.my_steam_id()))
		copy.text = "Código copiado")
	var invite := Button.new()
	invite.text = "Convidar pelo Steam"
	row.add_child(invite)
	invite.pressed.connect(func():
		if not Net.invite_to_sport_room():
			var menu := PopupMenu.new()
			row.add_child(menu)
			for friend in Net.steam_friends():
				var index := menu.item_count
				menu.add_item(String(friend.name))
				menu.set_item_metadata(index, int(friend.id))
			if menu.item_count == 0:
				menu.add_item("Nenhum amigo online · compartilhe o código")
				menu.set_item_disabled(0, true)
			menu.index_pressed.connect(func(index: int):
				invite.text = "Convite enviado" if Net.invite_sport_friend(int(menu.get_item_metadata(index))) else "Não foi possível convidar")
			menu.popup_hide.connect(menu.queue_free)
			menu.position = Vector2i(invite.global_position + Vector2(0, invite.size.y))
			menu.popup()
		else:
			invite.text = "Convidar pelo Steam")
	return row

## Creates a peer for the sport's own multiplayer session.
## Steam virtual ports distinguish sports on the same Steam account.
static func open(owner: Node, options: Dictionary, hosting: bool, port: int, capacity: int,
		channels: int, virtual_port: int) -> Dictionary:
	if bool(options.get("steam", false)):
		if not Net.steam_transport_available() or Net.active:
			return {"peer": null, "error": ERR_UNAVAILABLE}
		var steam := ClassDB.instantiate("SteamMultiplayerPeer") as MultiplayerPeer
		if steam == null:
			return {"peer": null, "error": ERR_UNAVAILABLE}
		var host_id := int(options.get("steam_host_id", 0))
		if not hosting and (host_id <= 0 or host_id == Net.my_steam_id()):
			return {"peer": null, "error": ERR_INVALID_PARAMETER}
		var result: Variant
		if hosting:
			result = steam.call("create_host", virtual_port)
		else:
			result = steam.call("create_client", host_id, virtual_port)
		if int(result) == OK and hosting:
			if bool(options.get("sports_group", false)):
				Net.launch_sports_group("sport_%d" % virtual_port, options.get("group_names", {}))
			else:
				Net.advertise_sport_room(owner, steam, virtual_port, capacity + 1,
					bool(options.get("public_room", false)))
		return {"peer": steam, "error": int(result)}

	var enet := ENetMultiplayerPeer.new()
	var address := String(options.get("address", "127.0.0.1"))
	var error := enet.create_server(port, capacity, channels) if hosting else enet.create_client(address, port, channels)
	return {"peer": enet, "error": error}
