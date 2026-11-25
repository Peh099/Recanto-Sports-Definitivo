extends SceneTree
## QA of the golf scenery and of the ball and club at the ground
## (game/golf/golfe.gd, campo_golfe.gd, cenario_golfe.gd): on the first holes
## of both courses, the view down the hole from high over the tee, the
## horizon all around from the tee, a wide view from above the hole and
## close-ups of the ball and the club at address (on the tee and on the
## green), the ball in a bunker and the sand a shot throws up. The camera is placed by hand (the game's own camera is paused).
## The saved inventory is restored after.
##
##   tools/rodar_oculto.sh tools/captura_golfe_fundo.gd <pasta-de-saida> [buracos, ex. 0,3] [campos, ex. 2]

const BACKUP := "user://atleta_inventario.captura_golfe_fundo.cfg"
var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 400.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("CAPTURA ", name)

func _look(game: Node, at: Vector3, target: Vector3) -> void:
	game.camera.global_position = at
	game.camera.look_at(target, Vector3.UP)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var holes: Array = [0]
	if args.size() > 1:
		holes = []
		for part in String(args[1]).split(","):
			holes.append(int(part))
	var courses: Array = [0, 1]
	if args.size() > 2:
		courses = []
		for part in String(args[2]).split(","):
			courses.append(int(part))
	for course in courses:
		root.get_node("GameConfig").set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 9, "course": course})
		change_scene_to_file("res://game/golf/golfe.tscn")
		await _wait(1.0)
		var game := current_scene
		while game.presenting:
			await _wait(0.2)
		var id: String = game.COURSE.COURSES[course].id
		for i in holes:
			if i >= game.COURSE.count():
				continue
			var built := Time.get_ticks_msec()
			game._start_hole(i)
			print("BURACO %s %d montado em %d ms" % [id, i + 1, Time.get_ticks_msec() - built])
			await _wait(0.6)
			for layer in game.find_children("*", "CanvasLayer", true, false):
				layer.visible = false
			var h: Dictionary = game.hole_data
			var tee: Vector3 = game.COURSE.tee(h)
			var pin: Vector3 = game.COURSE.pin(h)
			var forward := Vector3(pin.x - tee.x, 0, pin.z - tee.z).normalized()
			var right := forward.cross(Vector3.UP)
			var tag := "%s_%d" % [id, i + 1]
			# The ball and the club at address on the tee (the player's turn).
			var own = null
			for g in game.golfers:
				if g.own:
					own = g
			if own != null:
				# The player's turn, whoever the game picked to start.
				game.current = game.golfers.find(own)
				game.state = "mira"
				game.aim = game.start_aim(h, own.ball.pos)
				game._place_golfers()
				await _wait(0.6)
				game.set_physics_process(false)
				var ball: Vector3 = own.ball.pos
				_look(game, ball - game.aim * 0.9 + game.aim.cross(Vector3.UP) * 0.9 + Vector3.UP * 0.35, ball + Vector3.UP * 0.05)
				await _wait(0.3)
				_shot("%s_bola_tee" % tag)
				_look(game, ball + game.aim * 1.6 + Vector3.UP * 0.25, ball + Vector3.UP * 0.1)
				await _wait(0.3)
				_shot("%s_taco_tee" % tag)
				game.set_physics_process(true)
				# The same on the green: the ball moved 4 m short of the cup.
				own.ball.pos = pin - forward * 4.0
				own.ball.pos.y = float(game.ground.call(own.ball.pos.x, own.ball.pos.z).h)
				own.ball.lie = "green"
				game.aim = (pin - own.ball.pos).normalized()
				game.aim.y = 0.0
				game.aim = game.aim.normalized()
				game._place_golfers()
				await _wait(0.6)
				game.set_physics_process(false)
				ball = own.ball.pos
				_look(game, ball - game.aim * 0.9 + game.aim.cross(Vector3.UP) * 0.9 + Vector3.UP * 0.35, ball + Vector3.UP * 0.05)
				await _wait(0.3)
				_shot("%s_bola_green" % tag)
				_look(game, ball - game.aim * 2.6 + game.aim.cross(Vector3.UP) * 1.4 + Vector3.UP * 1.5, ball + game.aim * 1.5)
				await _wait(0.3)
				_shot("%s_putt" % tag)
				# The ball in a bunker (sunk in the sand) and the spray of a shot.
				var bunkers: Array = game.hole_data.get("bunkers", [])
				if not bunkers.is_empty():
					var c: Vector2 = bunkers[0][0]
					own.ball.pos = Vector3(c.x, float(game.ground.call(c.x, c.y).h), c.y)
					own.ball.state = "parada"
					own.ball.lie = "bunker"
					game._place_golfers()
					game.set_physics_process(true)
					await _wait(0.3)
					game.set_physics_process(false)
					ball = own.ball.pos
					_look(game, ball - game.aim * 0.9 + game.aim.cross(Vector3.UP) * 0.9 + Vector3.UP * 0.35, ball + Vector3.UP * 0.05)
					await _wait(0.3)
					_shot("%s_bola_areia" % tag)
					_look(game, ball - game.aim * 3.0 + game.aim.cross(Vector3.UP) * 1.8 + Vector3.UP * 1.2, ball + Vector3.UP * 0.6)
					game._ground_fx(ball, "bunker", 1.0)
					await _wait(0.15)
					_shot("%s_spray_areia" % tag)
			game.set_physics_process(false)
			# Down the hole from high over the tee (the overview).
			_look(game, tee - forward * 30.0 + Vector3.UP * 45.0, (tee + pin) * 0.5)
			await _wait(0.5)
			_shot("%s_visao_geral" % tag)
			# The horizon all around from the tee, at eye height.
			var eye := tee + Vector3.UP * 3.0
			var names := ["frente", "direita", "tras", "esquerda"]
			for k in 4:
				var way := forward.rotated(Vector3.UP, -k * PI * 0.5)
				_look(game, eye, eye + way * 100.0 + Vector3.UP * 4.0)
				await _wait(0.4)
				_shot("%s_horizonte_%s" % [tag, names[k]])
			# Wide from above and to the side of the hole.
			var mid := (tee + pin) * 0.5
			_look(game, mid + right * 260.0 + Vector3.UP * 120.0 - forward * 60.0, mid)
			await _wait(0.5)
			_shot("%s_alto_lado" % tag)
			# The hole's first obstacle tree, and (a city hole) its crossroads
			# down the street.
			var trees: Array = h.get("trees", [])
			if not trees.is_empty():
				var spot: Vector2 = trees[0][0]
				var at := Vector3(spot.x, game.COURSE.height(h, spot.x, spot.y), spot.y)
				_look(game, at - forward * 34.0 - right * 18.0 + Vector3.UP * 9.0, at + Vector3.UP * 7.0)
				await _wait(0.4)
				_shot("%s_arvore" % tag)
			var road: Array = h.get("road", [])
			if not road.is_empty():
				var corner: Vector2 = h.path[1]
				var way: Vector2 = ((road[0] as Vector2) - (road[1] as Vector2)).normalized()
				var eye_road := Vector3(corner.x, game.COURSE.height(h, corner.x, corner.y), corner.y)
				_look(game, eye_road - Vector3(way.x, 0, way.y) * 60.0 + Vector3(0, 5.0, 24.0), eye_road + Vector3(way.x, 0, way.y) * 80.0)
				await _wait(0.4)
				_shot("%s_cruzamento" % tag)
			# Straight down over the whole hole (its plan).
			_look(game, mid + Vector3.UP * 420.0 - forward * 30.0, mid)
			await _wait(0.5)
			_shot("%s_planta" % tag)
			_look(game, pin + forward * 80.0 + Vector3.UP * 60.0, pin + forward * 600.0)
			await _wait(0.5)
			_shot("%s_alem_do_green" % tag)
			game.set_physics_process(true)
			for layer in game.find_children("*", "CanvasLayer", true, false):
				layer.visible = true
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
