extends Node






var _settings_path: = "user://settings.json"



signal settings_saved
signal transition_finished
var transitioning := false

var master_volume: = 1.0
var sfx_volume: = 1.0
var crowd_volume: = 1.0
var music_volume: = 0.2
var ambient_volume: = 0.7
var streamer_mode: = false

var character: CharacterConfig = null








var free_mouse_harness: = false


var capture_wanted: = false
var capture_wanted_ms: = -1000000

func capture_mouse(on: bool) -> void :
	capture_wanted = on
	if on:
		capture_wanted_ms = Time.get_ticks_msec()
	if on and free_mouse_harness:
		on = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func may_warp_mouse() -> bool:
	return not free_mouse_harness

func _ready() -> void :






	if not ProjectSettings.has_setting("shader_globals/jv_night_rim"):
		RenderingServer.global_shader_parameter_add(&"jv_night_rim", 
			RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)


	if "--rtl" in LaunchGate.dev_args():
		TranslationServer.set_locale("ar")





	preload("res://game/ui/pt_br.gd").install()

	get_tree().node_added.connect(_ui_mips)
	free_mouse_harness = AppData.is_harness()\
	and not ("--grab-mouse" in LaunchGate.dev_args())


	if free_mouse_harness and DisplayServer.get_name() != "headless"\
	and not ("--take-focus" in LaunchGate.dev_args()):
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)




	print("[boot] renderer: %s (%s)" % [RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name()])
	if AppData.decide_safe_boot():
		AppData.relaunch_compatibility()
		get_tree().quit.call_deferred()
		return
	# A few seconds of drawing frames means the renderer works: clear the boot
	# counter, so a game closed during the intro never counts as a failed boot.
	get_tree().create_timer(4.0).timeout.connect(AppData.boot_succeeded)



	AppData.init_appdata()
	_settings_path = AppData.migrate("user://settings.json", "settings.json")
	_ensure_bus("sfx")



	_ensure_bus("feedback")
	_ensure_bus("crowd")


	_ensure_bus("music")
	_ensure_bus("ambient")
	_ensure_voice_bus()
	_ensure_announcer_bus()
	_load_settings()
	# Start editor play sessions fullscreen, keeping explicit window overrides.
	var args := OS.get_cmdline_args()
	if OS.has_feature("editor") and DisplayServer.get_name() != "headless" \
			and (not AppData.is_harness() or "--editor-pid" in args) \
			and "--windowed" not in args and "--resolution" not in args and "--window" not in LaunchGate.dev_args():
		window_mode = WindowMode.FULLSCREEN
	apply_pad_focus()
	set_process(false)



	if AppData.safe_mode:
		# Safe mode lowers these for this run only: the file keeps the player's choice.
		_safe_kept = {"reflections": reflections, "msaa": msaa, "shadows": shadows}
		reflections = false
		msaa = 0
		shadows = 0
	_apply_volumes()


	apply_display.call_deferred()
	apply_render_scale.call_deferred()
	apply_msaa.call_deferred()
	_hook_window_resize.call_deferred()
	character = CharacterConfig.load_local()





## Video values safe mode lowered at boot, as the player had them.
var _safe_kept: Dictionary = {}

## The value to save for a video setting: the player's own while safe mode's
## lowered value is still in place.
func _kept(key: String, current: Variant, lowered: Variant) -> Variant:
	if _safe_kept.has(key) and current == lowered:
		return _safe_kept[key]
	return current


func _hook_window_resize() -> void :
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	if not tree.root.size_changed.is_connected(_on_window_size_changed):
		tree.root.size_changed.connect(_on_window_size_changed)





var _last_applied_size: = Vector2i.ZERO
var _resize_save_pending: = false
var _applying_display := false
var _display_apply_seq := 0

func _on_window_size_changed() -> void :
	if _applying_display or window_mode == WindowMode.FULLSCREEN:
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var now: = DisplayServer.window_get_size()
	if now == _last_applied_size:
		return
	if now.x <= 0 or now.y <= 0:
		return
	window_size = now
	window_user_sized = true

	if _resize_save_pending:
		return
	_resize_save_pending = true
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null:
		_resize_save_pending = false
		_save_settings()
		return
	tree.create_timer(0.4, true, false, true).timeout.connect( func():
		_resize_save_pending = false
		_save_settings())

var match_seed: = 0


func new_match_seed() -> void :
	match_seed = randi()

func bot_character(side: int, slot: int, salt: = 0) -> CharacterConfig:





	var rng: = RandomNumberGenerator.new()
	rng.seed = hash("cpu:%d:%d:%d:%d" % [side, slot, match_seed, salt])
	return CharacterConfig.random(rng)

func team_gear(is_home: bool) -> Dictionary:



	var cfg: = character if character != null else CharacterConfig.new()
	if is_home:
		return {"socks": cfg.socks, "kneepad": cfg.kneepad, "kneepad_l": cfg.kneepad_left_color()}



	var rng: = RandomNumberGenerator.new()
	rng.seed = hash("gear:%d" % match_seed)
	var gear: = Color.from_hsv(rng.randf(), rng.randf_range(0.4, 0.7), 
		rng.randf_range(0.4, 0.6))
	return {"socks": gear, "kneepad": gear, "kneepad_l": gear}

func dress_in_team_gear(cfg: CharacterConfig, is_home: bool) -> CharacterConfig:

	var gear: = team_gear(is_home)
	cfg.socks = gear["socks"]
	cfg.kneepad = gear["kneepad"]
	cfg.kneepad_l = gear.get("kneepad_l", gear["kneepad"])
	return cfg

func team_kit(is_home: bool) -> Array:



	var cfg: = character if character != null else CharacterConfig.new()
	if is_home:
		return TeamKits.normalize(cfg.captain_kit)
	return opponent_kit()



func opponent_kit() -> Array:
	return TeamKits.generated_kit(team_kit(true), match_seed)






var local_kits: = {}

func side_kit(side: int) -> Array:
	if local_kits.has(side):
		return local_kits[side]
	return team_kit(side == (1 if local_side >= 0 else -1))






const VOICE_LINE_LIFT_DB: = 6.0

func _ensure_voice_bus() -> void :
	_build_voice_bus("voice", 0.0)


	_build_voice_bus("voice_line", VOICE_LINE_LIFT_DB)

func _build_voice_bus(bus_name: String, lift_db: float) -> void :



	_ensure_bus(bus_name)
	var idx: = AudioServer.get_bus_index(bus_name)
	if idx == -1 or AudioServer.get_bus_effect_count(idx) > 0:
		return
	var comp: = AudioEffectCompressor.new()
	comp.threshold = -22.0
	comp.ratio = 8.0
	comp.attack_us = 20.0
	comp.release_ms = 90.0
	comp.gain = 7.0
	AudioServer.add_bus_effect(idx, comp)
	var drive: = AudioEffectDistortion.new()
	drive.mode = AudioEffectDistortion.MODE_CLIP
	drive.drive = 0.22
	drive.pre_gain = 2.0
	drive.post_gain = -4.0 + lift_db
	AudioServer.add_bus_effect(idx, drive)







const MUFFLE_BUSES: = ["sfx", "voice", "voice_line", "crowd"]
const MUFFLE_HZ: = 650.0
var _muffle: Dictionary = {}

