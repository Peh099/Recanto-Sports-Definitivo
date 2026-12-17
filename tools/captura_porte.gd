extends SceneTree
## Full-body sheet of the athlete's build: one row per look, seen from the
## front, three-quarters, the side and the back, plus a close-up of the face.
##   tools/rodar_oculto.sh tools/captura_porte.gd <saida.png> [porte] [cabeca] [braco] [visual|pecas]
const CELL := Vector2i(400, 620)
var cam: Camera3D
func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	_run.call_deferred()
func _grab() -> Image:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im.get_region(Rect2i((im.get_width() - CELL.x) / 2, (im.get_height() - CELL.y) / 2, CELL.x, CELL.y))
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var keys := ["porte_atletico", "escala_cabeca", "comprimento_braco"]
	for i in 3:
		if args.size() > i + 1 and args[i + 1].is_valid_float():
			ProjectSettings.set_setting("recanto/avatar/" + keys[i], float(args[i + 1]))
	var LOOK: GDScript = load("res://game/avatar/avatar_look.gd")
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8b93a8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.environment.ambient_light_energy = 0.7
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 32, 0)
	stage.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 18
	stage.add_child(cam)
	cam.make_current()
	var looks := [{"hair_style": 13}, {"hair_style": 1, "skin": Color("#e8b48f"), "eye_style": 2, "equipped": ["top_hoodie", "pants_jogger"]},
		{"hair_style": 10, "skin": Color("#5d3623"), "mouth": 7, "equipped": ["uniform_fut_rubro_negro", "glasses_square_preto", "cap", "shoes_court"]}]
	if args.size() > 4:
		looks = []
		for group in args.slice(4):
			looks.append({"hair_style": 13, "equipped": Array(group.split(","))})
	var sheet := Image.create(CELL.x * 5, CELL.y * looks.size(), false, Image.FORMAT_RGBA8)
	for row in looks.size():
		var source: Dictionary = looks[row].duplicate()
		var worn := {}
		for id in source.get("equipped", []):
			if LOOK.CATALOG.has(id): worn[LOOK.CATALOG[id].slot] = id
			else: printerr("item desconhecido: ", id)
		source["equipped"] = worn
		var holder := Node3D.new()
		stage.add_child(holder)
		var avatar = LOOK.attach(holder, LOOK.clean(source))
		var motion = avatar.get_meta("motion")
		motion.alive = 0.0
		motion.animate("idle", 0.0, 1.0, true, 0.0, true)
		for i in 12: await process_frame
		var col := 0
		for a in [0.0, 40.0, 90.0, 180.0]:
			var dir := Vector3(sin(deg_to_rad(a)), 0.06, cos(deg_to_rad(a)))
			cam.look_at_from_position(Vector3(0, 0.86, 0) + dir * 6.3, Vector3(0, 0.86, 0))
			sheet.blit_rect(await _grab(), Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
			col += 1
		var rig: Skeleton3D = motion.experimental_skeleton
		var head := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Head"))
		var face := head.origin + Vector3(0, 0.16, 0)
		cam.look_at_from_position(face + Vector3(0.7, 0.05, 2.3), face)
		sheet.blit_rect(await _grab(), Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
		print("altura da cabeça (osso): ", head.origin.y, " quadril ", (rig.global_transform * rig.get_bone_global_pose(0)).origin.y)
		holder.free()
	sheet.save_png(args[0])
	quit()
