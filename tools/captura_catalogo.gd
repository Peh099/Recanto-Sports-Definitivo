extends SceneTree
## Every shop item worn by the athlete, 40 to a contact sheet
## (3/4 front; bags and wings from behind).
##   tools/rodar_oculto.sh tools/captura_catalogo.gd <pasta-de-saida>
const COLS := 10
const ROWS := 4
func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	_run.call_deferred()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var LOOK: GDScript = load("res://game/avatar/avatar_look.gd")
	root.content_scale_size = Vector2i(1900, 1060)
	root.size = Vector2i(1900, 1060)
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
	sun.rotation_degrees = Vector3(-38, 25, 0)
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.95 * ROWS
	stage.add_child(cam)
	cam.position = Vector3(0, 0, 20)
	cam.make_current()
	var ids: Array = LOOK.CATALOG.keys()
	for page in ceili(ids.size() / float(COLS * ROWS)):
		var holders := []
		for k in COLS * ROWS:
			var i := page * COLS * ROWS + k
			if i >= ids.size():
				break
			var slot: String = LOOK.CATALOG[ids[i]].slot
			var holder := Node3D.new()
			stage.add_child(holder)
			holder.position = Vector3((k % COLS - (COLS - 1) * 0.5) * 1.38, ((ROWS - 1) * 0.5 - k / COLS) * 1.95 - 0.88, 0)
			holder.rotation_degrees.y = 150.0 if slot == "costas" else 28.0
			var avatar = LOOK.attach(holder, LOOK.clean({"hair_style": 13, "equipped": {slot: ids[i]}}))
			avatar.get_meta("motion").animate("idle", 0.0, 1.0, true, 0.0, true)
			var label := Label3D.new()
			label.text = ids[i]
			label.font_size = 20
			label.position = holder.position + Vector3(0, -0.06, 2)
			stage.add_child(label)
			holders.append_array([holder, label])
		for i in 14: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/catalogo-%d.png" % [out, page + 1])
		for h in holders: h.free()
	quit()
