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
	vec2 a = world.xz * 0.05 + vec2(TIME * 0.012, TIME * 0.008);
	vec2 b = world.xz * 0.11 - vec2(TIME * 0.01, -TIME * 0.015);
	float h1 = texture(detail, a).r;
	float h2 = texture(detail, b).r;
	float ripple = h1 * 0.6 + h2 * 0.4;
	vec3 n = normalize(vec3((h1 - 0.5) * 0.35, 1.0, (h2 - 0.5) * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(shallow.rgb, deep.rgb, 0.55 + 0.35 * facing) * (0.92 + 0.16 * ripple);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = mix(0.95, 0.82, facing);
}
