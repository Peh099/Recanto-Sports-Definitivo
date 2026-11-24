extends GdUnitTestSuite
const P := preload("res://game/billiards/physics.gd")
const RULES := preload("res://game/billiards/rules.gd")

func contact(id: int) -> Dictionary:
	return {"type":"contact","a":0,"b":id}

func pot(id: int, hole := 0) -> Dictionary:
	return {"type":"pocket","ball":id,"pocket":hole}

func match_rules(size := 1) -> RULES:
	var rules := RULES.new()
	rules.setup(size)
	rules.breaking = false
	return rules

func test_tamanho_maximo_e_bola_da_vez() -> void:
	var rules := match_rules(9)
	assert_int(rules.team_size).is_equal(2)
	assert_int(rules.lowest(P.new().balls)).is_equal(1)

func test_bola_da_vez_sai_do_jogo_e_abre_continuacao_livre() -> void:
	var p := P.new()
	var r := match_rules()
	r.begin(p.balls,1,0)
	p.balls[1].live = false
	var result := r.resolve([contact(1),pot(1)],p.balls)
	assert_int(r.scores[0]).is_equal(1)
	assert_str(r.phase).is_equal("free")
	assert_bool(result.respot.is_empty()).is_true()
	assert_int(r.turn).is_equal(0)

func test_numerada_volta_e_obriga_bola_da_vez() -> void:
	var p := P.new()
	var r := match_rules()
	r.begin(p.balls,7,2)
	p.balls[7].live = false
	var result := r.resolve([contact(7),pot(7,2)],p.balls)
	assert_int(r.scores[0]).is_equal(7)
	assert_bool(7 in result.respot).is_true()
	assert_str(r.phase).is_equal("mandatory")
	assert_bool(r.begin(p.balls,6,0)).is_false()

func test_numerada_errada_custa_sete_e_permite_recusa() -> void:
	var p := P.new()
	var r := match_rules()
	r.begin(p.balls,6,0)
	r.resolve([contact(6)],p.balls)
	assert_int(r.scores[1]).is_equal(7)
	assert_int(r.turn).is_equal(1)
	assert_bool(r.can_refuse).is_true()
	assert_bool(r.refuse()).is_true()
	assert_int(r.turn).is_equal(0)
	assert_bool(r.refuse()).is_false()

func test_erro_na_continuacao_livre_nao_custa_pontos() -> void:
	var p := P.new()
	var r := match_rules()
	r.phase = "free"
	r.begin(p.balls,7,0)
	r.resolve([contact(7)],p.balls)
	assert_int(r.scores[1]).is_zero()
	assert_int(r.turn).is_equal(1)
	assert_bool(r.can_refuse).is_true()

func test_tacada_na_da_vez_sem_embocar_nao_exige_tabela() -> void:
	var p := P.new()
	var r := match_rules()
	r.begin(p.balls,1,0)
	assert_str(r.resolve([contact(1)],p.balls).foul).is_empty()
	assert_int(r.scores[1]).is_zero()

func test_falta_dupla_penaliza_so_uma_vez_e_retorna_bolas() -> void:
	var p := P.new()
	var r := match_rules()
	r.begin(p.balls,1,0)
	p.balls[1].live = false
	var result := r.resolve([contact(2),pot(1),pot(0)],p.balls)
	assert_int(r.scores[1]).is_equal(7)
	assert_bool(r.ball_in_hand).is_true()
	assert_bool(1 in result.respot).is_true()
	assert_int(r.scores[0]).is_zero()

func test_caçapa_diferente_da_cantada_e_duas_bolas_sao_faltas() -> void:
	for events in [[contact(1),pot(1,2)],[contact(1),pot(1),pot(2)]]:
		var p := P.new()
		var r := match_rules()
		r.begin(p.balls,1,0)
		var typed: Array[Dictionary] = []
		typed.assign(events)
		assert_str(r.resolve(typed,p.balls).foul).is_not_empty()
		assert_int(r.scores[1]).is_equal(7)

func test_tabela_antes_do_contato_deve_ser_cantada() -> void:
	for bank in [false,true]:
		var p := P.new()
		var r := match_rules()
		r.begin(p.balls,1,0,bank)
		var verdict := r.resolve([{"type":"rail","ball":0},contact(1)],p.balls)
		assert_bool(verdict.foul.is_empty()).is_equal(bank)

func test_saida_repetida_se_vermelha_cair_sem_marcar_ponto() -> void:
	var p := P.new()
	var r := RULES.new()
	r.begin(p.balls,1,0)
	p.balls[1].live = false
	assert_bool(r.resolve([contact(1),pot(1)],p.balls).rerack).is_true()
	assert_int(r.scores[0]).is_zero()
	assert_bool(r.breaking).is_true()

func test_dupla_alterna_parceiro_ao_continuar() -> void:
	var p := P.new()
	var r := match_rules(2)
	r.begin(p.balls,1,0)
	p.balls[1].live = false
	r.resolve([contact(1),pot(1)],p.balls)
	assert_int(r.turn).is_equal(2)
	assert_str(r.phase).is_equal("free")

func test_ultima_preta_decide_por_pontos_e_empate_recoloca_preta() -> void:
	for tie in [false,true]:
		var p := P.new()
		for id in range(1,7): p.balls[id].live = false
		var r := match_rules()
		r.scores = [0,7 if tie else 0]
		r.begin(p.balls,7,0)
		p.balls[7].live = false
		var verdict := r.resolve([contact(7),pot(7)],p.balls)
		assert_int(r.winner).is_equal(-1 if tie else 0)
		assert_bool(7 in verdict.respot).is_equal(tie)

func test_estado_pode_ser_sincronizado_na_lan() -> void:
	var a := match_rules(2)
	a.scores = [12,19]
	a.turn = 3
	a.phase = "free"
	var b := RULES.new()
	b.apply(a.snapshot())
	assert_int(b.turn).is_equal(3)
	assert_int(b.scores[1]).is_equal(19)
	assert_str(b.phase).is_equal("free")

func test_preta_numerada_na_continuacao_livre_volta_sem_encerrar_partida() -> void:
	var p := P.new()
	for id in range(1,7): p.balls[id].live = false
	var r := match_rules()
	r.phase = "free"
	r.begin(p.balls,7,0)
	p.balls[7].live = false
	var verdict := r.resolve([contact(7),pot(7)],p.balls)
	assert_int(r.winner).is_equal(-1)
	assert_bool(7 in verdict.respot).is_true()
	assert_int(r.scores[0]).is_equal(7)
