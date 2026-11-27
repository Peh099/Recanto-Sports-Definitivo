extends SceneTree
## QA of the LAN championship (design/campeonato.md, fase 2): two Godot
## processes on this computer, through the real menu (sports_launcher.gd).
## The host opens the championship room; the guest joins by 127.0.0.1. The
## host starts a 3-participant championship (2 people + 1 friend bot) with
## every LAN sport (campeonato.gd LAN_SPORTS) and launches each one in turn:
## both computers must land in the
## sport's room with the match running. The host then hands the result to
## campeonato.gd as the sport does at its end (golf through its own
## _championship_totals), without playing the match out, and the guest must
## receive the new table. Pictures of each step go to the output folder.
##
##   tools/rodar_oculto.sh tools/verificar_campeonato_lan.gd <pasta> --papel=anfitriao
##   tools/rodar_oculto.sh tools/verificar_campeonato_lan.gd <pasta> --papel=convidado
##
## Prints VERIFICAR_CAMPEONATO_LAN_OK or _FALHOU (exit code 0 / 1).

const MENU := "res://game/ui/menu.tscn"
const CHAMP := preload("res://game/core/campeonato.gd")
const TIMEOUT := 120.0
## Sport -> [scene prefix, the room's match field, seat key, room node path
## under the scene ("" when the scene is the room)].
const ROOMS := {
	"basquete": ["res://game/basketball/", "court", "slot", ""],
	"tenis": ["res://game/tennis/", "court", "slot", "TennisLAN"],
	"volei": ["res://game/volleyball/", "court", "slot", ""],
	"futebol": ["res://game/soccer/", "court", "seat", ""],
	"golfe": ["res://game/golf/", "course", "seat", ""],
	"sinuca": ["res://game/billiards/", "api", "slot", ""],
}

var _role := ""
var _out := ""
var _config: Node
var _errors: Array = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--papel="):
			_role = arg.trim_prefix("--papel=")
		elif not arg.begins_with("--"):
			_out = arg
	if _out.is_empty():
		_out = "user://verificar_campeonato_lan"
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/janela_oculta.gd").hide_window()
	_config = root.get_node("GameConfig")
	_run.call_deferred()

func _run() -> void:
	if _role == "anfitriao":
		await _host()
	elif _role == "convidado":
		await _guest()
	else:
		_errors.append("papel desconhecido: %s" % _role)
	print("VERIFICAR_CAMPEONATO_LAN_%s (%s) %s" % ["OK" if _errors.is_empty() else "FALHOU", _role, "; ".join(_errors)])
	var room := root.get_node_or_null("CampeonatoLan")
	if room != null:
		room.queue_free()
	await _frames(10)
	quit(0 if _errors.is_empty() else 1)


