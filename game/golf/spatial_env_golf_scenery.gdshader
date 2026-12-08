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
varying vec3 world_pos;
varying float local_y;

void vertex() {
	// Alpha 0: the instance colour tints this part; alpha 1: its own colour.
	tint = mix(INSTANCE_CUSTOM.rgb, vec3(1.0), COLOR.a);
	glass = UV.x;
	local_y = VERTEX.y;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float win_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	// The instance tint is sRGB everywhere; the vertex colour is too, except
	// on Compatibility (OpenGL), which hands it over already in linear.
	vec3 own = clamp(COLOR.rgb, 0.0, 1.0);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	own = pow(own, vec3(GAMMA));
#endif
	vec3 base = own * pow(clamp(tint, 0.0, 1.0), vec3(GAMMA));

	// Subtle height gradient gives towers, houses and foliage richer depth and grounding.
	float height_lift = mix(0.86, 1.06, smoothstep(0.0, 14.0, local_y));
	base *= mix(height_lift, 1.0, self_light);

	// Architectural skyscraper glass: per-window interior/sky tint variation + gleaming reflections.
	vec3 win_cell = floor(world_pos / vec3(2.8, 3.2, 2.8));
	float w_rnd = win_hash(win_cell);
	vec3 sky_glass = mix(vec3(0.24, 0.42, 0.62), vec3(0.55, 0.72, 0.84), w_rnd);
	float warm_office = smoothstep(0.72, 0.95, w_rnd);
	vec3 glass_albedo = mix(base * 0.55 + sky_glass * 0.45, vec3(0.95, 0.84, 0.62), warm_office * 0.35);

	ALBEDO = mix(base, glass_albedo, glass);
	ROUGHNESS = mix(PLAIN_ROUGHNESS, 0.07, glass);
	METALLIC = mix(0.0, 0.62, glass);
	SPECULAR = mix(PLAIN_SPECULAR, 0.85, glass);
	CLEARCOAT = glass * 0.85;
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = base * self_light + vec3(0.42, 0.35, 0.22) * (warm_office * glass * 0.18);
}
