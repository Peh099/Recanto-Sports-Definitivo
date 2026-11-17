// spatial_item_panels — clothing and sneakers in color panels.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md.
//
// Target: Forward+ desktop (Windows). Budget: no textures, ~15 ALU ops.
//
// The pieces built by tools/blender/build_roupas.py carry, per vertex, how
// much they belong to each panel as a smooth ramp across its edge: R = the
// second color's panels (ribbing, soles, stripes), G = the third color's
// (zippers, overlays), B = shading (seams, quilting, stitching). Splitting at
// the ramp's middle draws every panel edge as a clean line wherever it falls
// on the triangles (a material per triangle would leave jagged edges).
shader_type spatial;
render_mode cull_disabled;

// The ramp's middle: where a panel edge is drawn.
const float EDGE = 0.5;
// Roughness of plain fabric (ribbing, soles) and of the glossiest third-color panels.
const float FABRIC_ROUGHNESS = 0.6;
const float GLOSS_ROUGHNESS = 0.2;
// How metallic fully glossy third-color panels get (zipper pulls).
const float GLOSS_METALLIC = 0.6;
const float SPECULAR_LEVEL = 0.5;

group_uniforms colors;
uniform vec3 color_a : source_color = vec3(0.1);
uniform vec3 color_b : source_color = vec3(0.9);
uniform vec3 color_c : source_color = vec3(0.6);
group_uniforms finish;
// Fabric roughness (lower for satin, e.g. the puffer's shell) and how glossy
// the third color's panels are (metal zippers, patent overlays).
uniform float roughness_a : hint_range(0.0, 1.0) = 0.62;
uniform float gloss_c : hint_range(0.0, 1.0) = 0.0;
// Width of the anti-aliased edge, in ramp units.
uniform float edge_soft : hint_range(0.001, 0.2) = 0.04;
group_uniforms;

void fragment() {
	float b = smoothstep(EDGE - edge_soft, EDGE + edge_soft, COLOR.r);
	float c = smoothstep(EDGE - edge_soft, EDGE + edge_soft, COLOR.g);
	vec3 albedo = mix(mix(color_a, color_b, b), color_c, c);
	ALBEDO = albedo * COLOR.b;
	ROUGHNESS = mix(mix(roughness_a, FABRIC_ROUGHNESS, b), mix(FABRIC_ROUGHNESS, GLOSS_ROUGHNESS, gloss_c), c);
	METALLIC = c * gloss_c * GLOSS_METALLIC;
	SPECULAR = SPECULAR_LEVEL;
}
