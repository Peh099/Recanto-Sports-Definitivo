extends SceneTree
## QA: between "Começar partida" on the "Nova partida" page and the match,
## an online group sees only loading screens. For each sport it plays the
## leader (the real button: setup _start(), sample group, no Steam) and a
## member (the options Net.follow_sports_group() gives, then goto_scene)
## and checks EVERY frame for 8 s that an opaque loading cover
## (sports_showcase.gd, the scene change's or group_loading.gd's) is on
## screen. With no Steam here the connection fails, so the end state is
## the loading screen's error card: still a loading screen, never a room.
## Prints VERIFICAR_SEM_TELAS_OK or VERIFICAR_SEM_TELAS_FALHOU.
##   tools/rodar_oculto.sh tools/verificar_sem_telas_grupo.gd

const SPORTS := ["basquete", "tenis", "volei", "futebol", "golfe", "sinuca"]
## Compared by path: a preload here compiles before the autoloads exist.
const SHOWCASE_PATH := "res://game/ui/recanto/sports_showcase.gd"
## sport_transport.gd DESTINATIONS, by sport.
const ROOMS := {"tenis": "sport_1", "volei": "sport_2", "futebol": "sport_3", "golfe": "sport_4",
	"basquete": "sport_5", "sinuca": "sport_6"}

var _errors: Array = []
var _folder := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	_folder = ProjectSettings.globalize_path("res://production/qa/evidence/grupo-online-%s" % Time.get_date_string_from_system())
	DirAccess.make_dir_recursive_absolute(_folder)
	var config: Node = root.get_node("GameConfig")
	var net: Node = root.get_node("Net")
	var look: GDScript = load("res://game/avatar/avatar_look.gd")
	var catalog: GDScript = load("res://game/volleyball/catalog.gd")
	var transport: GDScript = load("res://game/net/sport_transport.gd")
	for sport in SPORTS:
		# Leader: the real page and its button.
		await _to_menu(config)
		var menu: Node = current_scene
		menu.call("_enter_menu")
		menu.call("_open_match", sport)
		await _wait(1.5)
		var setup: Node = menu.get("_match_setup")
		setup.set_process(false)
		setup.set("_preview_group", true)
		setup.set("_members", [
			{"id": int(net.call("my_steam_id")), "name": "Pedrao", "owner": true, "ready": true, "look": look.local_look(), "seat": ""},
			{"id": 111, "name": "Hian", "owner": false, "ready": true, "look": catalog.bot_look("Hian", Color("#60e3bb")), "seat": ""}])
		setup.call("_fit")
		await _wait(0.5)
		_check(String(setup.get("network")) == "group", "%s: página em modo grupo" % sport)
		setup.call("_start")
		await _watch("%s líder" % sport, "10-%s-lider" % sport)
		# Member: what follow_sports_group() does when the leader launches.
		await _to_menu(config)
		var destination: Array = transport.DESTINATIONS[ROOMS[sport]]
		config.set_meta(destination[0], {"network": "join", "kind": "join", "steam": true,
			"steam_host_id": 76561190000000001, "size": 1, "roster": [],
			"olimpiada": {"name": "Hian", "group": true}})
		config.call("goto_scene", destination[1])
		await _watch("%s convidado" % sport, "11-%s-convidado" % sport)
	print("VERIFICAR_SEM_TELAS_OK" if _errors.is_empty() else "VERIFICAR_SEM_TELAS_FALHOU %s" % "; ".join(_errors))
	quit(0 if _errors.is_empty() else 1)

## Every frame for 8 s: an opaque loading cover is on screen.
func _watch(what: String, shot: String) -> void:
	var frames := 0
	var bare := 0
	var fading := 0
	var first_bare := -1
	var until := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < until:
		await process_frame
		frames += 1
		if not _covered():
			# Uncovered is fine only while the menu (the "Nova partida" page)
			# is still the scene: the loading cover fading in over it.
			var under := current_scene.scene_file_path if current_scene != null else "(nenhuma)"
			if under == "res://game/ui/menu.tscn":
				fading += 1
			else:
				bare += 1
				if first_bare < 0:
					first_bare = frames
					print("[verificar] quadro descoberto sobre ", under)
	_check(bare == 0 and root.find_child("GroupLoading", true, false) != null,
		"%s: %d quadros; %d com a Nova partida sumindo sob o carregamento; %d com outra tela (primeiro: %d)" % [what, frames, fading, bare, first_bare])
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(shot + ".png"))

## True when a sports_showcase cover is in the tree, visible and opaque.
func _covered() -> bool:
	for node in root.find_children("*", "CanvasLayer", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path == SHOWCASE_PATH and (node as CanvasLayer).visible:
			var surface: Control = node.get("_surface")
			if surface != null and surface.modulate.a >= 0.99:
				return true
	return false

func _to_menu(config: Node) -> void:
	config.call("goto_scene", "res://game/ui/menu.tscn")
	await _wait(3.0)
	var until := Time.get_ticks_msec() + 10000
	while config.get("transitioning") and Time.get_ticks_msec() < until:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _check(ok: bool, what: String) -> void:
	print("[verificar] ", "ok    " if ok else "FALHA ", what)
	if not ok:
		_errors.append(what)
