// spatial_athlete_hair — hair cuts of the base athlete.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md.
//
// Target: Forward+ desktop (Windows). Budget: no textures, ~10 ALU ops.
//
// Albedo = chosen hair color x the cut's vertex color (darker at the roots,
// baked by tools/blender/build_cabelos_corpo.py). With headwear on, the hair
// above the hat's brim line is cut away, so only the hair under the brim shows.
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
uniform float clip_margin = 0.012;
group_uniforms;

void fragment() {
	float t = clamp((UV2.x - clip_span.y) / (clip_span.x - clip_span.y), 0.0, 1.0);
	float line = mix(clip_heights.y, clip_heights.x, t) - clip_margin;
	if (clip_on > 0.5 && UV.y > line) {
		discard;
	}
	ALBEDO = hair_color * COLOR.rgb;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.4;
}