func set_sfx_muffle(k: float) -> void :
	if k <= 0.001 and _muffle.is_empty():
		return
	for b in MUFFLE_BUSES:
		var idx: = AudioServer.get_bus_index(b)
		if idx == -1:
			continue
		if not _muffle.has(b):
			var lp: = AudioEffectLowPassFilter.new()
			_muffle[b] = [AudioServer.get_bus_effect_count(idx), lp]
			AudioServer.add_bus_effect(idx, lp)
		var e: Array = _muffle[b]
		var filt: AudioEffectLowPassFilter = e[1]
		filt.cutoff_hz = lerpf(20000.0, MUFFLE_HZ, clampf(k, 0.0, 1.0))
		AudioServer.set_bus_effect_enabled(idx, int(e[0]), k > 0.001)

func _ensure_announcer_bus() -> void :




	_ensure_bus("announcer")
	var idx: = AudioServer.get_bus_index("announcer")
	if idx == -1 or AudioServer.get_bus_effect_count(idx) > 0:
		return
	var comp: = AudioEffectCompressor.new()
	comp.threshold = -18.0
	comp.ratio = 4.0
	comp.attack_us = 15.0
	comp.release_ms = 120.0
	comp.gain = 4.0
	AudioServer.add_bus_effect(idx, comp)

func _ensure_bus(bus_name: String) -> void :
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	var idx: = AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")

func set_volume(which: String, value: float, save := true) -> void :
	match which:
		"master":
			master_volume = value
		"sfx":
			sfx_volume = value
		"crowd":
			crowd_volume = value
		"music":
			music_volume = value
		"ambient":
			ambient_volume = value
	_apply_volumes()
	if save:
		_save_settings()

func get_volume(which: String) -> float:
	match which:
		"master":
			return master_volume
		"sfx":
			return sfx_volume
		"music":
			return music_volume
		"ambient":
			return ambient_volume
	return crowd_volume

func _apply_volumes() -> void :
	_set_bus("Master", master_volume)
	_set_bus("sfx", sfx_volume)
	_set_bus("feedback", sfx_volume)
	_set_bus("crowd", crowd_volume)
	_set_bus("music", music_volume)
	_set_bus("ambient", ambient_volume)

func _set_bus(bus_name: String, value: float) -> void :
	var idx: = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, value <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.001)))









const CURSOR_POINT: = "res://game/kny/cursorpack/PNG/Outline/Default/hand_point.png"
const CURSOR_GRAB: = "res://game/kny/cursorpack/PNG/Outline/Default/hand_closed.png"
const CURSOR_AIM: = "res://game/kny/cursorpack/PNG/Outline/Default/line_cross.png"
const CURSOR_SIZE: = 40


const HAND_TIP: = Vector2(0.3, 0.06)

var _cursor_cache: = {}
var _cursor_aiming: = -1
var _cursor_pressed: = false
var _cursor_path: = ""

func _input(event: InputEvent) -> void :

	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var down: = (event as InputEventMouseButton).pressed
		if down != _cursor_pressed:
			_cursor_pressed = down
			if _cursor_aiming == 0:
				_apply_cursor(false)

func use_cursor(aiming: bool) -> void :
	var want: = 1 if aiming else 0
	if _cursor_aiming == want:
		return
	_cursor_aiming = want
	_apply_cursor(aiming)

func _apply_cursor(aiming: bool) -> void :
	var path: = CURSOR_AIM if aiming else (CURSOR_GRAB if _cursor_pressed else CURSOR_POINT)
	if path == _cursor_path:
		return
	_cursor_path = path
	var tex: Texture2D = _cursor_cache.get(path)
	if tex == null:
		var src: Texture2D = load(path)
		if src == null:
			return
		var img: = src.get_image()
		img.resize(CURSOR_SIZE, CURSOR_SIZE, Image.INTERPOLATE_NEAREST)
		tex = ImageTexture.create_from_image(img)
		_cursor_cache[path] = tex

	var hotspot: = HAND_TIP * CURSOR_SIZE
	if aiming:
		hotspot = Vector2(CURSOR_SIZE * 0.5, CURSOR_SIZE * 0.5)
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, hotspot)



func cursor_texture() -> Texture2D:
	if _cursor_aiming == 1:
		return null
	return _cursor_cache.get(_cursor_path)

func cursor_hotspot() -> Vector2:
	return HAND_TIP * CURSOR_SIZE



func aim_cursor_texture() -> Texture2D:
	var tex: Texture2D = _cursor_cache.get(CURSOR_AIM)
	if tex == null:
		var src: Texture2D = load(CURSOR_AIM)
		if src == null:
			return null
		var img: = src.get_image()
		img.resize(CURSOR_SIZE, CURSOR_SIZE, Image.INTERPOLATE_NEAREST)
		tex = ImageTexture.create_from_image(img)
		_cursor_cache[CURSOR_AIM] = tex
	return tex


















enum ArtStyle{CEL_CLASSIC, CEL_INK, WII}




const INK_OUTLINES: = true







var contour_outline: = not ("--no-contour" in LaunchGate.dev_args())
var contour_inner_scale: = 0.6



var contour_inner_lines: = false
var art_style: = ArtStyle.CEL_CLASSIC



var default_camera: = 1



var ranked_match: = false


var quick_match: = false


var time_of_day: = 0



var outfit_rule: = 0


var tod_live: = false


var quick_backfill_side: = 0


var migrate_carry: = {}
const ART_STYLE_NAMES: = [
	"classic (cel bands + ink outline)", 
	"screen ink (cel bands + post-process outline)", 
	"wii (no outline, gloss + rim light)", 
]

func style_is(kind: int) -> bool:
	return art_style == kind










var _scene_pending: = ""
var startup_loading := false







var _ts_token: = 0


var last_slow_time: Array = []

func slow_time(rate: float, duration: float) -> void :
	Engine.time_scale = rate
	last_slow_time = [rate, duration]
	_ts_token += 1
	var tok: = _ts_token
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null:
		Engine.time_scale = 1.0
		return
	tree.create_timer(duration, true, false, true).timeout.connect( func():
		if _ts_token == tok:
			Engine.time_scale = 1.0)

func goto_scene(path: String) -> void :
	if _scene_pending != "":
		return
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null:
		return







	Engine.time_scale = 1.0
	# Leaving a match from its pause menu would carry the pause into the next
	# scene: its tweens, particles and page changes would never run.
	tree.paused = false


	SandDeform.decal_y = 0.0
	SandDeform.decal_y_feet = 0.0
	_scene_pending = path



	_do_scene_change.call_deferred(path)

