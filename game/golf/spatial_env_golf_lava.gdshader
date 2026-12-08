shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv1 = world.xz * 0.038 + vec2(TIME * 0.014, -TIME * 0.009);
	vec2 uv2 = world.xz * 0.085 - vec2(TIME * 0.011, TIME * 0.016);
	float n1 = texture(detail, uv1).r;
	float n2 = texture(detail, uv2).r;
	float flow = n1 * 0.62 + n2 * 0.38;

	// Molten magma veins glowing bright yellow-orange between dark cooled basalt crust plates.
	float magma = smoothstep(0.36, 0.72, flow);
	float hot_core = smoothstep(0.62, 0.86, flow);
	float pulse = 0.88 + 0.12 * sin(TIME * 2.4 + world.x * 0.18 + world.z * 0.14);

	vec3 crust = vec3(0.10, 0.06, 0.05);
	vec3 orange = vec3(1.0, 0.28, 0.03);
	vec3 yellow = vec3(1.0, 0.82, 0.20);

	vec3 col = mix(crust, orange, magma);
	col = mix(col, yellow, hot_core);

	ALBEDO = col;
	ROUGHNESS = mix(0.88, 0.25, magma);
	SPECULAR = 0.35;
	EMISSION = mix(vec3(0.0), orange * 2.1 + yellow * (hot_core * 1.6), magma) * pulse;
}
