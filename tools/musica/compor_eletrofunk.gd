extends SceneTree
## Composes the Recanto Sports soundtrack: original electro-funk tracks made
## entirely in code (oscillators and noise, no samples and no third-party
## material), so the game owns every note and there is no copyright to clear.
##
## Each track: funk drums (tamborzão-style kick, claps, atabaque toms, hats,
## shaker, a little swing), an 808 bass on the kick, chord stabs, a pad, a
## pentatonic hook, the baile whistle and risers. Long arrangements
## (intro / A / B / break / C / A / B / break, about two minutes) with fills
## every 8 bars so the loop does not wear out. Loops are seamless: the tails
## that pass the last bar are mixed back into the first.
##
## Writes <pasta>/<faixa>_L.raw and _R.raw (float32, 44.1 kHz); encode them
## with tools/musica/compor_trilha.ps1, which writes game/audio/musica/*.ogg.
##
##   godot --headless --path . -s res://tools/musica/compor_eletrofunk.gd -- <pasta> [faixa ...]

const SR := 44100
const MASTER_RMS := 0.17

## Track settings. key: MIDI note of the tonic (octave 3); prog/alt: chord
## roots in semitones above the key with "m" or "M"; kick/kick_b: 16th steps.
const SONGS := {
	"eletrofunk_menu": {"bpm": 124, "key": 57, "minor": true, "seed": 11, "energy": 0.85, "swing": 0.10,
		"prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]], "alt": [[5, "m"], [0, "m"], [8, "M"], [10, "M"]],
		"kick": [0, 3, 6, 10], "kick_b": [0, 3, 6, 8, 11, 14], "pad": 1.0, "whistle": 0.5},
	# Shop and inventory: a slower, chill "funk melody" so the change from the
	# main menu is clearly heard (seventh chords, arpeggios, light drums).
	"eletrofunk_vestiario": {"bpm": 100, "key": 62, "minor": true, "seed": 23, "energy": 0.5, "swing": 0.18,
		"prog": [[0, "m"], [5, "m"], [10, "M"], [3, "M"]], "alt": [[8, "M"], [7, "m"], [5, "m"], [10, "M"]],
		"kick": [0, 10], "kick_b": [0, 6, 10], "pad": 1.5, "whistle": 0.0, "calm": true},
	"eletrofunk_basquete": {"bpm": 134, "key": 52, "minor": true, "seed": 37, "energy": 1.1, "swing": 0.06,
		"prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]], "alt": [[5, "m"], [3, "M"], [0, "m"], [10, "M"]],
		"kick": [0, 3, 6, 8, 11, 14], "kick_b": [0, 3, 6, 10, 12, 14], "pad": 0.7, "whistle": 1.0},
	"eletrofunk_tenis": {"bpm": 128, "key": 60, "minor": false, "seed": 41, "energy": 0.95, "swing": 0.08,
		"prog": [[0, "M"], [7, "M"], [9, "m"], [5, "M"]], "alt": [[2, "m"], [5, "M"], [0, "M"], [7, "M"]],
		"kick": [0, 3, 6, 10], "kick_b": [0, 3, 6, 8, 11], "pad": 0.9, "whistle": 0.6},
	"eletrofunk_futebol": {"bpm": 138, "key": 55, "minor": true, "seed": 67, "energy": 1.15, "swing": 0.07,
		"prog": [[0, "m"], [3, "M"], [10, "M"], [8, "M"]], "alt": [[5, "m"], [8, "M"], [3, "M"], [10, "M"]],
		"kick": [0, 3, 6, 10, 12], "kick_b": [0, 3, 6, 8, 11, 14], "pad": 0.7, "whistle": 1.0},
	"eletrofunk_volei": {"bpm": 130, "key": 53, "minor": false, "seed": 53, "energy": 1.0, "swing": 0.12,
		"prog": [[0, "M"], [7, "M"], [2, "m"], [10, "M"]], "alt": [[9, "m"], [5, "m"], [10, "M"], [7, "M"]],
		"kick": [0, 3, 6, 10, 12], "kick_b": [0, 3, 6, 8, 11, 14], "pad": 0.9, "whistle": 0.8},
	# Sinuca: lo-fi funk chill de salão (96 BPM, baixo quente, acordes com 7ª).
	"eletrofunk_sinuca": {"bpm": 96, "key": 50, "minor": true, "seed": 71, "energy": 0.45, "swing": 0.20,
		"prog": [[0, "m"], [7, "m"], [5, "m"], [10, "M"]], "alt": [[3, "M"], [8, "M"], [5, "m"], [7, "m"]],
		"kick": [0, 10], "kick_b": [0, 6, 10], "pad": 1.4, "whistle": 0.0, "calm": true},
	# Golfe: tropical electro-funk solar leve (108 BPM, tom maior aberto).
	"eletrofunk_golfe": {"bpm": 108, "key": 55, "minor": false, "seed": 83, "energy": 0.58, "swing": 0.14,
		"prog": [[0, "M"], [9, "m"], [5, "M"], [7, "M"]], "alt": [[4, "m"], [9, "m"], [2, "m"], [7, "M"]],
		"kick": [0, 6, 10], "kick_b": [0, 3, 10, 14], "pad": 1.25, "whistle": 0.0, "calm": true},
	# MTG limpa / Phonk BR para playlist do menu e vôlei (130 BPM, Fá# menor, drop imediato).
	"mtg_recanto_baile": {"bpm": 130, "key": 54, "minor": true, "seed": 197, "energy": 1.15, "swing": 0.04,
		"prog": [[0, "m"], [3, "M"], [7, "m"], [10, "M"]], "alt": [[5, "m"], [8, "M"], [7, "m"], [0, "m"]],
		"kick": [0, 3, 6, 10, 12], "kick_b": [0, 3, 6, 8, 11, 14], "pad": 0.35, "whistle": 0.0,
		"mtg": true, "cowbell": 1.15, "chop": 1.15},
	# MTG / Brazilian Phonk pesado para playlist de basquete e futebol (134 BPM).
	"mtg_quadra_drop": {"bpm": 134, "key": 52, "minor": true, "seed": 113, "energy": 1.2, "swing": 0.05,
		"prog": [[0, "m"], [8, "M"], [7, "m"], [5, "m"]], "alt": [[0, "m"], [3, "M"], [8, "M"], [10, "M"]],
		"kick": [0, 3, 6, 8, 11, 14], "kick_b": [0, 3, 6, 10, 12, 14], "pad": 0.55, "whistle": 0.9,
		"mtg": true, "cowbell": 1.1, "chop": 1.1},
}
## Sections: name, bars. Their parts are in _parts().
const ARRANGEMENT := [["intro", 4], ["A", 8], ["B", 8], ["break", 4], ["C", 8], ["A", 8], ["B", 8], ["break", 4]]

