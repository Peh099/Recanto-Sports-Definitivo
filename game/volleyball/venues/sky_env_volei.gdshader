shader_type sky;
// Recanto Sports, volleyball venues. Cartoon sky: banded gradient, soft sun,
// horizon cloud strips and (stars > 0) twinkling stars. Forward+, 1 pass, no
// textures. Colours are set by game/volleyball/venues/arena.gd.

uniform vec3 zenith : source_color = vec3(0.22, 0.42, 0.78);
uniform vec3 horizon : source_color = vec3(0.78, 0.88, 0.98);
uniform vec3 ground : source_color = vec3(0.32, 0.36, 0.42);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.95, 0.82);
uniform vec3 sun_dir = vec3(0.35, 0.45, -0.82);
uniform float stars = 0.0;
uniform float clouds = 0.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5);
}

void sky() {
	float up = EYEDIR.y;
	float h = clamp(up, 0.0, 1.0);
	// Two soft bands give the flat, painted look.
	vec3 col = mix(horizon, zenith, smoothstep(0.0, 0.18, h) * 0.55 + smoothstep(0.18, 0.7, h) * 0.45);
	col = mix(col, ground, smoothstep(0.0, -0.12, up));
	float toward = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	col += sun_tint * (pow(toward, 24.0) * 0.35 + smoothstep(0.9993, 0.9997, toward) * 0.9);
	// Puffy cloud strips near the horizon.
	float band = sin(EYEDIR.x * 9.0 + sin(EYEDIR.z * 5.0) * 2.0) * 0.5 + 0.5;
	float puff = smoothstep(0.55, 0.85, band) * smoothstep(0.03, 0.09, h) * (1.0 - smoothstep(0.14, 0.3, h));
	col = mix(col, mix(horizon, vec3(1.0), 0.6), puff * clouds * 0.45);
	// Stars: one cell per ~1 deg; a few cells light up and twinkle.
	vec2 cell = floor(vec2(atan(EYEDIR.x, EYEDIR.z) * 70.0, h * 90.0));
	float s = step(0.985, hash(cell)) * smoothstep(0.08, 0.3, h);
	s *= 0.6 + 0.4 * sin(TIME * 2.0 + hash(cell + 3.0) * 30.0);
	col += vec3(s) * stars;
	COLOR = col;
}
