extends GdUnitTestSuite
## The finish of the shop items (game/avatar): the uniform's sleeved jerseys
## rebuilt with a crew neck keep what the cloth shader reads, only gloves
## follow the finger bones, panel sneakers are known to the foot's lining,
## the cleats have their studs, and the panel pieces carry their colors.

const LOOK := preload("res://game/avatar/avatar_look.gd")

func _listed(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func test_crew_neck_jerseys_keep_the_uniform_material_and_rest_uvs() -> void:
	var listed := _listed("res://game/avatar/golas/golas.json")
	for part in ["top_tshirt", "top_long", "top_polo"]:
		assert_bool(listed.has(part)).override_failure_message(part).is_true()
		var mesh: Mesh = load("res://game/avatar/golas/%s.res" % part)
		assert_object(mesh).is_not_null()
		var format: int = mesh.surface_get_format(0)
		# UV = rest (x, height), UV2 = (rest depth, distance to the opening).
		assert_bool(format & Mesh.ARRAY_FORMAT_TEX_UV != 0).override_failure_message(part).is_true()
		assert_bool(format & Mesh.ARRAY_FORMAT_TEX_UV2 != 0).override_failure_message(part).is_true()
		assert_str(mesh.surface_get_material(0).resource_name.get_slice(".", 0)).is_equal("Recanto_Uniform")

func test_the_crew_neck_closes_round_the_neck() -> void:
	# The opening's lowest point at the front is just under the neck's base
	# (the Head bone, ~0.625 m): the old notch went down to ~0.60 m.
	var mesh: Mesh = load("res://game/avatar/golas/top_tshirt.res")
	var uvs: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var lowest_neck := INF
	for i in uvs.size():
		# On the neck's opening (distance ~0), at the front-center.
		if uv2[i].y < 0.002 and absf(uvs[i].x) < 0.02 and uvs[i].y > 0.55:
			lowest_neck = minf(lowest_neck, uvs[i].y)
	# Found the opening at all (not a vacuous pass), and it is high.
	assert_float(lowest_neck).is_less(1.0)
	assert_float(lowest_neck).is_greater(0.63)

func test_only_pieces_over_the_fingers_follow_the_finger_bones() -> void:
	var streetwear := _listed("res://game/avatar/roupas/roupas.json")
	for part in streetwear:
		assert_bool("Thumb.L" in streetwear[part] or "Thumb.R" in streetwear[part]).override_failure_message(part).is_false()
	var soccer := _listed("res://game/avatar/futebol/futebol.json")
	for name in ["Thumb.L", "Thumb.R", "Fingers1.L", "Fingers2.R"]:
		assert_bool(name in soccer.get("gloves_keeper", [])).override_failure_message(name).is_true()

func test_every_panel_sneaker_has_a_collar_height() -> void:
	for shoe in LOOK.PANEL_SHOES:
		assert_bool(LOOK.SHOE_TOPS.has(shoe)).override_failure_message(shoe).is_true()

func test_the_cleats_have_studs_under_the_sole() -> void:
	# The studs reach a centimeter under the sole: the mesh goes below the
	# ground line the plain low shoe stops at.
	var cleats: Mesh = load("res://game/avatar/futebol/shoes_cleats.res")
	var golf: Mesh = load("res://game/avatar/golfe/shoes_golf.res")
	assert_float(cleats.get_aabb().position.y).is_less(golf.get_aabb().position.y - 0.004)

func test_panel_pieces_carry_their_panel_colors() -> void:
	for path in ["res://game/avatar/roupas/shoes_retro.res", "res://game/avatar/futebol/gloves_keeper.res"]:
		var mesh: Mesh = load(path)
		assert_bool(mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR != 0).override_failure_message(path).is_true()
		var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var second := 0
		for c in colors:
			if c.r > 0.5:
				second += 1
		assert_int(second).override_failure_message(path).is_greater(0)
