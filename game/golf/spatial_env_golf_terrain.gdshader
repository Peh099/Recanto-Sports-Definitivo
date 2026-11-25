// Ground of the golf courses (game/golf/campo_golfe.gd). The vertex colour is
// the ground's tint (sRGB) and the rest of the vertex data says how much of
// each surface is there, smoothly between vertices, so cuts and hazards blend
// instead of stepping along the mesh:
//   UV.x  fine   — 1 on the green, less on the fringe, fairway and tee, 0 rough
//   UV.y  sand   — bunkers
//   UV2.x mud    — mud puddles and lake beds
//   COLOR.a wild — past the rough (forest ground mixed into the grass)
// The detail is procedural: the shared tileable noise read at a few scales
// gives each surface its grain and the short cut its mowing stripes; no image
// files.
//
// Recanto Sports golf (Claude Code with Pedro Campos). Target: Forward+,
// desktop (RTX 3050 laptop measured; Intel UHD as the floor). Budget: 4
// texture reads per pixel, no branches (weights and mix()).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

group_uniforms noise;
/** Shared tileable noise (campo_golfe.gd) that gives the grain. */
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
group_uniforms look;
/** Overall brightness of the ground. */
uniform float brightness = 0.9;
/** How strong the grain is on the long grass (the short cut is calmer). */
uniform float grain_strength = 0.28;
/** How much broad patches lighten and darken the turf. */
uniform float patch_strength = 0.18;
/** Brightness difference between two mowing stripes on the short cut. */
uniform float stripe_strength = 0.06;
group_uniforms;

// Noise scales (repeats per meter): broad patches, grass grain, forest
// patches, sand/mud grain.
const float BROAD_SCALE = 0.012;
const float GRASS_SCALE = 0.9;
const float WILD_SCALE = 0.07;
const float SAND_SCALE = 2.3;
const vec2 SAND_OFFSET = vec2(0.37, 0.11);
// Width of one mowing stripe pair (repeats per meter: 1 / 8 m).
const float STRIPE_SCALE = 0.125;
// The short cut keeps this share of the long grass's grain.
const float FINE_CALM = 0.35;
// Forest ground colour (multiplies the tint) and how much of it shows.
const vec3 FOREST_TINT = vec3(0.78, 0.7, 0.55);
const float FOREST_SHARE = 0.6;
// Grain strength of sand and of mud.
const float SAND_GRAIN = 0.16;
const float MUD_GRAIN = 0.3;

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

// The vertex colour is sRGB. Compatibility (OpenGL) already hands it to the
// shader in linear: converting again there made the ground dark and
// oversaturated.
vec3 to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return pow(c, vec3(2.2));
#endif
}

void fragment() {
	float broad = texture(detail, world.xz * BROAD_SCALE).r;
	float grain = texture(detail, world.xz * GRASS_SCALE).r;
	// Grass: a shade around 1.0 from the grain and the broad patches; the
	// short cut is calmer and gets mowing stripes (a square wave in x).
	float strength = mix(grain_strength, grain_strength * FINE_CALM, fine);
	float shade = 1.0 + (grain - 0.5) * strength + (broad - 0.5) * patch_strength;
	float stripe = (step(0.5, fract(world.x * STRIPE_SCALE)) - 0.5) * stripe_strength;
	shade += stripe * fine;
	// Forest ground showing through past the rough: browner patches.
	float patches = wild * smoothstep(0.3, 0.75, texture(detail, world.xz * WILD_SCALE).r) * FOREST_SHARE;
	vec3 tint = mix(vec3(1.0), FOREST_TINT, patches);
	// Sand and mud: their own finer grain over everything else.
	float fine_grain = texture(detail, world.xz * SAND_SCALE + SAND_OFFSET).r;
	shade = mix(shade, 1.0 + (fine_grain - 0.5) * SAND_GRAIN, sand);
	shade = mix(shade, 1.0 + (fine_grain - 0.5) * MUD_GRAIN, mud);
	ALBEDO = clamp(to_linear(COLOR.rgb) * tint * shade * brightness, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.92, 0.78, fine), 0.4, mud);
	SPECULAR = 0.3;
}