var _rng := RandomNumberGenerator.new()
var _cache := {}
var _left := PackedFloat32Array()
var _right := PackedFloat32Array()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(folder)
	var wanted: Array = args.slice(1)
	var all: Array = SONGS.keys() + ["eletrofunk_vitoria", "eletrofunk_derrota"]
	for name in all:
		if not wanted.is_empty() and name not in wanted:
			continue
		var started := Time.get_ticks_msec()
		_cache.clear()
		if name == "eletrofunk_vitoria":
			_victory()
		elif name == "eletrofunk_derrota":
			_defeat()
		else:
			_song(SONGS[name], name)
		_normalize(MASTER_RMS * (0.9 if name in ["eletrofunk_vitoria", "eletrofunk_derrota"] else 1.0))
		_write(folder, name)
		print("FAIXA %s %.1f s (%.1f s para compor)" % [name, _left.size() / float(SR), (Time.get_ticks_msec() - started) / 1000.0])
	print("COMPOR_OK")
	quit()


# ------------------------------------------------------------------ helpers ---
static func hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)

func _noise() -> float:
	return _rng.randf() * 2.0 - 1.0

## Adds a mono shot at [param at] seconds with gain and pan (-1 left, 1 right).
func _add(shot: PackedFloat32Array, at: float, gain: float, pan := 0.0) -> void:
	var start := int(at * SR)
	if start < 0:
		return
	var gl := cos((pan + 1.0) * PI * 0.25) * gain
	var gr := sin((pan + 1.0) * PI * 0.25) * gain
	var count := mini(shot.size(), _left.size() - start)
	for i in count:
		var v: float = shot[i]
		_left[start + i] += v * gl
		_right[start + i] += v * gr

func _cached(key: String, make: Callable) -> PackedFloat32Array:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]

## Chord tones (MIDI) of a root offset and quality, voiced around octave 4.
func _chord(key: int, root: int, quality: String, low := 57, seventh := false) -> Array:
	var base := key + root
	while base < low:
		base += 12
	while base >= low + 12:
		base -= 12
	var tones := [base, base + (3 if quality == "m" else 4), base + 7]
	if seventh:
		tones.append(base + (10 if quality == "m" else 11))
	return tones

func _bass_note(key: int, root: int) -> int:
	var note := key + root - 24
	while note > 40:
		note -= 12
	while note < 28:
		note += 12
	return note


