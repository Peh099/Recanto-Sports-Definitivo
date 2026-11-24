extends SceneTree
## QA of the golf courses' layout: every hole of each course drawn by the
## mini map (game/golf/mapa_golfe.gd), side by side, one picture per course
## (tee at the bottom of each, the cup at the top), with each hole's name,
## par and length. Movers drawn where they are at the clock 0.
##
##   tools/rodar_oculto.sh tools/mapas_golfe.gd <pasta-de-saida>

const COURSE := preload("res://game/golf/campo_golfe.gd")
const MAP := preload("res://game/golf/mapa_golfe.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	for c in COURSE.course_count():
		COURSE.use(c)
		var board := Control.new()
		board.size = Vector2(1280, 720)
		root.add_child(board)
		var back := ColorRect.new()
		back.color = Color("#2b3a2e")
		back.size = board.size
		board.add_child(back)
		var w := 1280.0 / COURSE.count()
		for i in COURSE.count():
			var h := COURSE.hole(i)
			var map := MAP.new()
			map.position = Vector2(i * w + 4, 34)
			map.size = Vector2(w - 8, 680)
			board.add_child(map)
			map.set_hole(h)
			var name := Label.new()
			name.text = "%d %s\npar %d · %d m" % [i + 1, h.name, int(h.par), roundi(COURSE.length(h))]
			name.position = Vector2(i * w + 6, 0)
			name.add_theme_font_size_override("font_size", 11)
			board.add_child(name)
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := out.path_join("mapas_%s.png" % COURSE.COURSES[c].id)
		root.get_texture().get_image().save_png(path)
		print("MAPA ", path)
		board.queue_free()
		await process_frame
	quit(0)
