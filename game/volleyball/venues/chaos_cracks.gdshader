// Floor cracking open before the hole (chaos_hazards.gd): cracks run out
// from the centre to progress × radius, glowing at their tips; a pulsing
// rim marks the edge. On a disc mesh (UV 0..1 across it).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://game/volleyball/venues/chaos_noise.gdshaderinc"

uniform float progress = 0.0;
uniform vec3 crack : source_color = vec3(0.07, 0.05, 0.14);
uniform vec3 glow : source_color = vec3(1.0, 0.83, 0.36);

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	// Jagged radial cracks plus a few rings between them.
	float wobble = (chaos_noise(vec2(r * 9.0, a * 3.0)) - 0.5) * 0.35;
	float spokes = abs(sin((a + wobble) * 7.0));
	float rays = 1.0 - smoothstep(0.02, 0.09 + r * 0.05, spokes);
	float rings = 1.0 - smoothstep(0.015, 0.05, abs(fract(r * 3.2 + chaos_noise(vec2(a * 4.0, 1.0)) * 0.4) - 0.5));
	rings *= step(0.55, chaos_noise(vec2(a * 6.0, floor(r * 3.2))));
	float reach = progress * 1.05;
	float lines = max(rays, rings * 0.8) * step(r, reach);
	float tip = smoothstep(reach - 0.18, reach, r) * step(r, reach);
	float rim = smoothstep(0.03, 0.0, abs(r - 0.97)) * (0.55 + 0.45 * sin(TIME * 14.0));
	vec3 col = mix(crack, glow, tip * 0.85);
	ALBEDO = mix(col, glow, rim);
	ALPHA = clamp(lines * (0.92 - tip * 0.2) + rim * 0.8, 0.0, 1.0) * step(r, 1.0);
}
