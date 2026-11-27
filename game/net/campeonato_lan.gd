extends Node
## Championship room on LAN (design/campeonato.md, fase 2): a host and up to
## three friends joining by IP. It lives under the root (not the scene), so it
## survives every scene change of the championship; own multiplayer root, like
## the sports' rooms: never the Net singleton.
##
## The host owns the championship (GameConfig meta "campeonato", campeonato.gd)
## and sends it to everyone whenever it changes. To play a sport the host
## opens that sport's LAN room (seats fixed by the draw), then tells the
## others to join it (sport_room_open); the sport's result is recorded on the
## host only (campeonato.gd report_match), which sends the new table.
##
## People are known by their championship id: the profile name, made unique
## ("Pedro 2"). Whoever drops can come back with the same name and gets the
## seat back; meanwhile a bot plays it.

signal changed
signal closed(reason: String)

const CHAMP := preload("res://game/core/campeonato.gd")
const VERSUS := preload("res://game/ui/recanto/versus_intro.gd")
const PORT := 7831
const PROTOCOL := 1
const MAX_PEOPLE := 4
## Sport -> [GameConfig meta of its LAN options, its LAN scene].
const SPORT_ROOMS := {
	"futebol": ["futebol_lan", "res://game/soccer/lan_futebol.tscn"],
	"golfe": ["golfe_lan", "res://game/golf/lan_golfe.tscn"],
	"volei": ["volleyball_lan", "res://game/volleyball/lan_session.tscn"],
	# Tennis: its room lives in the match scene, entered from "tennis_entry".
	"tenis": ["tennis_entry", "res://game/tennis/tennis.tscn"],
	# Basketball: host and guests both read "basketball_settings".
	"basquete": ["basketball_settings", "res://game/basketball/basketball_session.tscn"],
	# Billiards: its LAN lives in the match (billiards.gd), from "sinuca_settings".
	"sinuca": ["sinuca_settings", "res://game/billiards/billiards.tscn"],
}
## Sports whose room takes people during the match: someone coming back to the
## championship while one is on goes straight into it.
const MIDGAME_JOIN := ["basquete", "sinuca"]
const TENNIS_PORT := 7827

var api := SceneMultiplayer.new()
var peer := ENetMultiplayerPeer.new()
var hosting := false
## A guest is connected once the host has welcomed it.
var connected := false
## The host's address (guests); the sports' rooms are joined there too.
var address := "127.0.0.1"
## This computer's championship id.
var me := ""
## Host: peer id -> championship id.
var people := {}
## Everyone connected, host first (kept on both sides).
var names: Array = []
var _connect_left := 12.0

## The open room, or null.
static func room() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("CampeonatoLan") if tree != null else null

## Opens a room: hosting, or joining [param to_address]. Replaces any other.
static func open(host: bool, to_address := "") -> Node:
	close_room()
	var node: Node = load("res://game/net/campeonato_lan.gd").new()
	node.name = "CampeonatoLan"
	node.hosting = host
	if not to_address.is_empty():
		node.address = to_address
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node

## Leaves (or, for the host, ends) the room.
static func close_room() -> void:
	var node := room()
	if node != null:
		node.name = "CampeonatoLanFechando"
		node.queue_free()

func _ready() -> void:
	get_tree().set_multiplayer(api, get_path())
	api.connected_to_server.connect(func(): _hello.rpc_id(1, PROTOCOL, VERSUS.player_name()))
	api.connection_failed.connect(func(): _fail("Não foi possível conectar à sala do campeonato. Confira o IP e a rede/VPN."))
	api.server_disconnected.connect(func(): _fail("O anfitrião encerrou a sala do campeonato."))
	api.peer_disconnected.connect(_peer_left)
	var error: Error
	if hosting:
		error = peer.create_server(PORT, MAX_PEOPLE - 1)
		me = CHAMP.unique_name(VERSUS.player_name(), [])
		people[1] = me
		names = [me]
	else:
		error = peer.create_client(address, PORT)
	if error != OK:
		_fail.call_deferred("Falha ao abrir a sala (%d). A porta UDP %d pode estar em uso." % [error, PORT])
		return
	api.multiplayer_peer = peer
	connected = hosting

