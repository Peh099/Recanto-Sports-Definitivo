extends GdUnitTestSuite
const P := preload("res://game/billiards/physics.gd")

func isolated() -> P:
	var p := P.new()
	for b in p.balls: b.live = false
	p.balls[0].live = true
	p.balls[0].p = Vector2.ZERO
	return p

func test_bola_tem_massa_e_diametro_reais() -> void:
	assert_float(P.R*2).is_equal_approx(0.0525,0.000001)
	assert_float(P.MASS).is_equal(0.142)
	assert_int(P.new().balls.size()).is_equal(8)

func test_marcas_e_mesa_correspondem_ao_diagrama_brasileiro() -> void:
	# Vector2 components use float32: verify the drawing to one micrometre.
	assert_float(P.HALF.x*2).is_equal_approx(1.42,0.000001)
	assert_float(P.HALF.y*2).is_equal_approx(2.84,0.000001)
	assert_float(P.SPOTS[1].x).is_equal_approx(0.355,0.000001)
	assert_float(P.SPOTS[6].y).is_equal_approx(-0.71,0.000001)
	assert_float(P.SPOTS[7].y).is_equal_approx(-1.16,0.000001)
	assert_float(P.D_CENTER.y).is_equal_approx(0.85,0.000001)
	assert_float(P.D_RADIUS).is_equal(0.23)
	assert_bool(P.SPOTS[2].x > 0 and P.SPOTS[3].x < 0).is_true()

func test_rolamento_para_na_distancia_analitica() -> void:
	var p := isolated()
	var b: Dictionary = p.balls[0]
	b.v = Vector2(0.3,0)
	b.w = Vector3(0,0,-0.3/P.R)
	for i in 960: p._cloth(b,1.0/240)
	assert_float(b.p.x).is_equal_approx(0.3*0.3/(2*P.ROLL*P.G),0.000001)
	assert_bool(b.v == Vector2.ZERO).is_true()

func test_deslizamento_converge_para_rolamento_cinco_setimos() -> void:
	var p := isolated()
	var b: Dictionary = p.balls[0]
	b.v = Vector2(1,0)
	var t := 1.0/(3.5*P.SLIDE*P.G)
	p._cloth(b,t)
	assert_float(b.v.x).is_equal_approx(5.0/7.0,0.000001)
	assert_float(b.v.x+b.w.z*P.R).is_equal_approx(0,0.000001)

func test_colisao_frontal_transfere_momento_sem_criar_energia() -> void:
	var p := isolated()
	p.balls[0].p = Vector2(-P.R,0)
	p.balls[0].v = Vector2.RIGHT
	p.balls[1].live = true
	p.balls[1].p = Vector2(P.R-0.00001,0)
	var before := p.kinetic_energy()
	p._step(0.00001)
	assert_float(p.balls[1].v.x).is_greater(0.96)
	assert_float(p.balls[0].v.x).is_less(0.04)
	assert_float(p.balls[0].v.x+p.balls[1].v.x).is_equal_approx(1,0.0001)
	assert_float(p.kinetic_energy()).is_less_equal(before)

func test_corte_desvia_bola_alvo_sem_criar_energia() -> void:
	var p := isolated()
	p.balls[0].p = Vector2(-0.06,0)
	p.balls[0].v = Vector2(2,0)
	p.balls[1].live = true
	p.balls[1].p = Vector2(0,0.03)
	var before := p.kinetic_energy()
	p.advance(0.03)
	assert_float(p.balls[1].v.y).is_greater(0.1)
	assert_float(p.kinetic_energy()).is_less_equal(before)

func test_giz_evitar_escorregada_sem_mudar_forca_central() -> void:
	var dry := isolated()
	var clean := isolated()
	assert_bool(dry.shoot(Vector2.RIGHT,0.5,Vector2(0.58,0),0).miscue).is_true()
	assert_bool(clean.shoot(Vector2.RIGHT,0.5,Vector2(0.58,0),1).miscue).is_false()
	var a := isolated().shoot(Vector2.RIGHT,0.5,Vector2.ZERO,0)
	var b := isolated().shoot(Vector2.RIGHT,0.5,Vector2.ZERO,1)
	assert_float(a.speed).is_equal(b.speed)
	assert_float(b.chalk).is_less(1)

func test_efeito_alto_baixo_e_lateral_tem_sinais_corretos() -> void:
	for offset in [Vector2(0,0.5),Vector2(0,-0.5),Vector2(0.5,0)]:
		var p := isolated()
		p.shoot(Vector2.RIGHT,0.6,offset,1)
		if offset.y > 0: assert_float(p.balls[0].w.z).is_less(0)
		elif offset.y < 0: assert_float(p.balls[0].w.z).is_greater(0)
		else: assert_float(absf(p.balls[0].w.y)).is_greater(1)

func test_bola_rapida_nao_atravessa_outra_bola() -> void:
	var p := isolated()
	p.balls[0].p = Vector2(-0.4,0.3)
	p.balls[1].p = Vector2(0,0.3)
	p.balls[1].live = true
	p.shoot(Vector2.RIGHT,1,Vector2.ZERO,1)
	p.advance(0.07)
	assert_bool(p.events.any(func(e): return e.type == "contact")).is_true()
	assert_float(p.balls[1].v.x).is_greater(1)