func _do_scene_change(path: String) -> void:
	var tree := get_tree()
	if tree == null:
		_scene_pending = ""
		return
	var current := tree.current_scene.scene_file_path if tree.current_scene != null else ""
	var to_sport := _recanto_sport_scene(path)
	var from_sport := _recanto_sport_scene(current)
	var startup := current == "res://game/ui/recanto/sports_intro.tscn" and path == "res://game/ui/menu.tscn"
	if from_sport and path == "res://game/ui/menu.tscn":
		await _quick_curtain_change(tree, path)
		_scene_pending = ""
		return
	if not startup and not to_sport:
		_before_scene_change(tree, path)
		tree.change_scene_to_file(path)
		_scene_pending = ""
		return

	transitioning = true
	var cover := preload("res://game/ui/recanto/sports_showcase.gd").new()
	var sport_path := path if to_sport else current
	cover.tennis = sport_path.begins_with("res://game/tennis/")
	cover.volleyball = sport_path.begins_with("res://game/volleyball/")
	cover.soccer = sport_path.begins_with("res://game/soccer/")
	cover.billiards = sport_path.begins_with("res://game/billiards/")
	cover.golf = sport_path.begins_with("res://game/golf/")
	cover.context_text = _transition_context(sport_path, startup)
	startup_loading = startup
	cover.startup_loading = startup
	tree.root.add_child(cover)
	var destination: PackedScene = await cover.load_destination(path)
	if destination != null:
		cover.show_stage("PREPARANDO CENÁRIO...", 0.78)
		_before_scene_change(tree, path)
		if tree.change_scene_to_packed(destination) == OK:
			await tree.scene_changed
			var next_scene := tree.current_scene
			if next_scene != null and next_scene.has_method("prepare_async"):
				var reporter := func(stage: String, frac: float) -> void:
					cover.show_stage(stage, lerpf(0.78, 0.94, clampf(frac, 0.0, 1.0)))
				await next_scene.call("prepare_async", reporter)
			cover.show_stage("AQUECENDO GRÁFICOS...", 0.95)
			await tree.process_frame
			await tree.process_frame
			cover.show_progress(1.0)
	else:
		push_error("Falha ao carregar a cena: " + path)
	await cover.fade_out()
	cover.queue_free()
	startup_loading = false
	transitioning = false
	transition_finished.emit()
	if startup and tree.current_scene != null and tree.current_scene.scene_file_path == path:
		MusicManager.play("recanto_menu", 0.6)
	_scene_pending = ""

func _quick_curtain_change(tree: SceneTree, path: String) -> void:
	var fx := preload("res://game/ui/recanto/menu_fx.gd")
	var layer := CanvasLayer.new()
	layer.layer = 115
	var curtain := fx.Curtain.new()
	layer.add_child(curtain)
	tree.root.add_child(layer)
	var half := 0.10 if reduce_motion else 0.18
	var tw_in := layer.create_tween().set_ignore_time_scale(true)
	tw_in.tween_property(curtain, "progress", 1.0, half).set_trans(Tween.TRANS_SINE)
	await tw_in.finished
	_before_scene_change(tree, path)
	if tree.change_scene_to_file(path) == OK:
		await tree.scene_changed
		await tree.process_frame
	var tw_out := layer.create_tween().set_ignore_time_scale(true)
	tw_out.tween_property(curtain, "progress", 2.0, half).set_trans(Tween.TRANS_SINE)
	await tw_out.finished
	layer.queue_free()

func _transition_context(sport_path: String, startup: bool) -> String:
	if startup:
		return "ABRINDO O RECANTO"
	if has_meta("olimpiada_context"):
		var octx := String(get_meta("olimpiada_context", ""))
		if not octx.is_empty():
			return octx.to_upper()
	if sport_path.begins_with("res://game/basketball/"):
		var s: Dictionary = get_meta("basketball_settings", {})
		var sz := int(s.get("size", 2))
		var mode := "TREINO" if bool(s.get("practice", false)) else "%d×%d" % [sz, sz]
		return "BASQUETE · %s" % mode
	if sport_path.begins_with("res://game/tennis/"):
		return "TÊNIS · PARTIDA"
	if sport_path.begins_with("res://game/volleyball/"):
		return "VÔLEI · QUADRA"
	if sport_path.begins_with("res://game/soccer/"):
		return "FUTEBOL · ARENA"
	if sport_path.begins_with("res://game/billiards/"):
		return "SINUCA · MESA OFICIAL"
	if sport_path.begins_with("res://game/golf/"):
		var gs: Dictionary = get_meta("golfe_settings", {})
		var h := int(gs.get("holes", 3))
		return "GOLFE · %d BURACOS" % h
	return ""


func _recanto_sport_scene(path: String) -> bool:
	return path.begins_with("res://game/basketball/") or path.begins_with("res://game/tennis/") \
		or path.begins_with("res://game/volleyball/") or path.begins_with("res://game/soccer/") \
		or path.begins_with("res://game/billiards/") or path.begins_with("res://game/golf/")


func goto_packed(ps: PackedScene) -> void :
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null or ps == null:
		return
	Engine.time_scale = 1.0
	tree.paused = false
	SandDeform.decal_y = 0.0
	SandDeform.decal_y_feet = 0.0
	_before_scene_change(tree, ps.resource_path)
	tree.change_scene_to_packed(ps)



func _before_scene_change(tree: SceneTree, path: String) -> void :
	var cur: = tree.current_scene
	if cur != null and cur.has_method("before_scene_change"):
		cur.call("before_scene_change", path)

func save_settings() -> void :
	_save_settings()



func has_accepted_online_terms() -> bool:
	return online_terms_accepted and online_terms_version >= ONLINE_TERMS_VERSION

func accept_online_terms() -> void :
	online_terms_accepted = true
	online_terms_version = ONLINE_TERMS_VERSION
	_save_settings()




func flush_saves() -> void :
	_save_settings()
	if has_node("/root/ProfileStore"):
		get_node("/root/ProfileStore").capture_character()
	if has_node("/root/Career"):
		get_node("/root/Career").save_now()

## Quitting cleanly (window closed or quit from a menu) proves the renderer was
## fine: a boot closed early is never counted as a failed one.
func _exit_tree() -> void :
	AppData.boot_succeeded()

func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		AppData.boot_succeeded()
		flush_saves()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_app_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		apply_frame_cap()





