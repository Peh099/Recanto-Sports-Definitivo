extends SceneTree
## LAN check of the bar's interactive objects: one --host and one --join process.
## The guest uses them, the host decides, the guest sees the result.
##
##   godot4 --headless --path . --max-fps 60 -s res://tools/verificar_sinuca_bar_lan.gd -- --host --drive-role bar-a
##   godot4 --headless --path . --max-fps 60 -s res://tools/verificar_sinuca_bar_lan.gd -- --join --drive-role bar-b
const STATE := preload("res://game/billiards/bar_state.gd")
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

func _at(spot: Vector3) -> void:
	game.actors[1].root.position = spot
	game.walk_target = spot
	game._send_walk_state()

func _process(dt: float) -> bool:
	if game == null: return false
	elapsed += dt
	wait += dt
	var state = game.bar.state
	if is_host:
		if state.tv == 1: passed["tv"] = true
		if state.seat_of(1) == 1: passed["cadeira"] = true
		if passed.has("cadeira") and state.seat_of(1) < 0: passed["levantou"] = true
		if state.caps.has(1) and int(state.caps[1].left) == 4: passed["tampinha"] = true
	elif game.local_slot == 1 and game.walking_free and wait > 0.6:
		wait = 0.0
		match stage:
			0: _at(Vector3(-4.1, 0, 0))
			1: game.bar.ask("tv")
			2:
				if state.tv == 1: passed["tv"] = true
				# Too far from any chair: refused.
				game.bar.ask("sentar", 1)
			3:
				if state.seat_of(1) < 0: passed["recusa_longe"] = true
				_at(STATE.seat_exit(1))
			4: game.bar.ask("sentar", 1)
			5:
				if state.seat_of(1) == 1: passed["cadeira"] = true
				game.bar.ask("levantar")
			6: _at(Vector3(-4.0, 0, -1.9))
			7: game.bar.ask("tampinhas")
			8: game.bar.ask("lancar", 0, Vector3(-30, 0, 0))
			9:
				if int(state.caps.get(1, {}).get("left", 0)) == 5: passed["recusa_forca"] = true
				game.bar.ask("lancar", 0, game.bar.throw_velocity(PI, game.bar.THROW_PITCH, 0.0))
			10: if int(state.caps.get(1, {}).get("left", 0)) == 4: passed["tampinha"] = true
		stage += 1
	if elapsed > 18.0:
		var wanted := ["tv", "cadeira", "levantou", "tampinha"] if is_host else ["tv", "recusa_longe", "cadeira", "recusa_forca", "tampinha"]
		var ok: bool = passed.has_all(wanted)
		print("SINUCA_BAR_LAN ", "host" if is_host else "convidado", " ", "OK" if ok else "FALHOU", " ", passed.keys(), " etapa=", stage)
		quit(0 if ok else 1)
	return false
