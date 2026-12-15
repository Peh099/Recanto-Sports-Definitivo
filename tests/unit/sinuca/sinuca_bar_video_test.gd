extends GdUnitTestSuite
## Rules of the bar TV's YouTube channel (bar_video.gd) and where its player
## goes on the screen.

const VIDEO := preload("res://game/billiards/bar_video.gd")
const YOUTUBE := preload("res://game/billiards/bar_youtube.gd")
const STATE := preload("res://game/billiards/bar_state.gd")
const A := "M7lc1UVf-VE"
const B := "aaaaaaaaaaa"
const PANEL := VIDEO.Watch.PANEL
const AWAY := VIDEO.Watch.AWAY
const OUTSIDE := VIDEO.Watch.OUTSIDE

func test_link_reconhece_os_formatos_do_youtube() -> void:
	for link in [A, " https://www.youtube.com/watch?v=%s " % A, "youtu.be/%s?si=abc" % A, "https://m.youtube.com/watch?list=x&v=%s&index=2" % A,
			"https://music.youtube.com/watch?v=%s" % A, "https://www.youtube.com/shorts/%s" % A, "https://youtube.com/live/%s?feature=x" % A]:
		assert_str(String(VIDEO.parse_link(link).get("id", ""))).override_failure_message(link).is_equal(A)

func test_link_le_o_ponto_de_inicio() -> void:
	assert_float(VIDEO.parse_link("https://youtu.be/%s?t=90" % A).start).is_equal(90.0)
	assert_float(VIDEO.parse_link("https://youtu.be/%s?t=1h2m3s" % A).start).is_equal(3723.0)
	assert_float(VIDEO.parse_link("https://youtu.be/%s" % A).start).is_equal(0.0)

func test_link_recusa_outros_enderecos() -> void:
	for link in ["", "forró pé de serra", "https://exemplo.com/watch?v=%s" % A, "https://youtube.com.exemplo.com/watch?v=%s" % A,
			"https://www.youtube.com/watch?v=curto", "https://www.youtube.com/watch?v=%sextra" % A, "https://www.youtube.com/@canal"]:
		assert_dict(VIDEO.parse_link(link)).override_failure_message(link).is_empty()

func test_fila_toca_em_ordem_e_respeita_os_limites() -> void:
	var video := VIDEO.new()
	assert_str(video.add(0, A, 12.0)).is_empty()
	assert_str(String(video.now.id)).is_equal(A)
	assert_float(video.clock).is_equal(12.0)
	for i in int(STATE.value("video_por_pessoa", 0)): assert_str(video.add(0, B, 0.0)).is_empty()
	assert_str(video.add(0, B, 0.0)).is_not_empty()
	assert_str(video.add(1, "x');alert(1", 0.0)).is_not_empty()
	video.advance()
	assert_str(String(video.now.id)).is_equal(B)

func test_pular_precisa_da_maioria_de_quem_assiste() -> void:
	var video := VIDEO.new()
	video.add(0, A, 0.0)
	for slot in 3: video.watch(slot, PANEL)
	assert_bool(video.vote(3)).is_false()
	assert_bool(video.vote(0)).is_true()
	assert_bool(video.vote(0)).is_false()
	assert_bool(video.now.is_empty()).is_false()
	video.vote(1)
	assert_bool(video.now.is_empty()).is_true()

func test_saida_de_quem_assiste_refaz_a_conta_dos_votos() -> void:
	var video := VIDEO.new()
	video.add(0, A, 0.0)
	video.watch(0, PANEL)
	video.watch(1, PANEL)
	video.vote(0)
	video.leave(1)
	assert_bool(video.now.is_empty()).is_true()

func test_so_o_relator_do_video_atual_avanca_a_fila() -> void:
	var video := VIDEO.new()
	video.add(0, A, 0.0)
	video.watch(0, AWAY)
	video.watch(1, PANEL)
	video.watch(2, PANEL)
	assert_int(video.reporter()).is_equal(1)
	assert_bool(video.report(2, "fim", video.change)).is_false()
	assert_bool(video.report(1, "fim", video.change - 1)).is_false()
	assert_bool(video.report(1, "tempo", video.change, 40.0)).is_true()
	assert_float(video.clock).is_equal(40.0)
	assert_bool(video.report(1, "fim", video.change)).is_true()

func test_relogio_espera_quando_ninguem_assiste() -> void:
	var video := VIDEO.new()
	video.add(0, A, 0.0)
	video.tick(5.0)
	assert_float(video.clock).is_equal(0.0)
	video.watch(0, OUTSIDE)
	video.tick(5.0)
	assert_float(video.clock).is_equal(5.0)

func test_snapshot_refaz_o_estado() -> void:
	var video := VIDEO.new()
	video.add(1, A, 3.0)
	video.add(1, B, 0.0)
	video.watch(1, PANEL)
	var copy := VIDEO.new()
	copy.apply(bytes_to_var(var_to_bytes(video.snapshot())))
	assert_dict(copy.snapshot()).is_equal(video.snapshot())

func test_player_do_canto_respeita_o_minimo_do_youtube_e_cabe_na_janela() -> void:
	for window in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(3840, 2160)]:
		var pixels := YOUTUBE.player_pixels(window)
		assert_bool(pixels.size.x >= 200 and pixels.size.y >= 200 and pixels.size.x <= 360).is_true()
		assert_bool(Rect2i(Vector2i.ZERO, Vector2i(window)).encloses(pixels)).is_true()