func _save_settings() -> void :
	var data: = {
		"audio": {
			"master": master_volume, "sfx": sfx_volume, "crowd": crowd_volume, 
			"music": music_volume, "ambient": ambient_volume, "streamer_mode": streamer_mode,
		}, 
		"game": {
			"crowd_enabled": crowd_enabled, "voice_enabled": voice_enabled, 
			"quick_chat_voices": quick_chat_voices, "reduce_motion": reduce_motion, 
			"dark_theme": dark_theme, "tutorial_seen": tutorial_seen, 
			"online_terms_accepted": online_terms_accepted, 
			"online_terms_version": online_terms_version, 
			"aim_assist": aim_assist, "set_assist": set_assist, "set_preview": set_preview, 
			"hardware_cursor": hardware_cursor, 
			"sprint_toggle": sprint_toggle, 
			"sprint_double_tap": sprint_double_tap, 
			"show_own_name": show_own_name, "touch_highlight": touch_highlight, 
			"hide_names_in_rally": hide_names_in_rally, "hide_titles_in_rally": hide_titles_in_rally, 
			"split_pref": int(split_pref), 
			"camera_shake": camera_shake, "camera_fov_fx": camera_fov_fx, "rumble": rumble, 
			"aim_color_cue": aim_color_cue, 
			"crosshair_shape": crosshair_shape, 
			"crosshair_custom": crosshair_custom, 
			"crosshair_color": crosshair_color.to_html(), 
			"crosshair_outline": crosshair_outline.to_html(), 
			"crosshair_size": crosshair_size, 
			"crosshair_ring": crosshair_ring, 
			"mouse_sensitivity": mouse_sensitivity, "basketball_mouse_sensitivity": basketball_mouse_sensitivity, 
			"stick_sensitivity": stick_sensitivity, "stage": stage, 
			"invert_cam_x": invert_cam_x, "invert_cam_y": invert_cam_y, 
			"chat_enabled": chat_enabled, "chat_w": chat_w, "chat_h": chat_h, 
			"chat_filter": chat_filter, "chat_bubbles": chat_bubbles, 
			"pad_when_unfocused": pad_when_unfocused, 
			"fade_scoreboard": fade_scoreboard, 
			"chat_collapsed": chat_collapsed, "reach_marker": reach_marker, 
			"show_control_hints": show_control_hints, 
			"replay_capture": replay_capture, "art_style": int(art_style), 
			"default_camera": default_camera, "difficulty": difficulty, 
			"menu_outfit": menu_outfit, "menu_ball": menu_ball, 
			"freeplay_stage": freeplay_stage, "studio_dir": studio_dir, 
		}, 
		"video": {
			"window_mode": int(window_mode), "vsync": vsync, 
			"max_fps": max_fps, "background_fps": background_fps, 
			"show_fps": show_fps, "resolution_3d": resolution_3d, "fullscreen_render_height": fullscreen_render_height,
			"reflections": _kept("reflections", reflections, false),
			"bloom": bloom, "grass": grass, "hair_physics": hair_physics, 
			"floor_sunlight": floor_sunlight, "court_dome": court_dome, 
			"camera_occlusion": camera_occlusion, 
			"window_w": window_size.x, "window_h": window_size.y, "msaa": _kept("msaa", msaa, 0),
			"shadows": _kept("shadows", shadows, 0),
			"window_user_sized": window_user_sized,
			"sharpness_v1": true, 
		}, 
		"debug": {
			"menu": debug_menu, 


			"net_log": debug_net_log, "predict_contacts": predict_contacts, 
		}, 
	}
	AppData.write_safely(_settings_path, JSON.stringify(data, "\t"))
	settings_saved.emit()








const QUALITY: = [
	{"shadows": 0, "reflections": false, "bloom": false, "grass": false, "hair_physics": false, 
		"floor_sunlight": false, "court_dome": false}, 
	{"shadows": 1, "reflections": false, "bloom": false, "grass": true, "hair_physics": true, 
		"floor_sunlight": true, "court_dome": true}, 
	{"shadows": 2, "reflections": true, "bloom": true, "grass": true, "hair_physics": true, 
		"floor_sunlight": true, "court_dome": true}, 
]
const QUALITY_MEDIUM: = 1
const QUALITY_LOW: = 0

func apply_quality(i: int) -> void :
	for key in QUALITY[i]:
		set(key, QUALITY[i][key])





static func first_run_quality(deck: bool, opengl: bool) -> int:
	if deck:
		return QUALITY_MEDIUM
	if opengl:
		return QUALITY_LOW
	return -1



static func on_opengl() -> bool:
	return RenderingServer.get_current_rendering_driver_name().begins_with("opengl3")



func on_steam_deck() -> bool:
	if OS.get_environment("SteamDeck") == "1" or "--deck" in LaunchGate.dev_args():
		return true
	if not Engine.has_singleton("Steam"):
		return false
	var s: Object = Engine.get_singleton("Steam")
	return s.has_method("isSteamRunningOnSteamDeck") and bool(s.isSteamRunningOnSteamDeck())

func _load_settings() -> void :

	var parsed: Variant = AppData.read_json(_settings_path)
	if not (parsed is Dictionary):
		if not FileAccess.file_exists(_settings_path + ".bak"):
			var had_old: = FileAccess.file_exists("user://settings.cfg")
			_migrate_settings_cfg()



			var first: = first_run_quality(on_steam_deck(), on_opengl())
			if not had_old and first >= 0:
				apply_quality(first)
		return
	var data: Dictionary = parsed
	var audio: Dictionary = data.get("audio", {})
	var game: Dictionary = data.get("game", {})
	var video: Dictionary = data.get("video", {})
	var dbg: Dictionary = data.get("debug", {})
	master_volume = float(audio.get("master", 1.0))
	sfx_volume = float(audio.get("sfx", 1.0))
	crowd_volume = float(audio.get("crowd", 1.0))
	music_volume = float(audio.get("music", 0.2))
	ambient_volume = float(audio.get("ambient", 0.7))
	streamer_mode = bool(audio.get("streamer_mode", false))
	crowd_enabled = bool(game.get("crowd_enabled", true))
	voice_enabled = bool(game.get("voice_enabled", true))
	quick_chat_voices = bool(game.get("quick_chat_voices", true))
	reduce_motion = bool(game.get("reduce_motion", false))
	dark_theme = bool(game.get("dark_theme", false))
	UiStyle.dark = dark_theme
	if "--dark" in LaunchGate.dev_args():
		UiStyle.dark = true
	tutorial_seen = bool(game.get("tutorial_seen", false))


	if AppData.did_wipe:
		tutorial_seen = false
	online_terms_accepted = bool(game.get("online_terms_accepted", false))
	online_terms_version = int(game.get("online_terms_version", 0))
	aim_assist = bool(game.get("aim_assist", false))
	set_assist = bool(game.get("set_assist", false))
	set_preview = bool(game.get("set_preview", false))
	sprint_toggle = bool(game.get("sprint_toggle", false))
	sprint_double_tap = bool(game.get("sprint_double_tap", true))
	hardware_cursor = bool(game.get("hardware_cursor", false))
	show_own_name = bool(game.get("show_own_name", false))
	hide_names_in_rally = bool(game.get("hide_names_in_rally", false))
	hide_titles_in_rally = bool(game.get("hide_titles_in_rally", false))
	split_pref = clampi(int(game.get("split_pref", SplitPref.VERTICAL_WHEN_POSSIBLE)), 
		0, 1) as SplitPref
	touch_highlight = bool(game.get("touch_highlight", true))
	camera_shake = bool(game.get("camera_shake", true))
	camera_fov_fx = bool(game.get("camera_fov_fx", true))
	rumble = bool(game.get("rumble", true))
	aim_color_cue = bool(game.get("aim_color_cue", true))
	crosshair_shape = String(game.get("crosshair_shape", "line_cross"))
	crosshair_custom = bool(game.get("crosshair_custom", false))
	crosshair_color = Color(String(game.get("crosshair_color", "ffffff")))
	crosshair_outline = Color(String(game.get("crosshair_outline", "0d0d14")))
	crosshair_size = clampf(float(game.get("crosshair_size", 4.0)), 1.0, 8.0)
	crosshair_ring = bool(game.get("crosshair_ring", true))
	basketball_mouse_sensitivity = clampf(float(game.get("basketball_mouse_sensitivity", 1.0)), 0.10, 3.0)
	mouse_sensitivity = clampf(float(game.get("mouse_sensitivity", 1.0)), 0.25, 3.0)
	stick_sensitivity = clampf(float(game.get("stick_sensitivity", 1.0)), 0.25, 3.0)
	invert_cam_x = bool(game.get("invert_cam_x", false))
	invert_cam_y = bool(game.get("invert_cam_y", false))
	stage = Stage.saved_pick(String(game.get("stage", Stage.home())))
	chat_enabled = bool(game.get("chat_enabled", true))
	chat_filter = bool(game.get("chat_filter", true))
	pad_when_unfocused = bool(game.get("pad_when_unfocused", false))
	fade_scoreboard = bool(game.get("fade_scoreboard", false))
	chat_bubbles = bool(game.get("chat_bubbles", true))
	chat_w = float(game.get("chat_w", 300.0))
	chat_h = float(game.get("chat_h", 160.0))
	chat_collapsed = bool(game.get("chat_collapsed", false))
	reach_marker = bool(game.get("reach_marker", true))
	show_control_hints = bool(game.get("show_control_hints", true))
	replay_capture = bool(game.get("replay_capture", true))
	art_style = int(game.get("art_style", ArtStyle.CEL_CLASSIC))


	default_camera = clampi(int(game.get("default_camera", 1)), 0, 3)
	difficulty = int(game.get("difficulty", 1))
	menu_outfit = String(game.get("menu_outfit", "gym"))
	menu_ball = String(game.get("menu_ball", "nationals"))
	freeplay_stage = String(game.get("freeplay_stage", Stage.home()))
	studio_dir = String(game.get("studio_dir", ""))
	window_mode = int(video.get("window_mode", WindowMode.WINDOWED)) as WindowMode
	vsync = bool(video.get("vsync", true))
	max_fps = int(video.get("max_fps", 60))
	background_fps = maxi(int(video.get("background_fps", 10)), 0)
	show_fps = bool(video.get("show_fps", false))


	resolution_3d = int(video.get("resolution_3d", 100))
	fullscreen_render_height = maxi(0, int(video.get("fullscreen_render_height", 0)))
	reflections = bool(video.get("reflections", true))
	bloom = bool(video.get("bloom", true))
	camera_occlusion = bool(video.get("camera_occlusion", true))
	hair_physics = bool(video.get("hair_physics", true))
	grass = bool(video.get("grass", true))
	window_size = Vector2i(int(video.get("window_w", WINDOWED_SIZE.x)), 
		int(video.get("window_h", WINDOWED_SIZE.y)))
	window_user_sized = bool(video.get("window_user_sized", false))
	msaa = int(video.get("msaa", 2))
	if not bool(video.get("sharpness_v1", false)) and msaa == 0:
		msaa = 2
	shadows = clampi(int(video.get("shadows", 2)), 0, 2)



	var was_low: = shadows == 0 and not reflections and not bloom and not grass\
	and not hair_physics
	floor_sunlight = bool(video.get("floor_sunlight", not was_low))
	court_dome = bool(video.get("court_dome", not was_low))
	debug_menu = bool(dbg.get("menu", false))
	show_cam_debug = false
	debug_net_log = bool(dbg.get("net_log", false))
	predict_contacts = bool(dbg.get("predict_contacts", true))




	if LaunchGate.public_beta() or not OS.has_feature("editor"):
		debug_menu = false
		show_cam_debug = false
		debug_net_log = false



