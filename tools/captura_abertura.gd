extends SceneTree
## QA: play the compressed film, capture shots and enter the menu.
## godot --path . -s res://tools/captura_abertura.gd -- <existing-output-folder>
const INTRO := "res://game/ui/recanto/sports_intro.tscn"
## Stage banner, basket pop, tennis cut, tennis pop, volleyball banner, title slam, title.
const SHOTS := [0.6,2.5,3.68,5.0,6.3,7.45,8.1]
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	change_scene_to_file(INTRO)
	await process_frame
	await process_frame
	var intro := current_scene
	Engine.max_fps = 60
	assert(intro != null and intro._video.stream != null, "Movie must be present")
	assert(intro.find_children("*", "Skeleton3D", true, false).is_empty(), "No live athletes during playback")
	var args := OS.get_cmdline_user_args()
	var output: String = args[0] if not args.is_empty() else OS.get_environment("TEMP")
	if "--skip" in args:
		await create_timer(1.2).timeout
		assert(intro._ready_for_input)
		assert(intro._video.size.x <= root.get_visible_rect().size.x + 1)
		assert(intro._video.size.y <= root.get_visible_rect().size.y + 1)
		intro._skip.pressed.emit()
		assert(intro._leaving, "Skip button must start the transition")
		var skip_start := Time.get_ticks_msec()
		while (current_scene == null or current_scene == intro) and Time.get_ticks_msec()-skip_start < 45000:
			await process_frame
		assert(current_scene != null and current_scene != intro and current_scene.scene_file_path == "res://game/ui/menu.tscn")
		print("INTRO_SKIP_AND_ASPECT_PASS")
		quit()
		return
	var next := 0
	var start := Time.get_ticks_msec()
	while is_instance_valid(intro) and not intro._finished and Time.get_ticks_msec()-start < 45000:
		await process_frame
		if next < SHOTS.size() and intro._video.stream_position >= SHOTS[next]:
			next += 1
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join("playback_%02d.png" % next))
	if not intro._finished or not intro._end_card.visible:
		printerr("INTRO_PLAYBACK_TIMEOUT")
		quit(1)
		return
	assert(next == SHOTS.size(), "The venue montage and the title must play")
	print("INTRO_PLAYBACK_PASS shots=",next," end_card=OK")
	await create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join("titulo.png"))
	intro._leave()
	start = Time.get_ticks_msec()
	while (current_scene == null or current_scene == intro) and Time.get_ticks_msec()-start < 45000:
		await process_frame
	assert(current_scene != null and current_scene != intro and current_scene.scene_file_path == "res://game/ui/menu.tscn", "Intro must enter the menu")
	print("INTRO_MENU_TRANSITION_PASS")
	quit()
