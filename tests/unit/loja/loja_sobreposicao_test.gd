extends GdUnitTestSuite
## Shop preview and equip conflict resolution (game/avatar/avatar_look.gd):
## trying on or equipping an item clears slots that would hide or cancel it
## (uniform over shirt/shorts, socks under sandals/long pants/high shoes,
## arm sleeve under long sleeves, leg sleeve under long pants) without mutating
## the saved look during preview.

const LOOK := preload("res://game/avatar/avatar_look.gd")
const WARDROBE := preload("res://game/avatar/wardrobe.gd")


func test_wardrobe_script_loads_and_avatar_meshes_switch_on_uniform_preview() -> void:
	assert_object(WARDROBE).is_not_null()
	var stage: Node3D = auto_free(Node3D.new())
	add_child(stage)
	var source := LOOK.clean({
		"equipped": {
			"camisa": "camisa_sinuca_petroleo",
			"calça": "bermuda_sinuca_casual",
			"calçados": "chinelo_sinuca",
		}
	})
	var avatar := LOOK.attach(stage, source)
	assert_object(avatar).is_not_null()
	var top_sinuca := avatar.find_child("Item__top_sinuca", true, false) as MeshInstance3D
	var shorts_sinuca := avatar.find_child("Item__shorts_sinuca", true, false) as MeshInstance3D
	assert_object(top_sinuca).is_not_null()
	assert_bool(top_sinuca.visible).is_true()
	assert_object(shorts_sinuca).is_not_null()
	assert_bool(shorts_sinuca.visible).is_true()

	LOOK.apply(avatar, LOOK.preview_look(source, "uniform_tennis_club"))
	var top_polo := avatar.find_child("Item__top_polo", true, false) as MeshInstance3D
	var bottom_shorts := avatar.find_child("Item__bottom_shorts", true, false) as MeshInstance3D
	assert_object(top_polo).is_not_null()
	assert_bool(top_polo.visible).is_true()
	assert_bool(top_sinuca.visible).is_false()
	assert_object(bottom_shorts).is_not_null()
	assert_bool(bottom_shorts.visible).is_true()
	assert_bool(shorts_sinuca.visible).is_false()

	# Clearing the preview restores the equipped sinuca outfit.
	LOOK.apply(avatar, LOOK.preview_look(source, ""))
	assert_bool(top_sinuca.visible).is_true()
	assert_bool(shorts_sinuca.visible).is_true()
	assert_bool(top_polo.visible).is_false()
	assert_bool(bottom_shorts.visible).is_false()


func test_previewing_uniform_over_sinuca_outfit_shows_uniform_without_mutating_source() -> void:
	# Exact repro: Camisa de salão azul-petróleo + bermuda + chinelo + relógio + brincos.
	var source := LOOK.clean({
		"equipped": {
			"camisa": "camisa_sinuca_petroleo",
			"calça": "bermuda_sinuca_casual",
			"calçados": "chinelo_sinuca",
			"pulsos": "watch",
			"orelhas": "earrings_hoop",
		}
	})
	var preview := LOOK.preview_look(source, "uniform_tennis_club")
	var parts := LOOK.worn_parts(LOOK.clean(preview))
	# Uniform polo and default uniform shorts show instead of the sinuca shirt/shorts.
	assert_bool(parts.has("top_polo")).is_true()
	assert_bool(parts.has("top_sinuca")).is_false()
	assert_bool(parts.has("bottom_shorts")).is_true()
	assert_bool(parts.has("shorts_sinuca")).is_false()
	# Unrelated accessories stay on during preview.
	assert_str(String(preview.equipped.get("pulsos", ""))).is_equal("watch")
	assert_str(String(preview.equipped.get("orelhas", ""))).is_equal("earrings_hoop")
	assert_str(String(preview.equipped.get("calçados", ""))).is_equal("chinelo_sinuca")
	# Source look is never mutated.
	assert_str(String(source.equipped.get("camisa", ""))).is_equal("camisa_sinuca_petroleo")
	assert_str(String(source.equipped.get("calça", ""))).is_equal("bermuda_sinuca_casual")
	assert_bool(source.equipped.has("roupa")).is_false()


func test_previewing_tank_uniform_over_shirt_and_shorts_shows_tank_and_shorts() -> void:
	var source := LOOK.clean({
		"equipped": {"camisa": "camisa_sinuca_petroleo", "calça": "bermuda_sinuca_jeans"}
	})
	var preview := LOOK.preview_look(source, "uniform_basket_street")
	var parts := LOOK.worn_parts(LOOK.clean(preview))
	assert_bool(parts.has("top_tank")).is_true()
	assert_bool(parts.has("top_sinuca")).is_false()
	assert_bool(parts.has("bottom_shorts")).is_true()
	assert_bool(parts.has("shorts_sinuca")).is_false()
	assert_str(String(preview.equipped.get("roupa", ""))).is_equal("uniform_basket_street")


