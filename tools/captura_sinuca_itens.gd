extends SceneTree
## Every arm, wrist and hand item of the shop, as the shop draws it and as the
## pool table does in third person: one sheet per item (top row the shop, bottom
## row the table; the cue arm from the front and the side, then the free arm).
## Without ids, all of them; ids joined by commas are worn together.
##
##   tools/rodar_oculto.sh tools/captura_sinuca_itens.gd <pasta-de-saida> [gloves top_hoodie,watch ...]
var out := ""
var cam: Camera3D
const CELL := Vector2i(480, 480)

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	_run.call_deferred()

func _grab() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im.get_region(Rect2i((im.get_width() - CELL.x) / 2, (im.get_height() - CELL.y) / 2, CELL.x, CELL.y))

func _bone(model: Node, n: String) -> Vector3:
	var sk: Skeleton3D = model.get_meta("motion").experimental_skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	var LOOK: GDScript = load("res://game/avatar/avatar_look.gd")
	var MOT: GDScript = load("res://game/billiards/motion.gd")
	var ids: Array = []
	if args.size() > 1:
		ids = Array(args.slice(1))
	else:
		for id in LOOK.CATALOG:
			if LOOK.CATALOG[id].slot in ["pulsos", "braços"]:
				ids.append(id)
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#59607a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.6
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	stage.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 30
	stage.add_child(cam)
	cam.make_current()
	for group in ids:
		var equipped := {}
		for id in String(group).split(","):
			if not LOOK.CATALOG.has(id):
				printerr("item desconhecido: ", id)
				continue
			equipped[LOOK.CATALOG[id].slot] = id
		var look: Dictionary = LOOK.clean({"equipped": equipped})
		var sheet := Image.create(CELL.x * 4, CELL.y * 2, false, Image.FORMAT_RGBA8)
		# Shop
		var holder := Node3D.new()
		stage.add_child(holder)
		var model = LOOK.attach(holder, look)
		for i in 20: await process_frame
		var col := 0
		for s in [".L", ".R"]:
			var h := _bone(model, "Hand" + s)
			var e := _bone(model, "Forearm" + s)
			var out_dir := signf(h.x) * Vector3.RIGHT
			for v in [Vector3(0, 0.15, 1.3) + out_dir * 0.5, out_dir * 1.35 + Vector3(0, 0.15, -0.3)]:
				cam.look_at_from_position(h.lerp(e, 0.35) + v, h.lerp(e, 0.35))
				sheet.blit_rect(await _grab(), Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, 0))
				col += 1
		holder.free()
		# Pool
		var pool := Node3D.new()
		stage.add_child(pool)
		var shooter = MOT.new()
		shooter.build(pool, look, 0)
		_stand(shooter)
		for i in 5: await process_frame
		col = 0
		for s in [".L", ".R"]:
			var sk: Skeleton3D = shooter.animator.experimental_skeleton
			var h: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hand" + s)).origin
			var e: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Forearm" + s)).origin
			var out_dir := signf(h.x) * Vector3.RIGHT
			for v in [Vector3(0, 0.15, 1.5) + out_dir * 0.5, out_dir * 1.55 + Vector3(0, 0.15, -0.3)]:
				cam.look_at_from_position(h.lerp(e, 0.35) + v, h.lerp(e, 0.35))
				sheet.blit_rect(await _grab(), Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, CELL.y))
				col += 1
		pool.free()
		sheet.save_png(out.path_join(String(group).replace(",", "+") + ".png"))
		print("CAPTURA ", group)
	quit(0)

func _stand(shooter) -> void:
	for i in 90:
		shooter.update(1.0 / 60, shooter.track, Vector3(0, 0, 1), false, Vector3.ZERO, Vector3.RIGHT, 0.0, 0.0)
