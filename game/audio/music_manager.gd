extends Node
































const TRACKS: = {
	"menu": {"node": "MainTheme", "loop": true}, 
	"replay": {"node": "ReplayTheme", "loop": true}, 
	"gym": {"node": "OpenGymTheme", "loop": true}, 
	"match": {"node": "MatchTheme", "loop": true}, 











	"match_bass": {"node": "MatchBass", "loop": true}, 
	"match_l1": {"node": "MatchLayer1", "loop": true}, 
	"match_l2": {"node": "MatchLayer2", "loop": true}, 

	"win": {"node": "WinJingle", "loop": false}, 
	"recanto_menu": {"node": "recanto_menu", "loop": true},
	"basquete": {"node": "basquete", "loop": true},
	"tenis": {"node": "tenis", "loop": true},
	"vestiario": {"node": "vestiario", "loop": true},
	"vitoria": {"node": "vitoria", "loop": false},
	"volei": {"node": "volei", "loop": true},
	"derrota": {"node": "derrota", "loop": false},
	"futebol": {"node": "futebol", "loop": true},
}

## Original electro-funk soundtrack composed in code for the game
## (tools/musica/compor_eletrofunk.gd; credits: game/audio/musica/CREDITOS.md).
## Players are built in code; every track is mastered to about -16 LUFS, so
## one trim keeps them even.
const LEGACY_MUSIC := {
	"menu": "res://game/ost/preview/volleyball menu.wav",
	"replay": "res://game/ost/replay/replay loop.wav",
	"gym": "res://game/ost/preview/volleyball open court.wav",
	"match": "res://game/ost/match/match (drums).wav",
	"match_bass": "res://game/ost/match/match (bass).wav",
	"match_l1": "res://game/ost/match/match (synths full).wav",
	"match_l2": "res://game/ost/match/match (instruments).wav",
	"win": "res://game/ost/replay/replay (stinger only).wav",
}

const RECANTO_MUSIC := {
	"recanto_menu": ["res://game/audio/musica/eletrofunk_menu.ogg", 2.0],
	"basquete": ["res://game/audio/musica/eletrofunk_basquete.ogg", 2.0],
	"tenis": ["res://game/audio/musica/eletrofunk_tenis.ogg", 2.0],
	"volei": ["res://game/audio/musica/eletrofunk_volei.ogg", 2.0],
	"futebol": ["res://game/audio/musica/eletrofunk_futebol.ogg", 2.0],
	"vestiario": ["res://game/audio/musica/eletrofunk_vestiario.ogg", 2.0],
	"vitoria": ["res://game/audio/musica/eletrofunk_vitoria.ogg", 3.0],
	"derrota": ["res://game/audio/musica/eletrofunk_derrota.ogg", 3.0],
}

const BUS: = "music"

const FULL_FADE: = 1.2

const QUICK_FADE: = 0.4
const JINGLE_FADE: = 0.45

const MUFFLE_FADE: = 0.3
const MUFFLE_OPEN_HZ: = 20000.0
const MUFFLE_SHUT_HZ: = 380.0
const DUCK_FADE: = 0.25


var _gain: = {}
var _target: = {}
var _rate: = {}


var _duck: = 1.0
var _duck_target: = 1.0
var _duck_rate: = 0.0


var _muffle: = 0.0
var _muffle_target: = 0.0
var _muffle_rate: = 0.0
var _lowpass: AudioEffectLowPassFilter = null

var _primary: = ""
var _layers: = {}


var _intensity: = 0
const INTENSITY_STEMS: = ["match_l1", "match_l2"]
const MATCH_BED: = ["match_bass"]








const MATCH_BPM: = 155.0
const SWELL_GRID_BEATS: = 1.0
const SWELL_MIN: = 0.15
var _swell: = {}









const CLIMAX_AT: = 99.067
var _floor: = 0




var _tree_paused: = false

func _ready() -> void :




	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus()
	_build_recanto_players()
	get_tree().scene_changed.connect(_on_scene_changed)
	for key in TRACKS:
		var p: = _player(key)
		if p == null:
			continue
		p.bus = BUS


		p.finished.connect(_on_track_finished.bind(key))
		_gain[key] = 0.0
		_target[key] = 0.0
		_rate[key] = 0.0




func _ensure_bus() -> void :
	if AudioServer.get_bus_index(BUS) == -1:
		var idx: = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Master")
	var bi: = AudioServer.get_bus_index(BUS)

	for e in AudioServer.get_bus_effect_count(bi):
		var eff: = AudioServer.get_bus_effect(bi, e)
		if eff is AudioEffectLowPassFilter:
			_lowpass = eff
			break
	if _lowpass == null:
		_lowpass = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(bi, _lowpass)
	_lowpass.cutoff_hz = MUFFLE_OPEN_HZ