func _migrate_settings_cfg() -> void :
	var cfg: = ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return
	master_volume = cfg.get_value("audio", "master", 1.0)
	sfx_volume = cfg.get_value("audio", "sfx", 1.0)
	crowd_volume = cfg.get_value("audio", "crowd", 1.0)
	music_volume = cfg.get_value("audio", "music", 0.2)
	ambient_volume = cfg.get_value("audio", "ambient", 0.7)
	crowd_enabled = cfg.get_value("game", "crowd_enabled", true)
	voice_enabled = cfg.get_value("game", "voice_enabled", true)
	quick_chat_voices = cfg.get_value("game", "quick_chat_voices", true)
	tutorial_seen = bool(cfg.get_value("game", "tutorial_seen", false))
	aim_assist = cfg.get_value("game", "aim_assist", false)
	set_assist = bool(cfg.get_value("game", "set_assist", false))
	set_preview = bool(cfg.get_value("game", "set_preview", false))
	sprint_toggle = cfg.get_value("game", "sprint_toggle", false)
	sprint_double_tap = bool(cfg.get_value("game", "sprint_double_tap", true))
	hardware_cursor = cfg.get_value("game", "hardware_cursor", false)
	show_own_name = cfg.get_value("game", "show_own_name", false)
	touch_highlight = cfg.get_value("game", "touch_highlight", true)
	camera_shake = cfg.get_value("game", "camera_shake", true)
	camera_fov_fx = bool(cfg.get_value("game", "camera_fov_fx", true))
	invert_cam_x = bool(cfg.get_value("game", "invert_cam_x", false))
	invert_cam_y = bool(cfg.get_value("game", "invert_cam_y", false))
	aim_color_cue = bool(cfg.get_value("game", "aim_color_cue", true))
	stage = Stage.saved_pick(String(cfg.get_value("game", "stage", Stage.home())))
	chat_enabled = bool(cfg.get_value("game", "chat_enabled", true))
	chat_filter = bool(cfg.get_value("game", "chat_filter", true))
	fade_scoreboard = bool(cfg.get_value("game", "fade_scoreboard", false))
	chat_bubbles = bool(cfg.get_value("game", "chat_bubbles", true))
	chat_w = float(cfg.get_value("game", "chat_w", 300.0))
	chat_h = float(cfg.get_value("game", "chat_h", 160.0))
	chat_collapsed = bool(cfg.get_value("game", "chat_collapsed", false))
	reach_marker = cfg.get_value("game", "reach_marker", true)
	replay_capture = cfg.get_value("game", "replay_capture", true)
	art_style = cfg.get_value("game", "art_style", ArtStyle.CEL_CLASSIC)
	default_camera = clampi(int(cfg.get_value("game", "default_camera", 1)), 0, 3)
	difficulty = cfg.get_value("game", "difficulty", 1)
	window_mode = int(cfg.get_value("video", "window_mode", WindowMode.WINDOWED)) as WindowMode
	vsync = cfg.get_value("video", "vsync", true)
	show_fps = cfg.get_value("video", "show_fps", false)
	resolution_3d = 100
	reflections = cfg.get_value("video", "reflections", true)
	bloom = cfg.get_value("video", "bloom", true)
	hair_physics = cfg.get_value("video", "hair_physics", true)
	grass = bool(cfg.get_value("video", "grass", true))

	debug_menu = cfg.get_value("debug", "menu", false) and OS.has_feature("editor")
	show_cam_debug = false
	debug_net_log = cfg.get_value("debug", "net_log", false) and OS.has_feature("editor")
	predict_contacts = cfg.get_value("debug", "predict_contacts", true)
	_save_settings()
	DirAccess.remove_absolute("user://settings.cfg")

var team_size: = 2



var pre_tutorial_settings: = {}
var court_half_width: = 4.5
var court_half_length: = 9.0
var set_points: = 7
var sets_to_win: = 2
var win_by_two: = true





var sweat_enabled: = false
var sweat_rate: = 1.0




var instant_replays: = true

## Menus without motion: still background, no specks of light, no entrance
## or celebration animations (ui/recanto/menu_fx.gd calm()).
var reduce_motion: = false


var team_collision: = true



var serve_seconds: = 15



var ball_hints: = true


var match_intro: = true




