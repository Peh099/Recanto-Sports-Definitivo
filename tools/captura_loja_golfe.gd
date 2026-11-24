extends SceneTree
## QA of the golfe items of the shop (game/avatar/avatar_look.gd "sport":
## "golfe"): the shop on the "Golfe" filter, a kit being tried on, and the
## base athlete in a whole golf outfit (polo kit, visor, glove, golf shoes,
## club bag) from the front, the back, the left hand and the feet. The saved
## inventory is copied before and restored after.
##
##   tools/rodar_oculto.sh tools/captura_loja_golfe.gd <pasta-de-saida>

const BACKUP := "user://atleta_inventario.captura_loja_golfe.cfg"
const OUTFIT := {"roupa": "uniform_golfe_verde_clube", "cabeça": "viseira_golfe", "pulsos": "luva_golfe_branca",
	"calçados": "sapato_golfe_classico", "costas": "bolsa_tacos_verde"}
var _out := ""
var LOOK: GDScript

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/save_seguro.gd").protect(self, BACKUP)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("CAPTURA ", name)

func _run() -> void:
	LOOK = load("res://game/avatar/avatar_look.gd")
	# The shop, on the Golfe filter, then a kit tried on.
	var menu: Node = load("res://game/ui/menu.tscn").instantiate()
	root.add_child(menu)
	await _wait(1.0)
	menu.call("_open_wardrobe", 2)
	await _wait(0.3)
	var wardrobe: Node = menu.get("_wardrobe")
	wardrobe.call("open_section", 2)
	await _wait(0.8)
	wardrobe.get("shop").call("_set_category", "golfe")
	await _wait(1.0)
	_shot("loja_filtro_golfe")
	wardrobe.call("_preview", "uniform_golfe_ceu_listrado")
	await _wait(0.8)
	_shot("loja_provando_ceu_listrado")
	wardrobe.call("_preview", "bolsa_tacos_vermelha")
	await _wait(0.8)
	_shot("loja_provando_bolsa_vermelha")
	menu.queue_free()
	await _wait(0.3)
	# The athlete in a whole golf outfit.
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
	var look: Dictionary = LOOK.local_look().duplicate(true)
	look.equipped = OUTFIT.duplicate()
	var athlete := Node3D.new()
	stage.add_child(athlete)
	LOOK.attach(athlete, LOOK.clean(look))
	var camera := Camera3D.new()
	camera.fov = 30.0
	stage.add_child(camera)
	camera.make_current()
	# Front, back, the left hand (the glove) and the feet (the shoes).
	# The athlete faces +z.
	for view in [["atleta_golfe_frente", Vector3(0.6, 1.0, 3.2), Vector3(0, 0.75, 0)],
			["atleta_golfe_costas", Vector3(-0.8, 1.1, -3.0), Vector3(0, 0.8, 0)],
			["atleta_golfe_luva", Vector3(-1.0, 0.8, 1.2), Vector3(-0.35, 0.62, 0)],
			["atleta_golfe_sapatos", Vector3(0.7, 0.4, 1.3), Vector3(0, 0.05, 0)]]:
		camera.position = view[1]
		camera.look_at(view[2], Vector3.UP)
		await _wait(0.6)
		_shot(view[0])
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit(0)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