func _player(key: String) -> AudioStreamPlayer:
	var info: Dictionary = TRACKS.get(key, {})
	if info.is_empty():
		return null
	return get_node_or_null(NodePath(info["node"])) as AudioStreamPlayer







func _ensure_stream(key: String) -> AudioStreamPlayer:
	var p := _player(key)
	if p == null or p.stream != null:
		return p
	if RECANTO_MUSIC.has(key):
		var stream := load(RECANTO_MUSIC[key][0]) as AudioStreamOggVorbis
		if stream != null:
			stream.loop = bool(TRACKS[key].loop)
			p.stream = stream
	elif LEGACY_MUSIC.has(key):
		var stream := load(LEGACY_MUSIC[key]) as AudioStream
		if stream != null:
			p.stream = stream
	return p

func play(key: String, fade: = FULL_FADE, restart: = false) -> void :
	if not TRACKS.has(key):
		return
	_ensure_stream(key)
	_primary = key
	_layers.clear()
	_swell.clear()
	for k in TRACKS:
		_set_target(k, 1.0 if k == key else 0.0, fade)
	_start(key, restart)


	if key == "match":
		_apply_intensity(fade)







func play_build(stage: int, fade: = FULL_FADE, at: = 0.0) -> void :
	if _primary != "match":
		_primary = "match"
		_layers.clear()
		_swell.clear()
		_intensity = 0
		_floor = 0
		for k in TRACKS:
			_set_target(k, 1.0 if k == "match" else 0.0, fade)
		var lead: = _ensure_stream("match")
		if lead != null and lead.stream != null:
			lead.play(maxf(at, 0.0))
	if stage >= 1:
		for key in MATCH_BED:
			if not _layers.has(key):
				set_layer(key, true, fade)
	set_intensity(clampi(stage - 1, 0, INTENSITY_STEMS.size()), fade)



func match_position() -> float:
	var lead: = _player("match")
	if lead == null or not lead.playing:
		return -1.0
	return lead.get_playback_position()\
	+ AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


func seek_match(pos: float) -> void :
	for key in ["match"] + MATCH_BED + INTENSITY_STEMS:
		var p: = _player(key)
		if p != null and p.playing:
			p.seek(maxf(pos, 0.0))


func stinger(key: String, fade: = JINGLE_FADE) -> void :
	play(key, fade, true)

func stop(fade: = FULL_FADE) -> void :
	_primary = ""
	_layers.clear()
	_swell.clear()
	for k in TRACKS:
		_set_target(k, 0.0, fade)



func set_layer(key: String, on: bool, fade: = QUICK_FADE) -> void :
	if not TRACKS.has(key):
		return
	if on:
		_layers[key] = true
		_set_target(key, 1.0, fade)
		var p: = _player(key)
		var lead: = _player(_primary)
		if p != null and p.stream != null and not p.playing and not _tree_paused:
			p.play(lead.get_playback_position() if lead != null and lead.playing else 0.0)
	else:
		_layers.erase(key)
		_set_target(key, 0.0, fade)





func set_intensity(tier: int, fade: = QUICK_FADE) -> void :
	tier = clampi(tier, 0, INTENSITY_STEMS.size())
	if tier == _intensity:
		return
	var lead: = _player("match")
	if tier > _intensity and _primary == "match" and lead != null and lead.playing:

		var grid: = 60.0 / MATCH_BPM * SWELL_GRID_BEATS
		var pos: = lead.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		var to_beat: = grid - fmod(maxf(pos, 0.0), grid)
		if to_beat < SWELL_MIN:
			to_beat += grid
		var prev: = _intensity
		_intensity = tier
		_apply_intensity(fade)
		for i in range(prev, tier):
			var key: String = INTENSITY_STEMS[i]
			_gain[key] = 0.0
			_rate[key] = 0.0
			_swell[key] = {"t": 0.0, "T": to_beat}
		return
	_intensity = tier
	if _primary == "match":
		_apply_intensity(fade)



func _tick_swells(delta: float) -> void :
	for key in _swell.keys():
		var sw: Dictionary = _swell[key]
		sw["t"] = float(sw["t"]) + delta
		var u: = clampf(float(sw["t"]) / maxf(float(sw["T"]), 0.001), 0.0, 1.0)
		_gain[key] = u * u * (3.0 - 2.0 * u)
		if u >= 1.0 or float(_target.get(key, 0.0)) < 0.5:
			_swell.erase(key)
			if float(_target.get(key, 0.0)) < 0.5:
				_rate[key] = absf(float(_gain[key])) / QUICK_FADE




