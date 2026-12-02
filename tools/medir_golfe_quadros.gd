extends SceneTree
## Performance of golfe (game/golf/golfe.tscn): the computer plays at real
## speed for a while on each course and every frame is timed (wall clock
## between frames, plus the engine's process and physics times); prints the
## frame-time spread (mean, p95, p99, worst), how many frames passed 33 and
## 50 ms, and each hitch with the game state it happened in. Observations
## only: what counts as too slow is for the reader.
##
##   tools/rodar_oculto.sh tools/medir_golfe_quadros.gd [segundos por campo, ex. 60] [campos, ex. 0,2]
## Append --poses to time animation updates without advancing the match.

const BACKUP := "user://atleta_inventario.medir_golfe_quadros.cfg"
## Where each frame's time went: from its process step to its draw, the draw
## itself, and the rest (physics steps and waiting) (microseconds).
var _marks := {"process": 0, "pre_draw": 0, "post_draw": 0}

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 900.0)
	process_frame.connect(func(): _marks.process = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func(): _marks.pre_draw = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): _marks.post_draw = Time.get_ticks_usec())
	_run.call_deferred()

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var poses := "--poses" in args
	args.erase("--poses")
	var seconds := float(args[0]) if args.size() > 0 else 60.0
	var courses: Array = [0, 1, 2]
	if args.size() > 1:
		courses = []
		for part in String(args[1]).split(","):
			courses.append(int(part))
	for course in courses:
		root.get_node("GameConfig").set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "course": course})
		change_scene_to_file("res://game/golf/golfe.tscn")
		await create_timer(1.0).timeout
		var game := current_scene
		if poses:
			_measure_poses(game, String(game.COURSE.COURSES[course].id))
			continue
		while game.presenting:
			await process_frame
		game.autoplay = true
		var frames: Array = []
		var start := Time.get_ticks_usec()
		var last := start
		while Time.get_ticks_usec() - start < seconds * 1000000.0:
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append({"ms": (now - last) / 1000.0, "state": String(game.state), "hole": game.hole_index + 1,
				"process": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				"physics": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				"draws": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				"tris": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)})
			var f: Dictionary = frames[frames.size() - 1]
			f["to_draw"] = (_marks.pre_draw - _marks.process) / 1000.0
			f["draw"] = (_marks.post_draw - _marks.pre_draw) / 1000.0
			last = now
		_report(String(game.COURSE.COURSES[course].id), frames)
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0)

func _measure_poses(game: Node, course: String) -> void:
	game.set_physics_process(false)
	var golfer = game.golfers[0]
	const STEP := 1.0 / 120.0
	const WARMUP := 240
	const SAMPLES := 1200
	for clip in ["golfe_swing", "golfe_putt"]:
		var cycle := ceili((golfer.motion.clip_length(clip) + 0.65) / STEP)
		var results := PackedFloat64Array()
		for tick in WARMUP + SAMPLES:
			golfer.anim = clip
			golfer.anim_t = (tick % cycle) * STEP
			var start := Time.get_ticks_usec()
			game._animate(STEP)
			if tick >= WARMUP:
				results.push_back(float(Time.get_ticks_usec() - start))
		var total := 0.0
		for sample in results:
			total += sample
		results.sort()
		print("CPU_POSES %s %s · %d atletas · %d amostras · média %.3f ms · mediana %.3f ms · p95 %.3f ms" % [
			course, clip, game.golfers.size(), results.size(), total / results.size() / 1000.0,
			results[results.size() / 2] / 1000.0, results[int(results.size() * 0.95)] / 1000.0])

func _report(id: String, frames: Array) -> void:
	var times: Array = frames.map(func(f: Dictionary) -> float: return float(f.ms))
	times.sort()
	var total := 0.0
	for t in times:
		total += float(t)
	var at := func(q: float) -> float: return float(times[mini(times.size() - 1, int(q * times.size()))])
	var over33 := times.filter(func(t: float) -> bool: return t > 33.4).size()
	var over50 := times.filter(func(t: float) -> bool: return t > 50.0).size()
	var draws := 0.0
	var tris := 0.0
	for f in frames:
		draws = maxf(draws, float(f.draws))
		tris = maxf(tris, float(f.tris))
	print("QUADROS %s: %d quadros, media %.1f ms (%.0f fps), p95 %.1f, p99 %.1f, pior %.1f; >33ms %d, >50ms %d; draw calls ate %d, triangulos ate %.0fk" % [
		id, frames.size(), total / frames.size(), 1000.0 * frames.size() / total, at.call(0.95), at.call(0.99), times[times.size() - 1],
		over33, over50, draws, tris / 1000.0])
	# The hitches, with what the game was doing (by state).
	var by_state := {}
	for f in frames:
		var key := String(f.state)
		if not by_state.has(key):
			by_state[key] = [0, 0.0, 0]
		by_state[key][0] += 1
		by_state[key][1] += float(f.ms)
		if float(f.ms) > 33.4:
			by_state[key][2] += 1
	for key in by_state:
		var s: Array = by_state[key]
		print("  ESTADO %s: %d quadros, media %.1f ms, >33ms %d" % [key, s[0], s[1] / s[0], s[2]])
	var spikes: Array = frames.filter(func(f: Dictionary) -> bool: return float(f.ms) > 50.0)
	spikes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.ms) > float(b.ms))
	for f in spikes.slice(0, 12):
		print("  PICO %.1f ms (buraco %d, %s): process %.1f ms, physics %.1f ms; antes do desenho %.1f, desenho %.1f" % [f.ms, f.hole, f.state, f.process, f.physics, f.get("to_draw", 0.0), f.get("draw", 0.0)])

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
