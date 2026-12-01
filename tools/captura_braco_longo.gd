extends SceneTree
## Captures one athlete on a plain floor to check the arm length baked into
## the model (game/avatar/arm_lengthen.gd) and the body physics
## (game/avatar/body_guard.gd): standing (idle clip), arms out to the sides
## (the whole arm stretched evenly, hands the same size) and arms crossed in
## front of the body (the guard must keep them out of the trunk and head).
## Front and side view of each, plus the numbers in medidas.txt.
##
##   tools/rodar_oculto.sh tools/captura_braco_longo.gd <pasta-de-saida>

var LOOK: GDScript
var MOTION: GDScript
var COLLIDER: GDScript
const POSES := ["parado", "bracos-abertos", "bracos-cruzados", "maos-na-cabeca"]
const VIEWS := ["frente", "lado"]
const FRAMES_PER_POSE := 40

var _out := ""
var _frames := 0
var _athlete: Node3D
var _avatar: Node3D
var _motion
var _camera: Camera3D
var _report: PackedStringArray = []

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	LOOK = load("res://game/avatar/avatar_look.gd")
	MOTION = load("res://game/avatar/athlete_motion.gd")
	COLLIDER = load("res://game/avatar/body_collider.gd")
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_braco_longo"
	DirAccess.make_dir_recursive_absolute(_out)
	var world := Node3D.new()
	root.add_child(world)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#c9b48f")
	floor.material_override = mat
	world.add_child(floor)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#9fc3d9")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	world.add_child(env)
	_athlete = Node3D.new()
	world.add_child(_athlete)
	_avatar = LOOK.attach(_athlete, {})
	_motion = _avatar.get_meta("motion")
	_camera = Camera3D.new()
	_camera.fov = 30.0
	world.add_child(_camera)
	_camera.current = true

func _pose(name: String, delta: float) -> void:
	_motion.animate("idle", delta, 1.0, true, -1.0, true)
	var basis := _athlete.global_basis.orthonormalized()
	for side in [-1.0, 1.0]:
		var shoulder = _motion.experimental_shoulder(side)
		var length = _motion.experimental_arm_length(side)
		match name:
			"bracos-abertos":
				var out := (basis * Vector3(side, 0.0, 0.0)).normalized()
				_motion.reach_experimental_arm(side, shoulder + out * length * 0.99, shoulder + Vector3.DOWN,
					out, basis * Vector3(0, -1, 0))
			"bracos-cruzados":
				# Each hand aims through the chest at the other shoulder.
				var goal = _motion.experimental_shoulder(-side) + basis * Vector3(0, -0.12, 0.02)
				_motion.reach_experimental_arm(side, goal, shoulder + basis * Vector3(side * 0.2, -0.3, 0.3),
					basis * Vector3(-side, 0, 0), basis * Vector3(0, 0, -1))
			"maos-na-cabeca":
				# Hands aimed at the middle of the head.
				var head = COLLIDER.head_center(_motion)
				_motion.reach_experimental_arm(side, head, shoulder + basis * Vector3(side, 0.3, -0.2),
					Vector3.UP, basis * Vector3(-side, 0, 0))

func _process(delta: float) -> bool:
	_frames += 1
	var pose_index := _frames / FRAMES_PER_POSE
	if pose_index >= POSES.size():
		var file := FileAccess.open(_out.path_join("medidas.txt"), FileAccess.WRITE)
		file.store_string("\n".join(_report) + "\n")
		print("\n".join(_report))
		print("captura_braco_longo: pronto em %s" % _out)
		return true
	if _frames == 3:
		var sk = _motion.experimental_skeleton
		_report.append("comprimento do braço: %.2f× o esculpido (assado no modelo: %.2f×)" % [
			MOTION.arm_length_scale(), float(sk.get_meta("arm_baked", 1.0))])
		_report.append("ombro→punho: %.3f m (mão: palma a %.3f m do punho)" % [_motion.experimental_arm_length(1.0),
			_motion.palm_surface(1.0)[0].distance_to(COLLIDER.bone(_motion, "Hand.R"))])
	var pose: String = POSES[pose_index]
	# What the guard left on the previous frame (the frame the image shows).
	var after: Dictionary = _avatar.get_meta("body_guard").last_report
	_pose(pose, delta)
	var in_pose := _frames % FRAMES_PER_POSE
	var view: String = VIEWS[0] if in_pose < FRAMES_PER_POSE / 2 else VIEWS[1]
	var eye := Vector3(0.0, 1.0, 3.6) if view == "frente" else Vector3(3.6, 1.0, 0.4)
	_camera.look_at_from_position(eye, Vector3(0, 0.62, 0))
	# The image read now was drawn on the previous frame, with this camera.
	if in_pose == FRAMES_PER_POSE / 2 - 1 or in_pose == FRAMES_PER_POSE - 1:
		root.get_texture().get_image().save_png(_out.path_join("%s-%s.png" % [pose, view]))
		var asked: Array = COLLIDER.self_clearance(_motion)
		_report.append("%-16s %-6s pose pedida %+.3f m (%s) → depois da física %+.3f m (%s)" % [pose, view,
			float(asked[0]), asked[1], float(after.get("gap", INF)), after.get("label", "")])
	return false
