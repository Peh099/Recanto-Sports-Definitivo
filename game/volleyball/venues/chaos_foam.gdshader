// Foam left on the deck behind the wave (UV.y 0 far behind, 1 at the wave).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://game/volleyball/venues/chaos_noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.92, 0.97, 1.0);
uniform float strength = 0.55;

void fragment() {
	float n = chaos_fbm(vec2(UV.x * 18.0, UV.y * 7.0 + TIME * 0.6));
	float lace = smoothstep(0.48, 0.62, n) * (1.0 - smoothstep(0.66, 0.8, n) * 0.6);
	float edge = smoothstep(0.0, 0.6, UV.y) * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	ALBEDO = tint;
	ALPHA = clamp(lace * edge * strength + edge * 0.06, 0.0, 1.0);
}
