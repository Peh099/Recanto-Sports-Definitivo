extends SceneTree
## QA of the golf aim (game/golf/golfe.gd): where it points when the
## player's turn starts (along the fairway, not at the cup), and how far it
## turns with a short tap and with the key held (D pressed through Input).
## Screenshots of the start and after the hold. The saved inventory is
## restored after.
##
##   tools/rodar_oculto.sh tools/captura_golfe_mira.gd <pasta-de-saida> [buraco]

const BACKUP := "user://atleta_inventario.captura_golfe_mira.cfg"
var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 120.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _key(down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.keycode = KEY_D
	key.pressed = down
	Input.parse_input_event(key)

## Degrees the aim turns while D is held for [param seconds].
func _hold(game: Node, seconds: float) -> float:
	var before: Vector3 = game.aim
	_key(true)
	await _wait(seconds)
	_key(false)
	await _wait(0.1)
	return absf(rad_to_deg(Vector2(before.x, before.z).angle_to(Vector2(game.aim.x, game.aim.z))))

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var hole := int(args[1]) - 1 if args.size() > 1 else 0
	root.get_node("GameConfig").set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0})
	change_scene_to_file("res://game/golf/golfe.tscn")
	await _wait(1.0)
	var game := current_scene
	while game.presenting:
		await _wait(0.2)
	if hole > 0:
		game._start_hole(hole)
	# Until it is the player's turn to aim (the rival may tee off first).
	while not (game.state == "mira" and game.golfers[game.current].own):
		if game.state == "mira":
			game.autoplay = false
		await _wait(0.2)
	await _wait(0.8)
	var g = game.golfers[game.current]
	var pin: Vector3 = game.COURSE.pin(game.hole_data)
	var to_pin := Vector2(pin.x - g.ball.pos.x, pin.z - g.ball.pos.z)
	print("MIRA inicial a %.1f graus da linha do buraco" % absf(rad_to_deg(Vector2(game.aim.x, game.aim.z).angle_to(to_pin))))
	root.get_texture().get_image().save_png(_out.path_join("mira_inicio_buraco%d.png" % (hole + 1)))
	print("MIRA toque de 0,1 s: %.2f graus" % await _hold(game, 0.1))
	await _wait(0.3)
	print("MIRA segurando 0,5 s: %.2f graus" % await _hold(game, 0.5))
	await _wait(0.3)
	print("MIRA segurando 2,5 s: %.2f graus" % await _hold(game, 2.5))
	await _wait(0.6)
	root.get_texture().get_image().save_png(_out.path_join("mira_girada_buraco%d.png" % (hole + 1)))
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
