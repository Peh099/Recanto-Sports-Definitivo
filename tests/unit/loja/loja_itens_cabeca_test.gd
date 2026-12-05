extends GdUnitTestSuite
## Unit tests for the head and face shop items (game/avatar/avatar_look.gd
## catalog, game/avatar/itens/): every one is rebuilt, none can disappear in
## a bulky haircut, and glasses have a lens color apart from the frame.

const LOOK := "res://game/avatar/avatar_look.gd"
const LIST := "res://game/avatar/itens/itens.json"
const HEAD_SLOTS := ["cabeça", "rosto", "orelhas"]

func _catalog() -> Dictionary:
	return (load(LOOK) as GDScript).get("CATALOG")

func _rebuilt() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LIST))

func _rebuilt_folders() -> Dictionary:
	var out := {}
	var piece_sets: Array = (load(LOOK) as GDScript).get("PIECE_SETS")
	for entry in piece_sets:
		if not FileAccess.file_exists(entry[0]):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(entry[0]))
		if parsed is Dictionary:
			for part in parsed:
				out[part] = String(entry[1])
	return out

func test_every_head_and_face_item_uses_a_rebuilt_mesh() -> void:
	# Arrange
	var rebuilt := _rebuilt_folders()
	# Act / Assert
	for id in _catalog():
		var item: Dictionary = _catalog()[id]
		if item.slot in HEAD_SLOTS:
			assert_bool(rebuilt.has(item.part)).override_failure_message("%s (%s) sem malha refeita" % [id, item.part]).is_true()
			if rebuilt.has(item.part):
				assert_bool(ResourceLoader.exists("%s/%s.res" % [rebuilt[item.part], item.part])).is_true()

func test_no_headwear_can_disappear_in_the_hair() -> void:
	# A hat cuts the hair above its brim; a band opens the hair round it.
	for id in _catalog():
		var item: Dictionary = _catalog()[id]
		if item.slot == "cabeça":
			var handled: bool = item.has("hair_clip") or item.has("hair_band")
			assert_bool(handled).override_failure_message("%s some dentro do cabelo" % id).is_true()

func test_bands_open_a_slot_wider_than_nothing() -> void:
	for id in _catalog():
		var item: Dictionary = _catalog()[id]
		if item.has("hair_band"):
			var band: Array = item.hair_band
			# Top line above the bottom line at the forehead and at the back.
			assert_float(float(band[2])).is_greater(float(band[0]))
			assert_float(float(band[3])).is_greater(float(band[1]))

func test_glasses_have_their_own_lens_color() -> void:
	for id in _catalog():
		var item: Dictionary = _catalog()[id]
		if item.slot == "rosto":
			assert_int((item.colors as Array).size()).is_greater_equal(2)

func test_rebuilt_items_have_no_stray_vertices() -> void:
	# Every rebuilt item sits at the head or the neck (rest pose, skeleton
	# space): a vertex near the floor is a stray one (zero-area faces turned
	# into points at the origin), which also wrecks the shop icon's framing.
	for part in _rebuilt():
		var mesh := load("res://game/avatar/itens/%s.res" % part) as Mesh
		assert_float(mesh.get_aabb().position.y).override_failure_message("%s tem vértice solto em y=%.2f" % [part, mesh.get_aabb().position.y]).is_greater(0.35)
