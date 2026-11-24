extends RefCounted
## Original short impact synthesis, no reused ball-bounce sound from a sport.
static func impact(cue := false) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(2205*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 731 if cue else 193
	var previous := 0.0
	for i in 2205:
		var t := float(i)/22050
		var noise := rng.randf_range(-1,1)
		var click := (noise-previous)*exp(-t*900)*0.26
		previous = noise
		var tone := sin(TAU*(1850 if cue else 2850)*t)*exp(-t*180)*0.38
		tone += sin(TAU*630*t)*exp(-t*110)*0.12 if cue else sin(TAU*4300*t)*exp(-t*250)*0.1
		bytes.encode_s16(i*2,roundi(clampf(tone+click,-1,1)*24000))
	sample.data = bytes
	return sample