var lock_teams: = false



var rotate_every_point: = false


var local_side: = 1
var crowd_enabled: = true
var voice_enabled: = true



var quick_chat_voices: = true


var dark_theme: = false




var debug_menu: = false




var dev_tools: = OS.has_feature("editor")


var review_replay_path: = ""



var review_seek_t: = 0.0



var review_chat: = ""


var debug_net_log: = false


var predict_contacts: = true


var lobby_notice: = ""



var menu_return_local: = false


var lobby_page: = ""



var menu_outfit: = "gym"



var studio_dir: = ""


var menu_ball: = "nationals"
var freeplay_stage: = Stage.home()


const VERSION: = "0.9.6"


var show_cam_debug: = false



var no_cooldowns: = false


var spike_hitstop: = true



var simple_bot_serves: = false


var tutorial_finale: = false



var debug_serve_zones: = false








var onboarding_active: = false
var onboarding_seen: = false



var tutorial_seen: = false




const ONLINE_TERMS_VERSION: = 3
var online_terms_accepted: = false
var online_terms_version: = 0





const NOTICES_FILE: = "notices.json"
var _notices: Variant = null

func notice_dismissed(id: String) -> bool:
	return bool(_notices_dict().get(id, false))

func dismiss_notice(id: String) -> void :
	_notices_dict()[id] = true
	AppData.write_safely(AppData.path(NOTICES_FILE), JSON.stringify(_notices, "\t"))

func _notices_dict() -> Dictionary:
	if not (_notices is Dictionary):
		var d: Variant = AppData.read_json(AppData.path(NOTICES_FILE))
		_notices = d if d is Dictionary else {}
	return _notices
var aim_assist: = false






var set_assist: = false


var set_preview: = false





func set_arc_on() -> bool:
	return set_preview and not LaunchGate.public_beta()



var sprint_toggle: = false



var sprint_double_tap: = true




var hardware_cursor: = false


var show_own_name: = false





var hide_names_in_rally: = false
var hide_titles_in_rally: = false







enum SplitPref{VERTICAL_WHEN_POSSIBLE, SHARED_WHEN_POSSIBLE}
var split_pref: = SplitPref.VERTICAL_WHEN_POSSIBLE



var touch_highlight: = true
var camera_shake: = true


var camera_fov_fx: = true

var camera_shake_preset: = 2
func camera_shake_multiplier(preset: = -1) -> float:
	var choice: int = camera_shake_preset if preset < 0 else preset
	return [1.0, 0.5, 0.25][clampi(choice, 0, 2)]
var rumble: = true
var aim_color_cue: = true



var crosshair_shape: = "line_cross"
var crosshair_custom: = false
var crosshair_color: = Color(1, 1, 1)
var crosshair_outline: = Color(0.05, 0.05, 0.08)
var crosshair_size: = 4.0
var crosshair_ring: = true


var mouse_sensitivity: = 1.0
var basketball_mouse_sensitivity := 1.0
var stick_sensitivity: = 1.0


var invert_cam_x: = false
var invert_cam_y: = false

var chat_enabled: = true
var chat_filter: = true


var pad_when_unfocused: = false:
	set(v):
		pad_when_unfocused = v
		apply_pad_focus()




func apply_pad_focus() -> void :
	Input.set_ignore_joypad_on_unfocused_application(
		not (pad_when_unfocused or InputCollector.dev_assume_focus))

var fade_scoreboard: = false
var chat_bubbles: = true
var chat_w: = 300.0
var chat_h: = 160.0
var chat_collapsed: = false


var stage: = Stage.home()



var stage_barefoot: = false



var stage_reflections: = true

func reflections_live(n: Node = null) -> bool:
	return reflections and world_flag(n, "stage_reflections", stage_reflections)












func view_idle(n: Node) -> bool:
	if n == null or not n.is_inside_tree():
		return false
	var vp: = n.get_viewport()
	if vp == null:
		return false
	if vp.disable_3d:
		return true
	return vp is SubViewport\
	and (vp as SubViewport).render_target_update_mode == SubViewport.UPDATE_DISABLED

func world_flag(n: Node, key: String, fallback: bool) -> bool:
	if n != null and n.is_inside_tree():
		var vp: = n.get_viewport()
		if vp != null and vp.has_meta(key):
			return bool(vp.get_meta(key))
	return fallback

func barefoot_for(n: Node) -> bool:
	return world_flag(n, "stage_barefoot", stage_barefoot)

func team_collision_for(n: Node) -> bool:
	return world_flag(n, "team_collision", team_collision)




var reach_marker: = true


var show_control_hints: = true
var replay_capture: = true







enum WindowMode{WINDOWED, BORDERLESS, FULLSCREEN}
var window_mode: = WindowMode.WINDOWED
var vsync: = true
var bloom: = true



var hair_physics: = true



const ViewClear: = preload("res://game/fx/view_clear.gd")
var camera_occlusion: = true:
	set(v):
		camera_occlusion = v
		ViewClear.set_shaders(v)
var net_see_through: = true


var grass: = true
var max_fps: = 60


var background_fps: = 10
var _app_focused: = true
var show_fps: = false






const RESOLUTION_3D_MIN: = 25
var resolution_3d: = 100:
	set(v):
		resolution_3d = clampi(v, RESOLUTION_3D_MIN, 100)
		render_scale = resolution_3d / 100.0
var render_scale: = 1.0
var reflections: = true




var floor_sunlight: = true
var court_dome: = true



var msaa: = 2



var shadows: = 2


const MSAA_2D: = Viewport.MSAA_4X






const WINDOWED_SIZE: = Vector2i(1600, 900)



var window_size: = WINDOWED_SIZE
var fullscreen_render_height := 0
var _fullscreen_viewport_active := false
var _original_scale_size: Vector2i
var _original_scale_factor: float
var _original_scale_mode: Window.ContentScaleMode
var _original_scale_aspect: Window.ContentScaleAspect




var window_user_sized: = false

const DEV_WINDOW: = "res://game/dev/dev_window.gd"

const MIN_WINDOW_SIZE := Vector2i(640, 360)


func windowed_size_limit() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return fullscreen_monitor_size()
	var screen := DisplayServer.window_get_current_screen()
	var monitor := DisplayServer.screen_get_size(screen)
	if monitor.x > 0 and monitor.y > 0:
		return monitor
	var usable := DisplayServer.screen_get_usable_rect(screen).size
	return usable.max(MIN_WINDOW_SIZE)


func _target_window_size(borderless: bool) -> Vector2i:
	var screen := DisplayServer.window_get_current_screen()
	var monitor := DisplayServer.screen_get_size(screen)
	var usable := DisplayServer.screen_get_usable_rect(screen).size
	var max_size := monitor if (monitor.x > 0 and monitor.y > 0) else usable
	if max_size.x <= 0 or max_size.y <= 0:
		max_size = WINDOWED_SIZE
	var want := window_size
	if not window_user_sized:
		want = max_size if borderless else WINDOWED_SIZE.min(usable.max(MIN_WINDOW_SIZE))
	return want.clamp(MIN_WINDOW_SIZE.min(max_size), max_size)


