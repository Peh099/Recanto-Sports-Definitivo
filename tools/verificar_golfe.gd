extends SceneTree
## QA of golfe (game/golf/golfe.tscn): the computer plays both golfers
## (autoplay) through a round of the Morro do Recanto (3 holes and one
## rival; --completa: 9 holes against 3 rivals) at high speed and
## prints each shot (club, lie, distance left) and the scorecard; fails if
## the round does not end, a golfer needs more than par + 4 on a hole, or a
## ball is lost. Screenshots of the tee, the free camera, a flight, a green
## and the end; with
## --arte also the menu card art game/ui/recanto/golfe.png. The saved
## inventory is restored after (tools/save_seguro.gd).
##
##   tools/rodar_oculto.sh tools/verificar_golfe.gd <pasta-de-saida> [--arte] [--completa] [--orla | --centro] [--caos] [--corrida]
## (--caos: the Golfe Caos, design/gdd/golfe-caos.md; --corrida: the race
## format, everyone at once; the race also prints the points and catches two
## balls in the air together).

const BACKUP := "user://atleta_inventario.verificar_golfe.cfg"
var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 1000.0 if "--completa" in OS.get_cmdline_user_args() else 300.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _run() -> void:
	var full := "--completa" in OS.get_cmdline_user_args()
	var course := 2 if "--centro" in OS.get_cmdline_user_args() else (1 if "--orla" in OS.get_cmdline_user_args() else 0)
	var chaos := "--caos" in OS.get_cmdline_user_args()
	var race := "--corrida" in OS.get_cmdline_user_args()
	root.get_node("GameConfig").set_meta("golfe_settings",
		{"rivals": ["Luis", "Hian", "Aleatório"], "holes": 9, "course": course, "chaos": chaos, "race": race} if full else {"rivals": ["Luis"], "holes": 3, "course": course, "chaos": chaos, "race": race})
	change_scene_to_file("res://game/golf/golfe.tscn")
	await _wait(1.5)
	_shot("golfe_apresentacao")
	var game := current_scene
	await _wait(6.0)
	_shot("golfe_buraco1_tee")
	# Golfe Caos: the hole's card, big as it is dealt, then tucked in the
	# corner (after the presentation).
	if game.chaos:
		# The computer plays from here on (no turn waits for a person).
		game.autoplay = true
		while game.presenting:
			await _wait(0.2)
		await _wait(0.7)
		_shot("golfe_caos_carta_grande")
		await _wait(3.3)
		_shot("golfe_caos_carta_canto")
	# Golfe Caos on a city hole: the rooftop cup, from the free camera
	# (after the presentation, before the computer plays).
	if game.chaos and game._roof_cup.is_finite():
		while game.presenting:
			await _wait(0.2)
		await _wait(0.5)
		game.set_free_camera(true)
		# From high over the side the building faces (the hole: the towers
		# around are taller).
		var front: Vector2 = game.COURSE.roof_block(game.hole_data).front
		game._free_focus = game._roof_cup
		game._free_distance = 85.0
		game._free_yaw = atan2(front.x, front.y)
		await _wait(1.5)
		_shot("golfe_caos_telhado")
		game.set_free_camera(false)
	# The computer plays from here on (before the turn comes to the player).
	game.autoplay = true
	# The free camera (Space): over the landing spot, then flown ahead.
	game.set_free_camera(true)
	await _wait(1.5)
	_shot("golfe_camera_livre")
	game._free_focus += Vector3(0, 0, -60)
	game._free_yaw += 0.6
	await _wait(1.5)
	_shot("golfe_camera_livre_2")
	# Close to the first thing passing across the hole.
	game.set_free_camera(true)
	var near: Dictionary = game.COURSE.mover_at(game.hole_data, 0, game.COURSE.clock + 1.0)
	game._free_focus = Vector3(near.p.x, 0, near.p.y)
	game._free_distance = 14.0
	await _wait(1.0)
	_shot("golfe_movel")
	game.set_free_camera(false)
	if "--arte" in OS.get_cmdline_user_args():
		await _art(game)
	Engine.time_scale = 6.0 if full else 4.0
	var start := Time.get_ticks_msec()
	var last_state := ""
	var shots := {"voo": 0, "green": 0}
	var failed := []
	var last_hole := -1
	while game.state != "fim" and Time.get_ticks_msec() - start < (900000 if full else 240000):
		await _wait(0.25)
		# Golfe Caos: the card of each hole, and the Terremoto and a knock
		# caught on camera once each.
		if game.chaos and game.hole_index != last_hole:
			last_hole = game.hole_index
			print("CARTA buraco %d: %s" % [game.hole_index + 1, game.chaos_card])
			if not shots.has("carta"):
				shots.carta = true
				_shot("golfe_caos_carta")
		if game.chaos and game._quaked and not shots.has("terremoto"):
			shots.terremoto = true
			print("TERREMOTO buraco %d" % [game.hole_index + 1])
			_shot("golfe_caos_terremoto")
		if game.chaos and not game._knocked.is_empty() and not shots.has("choque"):
			shots.choque = true
			print("CHOQUE buraco %d" % [game.hole_index + 1])
			_shot("golfe_caos_choque")
		# Phase 2: a box taken, an item in use, a capybara ride, a ball run
		# over (each printed and caught once).
		if game.chaos:
			for g in game.golfers:
				if g.item != "" and not shots.has("caixa"):
					shots.caixa = true
					print("CAIXA %s pegou %s" % [g.name, g.item])
					_shot("golfe_caos_caixa")
				if g.shot_item != "" and game.state == "voo" and not shots.has("item_" + g.shot_item):
					shots["item_" + g.shot_item] = true
					print("ITEM %s usou %s" % [g.name, g.shot_item])
					_shot("golfe_caos_item_" + g.shot_item)
				if g.ball.run_over > 0 and not shots.has("atropelou"):
					shots.atropelou = true
					print("ATROPELOU buraco %d" % [game.hole_index + 1])
					_shot("golfe_caos_atropelou")
			if not game._rides.is_empty() and not shots.has("capivara"):
				shots.capivara = true
				print("CAPIVARA buraco %d" % [game.hole_index + 1])
				_shot("golfe_caos_capivara")
		# A ball resting in the water or in the mato (playable), caught once.
		for g in game.golfers:
			for lie in ["agua", "mato", "duna", "calcada", "bunker", "rough"]:
				if String(g.ball.lie) == lie and String(g.ball.state) == "parada" and not g.holed and not shots.has(lie):
					shots[lie] = true
					print("TERRENO %s %s no buraco %d" % [g.name, lie, game.hole_index + 1])
					_shot("golfe_terreno_" + lie)
		# The race: two balls in the air at once, caught once.
		if game.race and game.golfers.filter(func(g): return g.ball.moving()).size() >= 2 and not shots.has("corrida"):
			shots.corrida = true
			print("CORRIDA bolas juntas no buraco %d" % [game.hole_index + 1])
			_shot("golfe_corrida_juntas")
		if game.state != last_state:
			if game.state == "resultado" and game.current >= 0:
				var g = game.golfers[game.current]
				print("TACADA buraco %d %s: %s, %s, %.0f m do buraco, tacada %d" % [game.hole_index + 1, g.name,
					game.RULES.club(g.club).nome, g.ball.state if g.ball.state != "parada" else g.ball.lie, game._distance(g), g.strokes])
			if game.state == "fim_buraco" and not shots.has("placar"):
				shots.placar = true
				await _wait(0.4)
				_shot("golfe_placar")
			if game.state == "voo" and shots.voo < 2:
				shots.voo += 1
				await _wait(0.3)
				_shot("golfe_voo_%d" % shots.voo)
			if game.state == "mira" or game.state == "bot":
				if game.current >= 0 and game.golfers[game.current].ball.lie == "green" and shots.green < 1:
					shots.green += 1
					_shot("golfe_green")
			last_state = game.state
	Engine.time_scale = 1.0
	await _wait(1.0)
	_shot("golfe_fim")
	for g in game.golfers:
		print("CARTAO %s %s total %d" % [g.name, g.scores, g.total()])
		if game.race:
			print("PONTOS %s %s total %d" % [g.name, g.points, g.total_points()])
		for i in g.scores.size():
			if int(g.scores[i]) > int(game.COURSE.hole(i).par) + 4:
				print("AVISO %s fez %d no buraco %d" % [g.name, g.scores[i], i + 1])
			# Chaos may cost anyone a hole (knocked into the lake); a hole
			# everyone runs out of strokes on is a broken card.
			var everyone: bool = game.golfers.all(func(o) -> bool: return int(o.scores[i]) >= game.RULES.max_strokes())
			if int(g.scores[i]) >= game.RULES.max_strokes() and int(game.COURSE.hole(i).par) < 5 and (not game.chaos or everyone):
				failed.append("%s fez %d no buraco %d" % [g.name, g.scores[i], i + 1])
	if game.state != "fim":
		failed.append("a rodada não terminou (estado %s, buraco %d)" % [game.state, game.hole_index + 1])
	print("VERIFICAR_GOLFE_%s %s" % ["OK" if failed.is_empty() else "FALHOU", failed])
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0 if failed.is_empty() else 1)

## Menu card art: a view down the first hole, HUD hidden.
func _art(game: Node) -> void:
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	game.set_physics_process(false)
	var tee: Vector3 = game.COURSE.tee(game.hole_data)
	var pin: Vector3 = game.COURSE.pin(game.hole_data)
	var forward := (pin - tee).normalized()
	game.camera.position = tee - forward * 6.0 + Vector3.UP * 3.2 + forward.cross(Vector3.UP) * 2.0
	game.camera.look_at(tee + forward * 60.0, Vector3.UP)
	await _wait(0.6)
	var image := root.get_texture().get_image()
	image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	image.save_png(ProjectSettings.globalize_path("res://game/ui/recanto/golfe.png"))
	print("ARTE golfe.png")
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.visible = true
	game.set_physics_process(true)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
