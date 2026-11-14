// spatial_chibi_hair — sculpted-volume hair of the chibi athlete.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md, Etapa 4.
//
// Target: Forward+ desktop (Windows). Budget: no textures, ~12 ALU ops.
//
// UV2.y holds how high each point sits above the skull (0 deep between curls,
// 1 at the curl tops), written by tools/blender/build_atleta_chibi.py. Darkening
// the deep parts gives each curl its own volume without baked lighting, so the
// hair color stays a single uniform.
shader_type spatial;

group_uniforms hair;
uniform vec3 hair_color : source_color = vec3(0.09, 0.07, 0.06);
// Brightness of the deepest gaps relative to the curl tops.
uniform float cavity_dark : hint_range(0.0, 1.0) = 0.42;
uniform float cavity_curve : hint_range(0.3, 3.0) = 0.8;
uniform float sheen : hint_range(0.0, 1.0) = 0.35;
group_uniforms;

void fragment() {
	float height = pow(clamp(UV2.y, 0.0, 1.0), cavity_curve);
	ALBEDO = hair_color * mix(cavity_dark, 1.15, height);
	ROUGHNESS = mix(0.8, 0.55, height);
	SPECULAR = 0.25 + sheen * 0.3 * height;
}
