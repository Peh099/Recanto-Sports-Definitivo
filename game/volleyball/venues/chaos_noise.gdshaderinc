// Value noise shared by the Modo Caos event shaders: quintic smoothing and
// rotated octaves, so no grid shows through.
float chaos_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float chaos_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(chaos_hash(i), chaos_hash(i + vec2(1.0, 0.0)), u.x),
		mix(chaos_hash(i + vec2(0.0, 1.0)), chaos_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float chaos_fbm(vec2 p) {
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float weight = 0.5;
	for (int k = 0; k < 4; k++) {
		sum += weight * chaos_noise(p);
		p = turn * p * 2.03 + vec2(1.7, 9.2);
		weight *= 0.5;
	}
	return sum / 0.9375;
}
