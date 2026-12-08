// Ground of the golf courses (game/golf/campo_golfe.gd). The vertex colour is
// the ground's tint (sRGB) and the rest of the vertex data says how much of
// each surface is there, smoothly between vertices, so cuts and hazards blend
// instead of stepping along the mesh:
//   UV.x  fine   — 1 on the green, less on the fringe, fairway and tee, 0 rough
//   UV.y  sand   — bunkers
//   UV2.x mud    — mud puddles and lake beds
//   UV2.y paving — the city's sidewalks (square slabs with joints)
//   COLOR.a wild — past the rough (forest ground mixed into the grass)
// The detail is procedural: the shared tileable noise read at a few scales
// gives each surface its grain and the short cut its mowing stripes; no image
// files. Each surface reads apart: cross mowing on the green, rake lines in
// the sand, slab joints on the sidewalks, grain on the rough.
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
uniform float grain_strength = 0.4;
/** How much broad patches lighten and darken the turf. */
uniform float patch_strength = 0.18;
/** Brightness difference of the green's cross mowing (the fairway's
 *  stripes come from its two tints along the hole). */
uniform float stripe_strength = 0.13;
/** How much the rake lines darken the sand. */
uniform float rake_strength = 0.16;
/** How much the joints between sidewalk slabs darken them. */
uniform float joint_strength = 0.3;
group_uniforms;

// Noise scales (repeats per meter): broad patches, grass grain, forest
// patches, sand/mud grain.
const float BROAD_SCALE = 0.012;
const float GRASS_SCALE = 0.9;
const float WILD_SCALE = 0.07;
const float SAND_SCALE = 2.3;
const vec2 SAND_OFFSET = vec2(0.37, 0.11);
// The green's cross mowing: stripe pairs per meter along both diagonals.
const float STRIPE_SCALE = 0.16;
// Where the short cut counts as the green (its fine cut is 1).
const vec2 GREEN_FINE = vec2(0.85, 1.0);
// Rake lines in the sand: across (per meter) and how the broad patches
// bend them.
const float RAKE_SCALE = 3.0;
const float RAKE_BEND = 8.0;
// Sidewalk slabs (m) and the share of a slab the joint takes.
const float SLAB = 1.4;
const float JOINT = 0.08;
// The short cut keeps this share of the long grass's grain.
const float FINE_CALM = 0.35;
// Forest ground colour (multiplies the tint) and how much of it shows.
const vec3 FOREST_TINT = vec3(0.78, 0.7, 0.55);
const float FOREST_SHARE = 0.6;
// Grain strength of sand and of mud.
const float SAND_GRAIN = 0.16;
const float MUD_GRAIN = 0.3;

