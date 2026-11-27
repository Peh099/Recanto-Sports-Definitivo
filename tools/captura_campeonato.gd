extends SceneTree
## Walks the championship mode (design/campeonato.md) through the real menu
## (game/ui/sports_launcher.gd) and saves a picture of each screen: the sport
## choice with the CAMPEONATO button, the setup page, the panel before and
## after each sport, the sports launched with the championship's lineup, and
## the final standings.
##
## Results are handed to campeonato.gd as each sport does at the end of its
## match (golf through its own _championship_totals), without finishing real
## matches, so the saved profile's XP and credits are never touched. The
## championship save (user://campeonato.json) is backed up and restored.
##
##   tools/rodar_oculto.sh tools/captura_campeonato.gd <pasta-de-saida>

const MENU := "res://game/ui/menu.tscn"
const CHAMP := preload("res://game/core/campeonato.gd")
const BACKUP := "user://campeonato.captura_backup.json"

var _out := ""
var _shot := 0
var _config: Node

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_campeonato"
	DirAccess.make_dir_recursive_absolute(_out)
	if FileAccess.file_exists(CHAMP.SAVE_PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(CHAMP.SAVE_PATH), ProjectSettings.globalize_path(BACKUP))
		CHAMP.clear_saved()
	_config = root.get_node("GameConfig")
	_run.call_deferred()

func _run() -> void:
	var menu := await _open(MENU)
	await _page(menu, func(): menu.call("_show", menu.get("_sport_choose")), "_sport_choose")
	await _save("escolha_esporte")
	await _page(menu, func(): menu.call("_open_championship"), "_champ_setup")
	await _save("configurar")

	# A fixed championship, so every run shows the same teams.
	var state := CHAMP.create([CHAMP.YOU, "Luis", "Hian", "Edinho"], ["futebol", "golfe", "tenis"], 1, 4242)
	_config.set_meta("campeonato", state)
	await _page(menu, func(): menu.call("_open_championship"), "_champ_panel")
	await _save("painel_futebol")

	menu.call("_champ_launch")
	var soccer := await _settle("res://game/soccer/")
	await _frames(60)
	await _save("futebol_escalacao")
	CHAMP.report_match(true, {"sport": "futebol", "mine": 3, "theirs": 1})
	soccer = null
	menu = await _open(MENU)
	await _page(menu, Callable(), "_champ_panel")
	await _save("painel_golfe")

	menu.call("_champ_launch")
	var golf := await _settle("res://game/golf/")
	await _frames(60)
	await _save("golfe_golfistas")
	var strokes := {CHAMP.YOU: 13, "Luis": 12, "Hian": 15, "Edinho": 13}
	var you: Variant = golf.call("own_golfer")
	var totals: Dictionary = golf.call("_championship_totals", func(g):
		return strokes.get(CHAMP.YOU if g == you else String(g.name), 20))
	print("captura_campeonato: totais do golfe %s" % totals)
	CHAMP.report_match(true, {"sport": "golfe", "totals": totals, "lower_better": true})
	golf = null
	menu = await _open(MENU)
	await _page(menu, Callable(), "_champ_panel")
	await _save("painel_tenis")

	state = _config.get_meta("campeonato")
	state.playing = "tenis"
	CHAMP.report_match(false, {"sport": "tenis", "mine": 0, "theirs": 1})
	menu.call("_champ_refresh_panel")
	await _frames(20)
	await _save("final")
	print("captura_campeonato: tabela %s" % str(CHAMP.standings(state.participants, state.results).map(
		func(r): return "%dº %s %s" % [int(r.position), r.id, CHAMP.points_text(r.points)])))

	CHAMP.clear_saved()
	if FileAccess.file_exists(BACKUP):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(BACKUP), ProjectSettings.globalize_path(CHAMP.SAVE_PATH))
	print("captura_campeonato: pronto em %s" % _out)
	quit()

## Goes to [param path] through GameConfig and waits until it has settled.
func _open(path: String) -> Node:
	_config.goto_scene(path)
	return await _settle(path.get_base_dir())

## Waits for the scene under [param prefix] and for GameConfig's loading
## cover to be gone (no scene change pending).
func _settle(prefix: String) -> Node:
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.scene_file_path.begins_with(prefix) \
				and String(_config.get("_scene_pending")).is_empty() and not _cover_up():
			await _frames(30)
			return current_scene
	push_error("captura_campeonato: a cena %s não abriu" % prefix)
	return current_scene

## True while a loading cover (sports_showcase.gd) is still on the root.
func _cover_up() -> bool:
	for child in root.get_children():
		# By path: preloading it here would compile it before the autoloads exist.
		var script: Script = child.get_script()
		if child != current_scene and script != null and script.resource_path.ends_with("/sports_showcase.gd"):
			return true
	return false

## Runs [param action] on the menu, then waits until [param page] is shown
## and its curtain transition has finished.
func _page(menu: Node, action: Callable, page: String) -> void:
	if action.is_valid():
		action.call()
	for i in 600:
		await process_frame
		var blocker: Control = menu.get("_page_blocker")
		if menu.get("_visible_page") == menu.get(page) and (blocker == null or not blocker.visible):
			await _frames(20)
			return
	push_error("captura_campeonato: a página %s não abriu" % page)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	_shot += 1
	var path := _out.path_join("%02d_%s.png" % [_shot, name])
	root.get_texture().get_image().save_png(path)
	print("captura_campeonato: %s" % path)
