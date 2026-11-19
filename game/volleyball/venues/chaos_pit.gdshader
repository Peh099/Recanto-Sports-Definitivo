// Inside of the open hole seen from above (chaos_hazards.gd): the broken
// wall lit near the rim falling off into darkness, rough strata.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://game/volleyball/venues/chaos_noise.gdshaderinc"

uniform vec3 wall : source_color = vec3(0.24, 0.22, 0.33);
uniform vec3 dark : source_color = vec3(0.02, 0.015, 0.05);

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	float strata = chaos_fbm(vec2(a * 5.0, r * 14.0));
	float lit = smoothstep(0.55, 0.98, r) * (0.65 + strata * 0.5);
	ALBEDO = mix(dark, wall, lit);
	if (r > 1.0) {
		discard;
	}
}