func _position_window(size: Vector2i, borderless: bool) -> void:
	var screen := DisplayServer.window_get_current_screen()
	if borderless:
		var s_pos := DisplayServer.screen_get_position(screen)
		var s_size := DisplayServer.screen_get_size(screen)
		DisplayServer.window_set_position(s_pos + ((s_size - size) / 2).max(Vector2i.ZERO))
	else:
		var usable := DisplayServer.screen_get_usable_rect(screen)
		var pos := usable.position + (usable.size - size) / 2
		pos.x = maxi(usable.position.x, pos.x)
		pos.y = maxi(usable.position.y, pos.y)
		DisplayServer.window_set_position(pos)


func _settle_window_rect(seq: int, size: Vector2i, borderless: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		if seq == _display_apply_seq:
			_applying_display = false
		return
	# Window managers (X11/Wayland/Windows) often finish un-fullscreening
	# asynchronously on the next frame and can revert an immediate resize.
	for _i in 2:
		await tree.process_frame
		if seq != _display_apply_seq:
			return
	if window_mode == WindowMode.WINDOWED or window_mode == WindowMode.BORDERLESS:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, borderless)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		_last_applied_size = size
		if DisplayServer.window_get_size() != size:
			DisplayServer.window_set_size(size)
		_position_window(size, borderless)
	await tree.process_frame
	if seq == _display_apply_seq:
		_applying_display = false