func set_floor(tier: int) -> void :
	_floor = clampi(tier, 0, INTENSITY_STEMS.size())

func _apply_intensity(fade: float) -> void :
	for key in MATCH_BED:
		if not _layers.has(key):
			set_layer(key, true, fade)
	for i in INTENSITY_STEMS.size():
		var key: String = INTENSITY_STEMS[i]
		var want: = i < _intensity
		if want != _layers.has(key):
			set_layer(key, want, fade)


func duck(db: = -8.0, fade: = DUCK_FADE) -> void :
	_duck_target = db_to_linear(db)
	_duck_rate = absf(_duck_target - _duck) / maxf(fade, 0.001)

func unduck(fade: = DUCK_FADE) -> void :
	_duck_target = 1.0
	_duck_rate = absf(_duck_target - _duck) / maxf(fade, 0.001)

func set_muffled(on: bool, time: = MUFFLE_FADE) -> void :
	_muffle_target = 1.0 if on else 0.0
	_muffle_rate = absf(_muffle_target - _muffle) / maxf(time, 0.001)






const BURN_DEPTH: = 0.87
var _burn: = 0.0

func set_burn_muffle(k: float) -> void :
	k = clampf(k, 0.0, 1.0)
	if absf(k - _burn) < 0.0005:
		return
	_burn = k
	_apply_lowpass()

func _apply_lowpass() -> void :
	if _lowpass == null:
		return

	_lowpass.cutoff_hz = exp(lerpf(log(MUFFLE_OPEN_HZ), log(MUFFLE_SHUT_HZ), 
		maxf(_muffle, _burn * BURN_DEPTH)))



func _set_target(key: String, tgt: float, time: float) -> void :
	_target[key] = tgt
	_rate[key] = absf(tgt - float(_gain.get(key, 0.0))) / maxf(time, 0.001)

func _start(key: String, restart: bool) -> void :
	var p: = _ensure_stream(key)
	if p == null or p.stream == null:
		return


	if restart or ( not p.playing and not p.stream_paused):

		p.play(CLIMAX_AT if key == "match" and _floor >= 2 else 0.0)

func _on_track_finished(key: String) -> void :



	if _tree_paused:
		return


	if bool(TRACKS[key].get("loop", false)) and float(_target.get(key, 0.0)) > 0.01:
		var p: = _player(key)
		if p != null and p.stream != null:
			p.play(0.0)

func _process(delta: float) -> void :
	var paused: = get_tree().paused
	if paused != _tree_paused:
		_tree_paused = paused
		for key in TRACKS:
			var p: = _player(key)
			if p != null:
				p.stream_paused = paused
	if paused:
		return
	_tick_swells(delta)
	_duck = move_toward(_duck, _duck_target, _duck_rate * delta)
	if _muffle_rate > 0.0:
		_muffle = move_toward(_muffle, _muffle_target, _muffle_rate * delta)
		_apply_lowpass()
	for key in TRACKS:
		var p: = _player(key)
		if p == null:
			continue
		_gain[key] = move_toward(float(_gain[key]), float(_target[key]), 
			float(_rate[key]) * delta)
		var g: float = float(_gain[key]) * _duck
		if g <= 0.001:


			if p.playing and float(_target[key]) <= 0.001:
				p.stop()
		else:
			p.volume_db = linear_to_db(clampf(g, 0.0009, 4.0))


func _build_recanto_players() -> void:
	for key in RECANTO_MUSIC:
		var p := AudioStreamPlayer.new()
		p.name = key
		p.volume_db = float(RECANTO_MUSIC[key][1])
		add_child(p)


## Picks the Recanto track for the scene that just opened.
func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene != null else ""
	if path.begins_with("res://game/basketball/"):
		play("basquete")
	elif path.begins_with("res://game/tennis/"):
		play("tenis")
	elif path.begins_with("res://game/volleyball/"):
		play("volei")
	elif path.begins_with("res://game/soccer/"):
		play("futebol")
	elif path.begins_with("res://game/golf/"):
		play("vestiario")   # the calmest track, until golf has its own
	elif path == "res://game/ui/menu.tscn" and not GameConfig.startup_loading:
		if _primary != "recanto_menu":
			play("recanto_menu")


## Key of the track currently playing as the main one ("" when silent).
func current() -> String:
	return _primary
