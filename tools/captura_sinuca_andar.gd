extends SceneTree
## Photographs a player walking freely in the pool bar: one gait cycle from
## the side and one from the front, each as a contact sheet of 8 frames (the
## feet and hips over a stride).
##
##   godot --path . --rendering-method gl_compatibility -s res://tools/captura_sinuca_andar.gd -- --output=res://production/qa/evidence/sinuca-andar-AAAA-MM-DD
var game: Node3D
var output := "res://production/qa/evidence/sinuca-andar"
const FRAMES := 8
const CELL := Vector2i(320, 360)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	_run.call_deferred()

func _tick(seconds: float) -> void:
	for i in ceili(seconds * 60): game._process(1.0 / 60)

func _walk(from: Vector3, to: Vector3) -> void:
	var actor = game.actors[0]
	actor.root.position = from
	game.walk_target = to
	game.walkers[0] = to

## One stride (two steps) photographed [param view] ("lado" or "frente") of
## the walker, FRAMES evenly spread over its gait cycle, in one sheet.
func _sheet(title: String, view: String) -> void:
	var actor = game.actors[0]
	var sheet := Image.create(CELL.x * FRAMES / 2, CELL.y * 2, false, Image.FORMAT_RGBA8)
	var lens := Camera3D.new()
	lens.fov = 50
	root.add_child(lens)
	lens.current = true
	var gait = actor.walk_gait
	var start: float = gait.phase
	for i in FRAMES:
		var wanted := fposmod(start + float(i + 1) / FRAMES, 1.0)
		var guard := 0
		while absf(wrapf(gait.phase - wanted, -0.5, 0.5)) > 0.02 and guard < 240:
			game._process(1.0 / 120)
			guard += 1
		var body: Vector3 = actor.root.global_position
		var forward: Vector3 = actor.root.global_basis.z.normalized()
		var side := forward.cross(Vector3.UP)
		# From the room's side (toward its middle), never through a wall.
		if side.dot(-body) < 0.0:
			side = -side
		var eye := body + (side * 3.4 if view == "lado" else forward * 3.4) + Vector3.UP * 1.0
		lens.look_at_from_position(eye, body + Vector3.UP * 0.75)
		await process_frame
		await process_frame
		var image := root.get_texture().get_image()
		var corner := Vector2i((image.get_width() - CELL.x) / 2, (image.get_height() - CELL.y) / 2)
		sheet.blit_rect(image, Rect2i(corner, CELL), Vector2i((i % (FRAMES / 2)) * CELL.x, (i / (FRAMES / 2)) * CELL.y))
	sheet.save_png(output.path_join(title + ".png"))
	print("[captura] ", title, " fase=", gait.phase)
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
	game.bar.photos.folder = ""
	game._set_free_walk(true)
	# A long straight walk across the bar in front of the table (x), then the sheets mid-way.
	_walk(Vector3(-3.4, 0, 3.0), Vector3(3.4, 0, 3.0))
	_tick(0.8)
	await _sheet("01-andar-lado", "lado")
	_walk(Vector3(-3.4, 0, 3.0), Vector3(3.4, 0, 3.0))
	_tick(0.8)
	await _sheet("02-andar-frente", "frente")
	print("CAPTURA_SINUCA_ANDAR ok")
	quit()
