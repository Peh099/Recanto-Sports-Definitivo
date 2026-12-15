extends SceneTree
## LAN check of the bar TV's YouTube channel: one --host and one --join
## process, each with a stand-in for the browser (no video is loaded). The
## guest puts a video on, both watch, the room's clock agrees, both vote to
## skip; then the guest leaves.
##
##   godot4 --headless --path . --max-fps 60 -s res://tools/verificar_sinuca_youtube_lan.gd -- --host --drive-role yt-a
##   godot4 --headless --path . --max-fps 60 -s res://tools/verificar_sinuca_youtube_lan.gd -- --join --drive-role yt-b
const ID := "M7lc1UVf-VE"
const NEXT := "aaaaaaaaaaa"

class FakeBrowser extends CanvasLayer:
	signal told(message: Dictionary)
	var sent: Array = []
	var at := 0.0
	var playing := false
	func open(_pixels: Rect2i) -> void: pass
	func place(_pixels: Rect2i) -> void: pass
	func shown(_value: bool) -> void: pass
	func release_focus() -> void: pass
	func _process(dt: float) -> void:
		if playing: at += dt
	func send(command: String, args: Array = []) -> void:
		sent.append([command] + args)
		match command:
			"carregar":
				at = args[1]
				playing = true
				told.emit.call_deferred({"t": "estado", "v": 1.0, "s": at})
			"ir": at = args[0]
			"tempo": told.emit({"t": "tempo", "s": at})

var game: Node3D
var is_host := false
var elapsed := 0.0
var stage := 0
var wait := 0.0
var passed := {}

func _initialize() -> void:
	is_host = "--host" in OS.get_cmdline_user_args()
	_start.call_deferred()

func _start() -> void:
	root.get_node("GameConfig").set_meta("sinuca_settings", {"size": 1, "network": "host" if is_host else "join", "address": "127.0.0.1"})
	game = load("res://game/billiards/billiards.tscn").instantiate()
	root.add_child(game)
	game.bar.youtube.can_embed = true
	game.bar.youtube.accepted = true
	game.bar.youtube.make_browser = func(): return FakeBrowser.new()

func _loaded(id: String) -> bool:
	var browser = game.bar.youtube.browser
	return browser != null and browser.sent.any(func(entry): return entry[0] == "carregar" and entry[1] == id)

func _process(dt: float) -> bool:
	if game == null: return false
	elapsed += dt
	wait += dt
	var tv = game.bar.youtube
	var video = tv.state
	if is_host:
		if not video.now.is_empty() and tv.mode == 0: tv.turn(1)
		if _loaded(ID): passed["abriu"] = true
		if video.audience().size() == 2: passed["dois_assistem"] = true
		if video.votes.has(1) and video.votes_needed() == 2 and String(video.now.get("id", "")) == ID:
			passed["um_voto_nao_basta"] = true
			if wait > 1.5: tv.ask("pular")
		else: wait = 0.0
		if _loaded(NEXT): passed["pulou"] = true
		if passed.has("pulou") and video.watching.size() == 1: passed["saiu"] = true
	elif game.local_slot == 1 and game.walking_free and wait > 1.0:
		wait = 0.0
		match stage:
			0:
				# Too far from the TV: refused, with the reason.
				game.actors[1].root.position = Vector3(3, 0, 4)
				game.walk_target = Vector3(3, 0, 4)
				game._send_walk_state()
			1: tv.ask("por", ID, 30.0)
			2:
				if video.now.is_empty() and tv._note.contains("perto"): passed["recusa_longe"] = true
				game.actors[1].root.position = Vector3(-4.1, 0, 0)
				game.walk_target = Vector3(-4.1, 0, 0)
				game._send_walk_state()
			3:
				tv.turn(1)
				tv.ask("por", "ruim", 0.0)
				tv.ask("por", ID, 30.0)
				tv.ask("por", NEXT, 0.0)
			6:
				if _loaded(ID) and video.queue.size() == 1: passed["abriu"] = true
				# Behind the room: the next report puts it back.
				tv._seek_wait = 0.0
				tv.browser.at -= 12.0
			9:
				if absf(tv.browser.at - video.clock) < 1.0: passed["mesmo_ponto"] = true
				tv.ask("pular")
			13:
				if _loaded(NEXT): passed["pulou"] = true
				_finish(["recusa_longe", "abriu", "mesmo_ponto", "pulou"])
		stage += 1
	if elapsed > 28.0: _finish(["abriu", "dois_assistem", "um_voto_nao_basta", "pulou", "saiu"])
	return false

func _finish(wanted: Array) -> void:
	var ok: bool = passed.has_all(wanted)
	print("SINUCA_YOUTUBE_LAN ", "host" if is_host else "convidado", " ", "OK" if ok else "FALHOU", " ", passed.keys(), " etapa=", stage)
	quit(0 if ok else 1)
