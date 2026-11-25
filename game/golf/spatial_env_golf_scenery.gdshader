// Scenery around the golf holes (game/golf/cenario_golfe.gd): houses,
// buildings, trees, boats, kites, birds and clouds, drawn as MultiMeshes of
// a few prototype meshes. The vertex colour is the part's colour (sRGB); its
// alpha says how much it keeps its own colour against the instance's (MultiMesh custom data:
// alpha 0 is tinted), so walls and leaves vary per instance while roofs, windows and
// trunks keep theirs. UV.x marks glass (smooth and shinier). No image files.
//
// Recanto Sports golf (Claude Code with Pedro Campos). Target: Forward+,
// desktop (RTX 3050 laptop measured; Intel UHD as the floor). Budget: no
// texture reads, no branches.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

group_uniforms look;
/** Light of its own, as a share of the colour (clouds: so their undersides stay bright). */
uniform float self_light : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

// Roughness and specular of plain surfaces (walls, leaves) and of glass.
const float PLAIN_ROUGHNESS = 0.86;
const float GLASS_ROUGHNESS = 0.12;
const float PLAIN_SPECULAR = 0.3;
const float GLASS_SPECULAR = 0.75;
// sRGB to linear (the vertex and instance colours are sRGB).
const float GAMMA = 2.2;

varying vec3 tint;
varying float glass;

void vertex() {
	// Alpha 0: the instance colour tints this part; alpha 1: its own colour.
	tint = mix(INSTANCE_CUSTOM.rgb, vec3(1.0), COLOR.a);
	glass = UV.x;
}

void fragment() {
	// The instance tint is sRGB everywhere; the vertex colour is too, except
	// on Compatibility (OpenGL), which hands it over already in linear.
	vec3 own = clamp(COLOR.rgb, 0.0, 1.0);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	own = pow(own, vec3(GAMMA));
#endif
	vec3 base = own * pow(clamp(tint, 0.0, 1.0), vec3(GAMMA));
	ALBEDO = base;
	ROUGHNESS = mix(PLAIN_ROUGHNESS, GLASS_ROUGHNESS, glass);
	SPECULAR = mix(PLAIN_SPECULAR, GLASS_SPECULAR, glass);
	EMISSION = base * self_light;
}