# -------------------------------------------------------------- instruments ---
func _kick() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.42 * SR))
	var phase := 0.0
	for i in out.size():
		var t := i / float(SR)
		phase += (46.0 + 118.0 * exp(-t * 30.0)) / SR
		var v := sin(TAU * phase) * exp(-t * 6.5)
		if i < 220:
			v += (1.0 - i / 220.0) * 0.35 * _noise()
		out[i] = tanh(v * 1.5)
	return out

func _clap() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.32 * SR))
	var low := 0.0
	var high := 0.0
	for i in out.size():
		var t := i / float(SR)
		var env := exp(-t * 20.0) * 0.6
		for burst in [0.0, 0.011, 0.023]:
			if t >= burst:
				env += exp(-(t - burst) * 320.0)
		var x := _noise()
		low += 0.45 * (x - low)
		high = x - low
		out[i] = high * env * 0.8
	return out

func _hat(open: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((0.32 if open else 0.07) * SR))
	var previous := 0.0
	for i in out.size():
		var t := i / float(SR)
		var x := _noise()
		out[i] = (x - previous) * 0.5 * exp(-t * (8.0 if open else 55.0))
		previous = x
	return out

func _shaker() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.09 * SR))
	var previous := 0.0
	for i in out.size():
		var t := i / float(SR)
		var x := _noise()
		out[i] = (x - previous) * 0.4 * minf(1.0, t / 0.012) * exp(-t * 32.0)
		previous = x
	return out

## Atabaque-like tom of the funk beat: a pitched skin with a slap.
func _tom(high: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.24 * SR))
	var phase := 0.0
	var base: float = 330.0 if high else 205.0
	for i in out.size():
		var t := i / float(SR)
		phase += base * (1.0 + 0.45 * exp(-t * 45.0)) / SR
		out[i] = (sin(TAU * phase) * exp(-t * 15.0) + 0.3 * _noise() * exp(-t * 70.0)) * 0.9
	return out

## 808 bass: a sine sliding into the note, warmed by saturation.
func _bass(note: int, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((seconds + 0.07) * SR))
	var f := hz(note)
	var phase := 0.0
	for i in out.size():
		var t := i / float(SR)
		phase += f * (1.0 + 0.12 * exp(-t * 60.0)) / SR
		var amp := minf(1.0, t / 0.004) * exp(-t * 1.1)
		if t > seconds:
			amp *= maxf(0.0, 1.0 - (t - seconds) / 0.07)
		var v := sin(TAU * phase) + 0.18 * sin(TAU * phase * 2.0)
		out[i] = tanh(v * amp * 2.2) * 0.62
	return out

## Detuned saw voices through a one-pole lowpass, for stabs and pads.
func _saws(notes: Array, seconds: float, attack: float, release: float, cutoff: float, cutoff_end: float, decay: float, detune_seed: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((seconds + release) * SR))
	var phases: Array[float] = []
	var steps: Array[float] = []
	for note in notes:
		for d in [-1.0, 1.0]:
			phases.append(_rng.randf())
			steps.append(hz(float(note) + d * (0.07 + 0.03 * detune_seed)) / SR)
	var y1 := 0.0
	var y2 := 0.0
	var voices := float(phases.size())
	for i in out.size():
		var t := i / float(SR)
		var x := 0.0
		for v in phases.size():
			phases[v] = fmod(phases[v] + steps[v], 1.0)
			x += 2.0 * phases[v] - 1.0
		x /= voices
		var fc := lerpf(cutoff_end, cutoff, exp(-t * 9.0))
		var a := 1.0 - exp(-TAU * fc / SR)
		y1 += a * (x - y1)
		y2 += a * (y1 - y2)
		var amp := minf(1.0, t / attack) * exp(-t * decay)
		if t > seconds:
			amp *= maxf(0.0, 1.0 - (t - seconds) / release)
		out[i] = y2 * amp
	return out

func _stab(notes: Array, seconds: float) -> PackedFloat32Array:
	return _saws(notes, seconds, 0.003, 0.05, 3200.0, 900.0, 5.0, 0.0)

func _pad(notes: Array, seconds: float, side: float) -> PackedFloat32Array:
	return _saws(notes + [int(notes[0]) + 12], seconds, 0.35, 0.6, 1500.0, 1300.0, 0.15, side)

