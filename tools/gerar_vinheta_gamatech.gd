extends SceneTree
## Synthesizes the Gamatech sound logo (docs/identidade-visual, "Marca
## Gamatech"), timed to the splash (game/ui/boot/gamatech_splash.gd): five
## plucked notes rising while the G symbol comes in, a short whoosh as the
## green separator grows, then a sub hit and an open chord as GAMA·TECH
## appears, decaying with a soft echo by 4 s. Original, made here from sine
## and saw partials; no samples.
##
##   godot --headless --path . -s res://tools/gerar_vinheta_gamatech.gd
## Writes game/ui/boot/gamatech/vinheta.wav (the .ogg is converted from it
## with ffmpeg: ffmpeg -i vinheta.wav -c:a libvorbis -q:a 6 vinheta.ogg).

const RATE := 44100
const LENGTH := 4.0
const OUT := "res://game/ui/boot/gamatech/vinheta.wav"
## Rising plucks (s, Hz): E minor pentatonic up to the octave.
const PLUCKS := [[0.30, 329.63], [0.45, 392.00], [0.60, 493.88], [0.75, 587.33], [0.90, 659.25]]
const HIT := 1.35
## The final chord, open and bright (E, B, E, F#, B, D#).
const CHORD := [82.41, 123.47, 164.81, 185.00, 246.94, 311.13]

var _rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_rng.seed = 16_237  # the brand green, 16ED00: the noise is the same every run
	var frames := int(RATE * LENGTH)
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	left.resize(frames)
	right.resize(frames)
	for i in frames:
		var t := float(i) / RATE
		var dry := _plucks(t) + _whoosh(t) + _hit(t) + _chord(t)
		left[i] = dry
		right[i] = dry
	_echo(left, 0.231, 0.32)
	_echo(right, 0.287, 0.32)
	# Gentle fade-in of the first ms and fade-out of the last 0.5 s, then a
	# soft limiter so nothing clips.
	var bytes := PackedByteArray()
	bytes.resize(frames * 4)
	for i in frames:
		var t := float(i) / RATE
		var fade := clampf(t / 0.01, 0.0, 1.0) * clampf((LENGTH - t) / 0.5, 0.0, 1.0)
		var l := tanh(left[i] * 1.1) * 0.85 * fade
		var r := tanh(right[i] * 1.1) * 0.85 * fade
		bytes.encode_s16(i * 4, int(clampf(l, -1.0, 1.0) * 32767.0))
		bytes.encode_s16(i * 4 + 2, int(clampf(r, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = true
	stream.data = bytes
	var path := ProjectSettings.globalize_path(OUT)
	var error := stream.save_to_wav(path)
	print("VINHETA %s (%s)" % [path, error_string(error)])
	quit(0 if error == OK else 1)

## A saw-ish pluck: a few partials, a fast attack and an exponential decay.
func _pluck(t: float, freq: float, decay: float) -> float:
	if t < 0.0:
		return 0.0
	var env := (1.0 - exp(-t * 400.0)) * exp(-t * decay)
	var tone := 0.0
	for harmonic in [1.0, 2.0, 3.0, 4.0]:
		tone += sin(TAU * freq * harmonic * t) / (harmonic * harmonic)
	return tone * env

func _plucks(t: float) -> float:
	var sum := 0.0
	for k in PLUCKS.size():
		sum += _pluck(t - float(PLUCKS[k][0]), float(PLUCKS[k][1]), 7.0) * (0.16 + 0.03 * k)
	return sum

## Filtered noise rising and falling around 0.95 s (the separator line).
var _noise_state := 0.0
func _whoosh(t: float) -> float:
	var u := (t - 0.80) / 0.45
	if u < 0.0 or u > 1.0:
		return 0.0
	var env := sin(PI * u) * sin(PI * u)
	# One-pole low-pass that opens as the whoosh peaks.
	var cutoff := lerpf(0.01, 0.09, sin(PI * u))
	_noise_state += (_rng.randf_range(-1.0, 1.0) - _noise_state) * cutoff
	return _noise_state * env * 0.45

## The sub hit when GAMA·TECH appears: a sine sweeping down, and a click.
func _hit(t: float) -> float:
	var s := t - HIT
	if s < 0.0:
		return 0.0
	var freq := lerpf(110.0, 41.2, clampf(s / 0.12, 0.0, 1.0))
	var body := sin(TAU * freq * s) * exp(-s * 5.0) * 0.55
	var click := exp(-s * 900.0) * 0.25
	return body + click

## The open chord: detuned sines swelling in and fading over 2.6 s.
func _chord(t: float) -> float:
	var s := t - HIT
	if s < 0.0:
		return 0.0
	var env := (1.0 - exp(-s * 18.0)) * exp(-s * 1.1)
	var sum := 0.0
	for k in CHORD.size():
		var freq := float(CHORD[k])
		var level := 0.10 if k > 0 else 0.16
		sum += (sin(TAU * freq * t) + 0.6 * sin(TAU * freq * 1.003 * t) + 0.25 * sin(TAU * freq * 2.0 * t)) * level
	return sum * env * 0.55

## A feedback echo on [param channel]: [param delay] s, [param feedback] gain.
func _echo(channel: PackedFloat32Array, delay: float, feedback: float) -> void:
	var gap := int(delay * RATE)
	for i in range(gap, channel.size()):
		channel[i] += channel[i - gap] * feedback
