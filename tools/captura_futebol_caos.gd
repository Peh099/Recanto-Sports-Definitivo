extends SceneTree
## QA of Futebol Caos (game/soccer/caos_futebol.gd): goes through the menu
## (setup page with Modo: Caos), starts a 2x2, lets the computer play both
## teams at 2x speed for about a minute and a half and prints the Caos
## counters (boxes picked, powers used, burns, specials); fails when no box
## is picked or no power used. Then stages each effect for a screenshot: the
## boxes and the HUD, a frozen ball, a burned keeper with the ball dead in
## front of him, the giant hands, the special in flight. The saved inventory
## is restored after (tools/save_seguro.gd).
##
##   godot --path . --resolution 1600x900 -s res://tools/captura_futebol_caos.gd -- <pasta-de-saida>

const BACKUP := "user://atleta_inventario.captura_futebol_caos.cfg"
const CHAOS := preload("res://game/soccer/caos_futebol.gd")
var _out := ""

func _initialize() -> void:
	# No janela_oculta here: a no-focus window left the menu page half drawn
	# in the screenshots (2026-11-29); this tool keeps a normal window.
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 200.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _run() -> void:
	change_scene_to_file("res://game/ui/menu.tscn")
	await _wait(2.0)
	var menu := current_scene
	menu.call("_enter_menu")
	await _wait(3.0)
	menu.call("_apply_page", menu.get("_sport_choose"))
	await _wait(0.8)
	for button in menu.find_children("*", "Button", true, false):
		if button.tooltip_text == "FUTEBOL":
			button.pressed.emit()
	await _wait(1.0)
	menu.call("_apply_page", menu.get("_soccer_setup"))
	await _wait(1.0)
	var size: Variant = menu.get("_soccer_size")
	size.select(0)
	size.item_selected.emit(0)
	var style: Variant = menu.get("_soccer_style")
	style.select(1)
	style.item_selected.emit(1)
	await _wait(0.8)
	_shot("01_menu_modo_caos")
	menu.call("_soccer_launch")
	var waited := 0.0
	while (current_scene == null or current_scene.scene_file_path != "res://game/soccer/soccer.tscn") and waited < 20.0:
		await _wait(0.2)
		waited += 0.2
	await _wait(1.6)
	_shot("02_apresentacao_caos")
	var court := current_scene
	while court.presenting:
		await _wait(0.3)
	if not court.chaos:
		print("CAPTURA_FUTEBOL_CAOS_FALHOU a partida não está no modo caos")
		quit(1)
		return
	# Bots play both sides; the Caos runs by itself.
	court.autoplay = true
	Engine.time_scale = 2.0
	var start := Time.get_ticks_msec()
	var shots := 0
	while court.state != "over" and Time.get_ticks_msec() - start < 45000:
		await _wait(4.0)
		if shots < 3:
			shots += 1
			_shot("03_jogo_caos_%d" % shots)
	Engine.time_scale = 1.0
	print("FUTEBOL_CAOS placar %d x %d | %s" % [court.score[0], court.score[1], court.stats])
	var played: bool = court.stats.caixas > 0 and court.stats.poderes > 0
	# Staged effects, one screenshot each (the match paused under them).
	court.autoplay = false
	court.state = "play"
	court.match_seconds = 120.0
	var me = court.athletes[court.human_index]
	me.powers = ["fogo", "luvas"]
	me.meter = CHAOS.meter_max()
	court.boxes = {900: ["gelo", Vector3(-3, 0, 2)], 901: ["raio", Vector3(4, 0, -3)], 902: ["ginga", Vector3(1, 0, 5)]}
	await _wait(0.6)
	_shot("04_caixas_e_hud")
	# Frozen ball in the air.
	court.owner_index = -1
	court.ball.position = Vector3(0, 1.4, 0)
	court._freeze_ball()
	await _wait(0.5)
	_shot("05_bola_congelada")
	court.ball_frozen = 0.0
	# A super shot burns the visiting keeper (team 1 defends +x).
	var keeper = court.athletes[court.team_size]
	keeper.node.position = Vector3(16.2, 0, 0)
	court.owner_index = -1
	court.fire_ball = CHAOS.FIRE_SHOT
	court.fire_kicker = me.index
	court.ball.position = Vector3(15.9, 0.9, 0)
	court.ball_velocity = Vector3(30, 0, 0)
	court._fire_contacts(Vector3(15.0, 0.9, 0))
	var burned: bool = keeper.burned > 0.0 and court.ball_velocity.length() == 0.0
	await _wait(0.2)
	court.camera.position = Vector3(11.5, 4.5, 7.5)
	court.camera.look_at(Vector3(16.0, 0.8, 0))
	court.set_physics_process(false)
	await _wait(0.4)
	_shot("06_goleiro_queimado")
	court.set_physics_process(true)
	keeper.burned = 0.0
	keeper.stun = 0.0
	await _wait(0.2)
	# Giant hands on the same keeper.
	court.giant_hands[1] = 6.0
	court.owner_index = keeper.index
	court.set_physics_process(true)
	await _wait(0.3)
	court.set_physics_process(false)
	court.camera.position = Vector3(12.5, 2.8, 4.5)
	court.camera.look_at(Vector3(16.0, 1.1, 0))
	await _wait(0.4)
	_shot("07_maos_gigantes")
	court.set_physics_process(true)
	# The special in flight.
	court.giant_hands[1] = 0.0
	court.owner_index = me.index
	me.node.position = Vector3(6, 0, 0)
	me.pending = {}
	court.ball.position = me.node.position + Vector3(0.45, 0.22, 0)
	court._special(me)
	await _wait(0.55)
	_shot("08_especial")
	await _wait(1.5)
	print("FUTEBOL_CAOS encenado queimou=%s especial=%s placar %d x %d" % [burned, court.stats.especiais, court.score[0], court.score[1]])
	var ok: bool = played and burned and court.stats.especiais > 0
	print("CAPTURA_FUTEBOL_CAOS_%s" % ("OK" if ok else "FALHOU"))
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0 if ok else 1)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
