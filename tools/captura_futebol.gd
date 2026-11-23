extends SceneTree
## QA of the futebol prototype (game/soccer/soccer.tscn): goes through the
## menu (sport card, modes page, setup page: 3x3, away side, first to 3
## goals), starts the match,
## lets the computer play both teams (autoplay) at 3x speed for about two
## match minutes and prints what happened (goals, passes, shots, tackles,
## saves, possession changes); fails when nothing moves. Saves screenshots
## of the presentation, kick-off and play, and (with --arte) the menu card
## art game/ui/recanto/futebol.png without the HUD. The saved inventory is
## restored after (tools/save_seguro.gd), since a finished match is saved.
##
##   godot --path . --resolution 1600x900 -s res://tools/captura_futebol.gd -- <pasta-de-saida> [--arte]

const BACKUP := "user://atleta_inventario.captura_futebol.cfg"
var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 150.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _run() -> void:
	# Enter from the menu like a player: sport choice, then the FUTEBOL card.
	change_scene_to_file("res://game/ui/menu.tscn")
	await _wait(2.0)
	var menu := current_scene
	menu.call("_enter_menu")
	await _wait(3.0)
	menu.call("_apply_page", menu.get("_sport_choose"))
	await _wait(0.8)
	_shot("menu_esportes")
	var card: Button = null
	for button in menu.find_children("*", "Button", true, false):
		if button.tooltip_text == "FUTEBOL":
			card = button
	if card == null:
		print("CAPTURA_FUTEBOL_FALHOU sem cartão no menu")
		quit(1)
		return
	card.pressed.emit()
	await _wait(1.0)
	_shot("menu_futebol_modos")
	menu.call("_apply_page", menu.get("_soccer_setup"))
	await _wait(0.6)
	_shot("menu_futebol_config")
	# A 3x3 by goals as the away team, one bot chosen by name.
	var size: Variant = menu.get("_soccer_size")
	size.select(1)
	size.item_selected.emit(1)
	var side: Variant = menu.get("_soccer_side")
	side.select(1)
	side.item_selected.emit(1)
	var mode: Variant = menu.get("_soccer_mode")
	mode.select(1)
	mode.item_selected.emit(1)
	menu.get("_soccer_goals").select(0)
	var keeper: OptionButton = menu.get("_soccer_pickers")[0][0]
	keeper.select(keeper.get_item_count() - 1)
	await _wait(0.6)
	_shot("menu_futebol_config_3x3_gols")
	menu.call("_soccer_launch")
	print("FUTEBOL ajustes %s" % root.get_node("GameConfig").get_meta("futebol_settings"))
	await _wait(0.6)
	_shot("carregamento")
	var waited := 0.0
	while (current_scene == null or current_scene.scene_file_path != "res://game/soccer/soccer.tscn") and waited < 20.0:
		await _wait(0.2)
		waited += 0.2
	await _wait(1.6)
	_shot("futebol_apresentacao")
	var court := current_scene
	await _wait(4.6)
	_shot("futebol_saida")
	if "--arte" in OS.get_cmdline_user_args():
		await _art(court)
	court.autoplay = true
	Engine.time_scale = 3.0
	var shots := 0
	var start := Time.get_ticks_msec()
	while court.state != "over" and Time.get_ticks_msec() - start < 70000:
		await _wait(3.0)
		if shots < 4:
			shots += 1
			_shot("futebol_jogo_%d" % shots)
	Engine.time_scale = 1.0
	await _wait(0.6)
	_shot("futebol_fim")
	print("FUTEBOL placar %d x %d | estado %s | %s" % [court.score[0], court.score[1], court.state, court.stats])
	print("FUTEBOL time %d por lado, você no time %d, atletas %s" % [court.team_size, court.human_team, court.athletes.map(func(a): return "%s(%d)" % [a.name, a.team])])
	var moved: bool = court.stats.passes > 3 and court.stats.chutes > 1 and court.stats.posse_trocas > 1
	moved = moved and court.athletes.size() == 6 and court.human_team == 1
	print("CAPTURA_FUTEBOL_%s" % ("OK" if moved else "FALHOU"))
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0 if moved else 1)

## Menu card art: a closer camera on the play, HUD and labels hidden.
func _art(court: Node) -> void:
	for layer in court.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for tag in court.find_children("*", "Label3D", true, false):
		tag.visible = false
	court.set_physics_process(false)
	var camera: Camera3D = court.camera
	camera.position = Vector3(-4.5, 4.2, 9.5)
	camera.look_at(Vector3(-1.5, 0.8, 0))
	await _wait(0.5)
	var image := root.get_texture().get_image()
	image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	image.save_png(ProjectSettings.globalize_path("res://game/ui/recanto/futebol.png"))
	print("ARTE futebol.png")
	for layer in court.find_children("*", "CanvasLayer", true, false):
		layer.visible = true
	for tag in court.find_children("*", "Label3D", true, false):
		tag.visible = true
	court.set_physics_process(true)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
