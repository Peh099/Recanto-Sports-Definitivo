extends SceneTree
## QA of the golf reworked for crossing the land (2026-12-08,
## game/golf/golfe.gd and campo_golfe.gd). Screenshots of:
##   1. the aim with the inclination raised (W/S),
##   2. after the player's tee shot: the player stays at the tee and the HUD
##      points at their ball ("SUA BOLA · N m"),
##   3. the player on the bridge over the river,
##   4. (Caos) a weapon in first person,
##   5. (Caos) the Zona de Guerra warning circle before a shell lands.
## The saved inventory is restored after.
##
##   tools/rodar_oculto.sh tools/captura_golfe_montanhas.gd <pasta-de-saida>
## (with xvfb, add --fixed-fps 60 via GODOT_ARGS if animations look slow.)

const BACKUP := "user://atleta_inventario.captura_golfe_montanhas.cfg"
var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 240.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("CAPTURA ", name)

func _key(code: Key, down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = down
	Input.parse_input_event(key)

## A round of [param chaos] golf on the Morro, once the presentation is over.
func _round(chaos: bool) -> Node:
	root.get_node("GameConfig").set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": 0, "chaos": chaos})
	change_scene_to_file("res://game/golf/golfe.tscn")
	await _wait(1.0)
	var game := current_scene
	while game.presenting:
		await _wait(0.2)
	return game

## Until it is the player's turn to aim (the rival may play first).
func _until_my_aim(game: Node) -> void:
	var waited := 0.0
	while not (game.state == "mira" and game.golfers[game.current].own) and waited < 60.0:
		await _wait(0.2)
		waited += 0.2

func _run() -> void:
	# ---------------------------------------------------- Golfe Normal ---
	var game := await _round(false)
	await _until_my_aim(game)
	await _wait(0.6)
	var you = game.own_golfer()
	# 1. W held: the shot tilts up.
	_key(KEY_W, true)
	await _wait(0.9)
	_key(KEY_W, false)
	await _wait(0.3)
	print("INCLINACAO %+.0f graus" % you.loft)
	_shot("1_mira_inclinacao")
	# 2. The tee shot, played by the computer; the player stays put.
	var tee: Vector3 = you.node.position
	game.autoplay = true
	game.state = "bot"
	game.state_time = 0.0
	game._start_plan(you)
	var waited := 0.0
	while game.state in ["bot", "tacada"] and waited < 20.0:
		await _wait(0.1)
		waited += 0.1
	# From here on the player is a person again: they stay where they are.
	game.autoplay = false
	while (game.state == "voo" or you.ball.moving()) and waited < 40.0:
		await _wait(0.2)
		waited += 0.2
	await _wait(2.5)
	var stayed := Vector2(you.node.position.x - tee.x, you.node.position.z - tee.z).length()
	var ball_far := Vector2(you.node.position.x - you.ball.pos.x, you.node.position.z - you.ball.pos.z).length()
	print("FICOU a %.1f m da saida, bola a %.0f m" % [stayed, ball_far])
	_shot("2_hud_sua_bola")
	# 3. On the bridge, looking along it.
	var river: Array = game.COURSE.rivers(game.hole_data)[0]
	var centre: Vector2 = river[4]
	var way: Vector2 = river[5]
	game.set_roaming(true)
	var start := centre - way * 5.0
	you.free_pos = Vector3(start.x, game.COURSE.walk_height(game.hole_data, start.x, start.y, game.WADE_DEPTH), start.y)
	you.node.position = you.free_pos
	game._roam_cam_yaw = atan2(-way.x, -way.y)
	await _wait(1.2)
	print("PONTE altura %.2f (agua %.2f)" % [you.node.position.y, float(river[3])])
	_shot("3_ponte")
	# ------------------------------------------------------ Golfe Caos ---
	game = await _round(true)
	await _until_my_aim(game)
	you = game.own_golfer()
	# 4. A cannon, aimed in first person.
	you.item = "canhao"
	game.equip_weapon(you)
	await _wait(1.0)
	print("PRIMEIRA_PESSOA ", game._first_person())
	_shot("4_arma_primeira_pessoa")
	game.stow_weapon(you)
	game.set_roaming(false)
	await _wait(0.6)
	# 5. A Zona de Guerra shell, warned on the ground ahead of the tee.
	var ahead: Vector3 = you.ball.pos + game.aim * 22.0
	ahead.y = float(game.ground.call(ahead.x, ahead.z).h)
	game._schedule_shell(ahead, null, 2.2, 6.0, true)
	await _wait(0.9)
	_shot("5_bomba_aviso")
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
