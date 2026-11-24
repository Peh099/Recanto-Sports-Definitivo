extends SceneTree
## QA of what passes across the golf holes (game/golf/campo_golfe.gd
## "movers"): the free camera of golfe.gd flown close to the capybara
## (Morro 1), the golf cart (Morro 2) and the bicycle (Orla 1), and a wide
## free-camera view with the mini map. The saved inventory is restored after.
##
##   tools/rodar_oculto.sh tools/captura_golfe_moveis.gd <pasta-de-saida>

const BACKUP := "user://atleta_inventario.captura_golfe_moveis.cfg"
var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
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
	print("CAPTURA ", name)

func _run() -> void:
	for course in [0, 1]:
		root.get_node("GameConfig").set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": course})
		change_scene_to_file("res://game/golf/golfe.tscn")
		await _wait(1.0)
		var game := current_scene
		while game.presenting:
			await _wait(0.2)
		var holes: Array = [0, 1] if course == 0 else [0]
		for i in holes:
			game._start_hole(i)
			await _wait(0.3)
			game.set_free_camera(true)
			game._free_distance = 12.0
			# Follow the mover for a moment, so the camera settles on it.
			for k in 30:
				var now: Dictionary = game.COURSE.mover_at(game.hole_data, 0, game.COURSE.clock)
				game._free_focus = Vector3(now.p.x, 0, now.p.y)
				game._clamp_free_focus()
				await _wait(0.05)
			var kind: String = game.hole_data.movers[0][2]
			_shot("movel_%s" % kind)
			game._free_distance = 120.0
			game._free_yaw += 0.5
			await _wait(1.5)
			_shot("camera_livre_alta_%s_%d" % [game.COURSE.COURSES[course].id, i + 1])
			game.set_free_camera(false)
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