func _process(delta: float) -> void:
	if not hosting and not connected:
		_connect_left -= delta
		if _connect_left <= 0.0:
			_fail("Tempo de conexão esgotado. Confira o IP e a rede/VPN.")

func _exit_tree() -> void:
	peer.close()

## Ids of everyone in the room now.
func connected_names() -> Array:
	return names.duplicate()

## Host: sends the championship to everyone (without its "playing" mark: only
## the host records matches).
func push_state() -> void:
	if not hosting:
		return
	var state: Dictionary = GameConfig.get_meta("campeonato", {})
	if not state.is_empty():
		var copy := state.duplicate(true)
		copy.playing = ""
		_state.rpc(copy)
	changed.emit()

## Host: the sport's room is open, so everyone else goes into it.
func sport_room_open(sport: String) -> void:
	if hosting:
		_go_sport.rpc(sport)


# ------------------------------------------------------------------- host ---
@rpc("any_peer", "call_remote", "reliable", 0)
func _hello(protocol: int, wanted: String) -> void:
	var id := api.get_remote_sender_id()
	if not hosting or people.has(id):
		return
	var state: Dictionary = GameConfig.get_meta("campeonato", {})
	var name := CHAMP.unique_name(wanted, people.values())
	var refusal := ""
	if protocol != PROTOCOL:
		refusal = "Versão do jogo diferente da do anfitrião."
	elif not state.is_empty() and name not in state.get("humans", []):
		refusal = "O campeonato já começou; só quem estava nele pode voltar."
	elif people.size() >= MAX_PEOPLE:
		refusal = "A sala do campeonato está cheia."
	if not refusal.is_empty():
		_rejected.rpc_id(id, refusal)
		return
	people[id] = name
	_welcome.rpc_id(id, name)
	_share_people()
	var playing := String(state.get("playing", ""))
	if playing in MIDGAME_JOIN:
		_go_sport.rpc_id(id, playing)

func _peer_left(id: int) -> void:
	if hosting and people.has(id):
		people.erase(id)
		_share_people()

func _share_people() -> void:
	names = [people[1]] + people.keys().filter(func(k): return k != 1).map(func(k): return people[k])
	_people.rpc(names)
	push_state()


# ------------------------------------------------------------------ guests ---
@rpc("authority", "call_remote", "reliable", 0)
func _welcome(name: String) -> void:
	me = name
	connected = true
	changed.emit()

@rpc("authority", "call_remote", "reliable", 0)
func _people(list: Array) -> void:
	names = list
	changed.emit()

@rpc("authority", "call_remote", "reliable", 0)
func _state(data: Dictionary) -> void:
	GameConfig.set_meta("campeonato", data)
	changed.emit()

@rpc("authority", "call_remote", "reliable", 0)
func _rejected(reason: String) -> void:
	_fail(reason)

@rpc("authority", "call_remote", "reliable", 0)
func _go_sport(sport: String) -> void:
	var entry: Array = SPORT_ROOMS.get(sport, [])
	if entry.is_empty():
		return
	GameConfig.set_meta("campeonato_em_partida", true)
	GameConfig.set_meta(entry[0], join_options(sport, address, me))
	GameConfig.goto_scene(entry[1])

## What a guest's sport room needs to join the host at [param host_address]
## as [param id]: every room takes {network, address}, tennis {kind, address, port}.
static func join_options(sport: String, host_address: String, id: String) -> Dictionary:
	var champ := {"name": id}
	if sport == "tenis":
		return {"kind": "join", "address": host_address, "port": TENNIS_PORT, "campeonato": champ}
	return {"network": "join", "address": host_address, "campeonato": champ}

## The room is gone: the championship with it, the reason left for the menu
## (GameConfig meta "campeonato_aviso").
func _fail(reason: String) -> void:
	if is_queued_for_deletion():
		return
	connected = false
	peer.close()
	if GameConfig.has_meta("campeonato"):
		GameConfig.remove_meta("campeonato")
	GameConfig.set_meta("campeonato_aviso", reason)
	closed.emit(reason)
	name = "CampeonatoLanFechando"
	queue_free()
