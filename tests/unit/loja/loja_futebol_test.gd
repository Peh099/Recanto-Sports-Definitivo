extends GdUnitTestSuite
## Futebol items of the shop (game/avatar/avatar_look.gd): tagged for the
## "Futebol" filter, priced in the agreed range, with an icon, the kits drawn
## with short sleeves and their own shorts, and the gear (boots, keeper
## gloves, shin guards, armband) built and imported (game/avatar/futebol).

const LOOK := preload("res://game/avatar/avatar_look.gd")

func _soccer() -> Array:
	return LOOK.CATALOG.keys().filter(func(id): return LOOK.CATALOG[id].get("sport", "") == "futebol")

func test_there_are_six_futebol_kits_with_icon_and_price_in_range() -> void:
	var kits: Array = _soccer().filter(func(id): return LOOK.CATALOG[id].slot == "roupa")
	assert_int(kits.size()).is_equal(6)
	for id in _soccer():
		var price := int(LOOK.CATALOG[id].price)
		assert_bool(price >= 60 and price <= 220).override_failure_message("%s: %d" % [id, price]).is_true()
		assert_bool(ResourceLoader.exists("res://game/avatar/loja/icones/%s.png" % id)).override_failure_message(id).is_true()

func test_a_kit_brings_short_sleeves_unless_a_shirt_is_worn() -> void:
	# Arrange
	var look := LOOK.clean({"equipped": {"roupa": "uniform_fut_canarinho"}})
	# Act / Assert: the kit's own top replaces the default tank.
	var parts := LOOK.worn_parts(look)
	assert_bool(parts.has("top_tshirt")).is_true()
	assert_bool(parts.has("top_tank")).is_false()
	# A shirt bought separately still wins.
	var with_shirt := LOOK.clean({"equipped": {"roupa": "uniform_fut_canarinho", "camisa": "top_hoodie"}})
	var shirt_parts := LOOK.worn_parts(with_shirt)
	assert_bool(shirt_parts.has("top_hoodie")).is_true()
	assert_bool(shirt_parts.has("top_tshirt")).is_false()

func test_striped_kits_have_a_pattern_color_and_shorts() -> void:
	for id in ["uniform_fut_preto_branco", "uniform_fut_rubro_negro", "uniform_fut_grena"]:
		var kit: Dictionary = LOOK.CATALOG[id]
		assert_int(int(kit.jersey_pattern)).is_equal(1)
		assert_bool(kit.has("stripe") and kit.has("shorts")).is_true()
	assert_int(int(LOOK.CATALOG["uniform_fut_faixa_azul"].jersey_pattern)).is_equal(2)

func test_every_futebol_gear_part_was_built_and_imported() -> void:
	# Parts of tools/blender/build_futebol.py, listed by tools/importar_roupas.gd.
	var listed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://game/avatar/futebol/futebol.json"))
	assert_bool(listed is Dictionary).is_true()
	for id in _soccer():
		var part := String(LOOK.CATALOG[id].get("part", ""))
		if part.is_empty():
			continue
		assert_bool((listed as Dictionary).has(part)).override_failure_message(id).is_true()
		assert_bool(ResourceLoader.exists("res://game/avatar/futebol/%s.res" % part)).override_failure_message(part).is_true()
	# Cleats are low: the sock shows from their collar up.
	assert_bool(LOOK.SHOE_TOPS.has("shoes_cleats")).is_true()

func test_futebol_gear_covers_boots_gloves_shin_guards_and_armband() -> void:
	var slots := {}
	for id in _soccer():
		slots[LOOK.CATALOG[id].slot] = int(slots.get(LOOK.CATALOG[id].slot, 0)) + 1
	assert_int(int(slots.get("calçados", 0))).is_equal(3)
	assert_int(int(slots.get("pulsos", 0))).is_equal(2)
	assert_int(int(slots.get("pernas", 0))).is_equal(2)
	assert_int(int(slots.get("braços", 0))).is_equal(1)
