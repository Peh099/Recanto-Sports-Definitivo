extends SceneTree
## Opens the main menu as a finished basketball match leaves it (the result,
## the match settings and a reward to celebrate), without playing the match
## or touching the saved profile. Saves images over a few seconds, then clicks
## the menu's "Voltar" button and tells whether the page changed. Run it
## through tools/rodar_oculto.sh:
##
##   tools/rodar_oculto.sh tools/captura_retorno_partida.gd <pasta-de-saida>

const MENU := "res://game/ui/menu.tscn"
const SHOTS := [30, 90, 240]
const CLICK_AT := 260
const AFTER_CLICK := 320

var _out := ""
var _frames := 0
var _page_before: Variant

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_retorno"
	DirAccess.make_dir_recursive_absolute(_out)
	var config := root.get_node("GameConfig")
	config.set_meta("basketball_settings", {"teams": [0, 1], "duration": 180, "scene": "res://game/basketball/basketball.tscn",
		"size": 1, "bots": ["Você", "Luis"], "home": 1, "away": 1, "network": "", "address": "", "practice": false})
	config.set_meta("basketball_return", "Casa venceu!   11 × 07")
	config.set_meta("recanto_reward", {"won": true, "xp": 120, "credits": 60, "levels": 0, "level_credits": 0,
		"xp_before": 0, "xp_after": 120, "level_before": 1, "level_after": 1})
	# --pausado: leaves as the pause menu's "leave" does, with the tree paused.
	if args.has("--pausado"):
		paused = true
	# Leave as the game does (GameConfig.goto_scene), not by a bare scene change.
	config.goto_scene(MENU)

func _process(_delta: float) -> bool:
	_frames += 1
	if SHOTS.has(_frames) or _frames == AFTER_CLICK:
		root.get_texture().get_image().save_png(_out.path_join("q%03d.png" % _frames))
	if _frames == CLICK_AT:
		var menu := current_scene
		_page_before = menu.get("_visible_page")
		var back := _find_back(menu)
		print("botão Voltar: %s" % (back.get_path() if back != null else "NÃO ENCONTRADO"))
		if back != null:
			back.emit_signal("pressed")
	if _frames == AFTER_CLICK:
		var menu := current_scene
		print("página antes %s, depois %s; árvore pausada: %s" % [_page_name(_page_before), _page_name(menu.get("_visible_page")), paused])
		var errors_hint := ""
		print("captura_retorno_partida: pronto em %s%s" % [_out, errors_hint])
		return true
	return false

func _page_name(page: Variant) -> String:
	return (page as Node).name if page is Node else str(page)

func _find_back(node: Node) -> BaseButton:
	for button in node.find_children("*", "BaseButton", true, false):
		var text := String(button.get("text")) if button.get("text") != null else ""
		if "Voltar" in text and (button as Control).is_visible_in_tree():
			return button
	return null