func _release_display_guard(seq: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for _i in 2:
			await tree.process_frame
			if seq != _display_apply_seq:
				return
	if seq == _display_apply_seq:
		_applying_display = false


func apply_display() -> void :
	if DisplayServer.get_name() == "headless":
		apply_render_scale()
		apply_frame_cap()
		return

	if AppData.is_harness() and not LaunchGate.dev_args().has("--window"):
		if not "--position" in OS.get_cmdline_args() and ResourceLoader.exists(DEV_WINDOW):
			(load(DEV_WINDOW) as GDScript).place()
		apply_render_scale()
		return

	var uargs: = LaunchGate.dev_args()
	var wat: = uargs.find("--window")
	if wat >= 0 and wat + 1 < uargs.size():
		var wh: = String(uargs[wat + 1]).split("x")
		if wh.size() == 2:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var forced: = Vector2i(int(wh[0]), int(wh[1]))
			_last_applied_size = forced
			DisplayServer.window_set_size(forced)
			apply_render_scale()
			return

	_display_apply_seq += 1
	var seq := _display_apply_seq
	_applying_display = true
	match window_mode:
		WindowMode.WINDOWED:
			var size := _target_window_size(false)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			_last_applied_size = size
			DisplayServer.window_set_size(size)
			_position_window(size, false)
			window_size = size
			window_user_sized = true
			_settle_window_rect(seq, size, false)
		WindowMode.BORDERLESS:
			var size := _target_window_size(true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			_last_applied_size = size
			DisplayServer.window_set_size(size)
			_position_window(size, true)
			window_size = size
			window_user_sized = true
			_settle_window_rect(seq, size, true)
		WindowMode.FULLSCREEN:
			var screen := DisplayServer.window_get_current_screen()
			var monitor := DisplayServer.screen_get_size(screen)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			if monitor.x > 0 and monitor.y > 0:
				_last_applied_size = monitor
				DisplayServer.window_set_position(DisplayServer.screen_get_position(screen))
				DisplayServer.window_set_size(monitor)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
			_release_display_guard(seq)
	apply_render_scale()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync
		else DisplayServer.VSYNC_DISABLED)
	apply_frame_cap()








func _frame_cap() -> int:
	var net: = get_node_or_null("/root/Net")
	if _app_focused or background_fps <= 0 or AppData.is_harness()\
	or (net != null and bool(net.active) and bool(net.is_host)):
		return max_fps
	return background_fps if max_fps == 0 else mini(max_fps, background_fps)

func apply_frame_cap() -> void :
	Engine.max_fps = _frame_cap()


	set_process( not _app_focused)

func _process(_delta: float) -> void :
	var cap: = _frame_cap()
	if Engine.max_fps != cap:
		Engine.max_fps = cap

const ROOT_LIKE_VIEWS: = &"root_like_view"

func fullscreen_monitor_size() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"))
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


func fullscreen_render_size(height: int) -> Vector2i:
	var monitor := fullscreen_monitor_size()
	if height <= 0 or height >= monitor.y:
		return monitor
	return Vector2i(roundi(float(monitor.x) * height / monitor.y), height)


func _apply_fullscreen_viewport(window: Window) -> void:
	var base_w := int(ProjectSettings.get_setting("display/window/size/viewport_width", 1920))
	var base_h := int(ProjectSettings.get_setting("display/window/size/viewport_height", 1080))
	var base_scale := float(ProjectSettings.get_setting("display/window/stretch/scale", 1.4))
	var base_size := Vector2i(base_w, base_h)

	# Never switch to CONTENT_SCALE_MODE_VIEWPORT (which blurs 2D/UI).
	# In fullscreen, if the chosen resolution has a different aspect ratio than
	# the monitor (e.g. 4:3 or 16:10 on 16:9), apply CONTENT_SCALE_ASPECT_KEEP
	# so real letterbox/pillarbox bars preserve the chosen resolution's framing
	# while keeping all menus and HUD crisp in CANVAS_ITEMS.
	if window_mode == WindowMode.FULLSCREEN:
		var monitor := fullscreen_monitor_size()
		var target := _target_window_size(true)
		if monitor.x > 0 and monitor.y > 0 and target.x > 0 and target.y > 0:
			var mon_aspect := float(monitor.x) / float(monitor.y)
			var tgt_aspect := float(target.x) / float(target.y)
			if absf(mon_aspect - tgt_aspect) > 0.015:
				window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
				window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
				window.content_scale_size = Vector2i(maxi(1, roundi(float(base_h) * tgt_aspect)), base_h)
				window.content_scale_factor = base_scale
				_fullscreen_viewport_active = true
				return

	_fullscreen_viewport_active = false
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size = base_size
	window.content_scale_factor = base_scale


func _fullscreen_resolution_scale() -> float:
	if window_mode != WindowMode.FULLSCREEN:
		return 1.0
	var monitor := fullscreen_monitor_size()
	var target := _target_window_size(true)
	if monitor.x <= 0 or monitor.y <= 0 or target.x <= 0 or target.y <= 0:
		return 1.0
	if target.x >= monitor.x and target.y >= monitor.y:
		return 1.0
	var mon_aspect := float(monitor.x) / float(monitor.y)
	var tgt_aspect := float(target.x) / float(target.y)
	# Match the exact 3D render buffer size to target (W x H) inside the fitted
	# fullscreen area (accounting for pillarbox/letterbox if aspect differs).
	var ratio := float(target.y) / float(monitor.y) if mon_aspect >= tgt_aspect else float(target.x) / float(monitor.x)
	return clampf(ratio, 0.25, 1.0)


func apply_render_scale() -> void :
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return

	_apply_fullscreen_viewport(tree.root)
	var res_ratio := _fullscreen_resolution_scale()
	render_scale = clampf((resolution_3d / 100.0) * res_ratio, 0.25, 1.0)
	var use_fsr := RenderingServer.get_current_rendering_method() == "forward_plus" and render_scale < 0.999
	var mode := Viewport.SCALING_3D_MODE_FSR if use_fsr else Viewport.SCALING_3D_MODE_BILINEAR
	tree.root.scaling_3d_mode = mode
	tree.root.scaling_3d_scale = render_scale
	tree.root.fsr_sharpness = 0.2

	for vp in tree.get_nodes_in_group(ROOT_LIKE_VIEWS):
		(vp as Viewport).scaling_3d_mode = mode
		(vp as Viewport).scaling_3d_scale = render_scale
		(vp as Viewport).fsr_sharpness = 0.2

	tree.call_group(&"contour_rigs", "sync_res_scale")





var _compat: = -1
func is_compatibility() -> bool:
	if _compat < 0:
		_compat = 1 if RenderingServer.get_rendering_device() == null else 0
	return _compat == 1






func compat_alpha(a: float) -> float:
	if not is_compatibility():
		return a
	return 1.0 - pow(1.0 - clampf(a, 0.0, 1.0), 1.0 / 2.4)









const SHADOW_STENCIL: = 1



const BODY_STENCIL_IDS: = 6
const BALL_STENCIL: = 7

func stencil_mark_body(root: Node, ref: = SHADOW_STENCIL) -> void :
	if root == null:
		return
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi: = n as GeometryInstance3D
		var mats: Array = [gi.material_override, gi.material_overlay]
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var mi: = gi as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				mats.append(mi.get_active_material(s))
		for m in mats:
			var bm: = m as BaseMaterial3D

			if bm == null or bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			bm.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
			bm.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
			bm.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
			bm.stencil_reference = ref

func stencil_shadow(mat: BaseMaterial3D) -> void :
	if mat == null:
		return
	mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
	mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_EQUAL
	mat.stencil_reference = 0









const STAGE_WORLD: = "jv_stage_world"
var body_tint: = Vector3.ONE

func in_stage_world(n: Node) -> bool:
	var p: = n.get_parent() if n != null else null
	while p != null:
		if p is Viewport:
			return false
		if p.has_meta(STAGE_WORLD):
			return true
		p = p.get_parent()
	return false





func world_light(root: Node, props: = false) -> void :
	if root == null or not root.is_inside_tree() or not in_stage_world(root):
		return
	root.add_to_group(STAGE_WORLD)
	if props:
		root.set_meta("jv_light_props", true)
	props = props or root.has_meta("jv_light_props")
	var t: = Color(body_tint.x, body_tint.y, body_tint.z).linear_to_srgb()
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi: = n as GeometryInstance3D
		var mats: Array = [gi.material_override, gi.material_overlay]
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var mi: = gi as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				mats.append(mi.get_active_material(s))
		for m in mats:



			if m == null or ((m as Material).resource_path != "" and not props):
				continue
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("world_lit", 1.0)
			elif m is StandardMaterial3D:
				var sm: = m as StandardMaterial3D


				if (sm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not props) or \
				(sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED\
				and sm.albedo_texture == null):
					continue
				if not sm.has_meta("jv_albedo"):
					sm.set_meta("jv_albedo", sm.albedo_color)
				var base: Color = sm.get_meta("jv_albedo")
				sm.albedo_color = Color(base.r * t.r, base.g * t.g, base.b * t.b, base.a)



func compat_dim(mat: BaseMaterial3D) -> void :
	if mat == null or not is_compatibility() or mat.has_meta("compat_dimmed"):
		return
	mat.albedo_color.a = compat_alpha(mat.albedo_color.a)
	mat.set_meta("compat_dimmed", true)









func _ui_mips(node: Node) -> void :
	if node is TextureRect or node is TextureButton:
		var ci: = node as CanvasItem
		if ci.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
			ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			ci.set_meta("ui_mips", true)
	elif node is Label or node is RichTextLabel or node is Button:
		var ci: = node as CanvasItem
		if ci.texture_filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE:
			return
		var up: = node.get_parent()
		while up is CanvasItem:
			if up.has_meta("ui_mips"):
				ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				return
			if (up as CanvasItem).texture_filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE:
				return
			up = up.get_parent()

func apply_msaa() -> void :
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var aa_3d := clampi(msaa, 0, 3) as Viewport.MSAA
	var supports_ui_msaa := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	var aa_2d := MSAA_2D if root_ui_aa and supports_ui_msaa else Viewport.MSAA_DISABLED
	var ssa := Viewport.SCREEN_SPACE_AA_FXAA if msaa == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	var pos_shadows := 4096 if shadows >= 2 else (2048 if shadows == 1 else 0)
	_apply_viewport_sharpness(tree.root, aa_3d, aa_2d, ssa, pos_shadows)
	for vp in tree.get_nodes_in_group(ROOT_LIKE_VIEWS):
		_apply_viewport_sharpness(vp as Viewport, aa_3d, aa_2d, ssa, pos_shadows)


func _apply_viewport_sharpness(vp: Viewport, aa_3d: Viewport.MSAA, aa_2d: Viewport.MSAA, ssa: Viewport.ScreenSpaceAA, pos_shadows: int) -> void:
	if vp == null:
		return
	vp.msaa_3d = aa_3d
	vp.msaa_2d = aa_2d
	vp.screen_space_aa = ssa
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	vp.texture_mipmap_bias = -0.35
	vp.mesh_lod_threshold = 0.35
	vp.use_debanding = true
	vp.positional_shadow_atlas_size = pos_shadows






var root_ui_aa: = true
var difficulty: = 1


var local_cpus: Dictionary = {}
var net_roster: Array = []

func difficulty_aim_mult(level: = -1) -> float:
	return [1.7, 1.0, 0.55][difficulty if level < 0 else level]

func difficulty_think_mult(level: = -1) -> float:
	return [1.5, 1.0, 0.7][difficulty if level < 0 else level]










const DEMO_TEAM_SIZES: = [1, 2, 3, 4, 5, 6]
const ALL_TEAM_SIZES: = [1, 2, 3, 4, 5, 6]

func team_sizes() -> Array:
	return DEMO_TEAM_SIZES if LaunchGate.is_demo() else ALL_TEAM_SIZES


func legal_team_size(n: int) -> int:
	for s in team_sizes():
		if int(s) >= n:
			return int(s)
	return int(team_sizes().back())


func step_team_size(n: int, dir: int) -> int:
	var list: = team_sizes()
	var at: = list.find(legal_team_size(n))
	return int(list[clampi(at + dir, 0, list.size() - 1)])





func modifiers_allowed() -> bool:
	return not LaunchGate.is_demo()

func force_standard_modifiers() -> void :
	sweat_enabled = false
	sweat_rate = 1.0
	instant_replays = true
	team_collision = true
	serve_seconds = 15
	ball_hints = true
	lock_teams = false
	rotate_every_point = false
	match_intro = true

func set_mode(size: int) -> void :
	size = legal_team_size(size)











	team_size = size
	var d: = court_dims(size)
	court_half_width = d.x
	court_half_length = d.y



static func court_dims(size: int) -> Vector2:
	if size >= 6:

		return Vector2(7.6, 13.6)
	elif size >= 4:
		return Vector2(7.0, 12.8)
	elif size <= 1:



		return Vector2(4.0, 8.4)
	elif size == 3:




		return Vector2(5.6, 11.0)
	else:
		return Vector2(5.1, 10.2)
