// Ice patch of the Modo Caos (chaos_hazards.gd): glossy, cracked and
// frosted ice that freezes outward (grow 0..1) and melts (melt 0..1).
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, blend_mix, depth_draw_always;
#include "res://game/volleyball/venues/chaos_noise.gdshaderinc"

uniform float grow = 1.0;
uniform float melt = 0.0;
uniform vec3 deep : source_color = vec3(0.16, 0.47, 0.70);
uniform vec3 frost : source_color = vec3(0.82, 0.95, 1.0);

varying vec2 ice_pos;

void vertex() {
	ice_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = ice_pos;
	float r = length(UV * 2.0 - 1.0);
	float edge = chaos_noise(vec2(atan(p.y, p.x) * 3.0, 1.0)) * 0.12;
	if (r > grow * (0.9 + edge)) {
		discard;
	}
	float fractures = abs(sin(p.x * 9.4 + sin(p.y * 6.1) * 0.9)) * abs(sin(p.y * 7.3 - p.x * 2.0));
	float cracks = 1.0 - smoothstep(0.01, 0.07, fractures);
	float fr = chaos_fbm(p * 3.0);
	float rim_frost = smoothstep(0.55, 0.95, r / max(grow, 0.01));
	vec3 col = mix(deep, frost, clamp(fr * 0.45 + cracks * 0.7 + rim_frost * 0.5, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.04, 0.5, clamp(fr * 0.6 + rim_frost * 0.5, 0.0, 1.0));
	METALLIC = 0.1;
	SPECULAR = 0.85;
	RIM = 0.4;
	ALPHA = mix(0.88, 0.0, melt) * (1.0 - smoothstep(0.85, 1.0, r / max(grow, 0.01)) * 0.4);
}
