extends Node
































signal track_changed(meta: Dictionary)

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
	"sinuca": {"node": "sinuca", "loop": true},
	"golfe": {"node": "golfe", "loop": true},
	"loja": {"node": "loja", "loop": true},
}

## Curated Brazilian soundtrack playlists per context (Pixabay Content License,
## normalized to -16 LUFS OGG in game/audio/musica/faixas/) plus 100% original
## Recanto fallback tracks (streamer_safe = true) for Streamer Mode.
## Credits: game/audio/musica/CREDITOS.md.
const PLAYLISTS := {
	"recanto_menu": [
		{"path": "res://game/audio/musica/faixas/baile_no_ritmo.ogg", "trim": 1.5, "title": "Baile no Ritmo", "artist": "Dr. Maxwave", "style": "Funk · Baile", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazil_night_bounce.ogg", "trim": 1.5, "title": "Brazil Night Bounce", "artist": "OpenMindAudio", "style": "Funk Carioca", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/football_cup_brazil_funk.ogg", "trim": 1.5, "title": "Football Cup Brazil Funk", "artist": "Artissizm", "style": "Funk · Brasil", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_1.ogg", "trim": 1.5, "title": "Brazilian Phonk I", "artist": "Sub Clair", "style": "Brazilian Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_2.ogg", "trim": 1.5, "title": "Brazilian Phonk II", "artist": "Sub Clair", "style": "Brazilian Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_3.ogg", "trim": 1.5, "title": "Brazilian Phonk III", "artist": "Sub Clair", "style": "Brazilian Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_4.ogg", "trim": 1.5, "title": "Brazilian Phonk IV", "artist": "Sub Clair", "style": "Brazilian Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/phonk_loop.ogg", "trim": 1.5, "title": "Phonk Loop", "artist": "ShimaFM", "style": "Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_inst_1.ogg", "trim": 1.5, "title": "Brazilian Phonk Beat I", "artist": "Sub Clair", "style": "Phonk · Inst.", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_inst_2.ogg", "trim": 1.5, "title": "Brazilian Phonk Beat II", "artist": "Sub Clair", "style": "Phonk · Inst.", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/rio_carnival_samba.ogg", "trim": 1.5, "title": "Rio Carnival Samba", "artist": "HitsLab", "style": "Carnaval", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/carnaval_brasileiro.ogg", "trim": 1.5, "title": "Carnaval Brasileiro", "artist": "The Boys Beats", "style": "Carnaval · Beat", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazil_football_carnival.ogg", "trim": 1.5, "title": "Brazil Football Carnival", "artist": "Viacheslav Starostin", "style": "Samba · Brasil", "streamer_safe": false},
		{"path": "res://game/audio/musica/eletrofunk_menu.ogg", "trim": 2.0, "title": "Baile do Recanto", "artist": "Recanto Original", "style": "Eletrofunk", "streamer_safe": true},
		{"path": "res://game/audio/musica/mtg_recanto_baile.ogg", "trim": 2.0, "title": "MTG do Recanto", "artist": "Recanto Original", "style": "MTG · Funk", "streamer_safe": true},
	],
	"vestiario": [
		{"path": "res://game/audio/musica/faixas/brazil_bossa.ogg", "trim": 1.5, "title": "Brazil Bossa", "artist": "EchoBrainz", "style": "Trilha · Bossa", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/copacabana.ogg", "trim": 1.5, "title": "Copacabana", "artist": "PlaylistSons", "style": "Trilha · Bossa", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/voce_e_linda_violao.ogg", "trim": 1.5, "title": "Você é Linda", "artist": "Martin Willer", "style": "Trilha · Violão", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/smile_again.ogg", "trim": 1.5, "title": "Smile Again", "artist": "NRA Lab", "style": "Trilha · Vibe", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/calendar_july_20.ogg", "trim": 1.5, "title": "Calendar July 20", "artist": "Siles Felipe", "style": "Trilha · Chill", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/a_sombra_e_a_luz.ogg", "trim": 1.5, "title": "A Sombra e a Luz", "artist": "Djelcy", "style": "Trilha · Acústica", "streamer_safe": false},
		{"path": "res://game/audio/musica/eletrofunk_vestiario.ogg", "trim": 2.0, "title": "Vestiário Chill", "artist": "Recanto Original", "style": "Funk Melody", "streamer_safe": true},
	],
	"loja": [
		{"path": "res://game/audio/musica/faixas/brazil_competition_funk.ogg", "trim": -5.0, "title": "Brazil Competition Funk", "artist": "SweetFinger", "style": "Brazilian Funk", "streamer_safe": false},
	],
	"sinuca": [
		{"path": "res://game/audio/musica/faixas/forro_do_dragao.ogg", "trim": 1.5, "title": "Forró do Dragão", "artist": "Myiopsitta Band", "style": "Forró", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/forro_da_cigana.ogg", "trim": 1.5, "title": "Forró da Cigana", "artist": "Myiopsitta Band", "style": "Forró", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/forro_vida_de_farao.ogg", "trim": 1.5, "title": "Forró Vida de Faraó", "artist": "Myiopsitta Band", "style": "Forró", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/forro_do_sol_nascente.ogg", "trim": 1.5, "title": "Forró do Sol Nascente", "artist": "Renilson B", "style": "Forró", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/pe_de_serra.ogg", "trim": 1.5, "title": "Pé de Serra", "artist": "Renilson B", "style": "Pé de Serra", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/sentimental_forro.ogg", "trim": 1.5, "title": "Sentimental Forró", "artist": "Djelcy", "style": "Forró", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/baiao_da_reflexao.ogg", "trim": 1.5, "title": "Baião da Reflexão", "artist": "Myiopsitta Band", "style": "Baião", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/festa_do_interior.ogg", "trim": 1.5, "title": "Festa do Interior", "artist": "Myiopsitta Band", "style": "Bailão", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/porto_seguro_do_amor.ogg", "trim": 1.5, "title": "Porto Seguro do Amor", "artist": "Myiopsitta Band", "style": "Arrocha", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/ninguem_foge_do_amor.ogg", "trim": 1.5, "title": "Ninguém Foge do Amor", "artist": "Myiopsitta Band", "style": "Forró · Arrocha", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/fenix_sertanejo.ogg", "trim": 1.5, "title": "Fênix", "artist": "Myiopsitta Band", "style": "Sertanejo", "streamer_safe": false},
		{"path": "res://game/audio/musica/eletrofunk_sinuca.ogg", "trim": 2.0, "title": "Noites de Salão", "artist": "Recanto Original", "style": "Lo-fi Funk", "streamer_safe": true},
	],
	"basquete": [
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_1.ogg", "trim": 1.5, "title": "Brazilian Phonk I", "artist": "Sub Clair", "style": "Brazilian Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/phonk_loop.ogg", "trim": 1.5, "title": "Phonk Loop", "artist": "ShimaFM", "style": "Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_inst_1.ogg", "trim": 1.5, "title": "Brazilian Phonk Beat I", "artist": "Sub Clair", "style": "Phonk · Inst.", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_4.ogg", "trim": 1.5, "title": "Brazilian Phonk IV", "artist": "Sub Clair", "style": "Brazilian Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/baile_no_ritmo.ogg", "trim": 1.5, "title": "Baile no Ritmo", "artist": "Dr. Maxwave", "style": "Funk · Baile", "streamer_safe": false},
		{"path": "res://game/audio/musica/eletrofunk_basquete.ogg", "trim": 2.0, "title": "Quadra de Rua", "artist": "Recanto Original", "style": "Eletrofunk", "streamer_safe": true},
		{"path": "res://game/audio/musica/mtg_quadra_drop.ogg", "trim": 2.0, "title": "MTG da Quadra", "artist": "Recanto Original", "style": "MTG · Phonk BR", "streamer_safe": true},
	],
	"futebol": [
		{"path": "res://game/audio/musica/faixas/football_cup_brazil_funk.ogg", "trim": 1.5, "title": "Football Cup Brazil Funk", "artist": "Artissizm", "style": "Funk · Futebol", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazil_football_carnival.ogg", "trim": 1.5, "title": "Brazil Football Carnival", "artist": "Viacheslav Starostin", "style": "Samba · Futebol", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/rio_carnival_samba.ogg", "trim": 1.5, "title": "Rio Carnival Samba", "artist": "HitsLab", "style": "Carnaval", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/carnaval_brasileiro.ogg", "trim": 1.5, "title": "Carnaval Brasileiro", "artist": "The Boys Beats", "style": "Carnaval · Beat", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_3.ogg", "trim": 1.5, "title": "Brazilian Phonk III", "artist": "Sub Clair", "style": "Brazilian Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/eletrofunk_futebol.ogg", "trim": 2.0, "title": "Arquibancada 138", "artist": "Recanto Original", "style": "Baile Funk", "streamer_safe": true},
		{"path": "res://game/audio/musica/mtg_quadra_drop.ogg", "trim": 2.0, "title": "MTG da Quadra", "artist": "Recanto Original", "style": "MTG · Phonk BR", "streamer_safe": true},
	],
	"volei": [
		{"path": "res://game/audio/musica/faixas/rio_carnival_samba.ogg", "trim": 1.5, "title": "Rio Carnival Samba", "artist": "HitsLab", "style": "Carnaval", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazil_night_bounce.ogg", "trim": 1.5, "title": "Brazil Night Bounce", "artist": "OpenMindAudio", "style": "Funk Carioca", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/carnaval_brasileiro.ogg", "trim": 1.5, "title": "Carnaval Brasileiro", "artist": "The Boys Beats", "style": "Carnaval · Beat", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_2.ogg", "trim": 1.5, "title": "Brazilian Phonk II", "artist": "Sub Clair", "style": "Brazilian Phonk", "streamer_safe": false},
		{"path": "res://game/audio/musica/eletrofunk_volei.ogg", "trim": 2.0, "title": "Verão na Rede", "artist": "Recanto Original", "style": "Eletrofunk", "streamer_safe": true},
		{"path": "res://game/audio/musica/mtg_recanto_baile.ogg", "trim": 2.0, "title": "MTG do Recanto", "artist": "Recanto Original", "style": "MTG · Funk", "streamer_safe": true},
	],
	"tenis": [
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_inst_2.ogg", "trim": 1.5, "title": "Brazilian Phonk Beat II", "artist": "Sub Clair", "style": "Phonk · Inst.", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazil_night_bounce.ogg", "trim": 1.5, "title": "Brazil Night Bounce", "artist": "OpenMindAudio", "style": "Funk Carioca", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/smile_again.ogg", "trim": 1.5, "title": "Smile Again", "artist": "NRA Lab", "style": "Trilha · Vibe", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/brazilian_phonk_inst_1.ogg", "trim": 1.5, "title": "Brazilian Phonk Beat I", "artist": "Sub Clair", "style": "Phonk · Inst.", "streamer_safe": false},
		{"path": "res://game/audio/musica/eletrofunk_tenis.ogg", "trim": 2.0, "title": "Match Point Groove", "artist": "Recanto Original", "style": "Electro-Funk", "streamer_safe": true},
	],
	"golfe": [
		{"path": "res://game/audio/musica/faixas/brazil_bossa.ogg", "trim": 1.5, "title": "Brazil Bossa", "artist": "EchoBrainz", "style": "Bossa Nova", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/copacabana.ogg", "trim": 1.5, "title": "Copacabana", "artist": "PlaylistSons", "style": "Bossa · Orla", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/voce_e_linda_violao.ogg", "trim": 1.5, "title": "Você é Linda", "artist": "Martin Willer", "style": "Violão BR", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/calendar_july_20.ogg", "trim": 1.5, "title": "Calendar July 20", "artist": "Siles Felipe", "style": "Chill", "streamer_safe": false},
		{"path": "res://game/audio/musica/faixas/a_sombra_e_a_luz.ogg", "trim": 1.5, "title": "A Sombra e a Luz", "artist": "Djelcy", "style": "Acústica", "streamer_safe": false},
		{"path": "res://game/audio/musica/eletrofunk_golfe.ogg", "trim": 2.0, "title": "Brisa da Orla", "artist": "Recanto Original", "style": "Tropical Funk", "streamer_safe": true},
	],
	"vitoria": [
		{"path": "res://game/audio/musica/eletrofunk_vitoria.ogg", "trim": 3.0, "title": "Vitória no Baile", "artist": "Recanto Original", "style": "Vinheta", "streamer_safe": true},
	],
	"derrota": [
		{"path": "res://game/audio/musica/eletrofunk_derrota.ogg", "trim": 3.0, "title": "Próxima Rodada", "artist": "Recanto Original", "style": "Vinheta", "streamer_safe": true},
	],
}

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
	"sinuca": ["res://game/audio/musica/eletrofunk_sinuca.ogg", 2.0],
	"golfe": ["res://game/audio/musica/eletrofunk_golfe.ogg", 2.0],
	"vestiario": ["res://game/audio/musica/eletrofunk_vestiario.ogg", 2.0],
	"loja": ["res://game/audio/musica/eletrofunk_vestiario.ogg", -5.0],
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
var _rng := RandomNumberGenerator.new()
var _playlist_order := {}
var _playlist_pos := {}
var _active_meta := {}
var _trim_db := {}
var _stream_cache := {}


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
	_rng.randomize()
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







func _eligible_tracks(key: String) -> Array:
	if not PLAYLISTS.has(key):
		return []
	var gc := get_node_or_null("/root/GameConfig")
	var streamer_only: bool = gc != null and bool(gc.get("streamer_mode"))
	var curated: Array = []
	var safe: Array = []
	for entry in PLAYLISTS[key]:
		var path := String(entry.get("path", ""))
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		if bool(entry.get("streamer_safe", true)):
			safe.append(entry)
		else:
			curated.append(entry)
	if streamer_only:
		return safe
	# Prefer the curated studio/vocal tracks when available; fall back to
	# original synthesized tracks if none are present.
	return curated if not curated.is_empty() else safe


func _load_cached_ogg(path: String, loop_on: bool) -> AudioStreamOggVorbis:
	if not _stream_cache.has(path):
		var loaded := load(path) as AudioStreamOggVorbis
		if loaded == null:
			return null
		_stream_cache[path] = loaded
	var stream := _stream_cache[path] as AudioStreamOggVorbis
	if stream != null:
		stream.loop = loop_on
	return stream


func _shuffle_order(count: int, avoid_first := -1) -> Array:
	var order: Array = []
	for i in count:
		order.append(i)
	for i in range(count - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	if count > 1 and avoid_first >= 0 and int(order[0]) == avoid_first:
		var swap_idx := _rng.randi_range(1, count - 1)
		var tmp = order[0]
		order[0] = order[swap_idx]
		order[swap_idx] = tmp
	return order


func _current_playlist_idx(key: String, list_size: int) -> int:
	if list_size <= 0:
		return 0
	var order: Array = _playlist_order.get(key, [])
	if order.size() != list_size:
		order = _shuffle_order(list_size)
		_playlist_order[key] = order
		_playlist_pos[key] = 0
	var pos := int(_playlist_pos.get(key, 0)) % list_size
	_playlist_pos[key] = pos
	return int(order[pos])


func _advance_playlist(key: String, list_size: int) -> void:
	if list_size <= 1:
		return
	var prev_idx := _current_playlist_idx(key, list_size)
	var next_pos := int(_playlist_pos.get(key, 0)) + 1
	if next_pos >= list_size:
		_playlist_order[key] = _shuffle_order(list_size, prev_idx)
		_playlist_pos[key] = 0
	else:
		_playlist_pos[key] = next_pos


func _ensure_stream(key: String, force_reload := false) -> AudioStreamPlayer:
	var p := _player(key)
	if p == null or (p.stream != null and not force_reload):
		return p
	if PLAYLISTS.has(key):
		var list := _eligible_tracks(key)
		if not list.is_empty():
			var idx := _current_playlist_idx(key, list.size())
			var entry: Dictionary = list[idx]
			var wants_loop := bool(TRACKS[key].loop) and list.size() == 1
			var stream := _load_cached_ogg(String(entry.path), wants_loop)
			if stream != null:
				if force_reload and p.playing:
					p.stop()
				p.stream = stream
				_trim_db[key] = float(entry.get("trim", 2.0))
				_active_meta[key] = {
					"key": key,
					"title": String(entry.get("title", key)),
					"artist": String(entry.get("artist", "Recanto Original")),
					"style": String(entry.get("style", "")),
					"streamer_safe": bool(entry.get("streamer_safe", true)),
					"index": idx,
					"total": list.size(),
				}
				return p
	if RECANTO_MUSIC.has(key):
		var stream := _load_cached_ogg(RECANTO_MUSIC[key][0], bool(TRACKS[key].loop))
		if stream != null:
			p.stream = stream
			_trim_db[key] = float(RECANTO_MUSIC[key][1])
	elif LEGACY_MUSIC.has(key):
		var stream := load(LEGACY_MUSIC[key]) as AudioStream
		if stream != null:
			p.stream = stream
	return p

func play(key: String, fade: = FULL_FADE, restart: = false) -> void :
	if not TRACKS.has(key):
		return
	var switching := _primary != key
	# When re-entering a sport/context from another scene, rotate to the next
	# shuffled track so screens don't always start on the same song.
	if switching and PLAYLISTS.has(key):
		var list := _eligible_tracks(key)
		if list.size() > 1 and _playlist_order.has(key):
			_advance_playlist(key, list.size())
			_ensure_stream(key, true)
		else:
			_ensure_stream(key)
	else:
		_ensure_stream(key)
	_primary = key
	_layers.clear()
	_swell.clear()
	for k in TRACKS:
		_set_target(k, 1.0 if k == key else 0.0, fade)
	_start(key, restart or switching)
	if switching or restart:
		track_changed.emit(current_track_meta())


	if key == "match":
		_apply_intensity(fade)


func next_track(fade := 0.25) -> void:
	if _primary.is_empty() or not PLAYLISTS.has(_primary):
		return
	var list := _eligible_tracks(_primary)
	if list.size() <= 1:
		return
	var p := _player(_primary)
	if p != null and p.playing:
		p.stop()
	_advance_playlist(_primary, list.size())
	p = _ensure_stream(_primary, true)
	if p != null and p.stream != null:
		_gain[_primary] = 0.08
		_set_target(_primary, 1.0, fade)
		p.play(0.0)
	track_changed.emit(current_track_meta())


## Jumps the current playlist to its track [param index] (wrapped), so every
## computer of a room hears the same song.
func play_index(index: int) -> void:
	var list := _eligible_tracks(_primary)
	if list.is_empty():
		return
	_current_playlist_idx(_primary, list.size())
	var order: Array = _playlist_order[_primary]
	_playlist_pos[_primary] = order.find(posmod(index, list.size()))
	var p := _ensure_stream(_primary, true)
	if p != null and p.stream != null:
		_gain[_primary] = 0.08
		_set_target(_primary, 1.0, 0.25)
		p.play(0.0)
	track_changed.emit(current_track_meta())

func can_skip() -> bool:
	return not _primary.is_empty() and _eligible_tracks(_primary).size() > 1


func current_track_meta() -> Dictionary:
	if _primary.is_empty():
		return {}
	return _active_meta.get(_primary, {"key": _primary, "title": _primary, "artist": "", "style": "", "streamer_safe": true, "index": 0, "total": 1})


func apply_streamer_mode() -> void:
	_playlist_order.clear()
	_playlist_pos.clear()
	for key in PLAYLISTS:
		if key == _primary:
			continue
		var other := _player(key)
		if other != null:
			if other.playing:
				other.stop()
			other.stream = null
	if _primary.is_empty() or not PLAYLISTS.has(_primary):
		return
	var p := _player(_primary)
	if p != null and p.playing:
		p.stop()
	p = _ensure_stream(_primary, true)
	if p != null and p.stream != null:
		p.play(0.0)
	track_changed.emit(current_track_meta())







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
		var list := _eligible_tracks(key)
		if list.size() > 1:
			_advance_playlist(key, list.size())
			var p := _ensure_stream(key, true)
			if p != null and p.stream != null:
				p.play(0.0)
				if key == _primary:
					track_changed.emit(current_track_meta())
			return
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
			p.volume_db = linear_to_db(clampf(g, 0.0009, 4.0)) + float(_trim_db.get(key, 0.0))


func _build_recanto_players() -> void:
	for key in RECANTO_MUSIC:
		var p := AudioStreamPlayer.new()
		p.name = key
		_trim_db[key] = float(RECANTO_MUSIC[key][1])
		p.volume_db = _trim_db[key]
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
	elif path.begins_with("res://game/billiards/"):
		play("sinuca")
	elif path.begins_with("res://game/golf/"):
		play("golfe")
	elif path == "res://game/ui/menu.tscn" and not GameConfig.startup_loading:
		if _primary != "recanto_menu":
			play("recanto_menu")


## Key of the track currently playing as the main one ("" when silent).
func current() -> String:
	return _primary
