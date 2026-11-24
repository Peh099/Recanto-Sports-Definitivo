extends SceneTree
## QA of the authored football clips (game/avatar/movimentos_futebol.gd): for
## each clip, five athletes side by side hold it at 0, 25, 50, 75 and 100 %,
## seen almost in profile, and one PNG per clip is saved. Does not
## touch the save (it only reads the local look).
##
##   godot --path . --windowed --resolution 1600x700 -s res://tools/captura_movimentos_futebol.gd -- <pasta> [clip ...] [--fases=0,0.25,0.5,0.75,1]

const PHASES := [0.0, 0.25, 0.5, 0.75, 1.0]

var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var phases: Array = PHASES.duplicate()
	var names: Array = []
	for arg in args.slice(1):
		if String(arg).begins_with("--fases="):
			phases = Array(String(arg).trim_prefix("--fases=").split(",")).map(func(v: String) -> float: return float(v))
		else:
			names.append(arg)
	if names.is_empty():
		names = ["fut_chute", "fut_passe", "fut_carrinho", "fut_derrubado", "fut_defesa_r", "fut_defesa_l",
			"fut_encaixe", "fut_lancamento", "fut_comemora_aviao", "fut_comemora_soco", "fut_comemora_joelho"]
	var stage := Node3D.new()
	root.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#3a3f6b")
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.6
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30, 12)
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("#5aa95e")
	ground.material_override = grass
	stage.add_child(ground)
	var camera := Camera3D.new()
	camera.position = Vector3(0.3, 1.35, 4.3)
	stage.add_child(camera)
	camera.look_at(Vector3(0, 0.45, 0))
	camera.make_current()
	var title := Label3D.new()
	title.font_size = 64
	title.position = Vector3(0, 1.55, -0.5)
	stage.add_child(title)
	# Loaded here: avatar_look.gd needs the autoloads, ready only after start.
	var LOOK: GDScript = load("res://game/avatar/avatar_look.gd")
	var athletes: Array[RefCounted] = []
	for i in PHASES.size():
		var holder := Node3D.new()
		holder.position = Vector3((i - 2) * 1.45, 0, 0)
		holder.rotation.y = 1.15
		stage.add_child(holder)
		var avatar: Node3D = LOOK.attach(holder, LOOK.local_look())
		athletes.append(avatar.get_meta("motion"))
	for name in names:
		title.text = name
		for frame in 12:
			for i in athletes.size():
				athletes[i].animate(name, 1.0 / 30.0, 1.0, false, phases[i], true)
			await _wait(1)
		root.get_texture().get_image().save_png(_out.path_join(String(name) + ".png"))
		print("MOVIMENTO ", name)
	print("CAPTURA_MOVIMENTOS_OK")
	quit(0)
