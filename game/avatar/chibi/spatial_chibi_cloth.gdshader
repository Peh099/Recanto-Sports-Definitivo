// spatial_chibi_cloth — jersey, shorts and socks of the chibi athlete.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md, Etapa 5.
//
// Target: Forward+ desktop (Windows). Budget: 1 texture sample (number), ~50 ALU ops.
//
// Jersey patterns (futebol kits, game/avatar/avatar_look.gd SPORTS_UNIFORMS
// "jersey_pattern"): 0 plain, 1 vertical stripes, 2 horizontal hoops, in
// pattern_color over base_color; the trims and the number stay on top.
//
// Rest position comes from the UVs (tools/blender/build_atleta_chibi.py):
// UV = rest (x, z), UV2.x = rest y (-y = front), UV2.y = distance to the
// nearest opening (hem, neck, armhole, waist) in meters. Trims are bands on
// that distance, so they follow the real cut edge. piece selects the layout;
// it is a uniform, so every pixel of a draw takes the same branch.
shader_type spatial;

group_uniforms kit;
uniform int piece : hint_range(0, 2) = 0;   // 0 jersey, 1 shorts, 2 socks
uniform vec3 base_color : source_color = vec3(0.80, 0.10, 0.12);
uniform vec3 trim_color : source_color = vec3(0.96, 0.96, 0.94);
uniform vec3 edge_color : source_color = vec3(0.08, 0.08, 0.09);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.78;

group_uniforms trims;
uniform float trim_width : hint_range(0.0, 0.03) = 0.011;
uniform float edge_width : hint_range(0.0, 0.01) = 0.0028;
uniform bool folded_collar = false;
// 1 on the tank top: its straps have no inner dark line.
uniform float strap_top : hint_range(0.0, 1.0) = 0.0;
// Side stripe of the shorts, as an angle around the leg (radians).
uniform float stripe_half_angle : hint_range(0.0, 0.8) = 0.32;
// Leg axis at the hip and the knee, rest (x, y, z) of the right leg; mirrored for the left.
uniform vec3 hip_joint = vec3(0.069, -0.047, 0.385);
uniform vec3 knee_joint = vec3(0.095, -0.052, 0.235);
// Sock stripes, measured down from the sock top.
uniform float sock_top = 0.150;
// Socks: everything below this height is inside the shoe and is not drawn;
// above sock_hidden_above is covered by long pants so socks never poke through.
uniform float sock_hidden_below = 0.0;
uniform float sock_hidden_above = 10.0;
// The shorts' waist is pushed out this far (m) so a longer jersey hem stays
// tucked under it instead of flickering through (two colors meet there).
uniform float waist_lift : hint_range(0.0, 0.01) = 0.004;
// Height band (m, rest z, below the hip joint) the lift fades in over.
uniform float waist_lift_band : hint_range(0.01, 0.12) = 0.06;
// Rest heights of the outer layers. Ease the covered cloth inwards without
// removing triangles, so the waist stays continuous around curved hems.
uniform float outer_hem = 10.0;
// Where the covered band starts easing in: lower than outer_hem when the outer
// top hangs past its sculpted hem (athlete_build.gd HEM_DROP).
uniform float outer_tuck = 10.0;
uniform float outer_waistband = -10.0;

group_uniforms number;
uniform sampler2D number_texture : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 number_ink : source_color = vec3(0.02);
uniform vec3 number_outline : source_color = vec3(0.93);
uniform float number_enabled : hint_range(0.0, 1.0) = 1.0;
uniform vec2 number_center = vec2(0.0, 0.488);
uniform vec2 number_size = vec2(0.13, 0.11);
uniform float number_front_y = -0.03;
group_uniforms pattern;
// 0 plain, 1 vertical stripes, 2 horizontal hoops.
uniform int jersey_pattern : hint_range(0, 2) = 0;
uniform vec3 pattern_color : source_color = vec3(0.96, 0.96, 0.94);
// Distance between two stripes or two hoops (m, rest coordinates).
uniform float pattern_spacing : hint_range(0.01, 0.1) = 0.046;
// Share of each period painted in pattern_color.
uniform float pattern_fill : hint_range(0.1, 0.9) = 0.5;
group_uniforms;

// Anti-aliased coverage of a band [0, width] on a distance value.
float band(float d, float width) {
	float w = max(fwidth(d), 1e-5);
	return 1.0 - smoothstep(width - w, width + w, d);
}

void vertex() {
	if (piece == 1) {
		// UV.y is the rest height: full lift at the waist, none down the leg.
		float lift = waist_lift * smoothstep(hip_joint.z - waist_lift_band, hip_joint.z, UV.y);
		// Gently tuck only the covered band right at/above the outer hem so thighs below stay full.
		float under_top = smoothstep(outer_tuck - 0.010, outer_tuck + 0.006, UV.y);
		VERTEX += NORMAL * mix(lift, -0.010, under_top);
	}
	if (piece == 0) {
		// Keep the cloth edge off the shoulder as the skinned neck and arms move.
		float shoulder = smoothstep(0.52, 0.59, UV.y);
		float near_opening = 1.0 - smoothstep(0.008, 0.025, UV2.y);
		VERTEX += NORMAL * (0.0025 * shoulder * near_opening);
		float under_waist = 1.0 - smoothstep(outer_waistband - 0.024, outer_waistband, UV.y);
		VERTEX -= NORMAL * (0.012 * under_waist);
	}
}

