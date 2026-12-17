extends SceneTree
## Counts the skin that shows through the clothes: every shop top and bottom is
## worn in several poses (walking, running, throwing, pool with the cue, chalk
## and shot) and the skin that should be covered (spatial_athlete_face.gdshader,
## cover()) is painted magenta; prints the magenta pixels of each garment, and
## saves the worst view of each.
##
##   tools/rodar_oculto.sh tools/medir_roupa_vazando.gd <pasta-de-saida> [--sem-recolher] [peça ...]
## --sem-recolher measures with the covered skin left where it was.
const CELL := Vector2i(420, 620)
const CLIPS := ["idle", "run", "jump_rise", "recieve", "fut_chute", "fut_defesa_r", "fut_comemora_soco"]
const PHASES := [0.2, 0.5, 0.8]
const ANGLES := [20.0, 100.0, 180.0, 260.0]
const MAGENTA_CODE := "ALBEDO = col;\n\tif (cover(vec3(UV.x, UV.y, UV2.x)).x > 0.3) { ALBEDO = vec3(0.0); EMISSION = vec3(4.0, 0.0, 4.0); }"
var _cam: Camera3D
var _paint: Shader
var _depth := -1.0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	_run.call_deferred()

func _grab() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im.get_region(Rect2i((im.get_width() - CELL.x) / 2, (im.get_height() - CELL.y) / 2, CELL.x, CELL.y))

func _leaks(im: Image) -> int:
	var data := im.get_data()
	var count := 0
	for i in range(0, data.size(), 3):
		if data[i] > 190 and data[i + 2] > 190 and data[i + 1] < 90:
			count += 1
	return count

func _paint_skin(model: Node) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			var material := part.get_surface_override_material(surface) as ShaderMaterial
			if material != null and material.shader != null and material.shader.resource_path.ends_with("spatial_athlete_face.gdshader"):
				material.shader = _paint
				if _depth >= 0.0:
					material.set_shader_parameter("cover_depth", _depth)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	if args.has("--sem-recolher"):
		args.erase("--sem-recolher")
		_depth = 0.0
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	var LOOK: GDScript = load("res://game/avatar/avatar_look.gd")
	var POOL: GDScript = load("res://game/billiards/motion.gd")
	var source: Shader = load("res://game/avatar/spatial_athlete_face.gdshader")
	_paint = Shader.new()
	_paint.code = source.code.replace("ALBEDO = col;", MAGENTA_CODE)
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
	_cam = Camera3D.new()
	_cam.fov = 18
	stage.add_child(_cam)
	_cam.make_current()
	var seen := {}
	var total := 0
	for id in LOOK.CATALOG:
		var item: Dictionary = LOOK.CATALOG[id]
		var part: String = item.get("part", "")
		if not item.slot in ["camisa", "calça"] or seen.has(part) or (not args.is_empty() and not id in args):
			continue
		seen[part] = true
		var look: Dictionary = LOOK.clean({"hair_style": 1, "equipped": {item.slot: id}})
		var sum := 0
		var worst := 0
		var worst_name := ""
		var worst_image: Image = null
		var by_pose := {}
		for pose in CLIPS + ["sinuca_parado", "sinuca_giz", "sinuca_mira", "sinuca_anda"]:
			var holder := Node3D.new()
			stage.add_child(holder)
			var pool := String(pose).begins_with("sinuca")
			var shooter = null
			var model: Node3D
			if pool:
				shooter = POOL.new()
				shooter.build(holder, look, 0)
				model = shooter.figure
			else:
				model = LOOK.attach(holder, look)
			_paint_skin(model)
			for phase in ([0.5] if pool else PHASES):
				if pool:
					for i in 100:
						var goal: float = shooter.track + (0.8 if pose == "sinuca_anda" else 0.0)
						shooter.update(1.0 / 60, goal, Vector3(0, 0, 1), pose == "sinuca_mira", Vector3(0, 0.8, 0), Vector3.RIGHT, 0.0, 0.5 if pose == "sinuca_giz" else 0.0)
				else:
					var motion = model.get_meta("motion")
					motion.alive = 0.0
					for i in 20:
						motion.animate(pose, phase, 1.0, true, 0.0, true)
				var rig: Skeleton3D = model.get_meta("motion").experimental_skeleton
				var chest := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Head")).origin - Vector3(0, 0.25, 0)
				for angle in ANGLES:
					var dir := Vector3(sin(deg_to_rad(angle)), 0.25, cos(deg_to_rad(angle)))
					_cam.look_at_from_position(chest + dir * 5.0, chest)
					var im := await _grab()
					var count := _leaks(im)
					sum += count
					by_pose[pose] = int(by_pose.get(pose, 0)) + count
					if count > worst or worst_image == null:
						worst = count
						worst_image = im
						worst_name = "%s %.1f %d°" % [pose, phase, angle]
			holder.free()
		total += sum
		worst_image.save_png(out.path_join(String(id) + ".png"))
		print("VAZA %-24s %6d  pior %5d em %s  %s" % [id, sum, worst, worst_name, by_pose])
	print("VAZA TOTAL ", total)
	quit()
