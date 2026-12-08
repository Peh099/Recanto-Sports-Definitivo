// Water of the golf courses (lakes and the sea, game/golf/campo_golfe.gd):
// small moving ripples from the shared noise, a deeper tint looking down and
// the sky's sheen at grazing angles (the HDRI sky reflects in it).
//
// Recanto Sports golf (Claude Code with Pedro Campos). Target: Forward+,
// desktop; budget: 2 texture reads per pixel, alpha blended.
shader_type spatial;
render_mode blend_mix, specular_schlick_ggx, cull_back;

/** Shared tileable noise (campo_golfe.gd), scrolled for the ripples. */
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
/** Colour looking straight down, and at a grazing angle. */
uniform vec4 deep : source_color = vec4(0.14, 0.37, 0.45, 1.0);
uniform vec4 shallow : source_color = vec4(0.36, 0.66, 0.68, 1.0);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 a = world.xz * 0.045 + vec2(TIME * 0.015, TIME * 0.010);
	vec2 b = world.xz * 0.095 - vec2(TIME * 0.013, -TIME * 0.018);
	vec2 c = world.xz * 0.19 + vec2(-TIME * 0.022, TIME * 0.014);
	float h1 = texture(detail, a).r;
	float h2 = texture(detail, b).r;
	float h3 = texture(detail, c).r;
	float ripple = h1 * 0.50 + h2 * 0.32 + h3 * 0.18;

	vec3 n = normalize(vec3(
		(h1 - 0.5) * 0.32 + (h3 - 0.5) * 0.16,
		1.0,
		(h2 - 0.5) * 0.32 - (h3 - 0.5) * 0.14
	));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.2);
	float crest = smoothstep(0.68, 0.86, ripple);

	vec3 water_col = mix(shallow.rgb * 1.08, deep.rgb, 0.38 + 0.52 * facing);
	water_col *= (0.92 + 0.16 * ripple);
	// Bright sky reflection at grazing angles + soft sunlit wave sparkle.
	water_col = mix(water_col, vec3(0.74, 0.90, 0.96), fresnel * 0.48);
	water_col = mix(water_col, vec3(0.94, 0.98, 1.0), crest * 0.22);

	ALBEDO = water_col;
	ROUGHNESS = mix(0.05, 0.14, crest);
	METALLIC = 0.06;
	SPECULAR = 0.85;
	CLEARCOAT = 0.85;
	CLEARCOAT_ROUGHNESS = 0.06;
	ALPHA = mix(0.96, 0.84, facing);
}
