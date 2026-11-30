extends SceneTree
## Pictures of the menu's motion (game/ui/recanto/menu_fx.gd and
## olimpiada_widgets.gd) at chosen moments, since one still cannot show it:
## the living backdrop and its specks of light 3 s apart (with how much of the
## picture changed), the JOGAR page while its items come in and with a card
## hovered, the Olympiad panel while a new result counts up, and the final
## podium rising and its confetti. Never touches the saved profile; the
## Olympiad save (user://olimpiada.json) is left as it was.
##
##   tools/rodar_oculto.sh tools/captura_menu_vivo.gd <pasta-de-saida>

const MENU := "res://game/ui/menu.tscn"
const OLIMP := preload("res://game/core/olimpiada.gd")

var _out := ""
var _config: Node

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_menu_vivo"
	DirAccess.make_dir_recursive_absolute(_out)
	_config = root.get_node("GameConfig")
	_run.call_deferred()

func _run() -> void:
	_config.goto_scene(MENU)
	while current_scene == null or not current_scene.scene_file_path.ends_with("menu.tscn") \
			or not String(_config.get("_scene_pending")).is_empty():
		await process_frame
	await _seconds(1.5)
	var menu := current_scene
	menu.call("_show", menu.get("_main_menu"))
	await _seconds(1.0)
	var first := await _save("01_menu_inicio")
	await _seconds(3.0)
	var later := await _save("02_menu_3s_depois")
	print("captura_menu_vivo: fundo mudou em %.1f%% dos pixels em 3 s" % (_changed(first, later) * 100.0))

	menu.call("_show", menu.get("_play_choose"))
	await _seconds(0.5)
	await _save("03_jogar_entrando")
	await _seconds(1.2)
	await _save("04_jogar")
	var card: Button = menu.get("_play_choose").get_meta("focus")
	card.mouse_entered.emit()
	await _seconds(0.5)
	await _save("05_jogar_cartao_em_foco")
	card.mouse_exited.emit()

	# The panel right after a sport: its points count up and the medals jump.
	var state := OLIMP.create([OLIMP.YOU, "Luis", "Hian", "Edinho"], ["futebol", "golfe"], 1, 4242)
	_config.set_meta("olimpiada_visto", {"seed": 4242, "results": 0, "points": {}})
	state.playing = "futebol"
	OLIMP.record(OLIMP.tuning(), state, {"score": [3, 1]})
	state.playing = ""
	_config.set_meta("olimpiada", state)
	menu.call("_olimp_refresh_panel")
	menu.call("_show", menu.get("_olimp_panel"))
	await _seconds(1.25)
	await _save("06_painel_pontos_contando")
	await _seconds(1.5)
	await _save("07_painel_resultado")

	# The final podium: blocks rising, then the confetti.
	OLIMP.record(OLIMP.tuning(), state, {"totals": {OLIMP.YOU: 12, "Luis": 14, "Hian": 13, "Edinho": 15}, "lower_better": true})
	_config.remove_meta("olimpiada_podio")
	menu.call("_olimp_refresh_panel")
	await _seconds(1.7)
	await _save("08_podio_subindo")
	await _seconds(1.4)
	await _save("09_podio_confete")
	_config.remove_meta("olimpiada")
	print("captura_menu_vivo: pronto em %s" % _out)
	quit()

func _seconds(time: float) -> void:
	await create_timer(time, true, false, true).timeout

func _save(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(_out.path_join(name + ".png"))
	print("captura_menu_vivo: %s" % name)
	return image

## Share of pixels (sampled) that differ between two pictures.
func _changed(a: Image, b: Image) -> float:
	var changed := 0
	var total := 0
	for y in range(0, mini(a.get_height(), b.get_height()), 8):
		for x in range(0, mini(a.get_width(), b.get_width()), 8):
			total += 1
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.02:
				changed += 1
	return float(changed) / maxf(total, 1)
