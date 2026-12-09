extends GdUnitTestSuite
## Unit tests for avatar_look.gd dress_bot(): bots wear random shop items in
## their empty slots (shirts, shorts and uniforms included), the same on every
## machine for a given day; shirts and uniforms keep the team colour; their
## body, face and the items the friends already wear are not touched.

const LOOK := preload("res://game/avatar/avatar_look.gd")
const FRIENDS := preload("res://game/volleyball/catalog.gd")

const DAY := "2026-12-08"
const OTHER_DAY := "2026-12-09"
const TEAM := Color("#2266cc")
const NEVER_SLOTS := ["rosto", "asas"]

func _base() -> Dictionary:
	return {"skin": Color("#a86846"), "shirt": TEAM, "hair_style": 1, "height": 0.2}

## Outfits of 60 generic bots for DAY.
func _outfits() -> Array:
	var out := []
	for i in 60:
		out.append(LOOK.dress_bot(_base(), "bot_%d" % i, DAY))
	return out

func test_same_key_and_day_give_the_same_outfit() -> void:
	var first := LOOK.dress_bot(_base(), "Luis", DAY)
	var second := LOOK.dress_bot(_base(), "Luis", DAY)
	assert_dict(first.equipped).is_equal(second.equipped)

func test_outfits_vary_between_bots_and_days() -> void:
	var outfits := {}
	for name in FRIENDS.BOTS:
		outfits[str(LOOK.dress_bot(_base(), name, DAY).equipped)] = true
		outfits[str(LOOK.dress_bot(_base(), name, OTHER_DAY).equipped)] = true
	assert_int(outfits.size()).is_greater(12)

func test_most_bots_change_shirt_or_wear_a_uniform() -> void:
	var changed := 0
	for look in _outfits():
		if look.equipped.has("camisa") or look.equipped.has("roupa"):
			changed += 1
	assert_int(changed).is_greater(45)

func test_only_sellable_items_outside_face_and_wings() -> void:
	for look in _outfits():
		for slot in look.equipped:
			var item: Dictionary = LOOK.CATALOG[look.equipped[slot]]
			assert_str(String(item.slot)).is_equal(slot)
			assert_bool(NEVER_SLOTS.has(slot)).is_false()
			assert_bool(item.get("bots_only", false)).is_false()
			assert_bool(item.has("sport")).is_false()

func test_uniform_is_not_covered_by_shirt_or_shorts() -> void:
	var uniforms := 0
	for look in _outfits():
		if look.equipped.has("roupa"):
			uniforms += 1
			assert_bool(look.equipped.has("camisa")).is_false()
			assert_bool(look.equipped.has("calça")).is_false()
	assert_int(uniforms).is_greater(0)

func test_shirt_and_uniform_take_the_team_colour() -> void:
	var look := LOOK.clean(LOOK.dress_bot(_base(), "x", DAY))
	look.equipped = {"camisa": "hoodie_coral"}
	var colors: Array = LOOK._item_colors(look)["top_hoodie"]
	assert_that(colors[0]).is_equal(TEAM)
	assert_that(colors[1]).is_equal(LOOK.CATALOG.hoodie_coral.colors[1])
	look.equipped = {"roupa": "uniform_plum"}
	assert_that(LOOK.shirt_color(look)).is_equal(TEAM)

func test_player_items_keep_their_shop_colours() -> void:
	var look := LOOK.clean(_base())
	look.equipped = {"camisa": "hoodie_coral", "roupa": "uniform_plum"}
	assert_that(LOOK._item_colors(look)["top_hoodie"][0]).is_equal(LOOK.CATALOG.hoodie_coral.colors[0])
	assert_that(LOOK.shirt_color(look)).is_equal(LOOK.CATALOG.uniform_plum.base)

func test_body_face_and_existing_items_are_kept() -> void:
	var look := _base()
	look["equipped"] = {"rosto": "glasses_metal_fino", "pescoço": "corrente_prata_gelo"}
	for i in 20:
		var dressed := LOOK.dress_bot(look, "Samuel_%d" % i, DAY)
		for key in _base():
			assert_that(dressed[key]).is_equal(look[key])
		assert_str(dressed.equipped.rosto).is_equal("glasses_metal_fino")
		assert_str(dressed.equipped.pescoço).is_equal("corrente_prata_gelo")
	assert_dict(look.equipped).has_size(2)

func test_friend_look_keeps_face_and_survives_clean() -> void:
	var dressed: Dictionary = FRIENDS.bot_look("Hian", Color.RED)
	assert_str(dressed.equipped.rosto).is_equal("glasses_square_preto")
	assert_that(dressed.skin).is_equal(FRIENDS.LOOKS.Hian.skin)
	var cleaned := LOOK.clean(dressed)
	assert_dict(cleaned.equipped).is_equal(dressed.equipped)
	assert_bool(cleaned.team_items).is_true()