## Plucked lead: saw plus square with a closing filter.
func _pluck(note: int, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((seconds + 0.12) * SR))
	var phase := 0.0
	var step := hz(note) / SR
	var y := 0.0
	for i in out.size():
		var t := i / float(SR)
		phase = fmod(phase + step, 1.0)
		var x: float = (2.0 * phase - 1.0) * 0.6 + (0.4 if phase < 0.5 else -0.4)
		var a := 1.0 - exp(-TAU * lerpf(650.0, 5200.0, exp(-t * 16.0)) / SR)
		y += a * (x - y)
		var amp := minf(1.0, t / 0.003) * exp(-t * 5.5)
		if t > seconds:
			amp *= maxf(0.0, 1.0 - (t - seconds) / 0.12)
		out[i] = y * amp
	return out

## Baile whistle: a fast two-note trill.
func _whistle(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * SR))
	var phase := 0.0
	for i in out.size():
		var t := i / float(SR)
		var f: float = 2900.0 if fmod(t * 15.0, 1.0) < 0.5 else 3300.0
		phase += f / SR
		var amp := minf(1.0, t / 0.01) * minf(1.0, (seconds - t) / 0.04)
		out[i] = (sin(TAU * phase) + 0.08 * _noise()) * amp * 0.5
	return out

## Noise sweep that opens over [param seconds] (end of breaks).
func _riser(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * SR))
	var y := 0.0
	for i in out.size():
		var u := i / float(out.size())
		var a := 1.0 - exp(-TAU * lerpf(250.0, 7000.0, u * u) / SR)
		y += a * (_noise() - y)
		out[i] = y * u * u * 0.9
	return out

func _crash() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(1.6 * SR))
	var previous := 0.0
	for i in out.size():
		var t := i / float(SR)
		var x := _noise()
		out[i] = (x - previous) * 0.45 * exp(-t * 2.6)
		previous = x
	return out

## Phonk / MTG metallic cowbell tuned to a MIDI note.
func _cowbell(note: int, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((seconds + 0.08) * SR))
	var f1 := hz(note)
	var f2 := f1 * 1.481
	var p1 := 0.0
	var p2 := 0.0
	var bp := 0.0
	var lp := 0.0
	var a_hi := 1.0 - exp(-TAU * 2800.0 / SR)
	var a_lo := 1.0 - exp(-TAU * 520.0 / SR)
	for i in out.size():
		var t := i / float(SR)
		p1 = fmod(p1 + f1 / SR, 1.0)
		p2 = fmod(p2 + f2 / SR, 1.0)
		var raw: float = (1.0 if p1 < 0.5 else -1.0) * 0.55 + (1.0 if p2 < 0.5 else -1.0) * 0.45
		lp += a_lo * (raw - lp)
		bp += a_hi * ((raw - lp) - bp)
		var env := minf(1.0, t / 0.002) * exp(-t * 11.5)
		if t > seconds:
			env *= maxf(0.0, 1.0 - (t - seconds) / 0.08)
		out[i] = tanh(bp * 2.4) * env * 0.55
	return out

## Formant vocal-chop synth (clean MTG texture, zero third-party samples).
func _vocal_chop(note: int, vowel: int, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((seconds + 0.09) * SR))
	var f0 := hz(note)
	# Approximate vowel formants [F1, F2] for "a", "e", "o", "i".
	var formants := [[730.0, 1180.0], [520.0, 1850.0], [460.0, 920.0], [320.0, 2250.0]]
	var pair: Array = formants[vowel % formants.size()]
	var f1: float = float(pair[0])
	var f2: float = float(pair[1])
	var ph := 0.0
	var r1_y1 := 0.0
	var r1_y2 := 0.0
	var r2_y1 := 0.0
	var r2_y2 := 0.0
	var c1 := 2.0 * 0.94 * cos(TAU * f1 / SR)
	var d1 := 0.94 * 0.94
	var c2 := 2.0 * 0.92 * cos(TAU * f2 / SR)
	var d2 := 0.92 * 0.92
	for i in out.size():
		var t := i / float(SR)
		# Slight pitch scoop at the start for a modern vocal-chop feel.
		var vib := 1.0 + 0.006 * sin(TAU * 5.8 * t) - 0.04 * exp(-t * 42.0)
		ph = fmod(ph + f0 * vib / SR, 1.0)
		var src := (2.0 * ph - 1.0) * 0.7 + 0.3 * sin(TAU * ph)
		var y1 := 0.14 * src + c1 * r1_y1 - d1 * r1_y2
		r1_y2 = r1_y1
		r1_y1 = y1
		var y2 := 0.10 * src + c2 * r2_y1 - d2 * r2_y2
		r2_y2 = r2_y1
		r2_y1 = y2
		var env := minf(1.0, t / 0.008) * exp(-t * 3.8)
		if t > seconds:
			env *= maxf(0.0, 1.0 - (t - seconds) / 0.09)
		out[i] = tanh((y1 * 0.7 + y2 * 0.5) * 1.8) * env * 0.45
	return out