# ------------------------------------------------------------------- host ---
func _host() -> void:
	var menu := await _open(MENU)
	await _page(menu, func(): menu.call("_open_championship"), "_champ_setup")
	menu.call("_champ_toggle_host")
	menu.get("_champ_count").call("select", 1)
	menu.call("_champ_rebuild_bots")
	var joined: bool = await _until(func(): return root.get_node_or_null("CampeonatoLan") != null \
		and (root.get_node("CampeonatoLan").call("connected_names") as Array).size() == 2, "o convidado não entrou na sala")
	if not joined:
		return
	menu.call("_champ_fit_lan")
	await _frames(20)
	await _save("anfitriao_01_sala")
	menu.call("_champ_begin")
	await _page(menu, Callable(), "_champ_panel")
	await _save("anfitriao_02_painel")
	var state: Dictionary = _config.get_meta("campeonato", {})
	_check(state.get("sports", []) == CHAMP.LAN_SPORTS, "esportes da LAN: %s" % str(state.get("sports")))
	_check((state.get("humans", []) as Array).size() == 2 and (state.get("participants", []) as Array).size() == 3,
		"participantes: %s" % str(state.get("participants")))

	# Each sport: both computers in its room, the match running, then the
	# result as the sport hands it to finish_match.
	var shot := 3
	for sport in state.sports:
		var room_info: Array = ROOMS[sport]
		menu.call("_champ_launch")
		var lan: Node = await _sport_running(room_info)
		if lan != null:
			_check(_people(lan).size() == 2, "as duas pessoas na sala de %s: %s" % [sport, str(_people(lan))])
			await _frames(120)
			await _save("anfitriao_%02d_%s" % [shot, sport])
			shot += 1
			if sport == "golfe":
				var strokes := [12, 14, 13, 15]
				var totals: Dictionary = lan.get("course").call("_championship_totals", func(g): return strokes[int(g.seat)])
				print("verificar_campeonato_lan: totais do golfe %s" % totals)
				_check(totals.keys().all(func(id): return id in state.participants), "ids do golfe: %s" % str(totals.keys()))
				CHAMP.report_match(true, {"sport": "golfe", "totals": totals, "lower_better": true})
			else:
				CHAMP.report_match(true, {"sport": sport, "mine": 2, "theirs": 1})
		menu = await _open(MENU)
		await _page(menu, Callable(), "_champ_panel")
		await _save("anfitriao_%02d_painel" % shot)
		shot += 1
	state = _config.get_meta("campeonato", {})
	_check(CHAMP.is_finished(state), "campeonato encerrado no anfitrião")
	print("verificar_campeonato_lan: tabela %s" % str(CHAMP.standings(state.participants, state.results).map(
		func(r): return "%dº %s %s" % [int(r.position), r.id, CHAMP.points_text(r.points)])))
	# Give the guest time to see the final table before the room closes.
	await _wait_seconds(8.0)


# ------------------------------------------------------------------ guest ---
func _guest() -> void:
	var menu := await _open(MENU)
	await _page(menu, func(): menu.call("_open_championship"), "_champ_setup")
	# The host's room may take a moment to open.
	await _wait_seconds(4.0)
	(menu.get("_champ_ip") as LineEdit).text = "127.0.0.1"
	menu.call("_champ_join")
	await _until(func(): return root.get_node_or_null("CampeonatoLan") != null and bool(root.get_node("CampeonatoLan").connected),
		"o convidado não conectou")
	await _page(menu, Callable(), "_champ_panel")
	await _save("convidado_01_espera")
	await _until(func(): return _config.has_meta("campeonato"), "a tabela do anfitrião não chegou")
	await _frames(30)
	await _save("convidado_02_painel")

	var sports: Array = _config.get_meta("campeonato").sports
	var shot := 3
	for i in sports.size():
		var room_info: Array = ROOMS[sports[i]]
		var lan: Node = await _sport_running(room_info)
		if lan != null:
			var me := String(root.get_node("CampeonatoLan").me)
			var playing := _my_room_name(lan, room_info[2])
			_check(playing == me, "o convidado joga na própria vaga em %s (%s, veio %s)" % [sports[i], me, playing])
			await _frames(120)
			await _save("convidado_%02d_%s" % [shot, sports[i]])
			shot += 1
		await _until(func(): return int(_config.get_meta("campeonato", {}).get("current", 0)) == i + 1, "o resultado de %s não chegou" % sports[i])
		menu = await _open(MENU)
		await _page(menu, Callable(), "_champ_panel")
		await _save("convidado_%02d_painel" % shot)
		shot += 1
	var state: Dictionary = _config.get_meta("campeonato", {})
	_check(CHAMP.is_finished(state) and state.results.size() == sports.size(), "o convidado tem todos os resultados")


# ---------------------------------------------------------------- helpers ---
func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors.append(what)
		push_error("verificar_campeonato_lan: " + what)

