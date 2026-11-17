extends SceneTree
## Renders the shop's clothing and sneakers on the base athlete, named:
##   roupas_frente.png  every top and pair of pants, full body from the front
##   roupas_34.png      the same from three-quarters
##   tenis.png          every pair of sneakers, close on the feet, 3/4
## Only items of the given slots; with "novos" only the streetwear pieces
## (game/avatar/roupas). Run it through tools/rodar_oculto.sh:
##
##   tools/rodar_oculto.sh tools/captura_roupas.gd <pasta-de-saida> [novos]

const PER_ROW := 7
const SPACING := 1.25
const ROW_GAP := 3.0
const NEW_PARTS := "res://game/avatar/roupas/roupas.json"

var LOOK
var _out := ""
var _pages: Array = []
var _page := -1
var _row := 0
var _shots: Array[Image] = []
var _frames := 0
var _stage: Node3D
var _camera: Camera3D

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_roupas"
	DirAccess.make_dir_recursive_absolute(_out)
	LOOK = load("res://game/avatar/avatar_look.gd")
	var only_new := args.has("novos")
	var new_parts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NEW_PARTS)) if FileAccess.file_exists(NEW_PARTS) else {}
	var clothes: Array = []
	var shoes: Array = []
	for id in LOOK.CATALOG:
		var item: Dictionary = LOOK.CATALOG[id]
		if only_new and not new_parts.has(item.get("part", "")):
			continue
		var look: Dictionary = LOOK.clean({"hair_style": 13, "equipped": {item.slot: id}})
		if item.slot in ["camisa", "calça"]:
			clothes.append([String(item.name), look])
		elif item.slot == "calçados":
			shoes.append([String(item.name), look])
	# Low: feet to the top of the head (full body); the shoes band is low.
	_pages = [["roupas_frente", clothes, 0.0, Vector2(-0.05, 1.35)], ["roupas_34", clothes, 0.6, Vector2(-0.05, 1.35)],
		["tenis", shoes, 0.75, Vector2(-0.03, 0.32)]]
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(_camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 25, 0)
	root.add_child(light)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#232943")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.55
	root.add_child(world)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames != 1 and _frames % 6 != 0:
		return false
	if _page >= 0:
		_shots.append(root.get_texture().get_image())
		var rows := ceili(_pages[_page][1].size() / float(PER_ROW))
		if _row + 1 < rows:
			_row += 1
			_aim()
			return false
		_save_page()
	_page += 1
	while _page < _pages.size() and _pages[_page][1].is_empty():
		_page += 1
	if _page >= _pages.size():
		print("captura_roupas: pronto em %s" % _out)
		quit(0)
		return true
	_row = 0
	_shots.clear()
	_build(_pages[_page])
	_aim()
	return false

func _aim() -> void:
	var page: Array = _pages[_page]
	var band: Vector2 = page[3]
	var count := mini(page[1].size(), PER_ROW)
	var screen := Vector2(root.get_visible_rect().size)
	var tall := band.y - band.x
	var spacing := SPACING if band.y > 1.0 else 0.62
	_camera.size = maxf(tall, count * spacing * screen.y / screen.x)
	_camera.position = Vector3(0, -_row * ROW_GAP + (band.x + band.y) * 0.5, 6.0)
	_camera.current = true

func _save_page() -> void:
	var page: Array = _pages[_page]
	var band: Vector2 = page[3]
	var first := _shots[0]
	var height := int(first.get_height() * (band.y - band.x) / _camera.size)
	var top := int((first.get_height() - height) * 0.5)
	var sheet := Image.create(first.get_width(), height * _shots.size(), false, first.get_format())
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, top, first.get_width(), height), Vector2i(0, height * i))
	sheet.save_png(_out.path_join("%s.png" % page[0]))

func _build(page: Array) -> void:
	if _stage != null:
		_stage.free()
	_stage = Node3D.new()
	root.add_child(_stage)
	var entries: Array = page[1]
	var band: Vector2 = page[3]
	var spacing := SPACING if band.y > 1.0 else 0.62
	for i in entries.size():
		var spot := Node3D.new()
		_stage.add_child(spot)
		var column := i % PER_ROW
		var row := i / PER_ROW
		spot.position = Vector3((column - (mini(entries.size(), PER_ROW) - 1) * 0.5) * spacing, -row * ROW_GAP, 0)
		spot.rotation.y = float(page[2])
		LOOK.attach(spot, entries[i][1])
		var tag := Label3D.new()
		tag.text = String(entries[i][0])
		tag.font_size = 22
		tag.pixel_size = 0.0028 if band.y > 1.0 else 0.0014
		tag.position = spot.position + Vector3(0, band.y - 0.04, 0.6)
		tag.modulate = Color("#fff3da")
		_stage.add_child(tag)
