extends SceneTree
## Renders the athlete's head at a given size with everything that rides on
## it, close up (neck up), rows of athletes seen from the front, each named:
##   cabelos.png   every hair cut
##   itens.png     every head, face, ear and neck item
##   rostos.png    eye, mouth and brow styles, beards, face and ear sizes
##   perfil.png    a few looks from the side and three-quarters
##   combinacoes.png  each head item (columns) on the bulkiest hair cuts (rows)
##   itens_34.png  every head, face, ear and neck item seen from three-quarters
## Run it through tools/rodar_oculto.sh, with the head size (0..1, the
## project setting recanto/avatar/escala_cabeca) to render:
##
##   tools/rodar_oculto.sh tools/captura_cabeca.gd <pasta-de-saida> [escala]

## avatar_look.gd, loaded once the autoloads it uses exist.
var LOOK
const PER_ROW := 8
const SPACING := 0.62
const ROW_GAP := 4.0
## Height framed per row (m, from the floor): neck to above the tallest hair.
const FRAME_LOW := 0.62
const FRAME_HIGH := 1.42
## Slots of items worn on or around the head.
const HEAD_SLOTS := ["cabeça", "rosto", "orelhas", "pescoço"]

var _out := ""
var _pages: Array = []
var _page := -1
## The row being shot, and the rows shot so far of this page (images).
var _row := 0
var _shots: Array[Image] = []
var _frames := 0
var _stage: Node3D
var _camera: Camera3D

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_cabeca"
	DirAccess.make_dir_recursive_absolute(_out)
	if args.size() > 1 and args[1].is_valid_float():
		ProjectSettings.set_setting("recanto/avatar/escala_cabeca", float(args[1]))
	LOOK = load("res://game/avatar/avatar_look.gd")
	var base: Dictionary = LOOK.clean({})
	var hair: Array = []
	for i in LOOK.HAIR_STYLES.size():
		hair.append([LOOK.HAIR_STYLES[i], {"hair_style": i}])
	var items: Array = []
	for id in LOOK.CATALOG:
		var entry: Dictionary = LOOK.CATALOG[id]
		if entry.slot in HEAD_SLOTS:
			items.append([String(entry.name), {"hair_style": 13, "equipped": {entry.slot: id}}])
	var faces: Array = []
	for i in LOOK.EYE_STYLES.size():
		faces.append(["Olhos: " + LOOK.EYE_STYLES[i], {"eye_style": i}])
	for i in LOOK.MOUTH_STYLES.size():
		faces.append(["Boca: " + LOOK.MOUTH_STYLES[i], {"mouth": i}])
	for i in LOOK.BROW_STYLES.size():
		faces.append(["Sobrancelha: " + LOOK.BROW_STYLES[i], {"brow_style": i}])
	for i in LOOK.BEARD_STYLES.size():
		faces.append(["Barba: " + LOOK.BEARD_STYLES[i], {"beard": i}])
	for entry in [["Rosto largo", {"face": 1.0}], ["Rosto fino", {"face": -1.0}], ["Orelha grande", {"ears": 1.0}],
			["Orelha pequena", {"ears": -1.0}], ["Nariz grande", {"nose_size": 1.0}], ["Olhos grandes", {"eye_size": 1.0}],
			["Mais alto", {"height": 1.0}], ["Mais baixo", {"height": -1.0}], ["Mais forte", {"weight": 1.0}]]:
		faces.append(entry)
	_pages = [["cabelos", hair, false], ["itens", items, false], ["rostos", faces, false],
		["perfil", [["Cachos curtos", {"hair_style": 13}], ["Afro alto", {"hair_style": 4}],
			["Boné", {"hair_style": 1, "equipped": _first_item("cabeça")}], ["Óculos", {"hair_style": 0, "equipped": _first_item("rosto")}]], true]]
	var items_turned: Array = []
	for entry in items:
		items_turned.append([entry[0], entry[1].duplicate(true)])
	_pages.append(["itens_34", items_turned, "tres_quartos"])
	# Every head item on each bulky cut: does the hair swallow it?
	var bulky := [0, 3, 4, 8, 14, 19]
	var worn: Array = []
	for id in LOOK.CATALOG:
		var entry: Dictionary = LOOK.CATALOG[id]
		if entry.slot in ["cabeça", "rosto", "orelhas"]:
			worn.append([id, entry])
	var combos: Array = []
	for style in bulky:
		for item in worn:
			combos.append(["%s + %s" % [LOOK.HAIR_STYLES[style], item[1].name], {"hair_style": style, "equipped": {item[1].slot: item[0]}}])
	_pages.append(["combinacoes", combos, false, worn.size()])
	for page in _pages:
		for entry in page[1]:
			var look: Dictionary = base.duplicate(true)
			for key in entry[1]:
				look[key] = entry[1][key]
			entry[1] = look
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