## Waits for the sport's LAN room under [param prefix] with its match running
## ([param field] the match node, started true). Returns the room or null.
func _sport_running(room_info: Array) -> Node:
	var prefix: String = room_info[0]
	var field: String = room_info[1]
	var path: String = room_info[3]
	var room := func() -> Node:
		if current_scene == null or not current_scene.scene_file_path.begins_with(prefix):
			return null
		return current_scene if path.is_empty() else current_scene.get_node_or_null(path)
	var ok: bool = await _until(func():
		var lan: Node = room.call()
		return lan != null and lan.get(field) != null and bool(lan.get("started")), "a partida de %s não começou" % prefix)
	return room.call() if ok else null

## The people's names in a sport room: "players" {peer: {name, …}} in most,
## "names" {peer: name} in tennis, "player_names" {slot: name} in basketball.
func _people(lan: Node) -> Array:
	if lan.get("player_names") is Dictionary:
		return (lan.get("player_names") as Dictionary).values().map(func(n): return String(n))
	if lan.get("players") is Dictionary:
		return (lan.get("players") as Dictionary).values().map(func(p): return String(p.name))
	if lan.get("peers") is Dictionary:
		# Billiards: "peers" {peer: slot} on the host, "names" by slot.
		var names: Array = lan.get("names")
		return (lan.get("peers") as Dictionary).values().map(func(slot): return String(names[int(slot)]))
	return (lan.get("names") as Dictionary).values().map(func(n): return String(n))

## The name this computer plays under in the room.
func _my_room_name(lan: Node, key: String) -> String:
	if lan.get("player_names") is Dictionary:
		return String((lan.get("player_names") as Dictionary).get(int(lan.get("local_slot")), ""))
	if lan.get("names") is Array:
		var names: Array = lan.get("names")
		var slot := int(lan.get("local_slot"))
		return String(names[slot]) if slot >= 0 and slot < names.size() else ""
	if lan.get("players") is Dictionary:
		var mine: Array = (lan.get("players") as Dictionary).values().filter(func(p): return int(p[key]) == int(lan.get("local_" + key)))
		return String(mine[0].name) if not mine.is_empty() else ""
	var api: SceneMultiplayer = lan.get("api")
	return String((lan.get("names") as Dictionary).get(api.get_unique_id(), ""))

## Waits until [param condition] is true (or TIMEOUT). Returns whether it was.
func _until(condition: Callable, failure: String) -> bool:
	var deadline := Time.get_ticks_msec() + int(TIMEOUT * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await process_frame
	_check(false, failure)
	return false

func _open(path: String) -> Node:
	_config.goto_scene(path)
	var scene := await _settle(path.get_base_dir())
	# A script that fails to compile leaves a bare Control: say so, and stop.
	if path == MENU and (scene == null or not scene.has_method("_open_championship")):
		_check(false, "o menu não carregou o script (erro de compilação?)")
		_finish()
	return scene

## Ends the run now (after a failure that makes the rest meaningless).
func _finish() -> void:
	print("VERIFICAR_CAMPEONATO_LAN_FALHOU (%s) %s" % [_role, "; ".join(_errors)])
	quit(1)

func _settle(prefix: String) -> Node:
	await _until(func(): return current_scene != null and current_scene.scene_file_path.begins_with(prefix) \
		and String(_config.get("_scene_pending")).is_empty() and not _cover_up(), "a cena %s não abriu" % prefix)
	await _frames(30)
	return current_scene

func _cover_up() -> bool:
	for child in root.get_children():
		var script: Script = child.get_script()
		if child != current_scene and script != null and script.resource_path.ends_with("/sports_showcase.gd"):
			return true
	return false

func _page(menu: Node, action: Callable, page: String) -> void:
	if action.is_valid():
		action.call()
	await _until(func():
		var blocker: Control = menu.get("_page_blocker")
		return menu.get("_visible_page") == menu.get(page) and (blocker == null or not blocker.visible), "a página %s não abriu" % page)
	await _frames(20)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _wait_seconds(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out.path_join("%s.png" % name)
	root.get_texture().get_image().save_png(path)
	print("verificar_campeonato_lan: %s" % path)
