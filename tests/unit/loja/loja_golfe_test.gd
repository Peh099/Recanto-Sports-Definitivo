extends GdUnitTestSuite
## Golfe items of the shop (game/avatar/avatar_look.gd): tagged for the
## "Golfe" filter, priced in the agreed range, with an icon, the kits drawn
## as polos with their own shorts, and the gear (golf shoes, the one-hand
## glove, the club bag) built and imported (game/avatar/golfe), the glove
## following the finger bones.

const LOOK := preload("res://game/avatar/avatar_look.gd")
const SHOP := preload("res://game/avatar/loja_ui.gd")

func _golf() -> Array:
	return LOOK.CATALOG.keys().filter(func(id): return LOOK.CATALOG[id].get("sport", "") == "golfe")

func _listed() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://game/avatar/golfe/golfe.json"))
	return parsed if parsed is Dictionary else {}

func test_there_are_five_golf_kits_and_every_item_has_icon_and_price_in_range() -> void:
	var kits: Array = _golf().filter(func(id): return LOOK.CATALOG[id].slot == "roupa")
	assert_int(kits.size()).is_equal(5)
	for id in _golf():
		var price := int(LOOK.CATALOG[id].price)
		assert_bool(price >= 60 and price <= 220).override_failure_message("%s: %d" % [id, price]).is_true()
		assert_bool(ResourceLoader.exists("res://game/avatar/loja/icones/%s.png" % id)).override_failure_message(id).is_true()

func test_a_golf_kit_is_a_polo_unless_a_shirt_is_worn() -> void:
	# Arrange
	var look := LOOK.clean({"equipped": {"roupa": "uniform_golfe_verde_clube"}})
	# Act / Assert: the kit's polo replaces the default tank.
	var parts := LOOK.worn_parts(look)
	assert_bool(parts.has("top_polo")).is_true()
	assert_bool(parts.has("top_tank")).is_false()
	var with_shirt := LOOK.clean({"equipped": {"roupa": "uniform_golfe_verde_clube", "camisa": "top_hoodie"}})
	assert_bool(LOOK.worn_parts(with_shirt).has("top_polo")).is_false()

func test_every_golf_gear_part_was_built_and_imported() -> void:
	var listed := _listed()
	for id in _golf():
		var part := String(LOOK.CATALOG[id].get("part", ""))
		if part.is_empty() or part in ["visor", "cap"]:
			continue
		assert_bool(listed.has(part)).override_failure_message(id).is_true()
		assert_bool(ResourceLoader.exists("res://game/avatar/golfe/%s.res" % part)).override_failure_message(part).is_true()
	# Golf shoes are low: the sock shows from their collar up.
	assert_bool(LOOK.SHOE_TOPS.has("shoes_golf")).is_true()

func test_the_glove_is_on_the_left_hand_and_follows_its_fingers() -> void:
	var bones: Array = _listed().get("glove_golf", [])
	for name in ["Hand.L", "Fingers1.L", "Fingers2.L", "Thumb.L"]:
		assert_bool(name in bones).override_failure_message(name).is_true()
	assert_bool("Thumb.R" in bones).is_false()
	# Every vertex on the left of the body (the athlete's left is -x).
	var mesh: Mesh = load("res://game/avatar/golfe/glove_golf.res")
	assert_float(mesh.get_aabb().end.x).is_less(0.0)

func test_golf_gear_covers_kits_shoes_glove_bag_and_headwear() -> void:
	var slots := {}
	for id in _golf():
		slots[LOOK.CATALOG[id].slot] = int(slots.get(LOOK.CATALOG[id].slot, 0)) + 1
	assert_int(int(slots.get("calçados", 0))).is_equal(2)
	assert_int(int(slots.get("pulsos", 0))).is_equal(2)
	assert_int(int(slots.get("costas", 0))).is_equal(2)
	assert_int(int(slots.get("cabeça", 0))).is_equal(2)

func test_the_shop_has_a_golfe_filter_and_flags_the_items_as_new() -> void:
	assert_str(String(SHOP.CATEGORY_FILTERS.get("golfe", ""))).is_equal("Golfe")
	for id in _golf():
		assert_bool(id in SHOP.NEW_ITEMS).override_failure_message(id).is_true()
