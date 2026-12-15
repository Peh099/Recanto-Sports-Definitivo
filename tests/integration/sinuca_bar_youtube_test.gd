extends GdUnitTestSuite
## The TV's YouTube channel in the real pool scene, with a stand-in for the
## browser that writes down what it is told.

const VIDEO := preload("res://game/billiards/bar_video.gd")
const STATE := preload("res://game/billiards/bar_state.gd")
const ID := "M7lc1UVf-VE"
const LINK := "https://youtu.be/M7lc1UVf-VE?t=30"

class FakeBrowser extends CanvasLayer:
	signal told(message: Dictionary)
	var sent: Array = []
	var on := true
	var rect := Rect2i()
	func open(pixels: Rect2i) -> void: rect = pixels
	func place(pixels: Rect2i) -> void: rect = pixels
	func shown(value: bool) -> void: on = value
	func release_focus() -> void: pass
	func forget() -> void: sent.append(["esquecer"])
	func send(command: String, args: Array = []) -> void: sent.append([command] + args)
	func names() -> Array: return sent.map(func(entry): return entry[0])

var game: Node3D
var tv: Node

func before_test() -> void:
	get_tree().root.get_node("GameConfig").set_meta("sinuca_settings", {"size": 1})
	game = auto_free(load("res://game/billiards/billiards.tscn").instantiate())
	add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.presenting = false
	tv = game.bar.youtube
	tv.set_process(false)
	tv.can_embed = true
	tv.accepted = true
	tv.make_browser = func(): return FakeBrowser.new()
	game._set_free_walk(true)
	var at := Vector3(-4.1, 0, 0)
	game.actors[0].root.position = at
	game.walk_target = at
	game.walkers[0] = at
	game.walk_angle = PI

func after_test() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().root.get_node("GameConfig").remove_meta("sinuca_settings")

func _key(command: String) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = int(load("res://game/core/teclas_esportes.gd").bind("sinuca", command).c)
	event.keycode = event.physical_keycode
	event.pressed = true
	game._unhandled_input(event)

func _put(text := LINK) -> void:
	tv._field.text = text
	tv.submit()
	tv.tick(0.0)

func test_menu_abre_na_tv_e_segura_os_pes() -> void:
	_key("recusar")
	assert_bool(tv.menu.visible).is_true()
	assert_bool(game._walk_camera_active()).is_false()
	tv.close_menu()
	assert_bool(game.bar.busy()).is_false()

func test_link_abre_o_player_no_ponto_e_cala_a_jukebox() -> void:
	_put()
	assert_array(tv.browser.sent[0]).is_equal(["carregar", ID, 30.0])
	assert_bool(tv.browser.on).is_true()
	assert_bool(tv.sounding()).is_true()
	assert_int(game.bar.state.tv).is_equal(tv.CHANNEL)
	assert_str(STATE.TV_CHANNELS[tv.CHANNEL]).is_equal("YouTube")

func test_pausa_esconde_e_para_o_video() -> void:
	_put()
	game.pause_menu.set_open(true)
	tv.tick(0.1)
	assert_bool(tv.browser.on).is_false()
	assert_str(tv.browser.names()[-1]).is_equal("pausar")
	var stopped: float = tv.state.clock
	tv.tick(5.0)
	assert_float(tv.state.clock).is_equal(stopped)
	game.pause_menu.set_open(false)
	tv.tick(0.1)
	assert_bool(tv.browser.on).is_true()
	assert_array(tv.browser.names()).contains(["tocar"])

func test_fim_do_video_chama_o_proximo_e_depois_fecha() -> void:
	_put()
	_put("aaaaaaaaaaa")
	tv.browser.told.emit({"t": "estado", "v": 0.0, "s": 99.0})
	tv.tick(0.0)
	assert_array(tv.browser.sent[-1]).is_equal(["carregar", "aaaaaaaaaaa", 0.0])
	tv.ask("pular")
	tv.tick(0.0)
	assert_bool(tv.browser.on).is_false()
	assert_bool(tv.sounding()).is_false()

func test_video_bloqueado_e_pulado_com_aviso() -> void:
	_put()
	tv.browser.told.emit({"t": "erro", "v": 150.0})
	tv.tick(0.1)
	assert_bool(tv.state.now.is_empty()).is_true()
	assert_str(tv._note).contains("fora do YouTube")

func test_volta_no_ponto_dos_outros() -> void:
	_put()
	tv.state.watch(1, VIDEO.Watch.PANEL)
	tv.browser.told.emit({"t": "estado", "v": 2.0, "s": 31.0})
	tv.state.clock = 80.0
	tv.browser.told.emit({"t": "estado", "v": 1.0, "s": 31.0})
	assert_array(tv.browser.sent[-1]).is_equal(["ir", 80.0])

func test_player_mudo_cai_para_o_navegador_de_fora() -> void:
	_put()
	tv.tick(STATE.value("video_espera_s", 0.0) + 1.0)
	assert_object(tv.browser).is_null()
	assert_bool(tv.can_embed).is_false()
	assert_int(tv.mode).is_equal(0)

