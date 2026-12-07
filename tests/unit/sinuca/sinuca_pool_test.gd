extends GdUnitTestSuite
const P := preload("res://game/billiards/physics.gd")
const RULES := preload("res://game/billiards/pool_rules.gd")

func contact(id: int) -> Dictionary:
	return {"type":"contact","a":0,"b":id}

func pot(id: int, hole := 0) -> Dictionary:
	return {"type":"pocket","ball":id,"pocket":hole}

func test_triangulo_tem_quinze_bolas_sem_sobreposicao() -> void:
	var p := P.new(true)
	assert_int(p.balls.size()).is_equal(16)
	assert_bool(p.balls[1].p.is_equal_approx(P.FOOT_SPOT)).is_true()
	assert_float(p.balls[8].p.x).is_equal_approx(0,0.000001)
	for i in range(1,16):
		for j in range(i+1,16): assert_float((p.balls[i].p as Vector2).distance_to(p.balls[j].p)).is_greater_equal(P.R*2-0.000001)
	assert_bool(p.balls[6].p.x < 0 and p.balls[15].p.x > 0).is_true()

func test_branca_tem_ponto_fixo_na_saida_e_nao_e_livre() -> void:
	var p := P.new(true)
	assert_bool(p.can_place(Vector2(0,0),true)).is_false()
	assert_bool(p.can_place(Vector2(0,0),false)).is_true()
	assert_bool(p.can_place(P.POOL_START,true)).is_true()
	p.balls[0].p = Vector2(0.3, 0.2)
	p.reset_white()
	assert_bool(p.balls[0].p.is_equal_approx(P.POOL_START)).is_true()

func test_primeira_bola_na_saida_define_o_grupo() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.begin(p.balls,1,0)
	r.resolve([contact(1),pot(1)],p.balls)
	assert_int(r.groups[0]).is_equal(0)
	assert_int(r.groups[1]).is_equal(1)
	assert_bool(r.breaking).is_false()

func test_duplas_alternam_jogadores_individualmente_ao_passar() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.setup(2)
	r.breaking = false
	r.groups = [0,1]
	for expected in [1,2,3,0]:
		r.begin(p.balls,1,0)
		r.resolve([contact(1)],p.balls)
		assert_int(r.turn).is_equal(expected)

func test_conversao_cantada_define_grupos_e_alterna_parceiro() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.setup(2)
	r.breaking = false
	r.begin(p.balls,9,2)
	p.balls[9].live = false
	r.resolve([contact(9),pot(9,2)],p.balls)
	assert_int(r.groups[0]).is_equal(1)
	assert_int(r.groups[1]).is_equal(0)
	assert_int(r.turn).is_equal(0)

func test_contato_correto_sem_tabela_e_grupo_adversario() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.breaking = false
	r.groups = [0,1]
	r.begin(p.balls,1,0)
	var legal := r.resolve([contact(1)],p.balls)
	assert_str(legal.foul).is_empty()
	assert_bool(r.ball_in_hand).is_false()
	p = P.new(true)
	r = RULES.new()
	r.breaking = false
	r.groups = [0,1]
	r.begin(p.balls,1,0)
	var wrong := r.resolve([contact(9)],p.balls)
	assert_str(wrong.foul).is_not_empty()
	assert_bool(r.ball_in_hand).is_false()
	assert_bool(r.kitchen).is_false()

func test_falta_remove_menor_do_adversario_e_branca_sem_penalidade_vence() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.breaking = false
	r.groups = [0,1]
	r.begin(p.balls,1,0)
	r.resolve([contact(9)],p.balls)
	assert_bool(p.balls[9].live).is_false()
	p = P.new(true)
	r = RULES.new()
	r.breaking = false
	r.groups = [0,1]
	for id in range(9,16): p.balls[id].live = false
	r.begin(p.balls,1,0)
	r.resolve([{"type":"pocket","ball":0,"pocket":1}],p.balls)
	assert_int(r.winner).is_equal(1)
	assert_bool(r.ball_in_hand).is_false()

func test_branca_na_caçapa_penaliza_menor_bola_adversaria() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.breaking = false
	r.groups = [0,1]
	r.begin(p.balls,1,0)
	r.resolve([contact(1),{"type":"pocket","ball":0,"pocket":1}],p.balls)
	assert_bool(p.balls[9].live).is_false()
	assert_bool(r.ball_in_hand).is_false()
	assert_int(r.turn).is_equal(1)

func test_falta_na_ultima_colorida_aplica_penalidade_na_preta() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.breaking = false
	r.groups = [0,1]
	for id in range(10,16): p.balls[id].live = false
	p.balls[9].live = false # last colored ball of the opponent was pocketed
	r.begin(p.balls,1,0)
	var verdict := r.resolve([contact(9),pot(9)],p.balls)
	assert_int(r.winner).is_equal(1)
	assert_str(verdict.foul).is_not_empty()
	assert_str(r.message).contains("penalidade na preta")

func test_tacada_sem_contato_apenas_passa_a_vez_sem_reposicionar_branca() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.breaking = false
	r.groups = [0,1]
	r.begin(p.balls,1,0)
	var verdict := r.resolve([],p.balls)
	assert_str(verdict.foul).is_not_empty()
	assert_bool(verdict.reset_white).is_false()
	assert_bool(r.ball_in_hand).is_false()

func test_preta_antecipada_perde_e_preta_legal_vence() -> void:
	for cleared in [false,true]:
		var p := P.new(true)
		var r := RULES.new()
		r.breaking = false
		r.groups = [0,1]
		if cleared:
			for id in range(1,8): p.balls[id].live = false
		r.begin(p.balls,8 if cleared else 1,0)
		r.resolve([contact(8 if cleared else 1),pot(8)],p.balls)
		assert_int(r.winner).is_equal(0 if cleared else 1)

func test_preta_na_saida_volta_a_mesa() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.begin(p.balls,1,0)
	var verdict := r.resolve([contact(1),pot(8)],p.balls)
	assert_bool(8 in verdict.respot).is_true()
	assert_int(r.winner).is_equal(-1)

func test_saida_fraca_reorganiza_triangulo() -> void:
	var p := P.new(true)
	var r := RULES.new()
	r.begin(p.balls,1,0)
	assert_bool(r.resolve([contact(1)],p.balls).rerack).is_true()
	assert_int(r.turn).is_equal(1)
	assert_bool(r.kitchen).is_false()