## Optional user-recorded 16-bit PCM WAV vocal chops placed in tools/musica/vocais/<song>/.
func _load_user_chops(song_name: String) -> Array:
	var dir_path := "res://tools/musica/vocais/%s" % song_name
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return []
	var clips: Array = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.to_lower().ends_with(".wav"):
			var clip := _read_pcm16_wav(dir_path.path_join(fname))
			if not clip.is_empty():
				clips.append(clip)
		fname = dir.get_next()
	dir.list_dir_end()
	return clips

func _read_pcm16_wav(path: String) -> PackedFloat32Array:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 44:
		return PackedFloat32Array()
	var channels := bytes.decode_u16(22)
	var bits := bytes.decode_u16(34)
	if bits != 16 or channels < 1 or channels > 2:
		return PackedFloat32Array()
	var pos := 12
	while pos + 8 <= bytes.size():
		var tag := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var sz := bytes.decode_u32(pos + 4)
		pos += 8
		if tag == "data":
			var frames := mini(sz, bytes.size() - pos) / (2 * channels)
			var out := PackedFloat32Array()
			out.resize(frames)
			for i in frames:
				var o := pos + i * 2 * channels
				var s := float(bytes.decode_s16(o)) / 32768.0
				if channels == 2:
					s = 0.5 * (s + float(bytes.decode_s16(o + 2)) / 32768.0)
				out[i] = s
			return out
		pos += sz + (sz & 1)
	return PackedFloat32Array()


# ------------------------------------------------------------- composition ---
## Which parts play in a section (gain per part, 0 = off).
func _parts(section: String, song: Dictionary) -> Dictionary:
	var e := float(song.energy)
	if bool(song.get("mtg", false)):
		# MTG / Phonk BR: drop imediato na intro com cowbell, tamborzão e sub-808, bem distinto do eletrofunk clássico.
		match section:
			"intro":
				return {"kick": 0.95, "clap": 0.9, "hat": 0.8, "bass": 1.0, "pad": 0.2}
			"A":
				return {"kick": 1.15, "clap": 1.1, "hat": 1.0, "tom": e * 0.9, "bass": 1.25, "pad": 0.25}
			"B":
				return {"kick": 1.2, "kick_b": 1.0, "clap": 1.15, "hat": 1.0, "shaker": 0.8, "tom": e, "bass": 1.3, "stab": 0.45, "pad": 0.2}
			"C":
				return {"kick": 1.15, "kick_b": 1.0, "clap": 1.0, "hat": 1.0, "bass": 1.25, "arp": 0.65, "pad": 0.4, "alt": 1.0}
			"break":
				return {"clap": 0.7, "hat": 0.8, "tom": 0.9, "pad": 0.8, "riser": 1.1}
		return {}
	if bool(song.get("calm", false)):
		# Chill track: arpeggios instead of stabs, soft drums, no crash/whistle.
		match section:
			"intro":
				return {"pad": 1.4, "arp": 0.6, "shaker": 0.6, "calm": 1.0}
			"A":
				return {"kick": 0.7, "clap": 0.5, "hat": 0.55, "shaker": 0.7, "tom": e, "bass": 0.8, "arp": 0.9, "pad": 1.0, "calm": 1.0}
			"B":
				return {"kick": 0.7, "clap": 0.5, "hat": 0.55, "shaker": 0.7, "tom": e, "bass": 0.8, "arp": 0.5, "lead": 0.8, "pad": 1.0, "calm": 1.0}
			"C":
				return {"kick": 0.7, "kick_b": 1.0, "clap": 0.5, "hat": 0.5, "bass": 0.8, "arp": 0.8, "pad": 1.2, "alt": 1.0, "calm": 1.0}
			"break":
				return {"pad": 1.5, "lead": 0.6, "arp": 0.5, "shaker": 0.6, "calm": 1.0}
		return {}
	match section:
		"intro":
			return {"pad": 1.6, "hat": 0.8, "shaker": 1.0, "tom": 0.8, "arp": 0.7, "riser": 1.0}
		"A":
			return {"kick": 1.0, "clap": 1.0, "hat": 1.0, "shaker": 1.0, "tom": e, "bass": 1.0, "stab": 1.0, "pad": 0.35}
		"B":
			return {"kick": 1.0, "clap": 1.0, "hat": 1.0, "shaker": 1.0, "tom": e, "bass": 1.0, "stab": 0.7, "lead": 1.0, "whistle": float(song.whistle), "pad": 0.3}
		"C":
			return {"kick": 1.0, "kick_b": 1.0, "clap": 1.0, "hat": 1.0, "tom": e * 0.8, "bass": 1.0, "arp": 1.0, "pad": 0.8, "alt": 1.0}
		"break":
			return {"pad": 1.6, "lead": 0.8, "shaker": 1.0, "hat": 0.6, "tom": 0.7, "clap": 0.6, "riser": 1.0}
	return {}

