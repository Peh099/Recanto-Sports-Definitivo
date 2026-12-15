extends SceneTree
## Photographs the bar's interactive objects in the real pool scene.
##
##   tools/rodar_oculto.sh tools/captura_sinuca_bar.gd --output=res://production/qa/evidence/sinuca-bar-AAAA-MM-DD
const STATE := preload("res://game/billiards/bar_state.gd")
var game: Node3D
var output := "res://production/qa/evidence/sinuca-bar"

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	_run.call_deferred()

func _tick(seconds: float) -> void:
	for i in ceili(seconds * 60): game._process(1.0 / 60)

func _stroll(at: Vector3, angle: float, pitch := 0.12) -> void:
	game.actors[0].root.position = at
	game.walk_target = at
	game.walkers[0] = at
	game.walk_angle = angle
	game.walk_pitch = pitch
	game.actors[0].root.rotation.y = atan2(cos(angle), sin(angle))
	_tick(1.0)

func _shot(title: String) -> void:
	for i in 4:
		game._process(1.0 / 60)
		await process_frame
	root.get_texture().get_image().save_png(output.path_join(title + ".png"))

## A picture from outside the player's camera.
func _outside(title: String, eye: Vector3, focus: Vector3) -> void:
	var lens := Camera3D.new()
	lens.fov = 45
	root.add_child(lens)
	lens.look_at_from_position(eye, focus)
	lens.current = true
	for i in game.actors.size():
		game.actors[i].root.show()
		game.actors[i].cue.show()
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(output.path_join(title + ".png"))
	lens.queue_free()
	game.camera.current = true

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	root.get_node("GameConfig").set_meta("sinuca_settings", {"size": 1, "hotseat": true})
	game = load("res://game/billiards/billiards.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await create_timer(0.2).timeout
	for child in game.get_children():
		if child.name.contains("ersus") or (child.get_script() != null and String(child.get_script().resource_path).ends_with("versus_intro.gd")): child.queue_free()
	game.presenting = false
	var bar = game.bar
	bar.photos.folder = ""
	bar.dog.at = Vector2(-2.3, 3.0)
	bar.dog.left = 999.0
	game._set_free_walk(true)
	_stroll(Vector3(2.6, 0, 4.5), PI / 2)
	bar.perform(0, "musica")
	await _shot("01-jukebox")
	_stroll(Vector3(-3.4, 0, 0), PI)
	await _shot("02-tv-placar")
	for i in 60:
		game.physics.balls[0].p = Vector2(0.0, 0.7 - i * 0.015)
		bar.screen.record(1.0 / 30, game.physics.balls, true)
	bar.screen.record(1.0 / 30, game.physics.balls, false)
	for title in ["03-tv-replay", "04-tv-aquario", "05-tv-jornal"]:
		bar.perform(0, "tv")
		await _shot(title)
	_stroll(Vector3(-4.0, 0, 2.0), PI)
	bar.perform(0, STATE.DRINK)
	_tick(1.0)
	await _shot("06-balcao")
	game.actors[0].root.rotation.y = 1.2
	_tick(0.5)
	await _outside("07-lata-na-mao", Vector3(-2.2, 1.3, 2.9), Vector3(-4.0, 0.85, 2.0))
	bar.perform(0, "gole")
	_tick(0.75)
	await _outside("08-gole", Vector3(-2.2, 1.3, 2.9), Vector3(-4.0, 0.95, 2.0))
	_tick(1.5)
	_stroll(Vector3(-2.6, 0, 2.6), 0.6)
	bar.perform(0, "aplaudir")
	_tick(0.60)
	await _outside("09-palmas", Vector3(-0.8, 1.3, 3.3), Vector3(-2.6, 0.8, 2.6))
	_tick(1.4)
	bar.perform(0, "taco")
	_tick(0.28)
	await _outside("10-taco-no-chao", Vector3(-0.8, 1.3, 3.3), Vector3(-2.6, 0.7, 2.6))
	_tick(1.4)
	bar.dog.at = Vector2(-2.3, 3.1)
	bar.perform(0, "carinho")
	_tick(0.4)
	await _outside("11-cachorro", Vector3(-1.0, 0.9, 4.3), Vector3(-2.4, 0.4, 3.0))
	bar.dog.mode = 2
	bar.dog.left = 999.0
	_tick(1.5)
	await _outside("12-cachorro-dormindo", Vector3(-1.2, 0.8, 4.0), Vector3(-2.3, 0.15, 3.1))
	_stroll(STATE.seat_exit(0), 0.0)
	bar.perform(0, "sentar", 0)
	_tick(0.75)
	await _outside("13-sentando", Vector3(1.9, 1.3, -0.5), Vector3(3.8, 0.6, -2.0))
	_tick(2.0)
	await _outside("14-sentado", Vector3(1.9, 1.3, -0.5), Vector3(3.8, 0.6, -2.0))
	await _shot("15-vista-da-cadeira")
	bar.perform(0, "levantar")
	_tick(2.0)
	_stroll(Vector3(-3.3, 0, -1.9), PI)
	bar.perform(0, "tampinhas")
	_tick(0.5)
	await _shot("16-tampinhas")
	bar.perform(0, "largar_tampinhas")
	_tick(0.2)
	_stroll(Vector3(-2.9, 0, -4.2), PI + 0.8)
	await _shot("17-cordinha")
	bar.perform(0, "luz")
	_stroll(Vector3(2.2, 0, 3.6), -2.2)
	await _shot("18-so-a-mesa")
	bar.state.act(0, "luz")
	bar.state.act(0, "cor")
	_tick(1.0)
	await _shot("19-penumbra")
	bar.state.act(0, "luz")
	_tick(1.0)
	for i in 3:
		bar.photos.take(game.actors[i % 2].root, "Vitória 8 × %d · 15/12" % (i + 2))
		for k in 4: await process_frame
	_stroll(Vector3(3.6, 0, 4.4), 0.0)
	await _shot("20-mural-fotos")
	bar.photos.advance()
	await _shot("21-foto-aberta")
	bar.photos.close()
	print("CAPTURA_SINUCA_BAR fotos=", bar.photos.photos.size())
	quit()
