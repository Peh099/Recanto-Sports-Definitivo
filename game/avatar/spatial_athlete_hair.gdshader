// spatial_athlete_hair — hair cuts of the base athlete.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md.
//
// Target: Forward+ desktop (Windows). Budget: no textures, ~10 ALU ops.
//
// Albedo = chosen hair color x the cut's vertex color (darker at the roots,
// baked by tools/blender/build_cabelos_corpo.py). With headwear on, the hair
// above the hat's brim line is cut away, so only the hair under the brim shows;
// a band (headband, visor) opens the hair where it goes round the head.
// Away from the head (a full afro) the line drops with the distance, as a
// brim or a cuff slopes down past the skull: hair puffing out sideways
// below the line would otherwise come through the brim from above.
// The rest position comes from the UVs (tools/importar_cabelos_corpo.gd):
// UV = (x, height), UV2.x = forward, Godot avatar space in meters.
shader_type spatial;
render_mode cull_disabled;

group_uniforms hair;
uniform vec3 hair_color : source_color = vec3(0.13, 0.09, 0.07);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.5;

group_uniforms headwear;
// 0 = no headwear; 1 = cut the hair above the brim line.
uniform float clip_on : hint_range(0.0, 1.0) = 0.0;
// Brim line height at the forehead (x) and at the back of the head (y).
uniform vec2 clip_heights = vec2(0.975, 0.86);
// Forward position of the forehead (x) and of the back of the head (y).
uniform vec2 clip_span = vec2(0.148, -0.241);
// Hair this far under the line is cut too, so nothing pokes through the hat.
uniform float clip_margin = 0.016;
// The head seen from above: its axis (x, forward) and half size (m). Past
// that ellipse the line drops clip_drop meters per meter outward.
uniform vec2 head_axis = vec2(0.0, -0.047);
uniform vec2 head_half = vec2(0.165, 0.195);
uniform float clip_drop : hint_range(0.0, 3.0) = 0.6;
// At the forehead the line goes this much lower: the fringe's tips under a
// brim or a cuff would show as loose specks on the forehead.
uniform float clip_forehead : hint_range(0.0, 0.12) = 0.07;
// 1 = a band (headband, visor) goes round the head: the hair between its
// bottom and top lines (forehead x, back y) opens so the band shows, the
// hair puffing out above and below it.
uniform float band_on : hint_range(0.0, 1.0) = 0.0;
uniform vec2 band_low = vec2(0.93, 0.85);
uniform vec2 band_high = vec2(0.975, 0.893);
// The opening is this much wider than the band at each edge.
uniform float band_margin = 0.006;
group_uniforms;

void fragment() {
	float t = clamp((UV2.x - clip_span.y) / (clip_span.x - clip_span.y), 0.0, 1.0);
	// How far out of the head's outline this hair is (m, along its radius).
	vec2 spread = (vec2(UV.x, UV2.x) - head_axis) / head_half;
	float outside = max(length(spread) - 1.0, 0.0) * length(head_half) * 0.7071;
	float line = mix(clip_heights.y, clip_heights.x, t) - clip_margin - clip_drop * outside
		- clip_forehead * smoothstep(0.65, 1.0, t);
	if (clip_on > 0.5 && UV.y > line) {
		discard;
	}
	float low = mix(band_low.y, band_low.x, t) - band_margin;
	float high = mix(band_high.y, band_high.x, t) + band_margin;
	if (band_on > 0.5 && UV.y > low && UV.y < high) {
		discard;
	}
	ALBEDO = hair_color * COLOR.rgb;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.38;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float lit = smoothstep(-0.06, 0.16, ndl * ATTENUATION);
	vec3 shadow_col = vec3(0.50, 0.47, 0.65);
	vec3 warm_col = vec3(1.06, 1.03, 0.98);
	float ink = 1.0 - smoothstep(0.10, 0.24, ndv);
	vec3 inked = mix(ALBEDO * mix(shadow_col, warm_col, lit), ALBEDO * 0.22, ink * 0.72);
	DIFFUSE_LIGHT += inked * LIGHT_COLOR * 0.42;
	vec3 half_v = normalize(LIGHT + VIEW);
	float halo = smoothstep(0.86, 0.94, max(dot(NORMAL, half_v), 0.0)) * ATTENUATION;
	float rim = pow(1.0 - ndv, 3.0) * smoothstep(0.08, 0.55, ndl) * ATTENUATION * (1.0 - ink);
	vec3 hair_glint = mix(ALBEDO * 1.4, vec3(1.0, 0.96, 0.90), 0.22);
	SPECULAR_LIGHT += LIGHT_COLOR * hair_glint * (halo * 0.12 + rim * 0.10);
}