## A two-bar hook on the pentatonic scale: [step 0..31, scale degree, steps].
func _hook(song: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(song.seed)
	var pool := [0, 3, 6, 8, 10, 12, 14, 16, 19, 22, 24, 26, 28]
	var steps: Array = []
	for s in pool:
		if rng.randf() < 0.62 or s in [0, 16, 28]:
			steps.append(s)
	var notes: Array = []
	var degree := 4
	for i in steps.size():
		var s: int = steps[i]
		degree = clampi(degree + [-2, -1, -1, 1, 1, 2][rng.randi() % 6], 0, 8)
		if s == 28:
			degree = 5   # lands on the tonic, an octave up
		var next: int = steps[i + 1] if i + 1 < steps.size() else 32
		notes.append([s, degree, mini(next - s, 4)])
	return notes

func _song(song: Dictionary, song_name := "") -> void:
	_rng.seed = int(song.seed) * 7919
	var bpm := float(song.bpm)
	var step := 60.0 / bpm / 4.0
	var bar := step * 16.0
	var bars := 0
	for part in ARRANGEMENT:
		bars += int(part[1])
	var total := int(bars * bar * SR)
	_left = PackedFloat32Array()
	_right = PackedFloat32Array()
	_left.resize(total + 4 * SR)
	_right.resize(total + 4 * SR)
	var user_chops := _load_user_chops(song_name) if not song_name.is_empty() else []
	var is_mtg := bool(song.get("mtg", false))
	var key := int(song.key)
	var scale: Array = [0, 3, 5, 7, 10] if bool(song.minor) else [0, 2, 4, 7, 9]
	var hook := _hook(song)
	var kick := _cached("kick", _kick)
	var clap := _cached("clap", _clap)
	var hat := _cached("hat", _hat.bind(false))
	var open_hat := _cached("hat_open", _hat.bind(true))
	var shaker := _cached("shaker", _shaker)
	var tom_high := _cached("tom_h", _tom.bind(true))
	var tom_low := _cached("tom_l", _tom.bind(false))
	var crash := _cached("crash", _crash)
	var swing := float(song.swing)
	var at_bar := 0
	for part in ARRANGEMENT:
		var section: String = part[0]
		var parts := _parts(section, song)
		for local in int(part[1]):
			var b := at_bar + local
			var start := b * bar
			var prog: Array = song.alt if parts.has("alt") else song.prog
			var chord_def: Array = prog[local % prog.size()]
			var chord: Array = _chord(key, int(chord_def[0]), String(chord_def[1]), 57, parts.has("calm"))
			var fill := local % 8 == 7 or (section in ["intro", "break"] and local == int(part[1]) - 1)
			var when := func(s: int) -> float:
				return start + s * step + (swing * step if s % 2 == 1 else 0.0)
			if local == 0 and section in ["A", "B", "C"]:
				if not parts.has("calm"):
					_add(crash, start, 0.3, -0.2)
			# Drums.
			if parts.get("kick", 0.0) > 0.0:
				var pattern: Array = song.kick_b if (parts.has("kick_b") or (section == "B" and local % 2 == 1)) else song.kick
				for s in pattern:
					if fill and s >= 12:
						continue
					_add(kick, when.call(s), 0.42 * float(parts.kick))
			if parts.get("clap", 0.0) > 0.0:
				for s in [4, 12]:
					_add(clap, when.call(s), 1.25 * float(parts.clap), 0.05)
				if local % 4 == 3 and not fill:
					_add(clap, when.call(15), 0.55, 0.1)
			if parts.get("hat", 0.0) > 0.0:
				for s in [2, 6, 10, 14]:
					var is_open: bool = s == 14 and local % 2 == 1
					_add(open_hat if is_open else hat, when.call(s), 0.75 * float(parts.hat), 0.3)
			if parts.get("shaker", 0.0) > 0.0:
				for s in 16:
					_add(shaker, when.call(s), (0.34 if s % 4 == 0 else 0.22) * float(parts.shaker), -0.35)
			if parts.get("tom", 0.0) > 0.0:
				var toms: Array = [[7, true], [9, false], [13, true]] if local % 2 == 0 else [[2, false], [7, true], [11, false], [15, true]]
				if fill:
					toms = [[12, true], [13, true], [14, false], [15, false]]
				for t in toms:
					_add(tom_high if bool(t[1]) else tom_low, when.call(int(t[0])), 0.4 * float(parts.tom), 0.3 if bool(t[1]) else -0.25)
			# Bass on the kick, with a pickup into the next bar.
			if parts.get("bass", 0.0) > 0.0:
				var steps_on: Array = (song.kick_b if parts.has("kick_b") else song.kick).duplicate()
				if not fill:
					steps_on.append(14)
				steps_on.sort()
				var root := _bass_note(key, int(chord_def[0]))
				for i in steps_on.size():
					var s: int = steps_on[i]
					var next: int = steps_on[i + 1] if i + 1 < steps_on.size() else 16
					var note: int = root + (12 if s == 14 else 0)
					var length: float = minf((next - s) * step * 0.92, step * 4.0)
					var shot := _cached("bass:%d:%d" % [note, roundi(length * 1000)], _bass.bind(note, length))
					_add(shot, when.call(s), 0.15 * float(parts.bass))
			# Harmony.
			if parts.get("stab", 0.0) > 0.0:
				var shot := _cached("stab:%s" % [chord], _stab.bind(chord, step * 1.3))
				for s in [2, 7, 10]:
					_add(shot, when.call(s), 0.6 * float(parts.stab))
			if parts.get("pad", 0.0) > 0.0:
				var gain: float = 0.24 * float(parts.pad) * float(song.pad)
				_add(_cached("padL:%s:%d" % [chord, roundi(bar * 100)], _pad.bind(chord, bar, 0.0)), start, gain, -0.7)
				_add(_cached("padR:%s:%d" % [chord, roundi(bar * 100)], _pad.bind(chord, bar, 1.0)), start, gain, 0.7)
			if parts.get("arp", 0.0) > 0.0:
				var tones: Array = [chord[0], chord[1], chord[2], int(chord[0]) + 12, chord[2], chord[1]]
				for s in 16:
					if s % 2 == 0 or s in [3, 11]:
						var note: int = int(tones[s % tones.size()]) + 12
						_add(_cached("pluck:%d" % note, _pluck.bind(note, step * 1.2)), when.call(s), 0.32 * float(parts.arp), 0.15 if s % 4 == 0 else -0.15)
			# Hook (two bars long) and whistle.
			if parts.get("lead", 0.0) > 0.0:
				var half := (local % 2) * 16
				var lift: int = 2 if (section == "B" and local >= 4) else 0
				for n in hook:
					var s: int = int(n[0]) - half
					if s < 0 or s >= 16:
						continue
					var degree: int = int(n[1]) + lift
					var note: int = key + 12 + int(scale[degree % 5]) + 12 * (degree / 5)
					var length: float = float(n[2]) * step * 0.9
					_add(_cached("lead:%d:%d" % [note, int(n[2])], _pluck.bind(note, length)), when.call(s), 0.55 * float(parts.lead), 0.1)
			if parts.get("whistle", 0.0) > 0.0 and local % 4 == 3:
				_add(_cached("whistle", _whistle.bind(0.34)), when.call(12), 0.2 * float(parts.whistle), -0.25)
			# MTG / Phonk BR layers: tuned cowbell pattern + rhythmic formant vocal chops (or user WAV chops).
			if is_mtg and section in ["intro", "A", "B", "C"]:
				var cb_gain := float(song.get("cowbell", 0.9))
				var cb_steps := [0, 3, 6, 10, 12, 14] if section in ["intro", "B"] else [0, 6, 10, 14]
				for idx_cb in cb_steps.size():
					var s_cb: int = cb_steps[idx_cb]
					if fill and s_cb >= 12:
						continue
					var deg: int = [0, 2, 3, 1, 4, 2][(idx_cb + local) % 6]
					var note_cb: int = key + 24 + int(scale[deg % scale.size()])
					_add(_cached("cb:%d" % note_cb, _cowbell.bind(note_cb, step * 1.4)), when.call(s_cb), 0.26 * cb_gain, 0.22 if idx_cb % 2 == 0 else -0.22)
				var chop_gain := float(song.get("chop", 1.0))
				if chop_gain > 0.0 and (section in ["B", "C"] or local % 2 == 1):
					var chop_steps := [0, 3, 6, 8, 12] if section == "B" else [0, 6, 12]
					for idx_ch in chop_steps.size():
						var s_ch: int = chop_steps[idx_ch]
						if not user_chops.is_empty():
							var uclip: PackedFloat32Array = user_chops[(idx_ch + local) % user_chops.size()]
							_add(uclip, when.call(s_ch), 0.55 * chop_gain, -0.15 if idx_ch % 2 == 0 else 0.15)
						else:
							var deg_c: int = [0, 2, 4, 3, 0][(idx_ch + local) % 5]
							var note_c: int = key + 12 + int(scale[deg_c % scale.size()])
							var vowel_c: int = (idx_ch + local) % 4
							_add(_cached("vch:%d:%d" % [note_c, vowel_c], _vocal_chop.bind(note_c, vowel_c, step * 1.6)), when.call(s_ch), 0.42 * chop_gain, -0.18 if idx_ch % 2 == 0 else 0.18)
			if parts.get("riser", 0.0) > 0.0 and local == int(part[1]) - 1:
				_add(_cached("riser:%d" % roundi(bar * 100), _riser.bind(bar)), start, 0.2)
		at_bar += int(part[1])
	# Seamless loop: what rings past the end goes back to the start.
	for i in _left.size() - total:
		_left[i] += _left[total + i]
		_right[i] += _right[total + i]
	_left.resize(total)
	_right.resize(total)

## Victory sting (~6 s): a fill into rising major chords, a crash and the
## whistle, then the chord rings out. Not looped.
func _victory() -> void:
	_rng.seed = 777
	var step := 60.0 / 132.0 / 4.0
	var size := int(6.2 * SR)
	_left = PackedFloat32Array()
	_right = PackedFloat32Array()
	_left.resize(size)
	_right.resize(size)
	var key := 60
	for s in [0, 4, 8, 10, 12, 13, 14, 15]:
		_add(_tom(s % 2 == 0), s * step, 0.45, 0.3 if s % 2 == 0 else -0.3)
	for s in [0, 6, 10]:
		_add(_kick(), s * step, 0.9)
	var rise := [[5, "M"], [7, "M"], [0, "M"]]
	for i in rise.size():
		var chord: Array = _chord(key, int(rise[i][0]), String(rise[i][1]), 60)
		_add(_stab(chord, step * 3.0), (i * 4 + 4) * step, 0.3)
	var top := 16 * step
	var final: Array = _chord(key, 0, "M", 60)
	_add(_kick(), top, 1.0)
	_add(_clap(), top, 0.5)
	_add(_crash(), top, 0.35)
	_add(_bass(_bass_note(key, 0), 1.6), top, 0.6)
	_add(_pad(final, 2.6, 0.0), top, 0.22, -0.6)
	_add(_pad(final, 2.6, 1.0), top, 0.22, 0.6)
	for i in 4:
		var note: int = [72, 76, 79, 84][i]
		_add(_pluck(note, step * 2.0), top + i * step * 1.5, 0.24, 0.15)
	_add(_whistle(0.5), top + step * 4.0, 0.16, -0.3)

## Defeat sting (~5 s): a soft beat under a descending minor line.
func _defeat() -> void:
	_rng.seed = 999
	var beat := 60.0 / 92.0
	var size := int(5.4 * SR)
	_left = PackedFloat32Array()
	_right = PackedFloat32Array()
	_left.resize(size)
	_right.resize(size)
	var key := 57
	var chords := [[0, "m"], [8, "M"], [7, "M"]]
	for i in chords.size():
		var chord: Array = _chord(key, int(chords[i][0]), String(chords[i][1]))
		var at: float = i * beat * 1.5
		_add(_pad(chord, beat * 1.6, 0.0), at, 0.2, -0.6)
		_add(_pad(chord, beat * 1.6, 1.0), at, 0.2, 0.6)
		_add(_bass(_bass_note(key, int(chords[i][0])), beat * 1.2), at, 0.45)
		_add(_kick(), at, 0.5)
	for i in 5:
		var note: int = [76, 74, 72, 71, 69][i]
		_add(_pluck(note, beat * 0.7), i * beat * 0.75, 0.2, 0.1)
	_add(_tom(false), 4.5 * beat, 0.35)


# ------------------------------------------------------------------ output ---
func _normalize(target_rms: float) -> void:
	var sum := 0.0
	for i in _left.size():
		sum += _left[i] * _left[i] + _right[i] * _right[i]
	var rms := sqrt(sum / maxf(1.0, _left.size() * 2.0))
	var gain := target_rms / maxf(rms, 0.0001)
	for i in _left.size():
		# Soft limit with a -1 dBFS ceiling (Vorbis overshoots a little).
		_left[i] = tanh(_left[i] * gain) * 0.74
		_right[i] = tanh(_right[i] * gain) * 0.74

func _write(folder: String, name: String) -> void:
	for side in [["L", _left], ["R", _right]]:
		var file := FileAccess.open(folder.path_join("%s_%s.raw" % [name, side[0]]), FileAccess.WRITE)
		file.store_buffer((side[1] as PackedFloat32Array).to_byte_array())
		file.close()
