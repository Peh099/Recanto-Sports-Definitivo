extends SceneTree
## Screenshots of the futebol dribble combos (sainha, chapéu, caneta), the
## bicycle kick and the goal replay. The plays are set up by code in a local
## match; the game then runs them (a combo's cinematic is forced to see the
## body up close).
##   xvfb-run -a godot4 --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/captura_futebol_fintas.gd -- <pasta>

var _out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_futebol_fintas"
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

## The person on the ball at [param at] facing the visitors' goal, one
## rival 1.8 m in front, the others far.
func _setup(court: Node, at: Vector3):
	var me = court.athletes[court.human_index]
	var rivals: Array = court.athletes.filter(func(a): return a.team == 1 and not a.keeper)
	for a in rivals:
		a.node.position = Vector3(-8.0, 0, 6.0 * (1 if a.slot % 2 else -1))
	rivals[0].node.position = at + Vector3(1.8, 0, 0)
	rivals[0].facing = Vector3(-1, 0, 0)
	rivals[0].velocity = Vector3.ZERO
	me.node.position = at
	me.facing = Vector3(1, 0, 0)
	me.velocity = Vector3.ZERO
	me.feint_cool = 0.0
	court.ball.position = at + Vector3(0.45, court.BALL_R, 0)
	court.owner_index = me.index
	court._cinema_cool = 0.0
	return me

func _feint(court: Node, move: String, title: String, frames: Array) -> void:
	var me = _setup(court, Vector3(2.0, 0, 1.0))
	court._feint(me, move, Vector3.ZERO)
	court._cinema_end()
	court._cinema_cool = 0.0
	court._cinema_start("finta", me, {"title": title})
	for f in frames:
		await _wait(float(f[0]))
		await _shot(String(f[1]))
	await _wait(1.5)

func _run() -> void:
	var court := await _match()
	court.autoplay = true
	await _feint(court, "sainha", "SAINHA DO TUFÃO", [[0.12, "fintas_1_sainha_inicio"], [0.25, "fintas_2_sainha_giro"]])
	await _feint(court, "chapeu", "CHAPÉU NAS NUVENS", [[0.35, "fintas_3_chapeu"]])
	await _feint(court, "caneta", "CANETA FANTASMA", [[0.3, "fintas_4_caneta"]])
	court.queue_free()
	await _wait(0.3)
	# The bicycle: back to the visitors' goal, a cross above him.
	court = await _match()
	var me = court.athletes[court.human_index]
	for a in court.athletes:
		if a.team == 1 and not a.keeper:
			a.node.position = Vector3(4.0, 0, 6.0 * (1 if a.slot % 2 else -1))
	# The keeper caught out (stunned at a post), so the replay has a goal.
	var keeper = court.athletes.filter(func(a): return a.team == 1 and a.keeper)[0]
	keeper.node.position = Vector3(16.4, 0, 2.5)
	keeper.stun = 8.0
	me.node.position = Vector3(11.0, 0, -0.5)
	me.facing = Vector3(-1, 0, 0)
	me.velocity = Vector3.ZERO
	court.owner_index = -1
	court.last_touch_team = 0
	court._cinema_cool = 0.0
	court.ball.position = me.node.position + Vector3(-0.3, 1.7, 0)
	court.ball_velocity = Vector3.ZERO
	court._air_strike(me, false, -1.0, true)
	await _wait(0.25)
	await _shot("fintas_5_bicicleta_no_ar")
	await _wait(0.4)
	await _shot("fintas_6_bicicleta_chute")
	# Let it fly; then the goal's replay.
	var end := Time.get_ticks_msec() + 9000
	while court.state != "replay" and Time.get_ticks_msec() < end:
		await _wait(0.1)
	print("ESTADO ", court.state, " placar ", court.score)
	await _wait(0.5)
	await _shot("replay_1")
	await _wait(1.6)
	await _shot("replay_2")
	quit(0)
