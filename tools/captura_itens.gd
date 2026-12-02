extends SceneTree
## QA of shop items on the athlete (game/avatar/avatar_look.gd): for each
## group of item ids, the player's own look wearing them, captured from the
## front and in close-ups of the head, the waist (top over shorts), the feet
## and the hands. A group is ids joined by commas; --vistas=a,b picks views,
## --cabelo=N wears hair cut N (avatar_look.gd HAIR_STYLES).
##
##   tools/rodar_oculto.sh tools/captura_itens.gd <pasta-de-saida> uniform_fut_preto_branco cap,top_bomber ...
##
## Files: <first id>_<view>.png. The saved inventory is never written.

const VIEWS := [
	["frente", Vector3(0.0, 0.85, 2.6), Vector3(0, 0.6, 0)],
	["costas", Vector3(-0.4, 0.95, -2.4), Vector3(0, 0.6, 0)],
	["cabeca", Vector3(0.5, 1.15, 1.25), Vector3(0, 0.98, 0)],
	["cabeca_lado", Vector3(1.3, 1.08, 0.2), Vector3(0, 0.98, 0)],
	["cabeca_costas", Vector3(-0.4, 1.15, -1.25), Vector3(0, 0.98, 0)],
	["pescoco", Vector3(0.15, 0.72, 0.75), Vector3(0, 0.6, 0)],
	["cintura", Vector3(0.55, 0.45, 0.8), Vector3(0, 0.4, 0)],
	["pes", Vector3(0.45, 0.22, 0.75), Vector3(0, 0.04, 0)],
	["maos", Vector3(-0.75, 0.55, 0.85), Vector3(-0.35, 0.45, 0)],
	["pe_perto", Vector3(0.38, 0.14, 0.28), Vector3(0.07, 0.04, 0.0)],
]
var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	var LOOK: GDScript = load("res://game/avatar/avatar_look.gd")
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#232943")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.6
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 30.0
	stage.add_child(camera)
	camera.make_current()
	var only: Array = []
	var hair := -1
	for arg in args.slice(1):
		if String(arg).begins_with("--vistas="):
			only = String(arg).trim_prefix("--vistas=").split(",")
		if String(arg).begins_with("--cabelo="):
			hair = int(String(arg).trim_prefix("--cabelo="))
	for group in args.slice(1):
		if String(group).begins_with("--"):
			continue
		var ids: PackedStringArray = String(group).split(",")
		var look: Dictionary = LOOK.local_look().duplicate(true)
		look.equipped = {}
		if hair >= 0:
			look.hair_style = hair
		for id in ids:
			if LOOK.CATALOG.has(id):
				look.equipped[LOOK.CATALOG[id].slot] = id
			else:
				printerr("item desconhecido: ", id)
		var athlete := Node3D.new()
		stage.add_child(athlete)
		LOOK.attach(athlete, LOOK.clean(look))
		await _wait(0.4)
		for view in VIEWS:
			if not only.is_empty() and view[0] not in only:
				continue
			camera.position = view[1]
			camera.look_at(view[2], Vector3.UP)
			await _wait(0.25)
			var name := "%s%s_%s" % [ids[0], "" if hair < 0 else "_cabelo%d" % hair, view[0]]
			root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
			print("CAPTURA ", name)
		athlete.queue_free()
		await _wait(0.1)
	quit(0)