## The first catalog item of [param slot], as an equipped dictionary.
func _first_item(slot: String) -> Dictionary:
	for id in LOOK.CATALOG:
		if LOOK.CATALOG[id].slot == slot:
			return {slot: id}
	return {}

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames != 1 and _frames % 6 != 0:
		return false
	if _page >= 0:
		_shots.append(root.get_texture().get_image())
		var rows := ceili(_pages[_page][1].size() / float(_per_row(_pages[_page])))
		if _row + 1 < rows:
			_row += 1
			_aim(_row, mini(_pages[_page][1].size(), _per_row(_pages[_page])))
			return false
		_save_page()
	_page += 1
	if _page >= _pages.size():
		print("captura_cabeca: pronto em %s (escala %.2f)" % [_out, float(ProjectSettings.get_setting("recanto/avatar/escala_cabeca", 0.75))])
		quit(0)
		return true
	_row = 0
	_shots.clear()
	_build(_pages[_page])
	_aim(0, mini(_pages[_page][1].size(), _per_row(_pages[_page])))
	return false

## Points the camera at row [param row] of a page of [param count] athletes.
## Athletes per row of [param page] (its 4th entry, or PER_ROW).
func _per_row(page: Array) -> int:
	return int(page[3]) if page.size() > 3 else PER_ROW

func _aim(row: int, count: int) -> void:
	var width := count * SPACING
	var tall := FRAME_HIGH - FRAME_LOW
	var screen := Vector2(root.get_visible_rect().size)
	_camera.size = maxf(tall, width * screen.y / screen.x)
	_camera.position = Vector3(0, -row * ROW_GAP + (FRAME_LOW + FRAME_HIGH) * 0.5, 6.0)
	_camera.current = true

## Stacks the rows shot (each cropped to its framed band) into one image.
func _save_page() -> void:
	var first := _shots[0]
	var screen := Vector2(first.get_width(), first.get_height())
	var band := int(screen.y * (FRAME_HIGH - FRAME_LOW) / _camera.size)
	var top := int((screen.y - band) * 0.5)
	var sheet := Image.create(first.get_width(), band * _shots.size(), false, first.get_format())
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, top, first.get_width(), band), Vector2i(0, band * i))
	sheet.save_png(_out.path_join("%s.png" % _pages[_page][0]))

func _build(page: Array) -> void:
	if _stage != null:
		_stage.free()
	_stage = Node3D.new()
	root.add_child(_stage)
	var entries: Array = page[1]
	var turned: Variant = page[2]
	var per_row := _per_row(page)
	for i in entries.size():
		var spot := Node3D.new()
		_stage.add_child(spot)
		var column := i % per_row
		var row := i / per_row
		spot.position = Vector3((column - (mini(entries.size(), per_row) - 1) * 0.5) * SPACING, -row * ROW_GAP, 0)
		# Front views face the camera (+z); turned ones show side and 3/4.
		if turned is String:
			spot.rotation.y = PI * 0.3
		else:
			spot.rotation.y = [PI * 0.5, PI * 0.25, PI * 0.5, PI * 0.25][column % 4] if turned else 0.0
		LOOK.attach(spot, entries[i][1])
		var tag := Label3D.new()
		tag.text = String(entries[i][0])
		tag.font_size = 22
		tag.pixel_size = 0.0018
		tag.position = spot.position + Vector3(0, FRAME_HIGH - 0.05, 0.4)
		tag.modulate = Color("#fff3da")
		_stage.add_child(tag)
