// Tornado funnel (chaos_weather.gd): bands of cloud whipping around the
// funnel, faster at the bottom, thinning out at the base and the top.
// UV.x around the funnel, UV.y from the base (0) to the top (1).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://game/volleyball/venues/chaos_noise.gdshaderinc"

uniform vec3 light : source_color = vec3(0.78, 0.80, 0.88);
uniform vec3 shade : source_color = vec3(0.36, 0.37, 0.48);
uniform float spin = 1.4;
uniform float density = 0.85;

void vertex() {
	float t = TIME;
	float sway = sin(UV.y * 3.0 - t * 2.3) * 0.35 * UV.y;
	VERTEX.x += sway;
	VERTEX.z += cos(UV.y * 2.4 - t * 1.9) * 0.25 * UV.y;
}

void fragment() {
	float swirl = UV.x * 6.0 + TIME * spin * (2.2 - UV.y);
	float bands = chaos_fbm(vec2(swirl, UV.y * 9.0 - TIME * 1.2));
	float streak = chaos_noise(vec2(swirl * 2.5, UV.y * 30.0));
	float body = smoothstep(0.3, 0.7, bands + streak * 0.25);
	float ends = smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
	ALBEDO = mix(shade, light, bands);
	ALPHA = clamp(body * density * ends, 0.0, 1.0);
}
