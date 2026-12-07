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

## Opens a Steam friends popup near [param anchor], clamped inside the viewport
## (above [param anchor] when close to the bottom edge).
static func show_friends_popup(host: Node, anchor: Control, on_invite: Callable) -> void:
	var visual := preload("res://game/ui/recanto/recanto_theme.gd")
	var menu := PopupMenu.new()
	menu.theme = visual.build()
	host.add_child(menu)
	for friend in Net.steam_friends():
		var index := menu.item_count
		menu.add_item(String(friend.name))
		menu.set_item_metadata(index, int(friend.id))
	if menu.item_count == 0:
		menu.add_item("Nenhum amigo online · envie o código")
		menu.set_item_disabled(0, true)
	menu.index_pressed.connect(func(index: int):
		var friend_id: Variant = menu.get_item_metadata(index)
		if friend_id != null:
			on_invite.call(int(friend_id)))
	menu.popup_hide.connect(func():
		(func():
			if is_instance_valid(anchor) and anchor.is_inside_tree() and anchor.is_visible_in_tree():
				anchor.grab_focus()).call_deferred()
		menu.queue_free())
	menu.reset_size()
	var wanted := Vector2(maxf(240.0, float(menu.size.x)), maxf(48.0, float(menu.get_contents_minimum_size().y) + 16.0))
	var window := anchor.get_viewport().get_visible_rect().size
	var place := anchor.get_global_transform_with_canvas().origin
	var below := place.y + anchor.size.y + 6.0
	var y := below if below + wanted.y <= window.y - 8.0 else place.y - wanted.y - 6.0
	var x := clampf(place.x, 8.0, maxf(8.0, window.x - wanted.x - 8.0))
	menu.popup(Rect2i(Vector2i(int(x), int(clampf(y, 8.0, maxf(8.0, window.y - wanted.y - 8.0)))), Vector2i(wanted)))

## Flashes [param temporary] text on [param button] and reverts to [param restore]
## after [param seconds], cancelling any previous pending revert on the same button.
static func flash_button(button: Button, temporary: String, restore: String,
		accent: Color, seconds := 2.2) -> void:
	var visual := preload("res://game/ui/recanto/recanto_theme.gd")
	var seq := int(button.get_meta("_flash_seq", 0)) + 1
	button.set_meta("_flash_seq", seq)
	button.text = temporary
	visual.button(button, "secondary", accent)
	var tree := button.get_tree()
	if tree == null:
		return
	var timer := tree.create_timer(seconds)
	timer.timeout.connect(func():
		if not is_instance_valid(button) or int(button.get_meta("_flash_seq", 0)) != seq:
			return
		button.text = restore
		visual.button(button, "secondary", visual.YELLOW))

static func add_invite_controls(parent: Control) -> HBoxContainer:
	var visual := preload("res://game/ui/recanto/recanto_theme.gd")
	var fx := preload("res://game/ui/recanto/menu_fx.gd")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var copy := Button.new()
	copy.text = "Copiar código"
	copy.tooltip_text = "Copia o código da sala para enviar ao seu amigo."
	visual.button(copy, "secondary", visual.MINT)
	copy.custom_minimum_size.y = 40
	fx.juice(copy, 1.03)
	row.add_child(copy)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(str(Net.my_steam_id()))
		flash_button(copy, "Código copiado ✓", "Copiar código", visual.MINT))
	var invite := Button.new()
	invite.text = "Convidar pelo Steam"
	invite.tooltip_text = "Abre o convite do Steam ou a lista de amigos online."
	visual.button(invite, "secondary", visual.YELLOW)
	invite.custom_minimum_size.y = 40
	fx.juice(invite, 1.03)
	row.add_child(invite)
	invite.pressed.connect(func():
		if not Net.invite_to_sport_room():
			show_friends_popup(row, invite, func(friend_id: int):
				if Net.invite_sport_friend(friend_id):
					flash_button(invite, "Convite enviado ✓", "Convidar pelo Steam", visual.MINT)
				else:
					flash_button(invite, "Não foi possível convidar", "Convidar pelo Steam", visual.CORAL)))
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
