extends GdUnitTestSuite
## Rules of the bar's interactive objects (bar_state.gd, bar_life.gd's pure
## helpers and the dog's walk), without a scene.

const STATE := preload("res://game/billiards/bar_state.gd")
const LIFE := preload("res://game/billiards/bar_life.gd")
const PROPS := preload("res://game/billiards/bar_props.gd")
const ROOM := preload("res://game/billiards/bar_room.gd")
const DOG := preload("res://game/billiards/bar_dog.gd")
const TV := preload("res://game/billiards/bar_tv.gd")

func test_cadeira_ocupada_recusa_segunda_pessoa_e_libera_ao_levantar() -> void:
	var state := STATE.new()
	assert_bool(state.act(0, "sentar", 2)).is_true()
	assert_bool(state.act(1, "sentar", 2)).is_false()
	assert_bool(state.act(0, "sentar", 1)).is_false()
	assert_bool(state.act(0, "levantar")).is_true()
	assert_bool(state.act(1, "sentar", 2)).is_true()

func test_bebida_acaba_depois_dos_goles() -> void:
	var state := STATE.new()
	assert_bool(state.act(0, "gole")).is_false()
	state.act(0, STATE.DRINK)
	for i in int(STATE.value("goles", 0)):
		assert_bool(state.act(0, "gole")).is_true()
	assert_bool(state.items.has(0)).is_false()

func test_rodada_de_tampinhas_conta_pontos_e_guarda_recorde() -> void:
	var state := STATE.new()
	assert_dict(state.throw_cap(0, true, "Ana")).is_empty()
	state.act(0, "tampinhas")
	var total := int(STATE.value("tampinhas_por_rodada", 0))
	for i in total: state.throw_cap(0, i < 2, "Ana")
	assert_int(state.best.score).is_equal(2)
	assert_str(state.best.name).is_equal("Ana")
	assert_dict(state.throw_cap(0, true, "Ana")).is_empty()

func test_tampinha_mirada_no_copo_entra_e_desviada_erra() -> void:
	# No sway: time 0 for the yaw, and the loft's own offset taken away.
	var pitch_sway := sin(1.0) * STATE.value("tampinha_balanco", 0.0) * 2.0
	var straight := LIFE.throw_velocity(PI, LIFE.THROW_PITCH + pitch_sway / 0.8, 0.0)
	var wide := LIFE.throw_velocity(PI + 0.12, LIFE.THROW_PITCH, 0.0)
	assert_bool(STATE.cap_flight(LIFE.THROW_FROM, straight, PROPS.CUP).scored).is_true()
	assert_bool(STATE.cap_flight(LIFE.THROW_FROM, wide, PROPS.CUP).scored).is_false()

func test_balanco_da_mao_faz_a_tampinha_errar_parte_das_vezes() -> void:
	# Aiming dead at the cup and throwing at any moment is neither sure nor hopeless.
	var hits := 0
	for i in 200:
		if STATE.cap_flight(LIFE.THROW_FROM, LIFE.throw_velocity(PI, LIFE.THROW_PITCH, i * 0.173), PROPS.CUP).scored: hits += 1
	assert_int(hits).is_between(60, 180)

func test_estado_vai_e_volta_pela_rede() -> void:
	var host := STATE.new()
	host.act(1, "sentar", 3)
	host.act(0, STATE.SNACK)
	for action in ["musica", "som", "tv", "luz", "cor"]: host.act(0, action)
	var guest := STATE.new()
	guest.apply(bytes_to_var(var_to_bytes(host.snapshot())))
	assert_dict(guest.snapshot()).is_equal(host.snapshot())

func test_objeto_escolhido_e_o_da_frente_e_nunca_o_de_tras() -> void:
	var places := {"frente": Vector3(0.8, 0, 0), "tras": Vector3(-0.5, 0, 0), "longe": Vector3(5, 0, 0)}
	assert_str(LIFE.pick(Vector3.ZERO, Vector3.RIGHT, places, 1.15)).is_equal("frente")
	assert_str(LIFE.pick(Vector3.ZERO, Vector3.LEFT, places, 1.15)).is_equal("tras")
	assert_str(LIFE.pick(Vector3.ZERO, Vector3.FORWARD, places, 1.15)).is_empty()

func test_jukebox_bloqueia_passagem_e_lugares_de_uso_sao_alcancaveis() -> void:
	assert_bool(ROOM.can_walk(ROOM.JUKEBOX)).is_false()
	assert_bool(ROOM.can_walk(Vector3(ROOM.JUKEBOX.x, 0, 4.8))).is_true()
	assert_bool(ROOM.can_walk(LIFE.THROW_SPOT)).is_true()
	for i in STATE.SEATS.size(): assert_bool(ROOM.can_walk(STATE.seat_exit(i))).is_true()

func test_cachorro_passeia_sem_atravessar_moveis() -> void:
	var dog: Node3D = auto_free(DOG.new())
	dog.rng.seed = 7
	var walked := 0.0
	for i in 60 * 240:
		var before: Vector2 = dog.at
		dog.think(1.0 / 60.0, [])
		walked += before.distance_to(dog.at)
		if not ROOM.can_walk(Vector3(dog.at.x, 0, dog.at.y)):
			fail("cachorro dentro de um móvel em %s" % dog.at)
			return
	assert_float(walked).is_greater(10.0)

func test_replay_guarda_a_ultima_tacada_terminada() -> void:
	var tv: Control = auto_free(TV.new())
	var balls := [{"p": Vector2.ZERO, "live": true}, {"p": Vector2.ONE, "live": false}]
	for i in 30:
		balls[0].p = Vector2(0, i * 0.01)
		tv.record(1.0 / 60.0, balls, true)
	assert_array(tv.replay).is_empty()
	tv.record(1.0 / 60.0, balls, false)
	assert_int(tv.replay.size()).is_between(14, 16)
	assert_bool(tv.replay[0][1].is_finite()).is_false()
