// spatial_chibi_shoe — sneaker upper of the chibi athlete (toe cap, heel and side panels).
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md, Etapa 5.
//
// Target: Forward+ desktop (Windows). Budget: no textures, ~25 ALU ops.
//
// Panels are regions of the rest position stored in the UVs by
// tools/blender/build_atleta_chibi.py: UV = rest (x, z), UV2.x = rest y
// (-y is the toe). Both shoes share one layout, mirrored on x.
shader_type spatial;

group_uniforms colors;
uniform vec3 upper_color : source_color = vec3(0.78, 0.09, 0.12);
uniform vec3 panel_color : source_color = vec3(0.96, 0.95, 0.93);
uniform vec3 accent_color : source_color = vec3(0.08, 0.08, 0.09);

group_uniforms layout;
// Rest position of the ankle joint of the right foot (mirrored for the left).
uniform vec3 ankle = vec3(0.130, -0.054, 0.072);
uniform float toe_cap_length : hint_range(0.0, 0.1) = 0.052;   // from the toe tip backward
uniform float toe_length = 0.165;                                // toe tip in front of the ankle
uniform float heel_panel_start = 0.030;                          // heel panel behind the ankle
uniform float stripe_low = 0.050;
uniform float stripe_high = 0.064;
uniform float stripe_side = 0.028;                               // stripe only beyond this |x| offset
group_uniforms;

float soft_step(float edge, float x) {
	float w = max(fwidth(x), 1e-5);
	return smoothstep(edge - w, edge + w, x);
}

void fragment() {
	vec3 rest = vec3(abs(UV.x), UV2.x, UV.y);
	float ahead = ankle.y - rest.y;                    // + toward the toe
	float toe_cap = soft_step(toe_length - toe_cap_length, ahead) * (1.0 - soft_step(0.075, rest.z));
	float heel = soft_step(heel_panel_start, -ahead) * (1.0 - soft_step(0.11, rest.z));
	float side = soft_step(stripe_side, abs(rest.x - ankle.x));
	// Side stripe runs from just behind the ankle to the toe cap.
	float stripe = soft_step(stripe_low, rest.z) * (1.0 - soft_step(stripe_high, rest.z)) * side
		* soft_step(-0.02, ahead) * (1.0 - soft_step(toe_length - toe_cap_length, ahead));
	vec3 col = upper_color;
	col = mix(col, panel_color, toe_cap);
	col = mix(col, panel_color, heel);
	col = mix(col, accent_color, stripe);
	ALBEDO = col;
	ROUGHNESS = 0.5;
	SPECULAR = 0.4;
}
