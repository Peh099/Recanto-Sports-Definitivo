extends SceneTree
## Photographs the bar TV's YouTube channel in the real pool scene. The player
## itself is a labelled stand-in: the browser is a system window that only
## exists on Windows and never appears in the game's own picture.
##
##   tools/rodar_oculto.sh tools/captura_sinuca_youtube.gd --output=res://production/qa/evidence/sinuca-youtube-AAAA-MM-DD

class StandIn extends CanvasLayer:
	signal told(message: Dictionary)
	var box := ColorRect.new()
	func _init() -> void:
		layer = 90
		box.color = Color("#3a3f4a")
		add_child(box)
		var label := Label.new()
		label.text = "PLAYER DO YOUTUBE (simulado na captura)"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func open(pixels: Rect2i) -> void: place(pixels)
	func place(pixels: Rect2i) -> void:
		if not is_inside_tree(): return
		var spot: Rect2 = get_window().get_final_transform().affine_inverse() * Rect2(pixels)
		box.position = spot.position
		box.size = spot.size
	func shown(on: bool) -> void: visible = on
	func release_focus() -> void: pass
	func send(command: String, _args: Array = []) -> void:
		if command == "carregar": told.emit.call_deferred({"t": "estado", "v": 1.0, "s": 0.0})

var game: Node3D
var output := "res://production/qa/evidence/sinuca-youtube"

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	_run.call_deferred()

func _shot(title: String) -> void:
	for i in 40:
		game._process(1.0 / 60)
		if i % 10 == 0: await process_frame
	await process_frame
	root.get_texture().get_image().save_png(output.path_join(title + ".png"))

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280, 720)
	root.get_node("GameConfig").set_meta("sinuca_settings", {"size": 1})
	game = load("res://game/billiards/billiards.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await create_timer(0.2).timeout
	for child in game.get_children():
		if child.name.contains("ersus") or (child.get_script() != null and String(child.get_script().resource_path).ends_with("versus_intro.gd")): child.queue_free()
	game.presenting = false
	var tv = game.bar.youtube
	tv.can_embed = true
	tv.make_browser = func(): return StandIn.new()
	game._set_free_walk(true)
	var at := Vector3(-3.4, 0, 0)
	game.actors[0].root.position = at
	game.walk_target = at
	game.walkers[0] = at
	game.walk_angle = PI
	game.walk_pitch = 0.12
	game.bar.state.tv = tv.CHANNEL
	await _shot("01-canal-sem-video")
	tv.accepted = false
	tv.consent_path = ""
	tv.open_menu()
	await _shot("02a-aceite")
	tv.accept()
	await _shot("02-menu-vazio")
	tv._field.text = "forró pé de serra"
	await _shot("03-menu-busca")
	for link in ["https://youtu.be/M7lc1UVf-VE", "https://youtu.be/M7lc1UVf-VE?t=60"]:
		tv._field.text = link
		tv.submit()
	await _shot("04-menu-com-player")
	tv.close_menu()
	await _shot("05-tv-no-ar")
	game._set_free_walk(false)
	await _shot("06-na-tacada")
	game.aim_locked = true
	game.options_panel.visible = true
	await _shot("07-mira-travada")
	game.pause_menu.set_open(true)
	await _shot("08-pausa-esconde-o-player")
	game.pause_menu.set_open(false)
	root.size = Vector2i(1920, 1080)
	await _shot("09-janela-1080p")
	print("CAPTURA_SINUCA_YOUTUBE ok")
	quit()