func test_previewing_socks_clears_sandals_long_pants_and_high_shoes() -> void:
	var source := LOOK.clean({
		"equipped": {"calça": "pants_jeans", "calçados": "chinelo_sinuca"}
	})
	# Knee socks: clear long pants and sandals so the sock mesh is shown.
	var knee_preview := LOOK.preview_look(source, "socks_knee")
	var knee_parts := LOOK.worn_parts(LOOK.clean(knee_preview))
	assert_bool(knee_parts.has("socks_knee")).is_true()
	assert_bool(knee_parts.has("pants_jeans")).is_false()
	assert_bool(knee_parts.has("sandal_sinuca")).is_false()
	# Low socks: also swaps to a low shoe so the high-top collar does not clip it.
	var low_preview := LOOK.preview_look(source, "socks_low")
	var low_parts := LOOK.worn_parts(LOOK.clean(low_preview))
	assert_bool(low_parts.has("socks_low")).is_true()
	assert_bool(low_parts.has("shoes_low")).is_true()
	assert_bool(low_parts.has("shoes_high")).is_false()
	# When a low shoe is already worn, keep it instead of replacing it.
	var low_shoe_source := LOOK.clean({"equipped": {"calçados": "shoes_court"}})
	var kept_shoe := LOOK.preview_look(low_shoe_source, "socks_low")
	assert_str(String(kept_shoe.equipped.get("calçados", ""))).is_equal("shoes_court")


func test_previewing_compression_sleeves_clears_covering_long_garments() -> void:
	var source := LOOK.clean({
		"equipped": {"camisa": "jaqueta_track_brasil", "calça": "pants_cargo"}
	})
	var arm_preview := LOOK.preview_look(source, "sleeve_arm")
	assert_bool(LOOK.worn_parts(LOOK.clean(arm_preview)).has("sleeve_arm")).is_true()
	assert_bool(arm_preview.equipped.has("camisa")).is_false()
	assert_str(String(arm_preview.equipped.get("calça", ""))).is_equal("pants_cargo")

	var leg_preview := LOOK.preview_look(source, "leg_sleeve")
	assert_bool(LOOK.worn_parts(LOOK.clean(leg_preview)).has("leg_sleeve")).is_true()
	assert_bool(leg_preview.equipped.has("calça")).is_false()
	assert_str(String(leg_preview.equipped.get("camisa", ""))).is_equal("jaqueta_track_brasil")


func test_equipping_uniform_replaces_shirt_and_shorts_while_shirt_keeps_uniform() -> void:
	var equipped := {
		"camisa": "camisa_sinuca_petroleo",
		"calça": "bermuda_sinuca_casual",
		"pulsos": "watch",
	}
	var after_uniform := LOOK.equip_item(equipped, "uniform_tennis_club")
	assert_str(String(after_uniform.get("roupa", ""))).is_equal("uniform_tennis_club")
	assert_bool(after_uniform.has("camisa")).is_false()
	assert_bool(after_uniform.has("calça")).is_false()
	assert_str(String(after_uniform.get("pulsos", ""))).is_equal("watch")

	# Equipping a shirt on top of a uniform keeps the uniform (for its shorts/colors).
	var with_hoodie := LOOK.equip_item(after_uniform, "top_hoodie")
	assert_str(String(with_hoodie.get("roupa", ""))).is_equal("uniform_tennis_club")
	assert_str(String(with_hoodie.get("camisa", ""))).is_equal("top_hoodie")

	# Toggling the same item unequips it.
	var removed := LOOK.equip_item(with_hoodie, "top_hoodie")
	assert_bool(removed.has("camisa")).is_false()
	assert_str(String(removed.get("roupa", ""))).is_equal("uniform_tennis_club")


func test_equipping_mutually_exclusive_accessories_clears_blocking_slot() -> void:
	var with_sandals := {"calçados": "chinelo_sinuca"}
	var with_socks := LOOK.equip_item(with_sandals, "socks_knee")
	assert_str(String(with_socks.get("meias", ""))).is_equal("socks_knee")
	assert_bool(with_socks.has("calçados")).is_false()

	var back_to_sandals := LOOK.equip_item(with_socks, "chinelo_sinuca")
	assert_str(String(back_to_sandals.get("calçados", ""))).is_equal("chinelo_sinuca")
	assert_bool(back_to_sandals.has("meias")).is_false()

	var with_long_clothes := {"camisa": "top_hoodie", "calça": "pants_jeans"}
	var with_arm := LOOK.equip_item(with_long_clothes, "sleeve_arm")
	assert_str(String(with_arm.get("braços", ""))).is_equal("sleeve_arm")
	assert_bool(with_arm.has("camisa")).is_false()
	assert_str(String(with_arm.get("calça", ""))).is_equal("pants_jeans")

	var with_leg := LOOK.equip_item(with_long_clothes, "leg_sleeve")
	assert_str(String(with_leg.get("pernas", ""))).is_equal("leg_sleeve")
	assert_bool(with_leg.has("calça")).is_false()
	assert_str(String(with_leg.get("camisa", ""))).is_equal("top_hoodie")


func test_every_catalog_item_is_visible_when_previewed_over_blocking_outfit() -> void:
	var blocking := LOOK.clean({
		"equipped": {
			"camisa": "top_hoodie",
			"calça": "pants_jeans",
			"calçados": "chinelo_sinuca",
		}
	})
	for id in LOOK.CATALOG:
		var item: Dictionary = LOOK.CATALOG[id]
		var preview := LOOK.clean(LOOK.preview_look(blocking, id))
		var parts := LOOK.worn_parts(preview)
		if item.slot == "roupa":
			var expected_top := String(item.get("top", LOOK.DEFAULT_PARTS.camisa))
			assert_bool(parts.has(expected_top)).override_failure_message("%s sem topo %s" % [id, expected_top]).is_true()
			assert_bool(parts.has(LOOK.DEFAULT_PARTS.calça)).override_failure_message("%s sem bermuda padrão" % id).is_true()
		else:
			var part := String(item.get("part", ""))
			assert_bool(parts.has(part)).override_failure_message("%s (%s) oculto na prévia" % [id, part]).is_true()
