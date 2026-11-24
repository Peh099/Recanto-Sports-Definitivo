extends GdUnitTestSuite

const MOTION := preload("res://game/basketball/locomotion.gd")
const GAIT := preload("res://game/basketball/gait.gd")

func test_aceleracao_e_frenagem_independentes_da_taxa_de_quadros() -> void:
	for rate in [30, 60, 120]:
		var velocity := Vector3.ZERO
		for tick in range(rate/5): velocity = MOTION.velocity(velocity, Vector3(6,0,0), 1.0/rate)
		assert_bool(velocity.is_equal_approx(Vector3(4.4,0,0))).is_true()
		for tick in range(rate): velocity = MOTION.velocity(velocity, Vector3.ZERO, 1.0/rate)
		assert_bool(velocity == Vector3.ZERO).is_true()

func test_inversao_de_direcao_primeiro_absorve_o_impulso() -> void:
	var result := MOTION.velocity(Vector3(6,0,0), Vector3(-6,0,0), 1.0/60)
	assert_bool(result.x > 5 and result.x < 6).is_true()
	assert_bool(MOTION.velocity(Vector3.ZERO, Vector3(6,0,0), 0.0) == Vector3.ZERO).is_true()

func test_aterrissagem_absorve_impacto_e_volta_ao_repouso() -> void:
	var pose := MOTION.new()
	pose.update(1.0/60, 0, false, -6, false)
	pose.update(1.0/60, 0, true, 0, false)
	assert_bool(pose.landing > 0.03 and pose.landing <= 0.055).is_true()
	for tick in range(60): pose.update(1.0/60, 0, true, 0, false)
	assert_bool(pose.landing < 0.001).is_true()

func test_defesa_e_corrida_transicionam_gradualmente() -> void:
	var pose := MOTION.new()
	pose.update(1.0/60, 6, true, 0, true)
	assert_bool(pose.run > 0 and pose.run < 0.5).is_true()
	assert_bool(pose.defense > 0 and pose.defense < 0.5).is_true()
	for tick in range(60): pose.update(1.0/60, 6, true, 0, true)
	var previous: float = pose.defense
	pose.update(1.0/60, 0, true, 0, false)
	assert_bool(pose.defense > 0 and pose.defense < previous).is_true()

func test_cadencia_nao_salta_ao_mudar_velocidade() -> void:
	var gait := GAIT.new()
	var tuning := {"passada_cadencia": [[0, 2.0], [6, 4.0]]}
	gait.advance(tuning, 1.0/60, 0)
	var previous: float = gait.phase
	gait.advance(tuning, 1.0/60, 6)
	var increment: float = gait.phase - previous
	assert_bool(increment > 1.0/60 and increment < 2.0/60).is_true()
