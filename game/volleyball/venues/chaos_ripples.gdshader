// Raindrop rings on the wet deck (chaos_weather.gd rain): each cell of a
// grid holds a drop that lands at its own time and spreads a ring.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://game/volleyball/venues/chaos_noise.gdshaderinc"

uniform float strength = 0.0;
uniform vec3 tint : source_color = vec3(0.62, 0.78, 1.0);
uniform vec3 wet : source_color = vec3(0.10, 0.12, 0.24);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float ring(vec2 p, float scale, float speed, float seed) {
	vec2 cell = floor(p * scale);
	vec2 f = fract(p * scale) - 0.5;
	vec2 off = vec2(chaos_hash(cell + seed), chaos_hash(cell + seed + 7.0)) - 0.5;
	float phase = fract(TIME * speed + chaos_hash(cell + seed + 3.0));
	float d = length(f - off * 0.6);
	float radius = phase * 0.45;
	return smoothstep(0.02, 0.0, abs(d - radius)) * (1.0 - phase) * (1.0 - phase);
}

void fragment() {
	float rings = ring(world, 2.2, 1.6, 0.0) + ring(world + 11.3, 3.1, 2.1, 5.0) * 0.7;
	// The wet deck darkens a little, with faint rings where drops land.
	float puddles = smoothstep(0.45, 0.75, chaos_fbm(world * 0.35));
	ALBEDO = mix(wet, tint, clamp(rings, 0.0, 1.0));
	ALPHA = clamp(0.18 + puddles * 0.12 + rings * 0.3, 0.0, 1.0) * strength;
}