func test_tabela_inverte_velocidade_e_transfere_efeito() -> void:
	var p := isolated()
	p.balls[0].p = Vector2(P.HALF.x-P.R-0.001,0.3)
	p.balls[0].v = Vector2(1,0)
	p.balls[0].w = Vector3(0,30,0)
	var before := p.kinetic_energy()
	p.advance(0.02)
	assert_float(p.balls[0].v.x).is_less(0)
	assert_float(absf(p.balls[0].v.y)).is_greater(0.01)
	assert_float(p.kinetic_energy()).is_less_equal(before)

func test_caçapas_abertas_e_bicos_nao_perdem_bolas() -> void:
	for pocket: Vector2 in P.POCKETS:
		var p := isolated()
		p.balls[0].p = pocket+Vector2(0.001,0.001)
		p._step(0.001)
		assert_bool(p.balls[0].live).is_false()
		assert_str(p.events[0].type).is_equal("pocket")

func test_colocacao_no_d_rejeita_sobreposicao_e_fora_da_area() -> void:
	var p := P.new()
	assert_bool(p.can_place(Vector2.ZERO,true)).is_false()
	assert_bool(p.can_place(P.D_CENTER+Vector2(0,0.1),true)).is_true()
	assert_bool(p.can_place(P.SPOTS[4],true)).is_false()
	assert_bool(p.can_place(Vector2(INF,0),true)).is_false()

func test_resultado_independe_da_taxa_de_quadros() -> void:
	var a := isolated()
	var b := isolated()
	a.shoot(Vector2(0.3,-1).normalized(),0.4,Vector2(0.2,-0.2),1)
	b.shoot(Vector2(0.3,-1).normalized(),0.4,Vector2(0.2,-0.2),1)
	for i in 120: a.advance(1.0/60)
	for i in 288: b.advance(1.0/144)
	assert_float((a.balls[0].p as Vector2).distance_to(b.balls[0].p)).is_less(0.000001)

func test_entradas_invalidas_e_tacada_durante_movimento_sao_rejeitadas() -> void:
	var p := isolated()
	assert_bool(p.shoot(Vector2.ZERO,1,Vector2.ZERO,1).is_empty()).is_true()
	assert_bool(p.shoot(Vector2.RIGHT,NAN,Vector2.ZERO,1).is_empty()).is_true()
	p.shoot(Vector2.RIGHT,0.2,Vector2.ZERO,1)
	assert_bool(p.shoot(Vector2.RIGHT,0.2,Vector2.ZERO,1).is_empty()).is_true()

func test_puxada_e_seguida_agem_depois_da_colisao_real() -> void:
	for effect in [-0.45,0.45]:
		var p := isolated()
		p.balls[0].p = Vector2(-0.12,0.2)
		p.balls[1].p = Vector2(0,0.2)
		p.balls[1].live = true
		p.shoot(Vector2.RIGHT,0.6,Vector2(0,effect),1)
		p.advance(0.15)
		if effect < 0: assert_float(p.balls[0].v.x).is_less(0)
		else: assert_float(p.balls[0].v.x).is_greater(0.1)

func test_atributos_afetam_potencia_precisao_giz_e_guia() -> void:
	# Força aumenta velocidade de saída da branca.
	var fraco := isolated().shoot(Vector2.RIGHT, 1.0, Vector2.ZERO, 1.0, {"forca": 0.88})
	var forte := isolated().shoot(Vector2.RIGHT, 1.0, Vector2.ZERO, 1.0, {"forca": 1.15})
	assert_float(forte.speed).is_greater(fraco.speed * 1.25)
	# Técnica reduz dispersão, amplia efeito máximo e evita escorregada no limite.
	assert_float(P.aim_scatter(0.88, 0.8)).is_greater(P.aim_scatter(1.15, 0.8) * 5.0)
	assert_float(P.max_spin_offset(1.15)).is_greater(P.max_spin_offset(0.88))
	var baixa_tec := isolated().shoot(Vector2.RIGHT, 0.5, Vector2(0.54, 0.0), 0.55, {"tecnica": 0.88})
	var alta_tec := isolated().shoot(Vector2.RIGHT, 0.5, Vector2(0.54, 0.0), 0.55, {"tecnica": 1.15})
	assert_bool(baixa_tec.miscue).is_true()
	assert_bool(alta_tec.miscue).is_false()
	# Fôlego (menor chalk_cost) conserva mais giz após a tacada.
	var cansa := isolated().shoot(Vector2.RIGHT, 0.7, Vector2(0.2, 0.0), 1.0, {"chalk_cost": 1.12})
	var pulmao := isolated().shoot(Vector2.RIGHT, 0.7, Vector2(0.2, 0.0), 1.0, {"chalk_cost": 0.65})
	assert_float(pulmao.chalk).is_greater(cansa.chalk)
	# Alcance estende o comprimento da linha guia de mira.
	assert_float(P.aim_guide_reach(1.15)).is_greater(P.aim_guide_reach(0.88) + 1.5)

