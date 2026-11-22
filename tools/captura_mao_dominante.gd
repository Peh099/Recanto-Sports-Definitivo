extends SceneTree
## QA of the dominant hand (right-handed athletes):
##   - volleyball: plays a local 2x2 match with bots and saves the frames where
##     an athlete spikes or serves (volei_<n>_<action>.png), with a red marker
##     on the right palm and a blue one on the left, plus the printed side of
##     the hitting palm relative to the athlete (+ = right);
##   - loading showcase (sports_showcase.gd) in basketball and tennis.
##
##   godot --path . --resolution 1600x900 -s res://tools/captura_mao_dominante.gd -- <pasta-de-saida>

var _out := ""
var _shots := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	create_timer(120.0, true, false, true).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _run() -> void:
	# Loading showcase: basketball dribble, then tennis serve.
	for sport in ["basquete", "tenis"]:
		var cover: CanvasLayer = load("res://game/ui/recanto/sports_showcase.gd").new()
		cover.set("tennis", sport == "tenis")
		root.add_child(cover)
		await _wait(1.6 if sport == "basquete" else 1.05)
		_shot("carregamento_" + sport)
		cover.queue_free()
		await _wait(0.2)
	# Volleyball match.
	root.get_node("GameConfig").set_meta("recanto_volleyball", {"map": 2, "team_size": 2, "points": 7, "allies": [], "rivals": []})
	change_scene_to_file("res://game/volleyball/volleyball.tscn")
	await _wait(6.5)
	var court := current_scene
	load("res://game/volleyball/match_view.gd").camera_mode = 2
	var markers := {}
	var start := Time.get_ticks_msec()
	var seen := {}
	while Time.get_ticks_msec() - start < 40000 and _shots < 6:
		await process_frame
		for s in court.seats:
			if s.motion == null:
				continue
			for right in [true, false]:
				var key := "%d%s" % [s.id, right]
				if not markers.has(key):
					var dot := MeshInstance3D.new()
					var sphere := SphereMesh.new()
					sphere.radius = 0.07
					sphere.height = 0.14
					dot.mesh = sphere
					var paint := StandardMaterial3D.new()
					paint.albedo_color = Color.RED if right else Color.BLUE
					paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					paint.no_depth_test = true
					dot.material_override = paint
					court.add_child(dot)
					markers[key] = dot
				# Model side -1 is the right hand (see volley_animation.gd HIT_SIDE).
				markers[key].global_position = s.motion.palm_surface(-1.0 if right else 1.0)[0]
			var action := String(s.action)
			if action in ["spike", "serve"] and float(s.action_time) > 0.08 and float(s.action_time) < 0.2:
				var tag := "%d_%s_%d" % [s.id, action, int(court.referee.clock)]
				if seen.has(tag):
					continue
				seen[tag] = true
				var hit: Vector3 = s.motion.palm_surface(court.view.ANIMATOR.HIT_SIDE)[0]
				var right_dir: Vector3 = s.body.facing.cross(Vector3.UP)
				var lateral: float = (hit - s.body.position).dot(right_dir)
				print("GOLPE seat=%d %s mão do golpe lado=%+.2f (%s)" % [s.id, action, lateral, "DIREITA" if lateral > 0 else "ESQUERDA"])
				await RenderingServer.frame_post_draw
				_shots += 1
				_shot("volei_%d_%s" % [_shots, action])
	print("CAPTURA_MAO_OK golpes=", _shots)
	quit()