varying vec3 world;
varying vec3 world_n;
varying float fine;
varying float sand;
varying float mud;
varying float wild;
varying float paving;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	fine = UV.x;
	sand = UV.y;
	mud = UV2.x;
	wild = COLOR.a;
	paving = UV2.y;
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
	float fine_grain = texture(detail, world.xz * SAND_SCALE + SAND_OFFSET).r;

	// Grass: velvety turf variation with subtle emerald/golden micro-patch warmth.
	float strength = mix(grain_strength, grain_strength * FINE_CALM, fine);
	float shade = 1.0 + (grain - 0.5) * strength + (broad - 0.5) * (patch_strength * 1.15);

	// Fairway mowed bands + green diamond cross-cut mowing stripes.
	float green = smoothstep(GREEN_FINE.x, GREEN_FINE.y, fine);
	float fairway = smoothstep(0.25, 0.60, fine) * (1.0 - green);
	float fw_band = sin((world.z * 0.42 + world.x * 0.14)) * 0.5;
	shade += fw_band * 0.055 * fairway;

	float cross_a = smoothstep(0.45, 0.55, fract((world.x + world.z) * STRIPE_SCALE)) - 0.5;
	float cross_b = smoothstep(0.45, 0.55, fract((world.x - world.z) * STRIPE_SCALE)) - 0.5;
	shade += (cross_a + cross_b * 0.55) * (stripe_strength * 1.15) * green;

	// Subtle lush warm-to-cool grass hue shift across broad terrain patches.
	vec3 turf_shift = mix(vec3(0.95, 1.02, 0.96), vec3(1.06, 1.01, 0.90), broad);
	float patches = wild * smoothstep(0.3, 0.75, texture(detail, world.xz * WILD_SCALE).r) * FOREST_SHARE;
	vec3 tint = mix(turf_shift, FOREST_TINT, patches);
	tint = mix(tint, vec3(1.0), clamp(sand + mud + paving, 0.0, 1.0));

	// Sand rake ridges (both shading and subtle normal tilt so sunlight catches bunker grooves).
	float rake_phase = world.x * RAKE_SCALE + world.z * RAKE_SCALE * 0.3 + broad * RAKE_BEND;
	float rake = 0.5 + 0.5 * sin(rake_phase);
	float rake_slope = cos(rake_phase);
	shade = mix(shade, (1.0 + (fine_grain - 0.5) * SAND_GRAIN) * (1.0 - rake_strength * 1.15 * rake), sand);
	shade = mix(shade, 0.88 + (fine_grain - 0.5) * MUD_GRAIN, mud);

	// Sidewalk slabs: crisp chamfered concrete joints with subtle slab tone variation.
	vec2 slab_id = floor(world.xz / SLAB);
	vec2 slab = fract(world.xz / SLAB);
	float slab_var = 0.95 + 0.10 * fract(sin(dot(slab_id, vec2(12.9898, 78.233))) * 43758.5453);
	float joint_x = smoothstep(1.0 - JOINT, 1.0 - JOINT * 0.35, slab.x) + (1.0 - smoothstep(0.0, JOINT * 0.4, slab.x));
	float joint_y = smoothstep(1.0 - JOINT, 1.0 - JOINT * 0.35, slab.y) + (1.0 - smoothstep(0.0, JOINT * 0.4, slab.y));
	float joint = clamp(max(joint_x, joint_y), 0.0, 1.0);
	shade = mix(shade, shade * slab_var * (1.0 - joint * joint_strength * 1.1), paving);

	// Subtle procedural normal micro-detail (bunker rake ripples + grass grain + concrete joints).
	vec3 n_world = vec3(
		rake_slope * 0.14 * sand + (grain - 0.5) * 0.09 * (1.0 - fine * 0.5) * (1.0 - paving),
		1.0,
		rake_slope * 0.05 * sand + (fine_grain - 0.5) * 0.09 * (1.0 - fine * 0.5) * (1.0 - paving)
	);
	vec3 n_view = normalize((VIEW_MATRIX * vec4(normalize(n_world), 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, n_view, clamp(sand * 0.85 + (1.0 - paving) * 0.35, 0.0, 0.85)));

	// Soft velvety sunlit grass sheen at grazing angles on manicured turf.
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float turf_sheen = pow(1.0 - ndotv, 3.0) * (1.0 - clamp(sand + mud + paving, 0.0, 1.0)) * (0.35 + 0.65 * fine);

	vec3 base_col = to_linear(COLOR.rgb) * tint * shade * (brightness * 1.04);
	base_col += vec3(0.06, 0.08, 0.02) * turf_sheen;

	// Steep mountain slopes & cliff walls: expose layered rock striations and
	// deeper ridge shading so every steep incline around the player stands out clearly.
	float steep = smoothstep(0.90, 0.70, clamp(world_n.y, 0.0, 1.0)) * (1.0 - green * 0.85) * (1.0 - paving);
	float strata = 0.76 + 0.24 * sin(world.y * 1.15 + broad * 5.0 + fine_grain * 1.2);
	vec3 cliff_rock = mix(vec3(0.10, 0.095, 0.088), vec3(0.22, 0.19, 0.155), broad) * strata;
	base_col = mix(base_col, cliff_rock, steep * 0.74);
	// Subtle topographic elevation contour band on steeper climbs so inclines read immediately.
	float contour = smoothstep(0.08, 0.0, abs(fract(world.y * 0.25) - 0.5)) * smoothstep(0.95, 0.82, clamp(world_n.y, 0.0, 1.0)) * (1.0 - green);
	base_col *= (1.0 - contour * 0.14);

	ALBEDO = clamp(base_col, 0.0, 1.0);
	float turf_rough = mix(0.92, 0.72, fine);
	ROUGHNESS = mix(mix(mix(mix(turf_rough, 0.88, sand), 0.76, paving), 0.22, mud), 0.94, steep);
	SPECULAR = mix(mix(mix(0.30, 0.42, paving), 0.68, mud), 0.18, steep);
}