func test_taco_primeira_pessoa_nao_atravessa_borda_da_mesa() -> void:
	var motion_cls := preload("res://game/billiards/motion.gd")
	var table_cls := preload("res://game/billiards/table.gd")
	var solids: Array = motion_cls.view_table_shapes(Transform3D.IDENTITY)
	var cases := [
		[Vector3(0.0, table_cls.H + P.R, P.HALF.y - 0.12), Vector3(0.0, 0.0, -1.0)],
		[Vector3(P.HALF.x - 0.10, table_cls.H + P.R, 0.25), Vector3(-1.0, 0.0, 0.0)],
		[Vector3(P.HALF.x - 0.14, table_cls.H + P.R, P.HALF.y - 0.14), Vector3(-1.0, 0.0, -1.0).normalized()],
	]
	for entry in cases:
		var white: Vector3 = entry[0]
		var dir: Vector3 = entry[1]
		var strike: Vector3 = motion_cls.view_cue_aim(white, dir, solids)
		assert_float(strike.y).is_less(-0.08)
		var tip: Vector3 = white - dir * P.R + Vector3.UP * 0.003
		for retract: float in [0.04, 0.26]:
			var xf := Transform3D(Basis.looking_at(strike, Vector3.UP, true), tip - strike * retract)
			assert_float(motion_cls.view_cue_gap(xf, solids)).is_greater_equal(-0.0005)

func test_mesa_monta_todas_as_malhas_e_cantoneiras_sem_erros() -> void:
	var mesh_cls := preload("res://game/billiards/table_mesh.gd")
	var root: Node3D = auto_free(Node3D.new())
	var phys := P.new(true)
	mesh_cls.build(root, phys)
	var mesh_count := 0
	for child in root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			assert_object(mi.mesh).is_not_null()
			assert_int(mi.mesh.get_surface_count()).is_greater(0)
			mesh_count += 1
	assert_int(mesh_count).is_greater(50)

func test_inclinacao_do_taco_reduz_velocidade_horizontal_e_gera_curva_masse() -> void:
	# 1) Tacada inclinada transfere cos(elevacao) na horizontal.
	var plano := isolated().shoot(Vector2.RIGHT, 0.7, Vector2.ZERO, 1.0, {"elevation": 0.0})
	var inclinado := isolated().shoot(Vector2.RIGHT, 0.7, Vector2.ZERO, 1.0, {"elevation": deg_to_rad(30.0)})
	assert_float(inclinado.speed).is_equal_approx(plano.speed * cos(deg_to_rad(30.0)), 0.01)
	# 2) Tacada inclinada com efeito lateral direito vs esquerdo gera curva (swerve/masse) no pano.
	var dir_p := isolated()
	dir_p.balls[0].p = Vector2(-0.5, 0.0)
	dir_p.shoot(Vector2.RIGHT, 0.45, Vector2(0.45, 0.0), 1.0, {"elevation": deg_to_rad(32.0)})
	var v0_dir: Vector2 = dir_p.balls[0].v.normalized()
	dir_p.advance(0.6)
	var v1_dir: Vector2 = dir_p.balls[0].v.normalized()
	var esq_p := isolated()
	esq_p.balls[0].p = Vector2(-0.5, 0.0)
	esq_p.shoot(Vector2.RIGHT, 0.45, Vector2(-0.45, 0.0), 1.0, {"elevation": deg_to_rad(32.0)})
	var v0_esq: Vector2 = esq_p.balls[0].v.normalized()
	esq_p.advance(0.6)
	var v1_esq: Vector2 = esq_p.balls[0].v.normalized()
	# Curva lateral: o vetor velocidade gira para a direita (+y) com efeito direito e esquerda (-y) com efeito esquerdo.
	assert_float(v1_dir.y - v0_dir.y).is_greater(0.05)
	assert_float(v1_esq.y - v0_esq.y).is_less(-0.05)

func test_table_height_keeps_the_skirt_and_the_cue_tilt() -> void:
	# The skirt follows the cloth's height, and a shot over the rail tilts the
	# cue by the same angle wherever the table stands (it is measured from it).
	var motion_cls := preload("res://game/billiards/motion.gd")
	var table_cls := preload("res://game/billiards/table.gd")
	assert_float(table_cls.H - motion_cls.APRON_BOTTOM).is_equal_approx(0.241, 0.0005)
	var white := Vector3(0.0, table_cls.H + P.R, P.HALF.y - 0.12)
	var way := Vector3(0.0, 0.0, -1.0)
	var here: Vector3 = motion_cls.view_cue_aim(white, way, motion_cls.view_table_shapes(Transform3D.IDENTITY))
	var lift := Vector3.UP * 0.3
	var raised: Vector3 = motion_cls.view_cue_aim(white + lift, way, motion_cls.view_table_shapes(Transform3D(Basis(), lift)))
	assert_vector(raised).is_equal_approx(here, Vector3.ONE * 0.0005)
