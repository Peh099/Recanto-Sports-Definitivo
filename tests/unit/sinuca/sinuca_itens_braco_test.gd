extends GdUnitTestSuite
## The shop's arm, wrist and hand items worn at the pool table in third person
## (game/billiards/hand_wear.gd, arm_taper.gd).
const MOTION := preload("res://game/billiards/motion.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const TAPER := preload("res://game/billiards/arm_taper.gd")
const WEAR := preload("res://game/billiards/hand_wear.gd")
const HANDS := preload("res://game/billiards/hands_3p.gd")
## A made item never stands farther from the arm's bone than this (m, world):
## the arm's own radius is up to 0.047.
const MAX_STAND_OFF := 0.065

func _shooter(equipped: Dictionary) -> MOTION:
	var holder: Node3D = auto_free(Node3D.new())
	add_child(holder)
	var shooter := MOTION.new()
	shooter.build(holder, LOOK.clean({"equipped": equipped}), 0)
	return shooter

func _worn(shooter: MOTION, side: float) -> Array:
	return shooter.hands._rigs[side].find_children("ItemPulso*", "", true, false)

func _items(slot: String) -> Array:
	return LOOK.CATALOG.keys().filter(func(id: String) -> bool: return LOOK.CATALOG[id].slot == slot)

func test_cada_item_de_pulso_da_loja_e_vestido_na_mao_esculpida_e_o_original_some() -> void:
	for id: String in _items("pulsos"):
		# Arrange / Act
		var part := String(LOOK.CATALOG[id].part)
		var shooter := _shooter({"pulsos": id})
		# Assert: on both hands, or only on the left one, that bridges.
		assert_int(_worn(shooter, MOTION.FREE_HAND).size()).override_failure_message(id).is_equal(1)
		assert_int(_worn(shooter, MOTION.CUE_HAND).size()).override_failure_message(id).is_equal(0 if part in WEAR.LEFT_ONLY else 1)
		# Assert: the mesh made for the mitten hand is not drawn over it.
		for mesh: MeshInstance3D in shooter.root.find_children("Item__" + part, "MeshInstance3D", true, false):
			assert_bool(mesh.visible).override_failure_message(id).is_false()

func test_item_de_pulso_usa_o_material_e_as_cores_da_loja() -> void:
	# Arrange / Act
	var shooter := _shooter({"pulsos": "luvas_treino_neon"})
	var glove: MeshInstance3D = _worn(shooter, MOTION.CUE_HAND)[0]
	# Assert
	var material := glove.material_override as ShaderMaterial
	var colors: Array = LOOK.CATALOG["luvas_treino_neon"].colors
	assert_object(material.shader).is_same(LOOK.PANEL_SHADER)
	assert_that(material.get_shader_parameter("color_a")).is_equal(colors[0])
	assert_that(material.get_shader_parameter("color_b")).is_equal(colors[1])
	assert_that(material.get_shader_parameter("color_c")).is_equal(colors[2])

func test_manguito_e_bracadeira_acompanham_o_braco_sem_esticar() -> void:
	for case in [["sleeve_arm", ".R"], ["bracadeira_capitao", ".L"]]:
		# Arrange / Act
		var shooter := _shooter({"braços": case[0]})
		var skeleton: Skeleton3D = shooter.animator.experimental_skeleton
		var scale := skeleton.global_basis.get_scale()
		var joints: Array[Vector3] = []
		for bone in ["UpperArm", "Forearm", "Hand"]:
			joints.append(skeleton.get_bone_global_rest(skeleton.find_bone(bone + String(case[1]))).origin * scale)
		var part := String(LOOK.CATALOG[case[0]].part)
		var item: MeshInstance3D = shooter.root.find_children("Item__" + part, "MeshInstance3D", true, false)[0]
		# Assert: around the bones, over the skin everywhere and close to it.
		assert_bool(item.visible).is_true()
		var worst := 0.0
		for v: Vector3 in item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at := v * scale
			worst = maxf(worst, minf(at.distance_to(Geometry3D.get_closest_point_to_segment(at, joints[0], joints[1])),
				at.distance_to(Geometry3D.get_closest_point_to_segment(at, joints[1], joints[2]))))
		assert_float(worst).override_failure_message("%s: %.3f" % [case[0], worst]).is_less(MAX_STAND_OFF)

func test_munhequeira_fica_por_fora_da_manga_do_moletom() -> void:
	# Arrange / Act
	var shooter := _shooter({"camisa": "top_hoodie", "pulsos": "wristbands"})
	var sleeve := 0.0
	var widths := TAPER.cloth_radii(shooter.figure, shooter.animator.experimental_skeleton, ".L")
	for i in WEAR.SLEEVE_REACH:
		sleeve = maxf(sleeve, widths[i])
	var band: MeshInstance3D = _worn(shooter, MOTION.CUE_HAND)[0]
	# Assert: outside its turned-in edges, every ring clears the sleeve.
	assert_float(sleeve).is_greater(0.0)
	var vertices: PackedVector3Array = band.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v in range(WEAR.RADIAL, vertices.size() - WEAR.RADIAL):
		assert_float(Vector2(vertices[v].x, vertices[v].z).length() * HANDS.SCALE).is_greater(sleeve)