func test_longe_da_tv_o_anfitriao_recusa() -> void:
	game.walkers[0] = Vector3(3, 0, 4)
	assert_str(tv._do(0, "por", ID, 0.0, 0)).is_not_empty()
	assert_bool(tv.state.now.is_empty()).is_true()

func test_menu_nao_cobre_o_player() -> void:
	var window: Window = game.get_window()
	var before := window.size
	_put()
	tv.open_menu()
	for size: Vector2i in [Vector2i(1024, 576), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		window.size = size
		for i in 3: await get_tree().process_frame
		tv.tick(0.0)
		var covered: Rect2 = window.get_final_transform() * tv.menu.get_global_rect()
		assert_bool(covered.intersects(Rect2(tv.browser.rect))).override_failure_message(str(size)).is_false()
	window.size = before

func test_perto_da_tv_o_aviso_oferece_o_youtube() -> void:
	assert_array(game.bar.offers()).contains([["recusar", "YouTube"]])

func test_sem_aceite_nada_fala_com_o_youtube() -> void:
	tv.accepted = false
	_put()
	tv.turn(VIDEO.Watch.PANEL)
	tv.turn(VIDEO.Watch.OUTSIDE)
	tv.tick(0.0)
	assert_bool(tv.state.now.is_empty()).is_true()
	assert_object(tv.browser).is_null()
	tv.open_menu()
	assert_bool(tv._consent.visible).is_true()
	assert_bool(tv._controls.visible).is_false()
	tv.accept()
	assert_bool(tv._controls.visible).is_true()

func test_retirar_o_aceite_fecha_o_player_e_apaga_os_dados() -> void:
	_put()
	var browser = tv.browser
	tv.withdraw()
	assert_array(browser.names()).contains(["esquecer"])
	assert_object(tv.browser).is_null()
	assert_int(tv.mode).is_equal(0)

func test_janela_minimizada_para_o_video() -> void:
	_put()
	tv.minimized = func(): return true
	tv.tick(0.0)
	assert_bool(tv.browser.on).is_false()
	assert_str(tv.browser.names()[-1]).is_equal("pausar")

func _settle() -> void:
	for i in 90:
		game._process(1.0 / 60)
		tv.tick(1.0 / 60)

func test_de_frente_para_a_tv_o_player_fica_na_tela_dela() -> void:
	var window: Window = game.get_window()
	var before := window.size
	window.size = Vector2i(1280, 720)
	await get_tree().process_frame
	_put()
	_settle()
	assert_bool(tv.watching).is_true()
	var rect: Rect2i = tv.browser.rect
	assert_that(rect).is_not_equal(tv.player_pixels(Vector2(1280, 720)))
	assert_int(rect.size.x).is_greater(700)
	assert_float(float(rect.get_center().x)).is_equal_approx(640.0, 3.0)
	assert_bool(game.actors.any(func(actor): return actor.root.visible)).is_false()
	_key("recusar")
	_settle()
	assert_that(tv.browser.rect).is_equal(tv.player_pixels(Vector2(1280, 720)))
	tv.close_menu()
	_key("giz")
	_settle()
	assert_bool(tv.watching).is_false()
	assert_that(tv.browser.rect).is_equal(tv.player_pixels(Vector2(1280, 720)))
	assert_bool(tv.sounding()).is_true()
	window.size = before

func test_vez_de_jogar_tira_da_tv_sem_parar_o_video() -> void:
	_put()
	_settle()
	game._set_free_walk(false)
	_settle()
	assert_bool(tv.watching).is_false()
	assert_bool(tv.browser.on).is_true()
	assert_bool(tv.browser.names().has("pausar")).is_false()

func _stand(x: float, angle := PI) -> void:
	var at := Vector3(x, 0, 0)
	game.actors[0].root.position = at
	game.walk_target = at
	game.walkers[0] = at
	game.walk_angle = angle
	tv.tick(1.0 / 60)

func test_voltar_para_perto_da_tv_devolve_o_player_a_ela() -> void:
	_put()
	_settle()
	_key("giz")
	_settle()
	assert_bool(tv.watching).is_false()
	_stand(-2.0, 0.0)
	assert_bool(tv.watching).is_false()
	_stand(-3.4, 0.0)
	assert_bool(tv.watching).is_false()
	_stand(-3.4)
	assert_bool(tv.watching).is_true()

func test_andar_sai_da_tv_mas_so_depois_de_soltar_a_tecla() -> void:
	var key: int = load("res://game/core/teclas_esportes.gd").bind("sinuca", "tras").c
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	_put()
	tv.tick(0.1)
	tv.tick(0.1)
	var arriving: bool = tv.watching
	var up := event.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	tv.tick(0.1)
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	tv.tick(0.1)
	var after: bool = tv.watching
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	assert_bool(arriving).is_true()
	assert_bool(after).is_false()
