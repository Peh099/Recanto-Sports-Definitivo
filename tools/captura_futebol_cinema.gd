extends SceneTree
## Screenshots of the futebol pass bar and cinematic plays (cinema_futebol.gd): the
## superchute's keepy-uppies and strike, the cinematic header, the epic save.
## The scenes are set up by code in a local match; the game then runs them.
##   xvfb-run -a godot4 --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/captura_futebol_cinema.gd -- <pasta>

var _out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_futebol_cinema"
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("CAPTURA ", name)

func _match() -> Node:
	root.get_node("GameConfig").set_meta("futebol_settings", {"size": 3, "map": 0, "training": false, "duration": 600})
	var court: Node = load("res://game/soccer/soccer.tscn").instantiate()
	root.add_child(court)
	await _wait(0.5)
	var end := Time.get_ticks_msec() + 15000
	while court.presenting and Time.get_ticks_msec() < end:
		await _wait(0.2)
	await _wait(1.3)
	return court

func _run() -> void:
	var court := await _match()
	var me = court.athletes[court.human_index]
	# 0. The pass bar: half-way (ground pass), then full (lofted).
	court.autoplay = true
	court.ball.position = me.node.position + me.facing * 0.4 + Vector3.UP * court.BALL_R
	court.owner_index = me.index
	court.pass_holds[court.local_seat] = 0.1
	await _wait(0.05)
	await _shot("passe_barra_carregando")
	court.pass_holds[court.local_seat] = 0.5
	await _wait(0.05)
	await _shot("passe_barra_alto")
	court.pass_holds[court.local_seat] = -1.0
	court.autoplay = false
	# 1. Superchute from 12 m, nobody near.
	for a in court.athletes:
		if a.team == 1 and not a.keeper:
			a.node.position = Vector3(-6.0, 0, 5.0 * (1 if a.slot % 2 else -1))
	me.node.position = Vector3(5.0, 0, 1.0)
	court.ball.position = me.node.position + Vector3(0.4, court.BALL_R, 0)
	court.owner_index = me.index
	court._cinema_superchute(me, Vector3(1, 0, -0.08))
	await _wait(0.7)
	await _shot("cinema_1_embaixadinhas")
	await _wait(0.75)
	await _shot("cinema_2_chute_do_cometa")
	await _wait(0.25)
	await _shot("cinema_3_bola_voando")
	await _wait(2.5)
	court.queue_free()
	await _wait(0.3)
	# 2. Header from a cross.
	court = await _match()
	me = court.athletes[court.human_index]
	me.node.position = Vector3(11.0, 0, -1.0)
	court.owner_index = -1
	court.last_touch_team = 0
	court._last_kick_pass = true
	court.last_kicker = court.athletes.filter(func(a): return a.team == 0 and a.keeper)[0].index
	court.ball.position = me.node.position + Vector3(0.35, 1.85, 0.1)
	court._air_strike(me, false, 1.0)
	await _wait(0.3)
	await _shot("cinema_4_cabecada_meteoro")
	await _wait(2.0)
	court.queue_free()
	await _wait(0.3)
	# 3. Epic save: a rocket at the visiting keeper.
	court = await _match()
	var keeper = court.athletes.filter(func(a): return a.team == 1 and a.keeper)[0]
	keeper.node.position = Vector3(16.2, 0, 0.6)
	court.owner_index = -1
	court.last_touch_team = 0
	court.last_kicker = court.human_index
	court.ball.position = Vector3(15.6, 1.1, 0.2)
	court.ball_velocity = Vector3(30, 0.5, 0.4)
	court._cinema_shot = true
	court._keeper(keeper, 1.0 / 60.0)
	await _wait(0.45)
	await _shot("cinema_5_muralha_de_aco")
	quit(0)
