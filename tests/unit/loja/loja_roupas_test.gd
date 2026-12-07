extends GdUnitTestSuite
## Unit tests for the streetwear clothing and sneakers of the shop
## (game/avatar/avatar_look.gd catalog, game/avatar/roupas/): each piece is
## built, sits in the right slot, has its colors, and socks know where the
## sneakers end.

const LOOK := "res://game/avatar/avatar_look.gd"
const LIST := "res://game/avatar/roupas/roupas.json"
## Slot of each kind of piece, by the start of its part name.
const SLOT_OF := {"top_": "camisa", "pants_": "calça", "shorts_": "calça", "shoes_": "calçados"}

func _script() -> GDScript:
	return load(LOOK) as GDScript

func _built() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LIST))

func _new_items() -> Array:
	var built := _built()
	var out: Array = []
	var catalog: Dictionary = _script().get("CATALOG")
	for id in catalog:
		if built.has(catalog[id].get("part", "")):
			out.append(catalog[id])
	return out

func test_shop_has_many_new_pieces() -> void:
	# Arrange / Act
	var items := _new_items()
	# Assert: several tops, pants and sneakers, each in more than one color.
	assert_int(items.size()).is_greater_equal(25)
	assert_int(_built().size()).is_greater_equal(14)

func test_every_piece_sits_in_its_slot() -> void:
	# The mesh shorts once landed in "calçados" (their part starts with "sho").
	for item in _new_items():
		for prefix in SLOT_OF:
			if String(item.part).begins_with(prefix):
				assert_str(item.slot).override_failure_message("%s em %s" % [item.name, item.slot]).is_equal(SLOT_OF[prefix])

func test_every_piece_has_colors_and_a_mesh() -> void:
	for item in _new_items():
		assert_bool(item.has("colors") and not (item.colors as Array).is_empty()).is_true()
		assert_bool(ResourceLoader.exists("res://game/avatar/roupas/%s.res" % item.part)).is_true()

func test_every_piece_follows_body_bones() -> void:
	var built := _built()
	for part in built:
		var bones: Array = built[part]
		assert_bool(bones.has("Hips") or bones.has("Foot.L")).override_failure_message("%s sem ossos do corpo" % part).is_true()

func test_socks_know_where_every_sneaker_ends() -> void:
	var tops: Dictionary = _script().get("SHOE_TOPS")
	for part in _built():
		if String(part).begins_with("shoes_"):
			assert_bool(tops.has(part)).override_failure_message("%s sem altura para a meia" % part).is_true()

func test_every_shop_item_has_a_visible_icon() -> void:
	# The low sock's icon came out empty (the shoe hid it in the icon's pose).
	var catalog: Dictionary = _script().get("CATALOG")
	for id in catalog:
		if catalog[id].get("bots_only", false):
			# Never in the shop (loja_ui.gd skips them): only bots wear these.
			continue
		var path := "res://game/avatar/loja/icones/%s.png" % id
		assert_bool(FileAccess.file_exists(path)).override_failure_message("%s sem ícone" % id).is_true()
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		var used := image.get_used_rect()
		assert_int(used.size.x * used.size.y).override_failure_message("ícone vazio: %s" % id).is_greater(image.get_width() * image.get_height() / 50)
