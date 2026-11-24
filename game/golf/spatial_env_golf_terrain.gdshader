// Ground of the golf courses (game/golf/campo_golfe.gd). The vertex colour is
// the ground's tint (sRGB) and the rest of the vertex data says how much of
// each surface is there, smoothly between vertices, so cuts and hazards blend
// instead of stepping along the mesh:
//   UV.x  fine   — 1 on the green, less on the fringe, fairway and tee, 0 rough
//   UV.y  sand   — bunkers
//   UV2.x mud    — mud puddles and lake beds
//   COLOR.a wild — past the rough (forest ground mixed into the grass)
// Real CC0 photo textures (game/golf/texturas/, Poly Haven) give the detail.
// Each is read at two scales blended by a broad noise, so it does not tile.
//
// Recanto Sports golf (Claude Code with Pedro Campos). Target: Forward+,
// desktop (RTX 3050 laptop measured; Intel UHD as the floor). Budget: 15
// texture reads per pixel, no branches (weights and mix()).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

group_uniforms noise;
/** Shared tileable noise (campo_golfe.gd) that breaks up texture tiling. */
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
group_uniforms grass;
uniform sampler2D grass_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms ground;
uniform sampler2D ground_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms sand;
uniform sampler2D sand_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms mud;
uniform sampler2D mud_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms look;
/** Overall brightness of the ground under the HDRI sky. */
uniform float brightness = 0.82;
/** How much of the photos' own colour shows (0: only the tint's hue). */
uniform float photo_hue = 0.3;
group_uniforms;

// Texture scales (repeats per meter): long grass, short grass, forest
// ground, sand, mud.
const float ROUGH_SCALE = 0.42;
const float FINE_SCALE = 1.4;
const float WILD_SCALE = 0.18;
const float SAND_SCALE = 0.28;
const float MUD_SCALE = 0.3;
// The second, larger read of each texture (breaks the tiling).
const float FAR_SCALE = 0.23;
const vec2 FAR_OFFSET = vec2(0.37, 0.11);
// Mip level that averages a 1K texture to one colour.
const float AVERAGE_MIP = 10.0;

varying vec3 world;
varying float fine;
varying float sand;
varying float mud;
varying float wild;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	fine = UV.x;
	sand = UV.y;
	mud = UV2.x;
	wild = COLOR.a;
}

vec3 to_linear(vec3 c) {
	return pow(c, vec3(2.2));
}

// A texture's grain around its own average (1.0 = average).
vec3 grain_of(sampler2D tex, vec2 uv, float far) {
	vec3 c = mix(texture(tex, uv).rgb, texture(tex, uv * FAR_SCALE + FAR_OFFSET).rgb, far);
	return c / max(textureLod(tex, vec2(0.5), AVERAGE_MIP).rgb, vec3(0.04));
}

vec3 normal_of(sampler2D tex, vec2 uv, float far) {
	return mix(texture(tex, uv).rgb, texture(tex, uv * FAR_SCALE + FAR_OFFSET).rgb, far);
}

void fragment() {
	float broad = texture(detail, world.xz * 0.012).r;
	float far = smoothstep(0.35, 0.65, broad);
	vec2 uv = world.xz;
	// Grass: the long cut, the short cut, blended by how fine it is here; the
	// short cut is also calmer (closer to its average).
	vec3 long_grass = grain_of(grass_color, uv * ROUGH_SCALE, far);
	vec3 short_grass = mix(vec3(1.0), grain_of(grass_color, uv * FINE_SCALE, far), 0.35);
	vec3 grain = mix(long_grass, short_grass, fine);
	vec3 nmap = mix(normal_of(grass_normal, uv * ROUGH_SCALE, far), normal_of(grass_normal, uv * FINE_SCALE, far), fine);
	float depth = mix(0.9, 0.25, fine);
	// Forest ground showing through past the rough.
	float patches = wild * smoothstep(0.3, 0.75, texture(detail, world.xz * 0.07).r) * 0.6;
	grain = mix(grain, grain_of(ground_color, uv * WILD_SCALE, far), patches);
	nmap = mix(nmap, normal_of(ground_normal, uv * WILD_SCALE, far), patches);
	// Sand and mud over everything else.
	grain = mix(grain, mix(vec3(1.0), grain_of(sand_color, uv * SAND_SCALE, far), 0.7), sand);
	nmap = mix(nmap, normal_of(sand_normal, uv * SAND_SCALE, far), sand);
	grain = mix(grain, grain_of(mud_color, uv * MUD_SCALE, far), mud);
	nmap = mix(nmap, normal_of(mud_normal, uv * MUD_SCALE, far), mud);
	depth = mix(depth, 0.9, max(sand, mud));
	// The photos lean yellow-green: the tint keeps the hue, the photo gives the
	// light and shade.
	float light = dot(grain, vec3(0.3333));
	ALBEDO = clamp(to_linear(COLOR.rgb) * mix(vec3(light), grain, photo_hue) * brightness, 0.0, 1.0);
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = depth;
	ROUGHNESS = mix(mix(0.92, 0.78, fine), 0.4, mud);
	SPECULAR = 0.3;
}
