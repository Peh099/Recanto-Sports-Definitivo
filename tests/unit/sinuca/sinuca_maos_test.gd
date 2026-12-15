extends GdUnitTestSuite
## Third-person billiards hands (game/billiards/hands_3p.gd) and the cue-hand
## reach (motion.gd grip_distance, bridge_hold).
const MOTION := preload("res://game/billiards/motion.gd")
const HANDS := preload("res://game/billiards/hands_3p.gd")
## The avatar's arm (shoulder to wrist, m) and the arm solver's tightest fold:
## the wrist never comes nearer the shoulder than this share of the arm
## (athlete_motion.gd reach_experimental_arm, elbow bent at most 115°).
const ARM := 0.656
const FOLD_SHARE := 0.537

func test_mao_do_taco_tem_polegar_para_a_ponta_e_palma_para_o_corpo() -> void:
	# Arrange: a level cue pointing forward, the body on the left of it.
	var axis := Vector3(0, 0, -1)
	var toward_body := Vector3(-1, 0, 0)
	# Act
	var basis := HANDS.grip_basis(MOTION.CUE_HAND, axis, toward_body)
	# Assert: the right hand (fp side +1) has its thumb (+X) toward the tip,
	# the palm (+Z) toward the body and the fingers (+Y) wrapping down.
	assert_float(HANDS.fp_side(MOTION.CUE_HAND)).is_equal(1.0)
	assert_float(basis.x.dot(axis)).is_greater(0.99)
	assert_float(basis.z.dot(toward_body)).is_greater(0.99)
	assert_float(basis.y.dot(Vector3.DOWN)).is_greater(0.99)
	assert_float(basis.determinant()).is_greater(0.99)

func test_pegada_longe_do_ombro_fica_onde_o_braco_alcanca_o_pulso() -> void:
	# Arrange: the shooter's shoulder beyond the cue's butt, as at a ball in
	# the middle of the table shot diagonally (measured: 1.73 m behind it).
	var strike := Vector3(0.707, -0.044, -0.707).normalized()
	var tip := Vector3(0.18, 0.81, 0.32)
	var flat := Vector3(strike.x, 0, strike.z).normalized()
	var shoulder := tip - flat * 1.73 + Vector3.UP * 0.13 + flat.cross(Vector3.UP) * -0.07
	# Act
	var s := MOTION.grip_distance(tip, strike, shoulder, ARM, 1.2)
	# Assert: the wrist (above the cue in the grip) is within the arm solver's
	# reach, so the hand closes on the cue instead of stopping short of it.
	var wrist := tip - strike * s + Vector3.UP * MOTION.GRIP_WRIST_RISE
	assert_float(shoulder.distance_to(wrist)).is_greater_equal(ARM * FOLD_SHARE)
	assert_float(shoulder.distance_to(wrist)).is_less_equal(ARM * 0.98)

func test_ponte_com_taco_baixo_achata_a_mao_e_nao_afunda_o_pulso() -> void:
	# Arrange: a nearly level cue just over the cloth in the middle of the table.
	var table: Node3D = auto_free(Node3D.new())
	var under := Vector3(0.0, MOTION.TABLE.H + 0.030, 0.3)
	# Act
	var held := MOTION.bridge_hold(table, under, Vector3(0, 0, -1))
	# Assert: the V-groove is right under the shaft and the wrist above the cloth.
	var anchor: Vector3 = held.anchor
	var wrist := anchor - HANDS.from_wrist(held.basis, HANDS.v_groove(MOTION.FREE_HAND))
	assert_float(anchor.y).is_equal_approx(under.y - MOTION.SHAFT_RADIUS, 0.0005)
	assert_float(wrist.y).is_greater_equal(MOTION.TABLE.H + MOTION.BRIDGE_WRIST_LIFT - 0.0005)

func test_mao_copia_a_pele_sem_o_corte_do_pe_do_chinelo() -> void:
	# Arrange: an avatar in sandals, its skin drawn with the body's foot cut
	# (the sculpted hand's mesh has no rest height: it would be cut whole).
	var model: Node3D = auto_free(Node3D.new())
	var body := MeshInstance3D.new()
	model.add_child(body)
	var mesh := BoxMesh.new()
	var source := StandardMaterial3D.new()
	source.resource_name = "Recanto_Skin"
	mesh.material = source
	body.mesh = mesh
	var drawn := ShaderMaterial.new()
	drawn.shader = preload("res://game/avatar/spatial_athlete_face.gdshader")
	drawn.set_shader_parameter("foot_cut_below", 0.06)
	body.set_surface_override_material(0, drawn)
	# Act
	var skin := HANDS.skin_material_of(model) as ShaderMaterial
	# Assert: the hand keeps the skin but never the foot cut.
	assert_object(skin).is_not_null()
	assert_float(float(skin.get_shader_parameter("foot_cut_below"))).is_less(0.0)
