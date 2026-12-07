extends SceneTree
## Dev tool: renders each friend bot's head (volleyball/catalog.gd LOOKS) next
## to their photo, one sheet, for tuning the looks.
## godot --path . --rendering-method gl_compatibility -s res://tools/comparar_bots_fotos.gd -- --fotos "D:/Jogos/fotos skins"
## Saves production/qa/evidence/bots-visual-<date>/comparacao.png.

## Loaded at run time: the autoloads these scripts use exist only then.
var CATALOG: GDScript
var LOOK: GDScript
const CELL := 300

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	CATALOG = load("res://game/volleyball/catalog.gd")
	LOOK = load("res://game/avatar/avatar_look.gd")
	var args := OS.get_cmdline_user_args()
	var at := args.find("--fotos")
	var photos := String(args[at + 1]) if at != -1 and at + 1 < args.size() else ""
	var folder := ProjectSettings.globalize_path("res://production/qa/evidence/bots-visual-%s" % Time.get_date_string_from_system())
	DirAccess.make_dir_recursive_absolute(folder)
	var names: Array = CATALOG.LOOKS.keys()
	var sheet := Image.create(CELL * 4, CELL * 2 * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#14172b"))
	for index in names.size():
		var bot := String(names[index])
		var head := await _render(CATALOG.bot_look(bot, Color("#60e3bb")))
		var col := index % 4
		var row := (index / 4) * 2
		var photo := Image.load_from_file(photos.path_join(bot.to_lower() + ".jpg")) if not photos.is_empty() else null
		if photo != null:
			var edge := mini(photo.get_width(), photo.get_height())
			photo = photo.get_region(Rect2i((photo.get_width() - edge) / 2, (photo.get_height() - edge) / 2, edge, edge))
			photo.resize(CELL, CELL)
			photo.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(photo, Rect2i(0, 0, CELL, CELL), Vector2i(col * CELL, row * CELL))
		if head != null:
			head.convert(Image.FORMAT_RGBA8)
			sheet.blend_rect(head, Rect2i(0, 0, CELL, CELL), Vector2i(col * CELL, (row + 1) * CELL))
		if head != null:
			head.save_png(folder.path_join(bot.to_lower() + ".png"))
		print("[bots] ", bot)
	var path := folder.path_join("comparacao.png")
	print("[bots] folha: ", path, " ", error_string(sheet.save_png(path)))
	quit()

func _render(look: Dictionary) -> Image:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(CELL, CELL)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#2b3150")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.85
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -25, 0)
	light.light_energy = 1.3
	viewport.add_child(light)
	var holder := Node3D.new()
	viewport.add_child(holder)
	LOOK.attach(holder, LOOK.clean(look))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.72
	viewport.add_child(camera)
	camera.position = Vector3(0, 1.1, 5)
	camera.look_at(Vector3(0, 1.1, 0))
	camera.make_current()
	for frame in 4:
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	return image