void fragment() {
	vec3 rest = vec3(UV.x, UV2.x, UV.y);   // (x, y, z)
	float to_edge = UV2.y;
	vec3 col = base_color;

	if (piece == 0) {
		if (rest.z < outer_waistband - 0.012) {
			discard;
		}
		// Jersey: trim band at every opening, thin dark line on its inner side.
		float neckline = smoothstep(0.53, 0.59, rest.z)
			* (1.0 - smoothstep(0.07, 0.105, abs(rest.x)));
		// Stripes run along x, hoops along the height; the band is centered on
		// the chest's center line so the pattern is symmetric.
		float along = jersey_pattern == 1 ? rest.x : rest.z;
		float phase = abs(fract(along / pattern_spacing + 0.5) - 0.5);   // 0 at a band center, 0.5 between
		float pattern = band(phase, pattern_fill * 0.5) * step(0.5, float(jersey_pattern));
		col = mix(col, pattern_color, pattern);
		// Thin piping: the shoulder straps keep the jersey color between two lines.
		float width = trim_width * mix(0.8, 0.55, neckline);
		float trim = band(to_edge, width);
		float edge = band(abs(to_edge - width), edge_width) * step(0.0005, width);
		// On the narrow straps the two dark lines would run into one gray band.
		edge *= 1.0 - smoothstep(0.575, 0.600, rest.z) * step(0.5, strap_top);
		float lip = band(to_edge, width * 0.35);
		vec3 binding_color = mix(trim_color, trim_color * 0.78, lip * (0.35 + neckline * 0.55));
		// On the polo, the folded mesh defines the collar; keep the cut edge quieter.
		float polo_neck = folded_collar ? smoothstep(0.53, 0.59, rest.z) : 0.0;
		binding_color = mix(binding_color, mix(base_color, trim_color, 0.24), polo_neck);
		col = mix(col, binding_color, trim);
		col = mix(col, edge_color, edge * mix(0.76, 0.35, polo_neck));
		// Number on the chest (front) and on the back, read from the rest position.
		float front = step(rest.y, number_front_y);
		float back = step(-rest.y, number_front_y);
		vec2 nuv = vec2(rest.x * mix(-1.0, 1.0, front), rest.z) - number_center;
		nuv = vec2(nuv.x / number_size.x + 0.5, 0.5 - nuv.y / number_size.y);
		float inside = step(0.0, nuv.x) * step(nuv.x, 1.0) * step(0.0, nuv.y) * step(nuv.y, 1.0);
				vec2 coverage = texture(number_texture, clamp(nuv, 0.0, 1.0)).rg;
		float print_mask = inside * max(front, back) * number_enabled;
		float fill = min(coverage.g, coverage.r);
		col = col * (1.0 - coverage.r * print_mask)
			+ (number_outline * (coverage.r - fill) + number_ink * fill) * print_mask;
	} else if (piece == 1) {
		if (rest.z > outer_hem + 0.003) {
			discard;
		}
		// Shorts: hem and waist bands, plus a two-tone stripe down the outer side.
		float trim = band(to_edge, trim_width * 1.2);
		float edge = band(abs(to_edge - trim_width * 1.2), edge_width);
		float t = clamp((rest.z - knee_joint.z) / (hip_joint.z - knee_joint.z), 0.0, 1.0);
		vec2 axis = mix(knee_joint.xy, hip_joint.xy, t);
		float angle = atan(rest.y - axis.y, abs(rest.x) - axis.x);   // 0 = straight outward
		float stripe = band(abs(angle), stripe_half_angle);
		float stripe_edge = band(abs(abs(angle) - stripe_half_angle), 0.05);
		col = mix(col, trim_color, max(trim, stripe));
		col = mix(col, edge_color, max(edge, stripe_edge * (1.0 - trim)));
	} else {
		if (rest.z < sock_hidden_below || rest.z > sock_hidden_above) {
			discard;
		}
		// Socks: two team stripes near the top.
		float below = sock_top - rest.z;
		float stripes = band(abs(below - 0.020), 0.0045) + band(abs(below - 0.034), 0.0045);
		col = mix(trim_color, base_color, clamp(stripes, 0.0, 1.0));
	}
	ALBEDO = col;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.25;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float lit = smoothstep(-0.06, 0.14, ndl * ATTENUATION);
	vec3 shadow_col = vec3(0.50, 0.48, 0.66);
	vec3 warm_col = vec3(1.05, 1.02, 0.97);
	float ink = 1.0 - smoothstep(0.14, 0.27, ndv);
	vec3 inked = mix(ALBEDO * mix(shadow_col, warm_col, lit), vec3(0.06, 0.07, 0.14), ink * 0.82);
	DIFFUSE_LIGHT += inked * LIGHT_COLOR * 0.41;
	float rim = pow(1.0 - ndv, 3.0) * smoothstep(0.08, 0.55, ndl) * ATTENUATION * (1.0 - ink);
	SPECULAR_LIGHT += LIGHT_COLOR * mix(ALBEDO, vec3(1.0), 0.35) * rim * 0.10;
}
