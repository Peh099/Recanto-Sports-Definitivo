shader_type spatial;
render_mode cull_disabled;

void fragment() {
	// Crisp tournament baize weave with subtle ambient shading along the cushions.
	float weave = sin(UV.x * 1400.0) * sin(UV.y * 1400.0);
	float aa = 1.0 - smoothstep(0.25, 2.0, max(length(dFdx(UV) * 1400.0), length(dFdy(UV) * 1400.0)));
	float nap = sin(UV.x * 65.0 + sin(UV.y * 28.0) * 0.6) * 0.5 + 0.5;
	float edge_x = smoothstep(0.58, 0.71, abs(UV.x));
	float edge_z = smoothstep(1.26, 1.42, abs(UV.y));
	float cushion_ao = 1.0 - max(edge_x, edge_z) * 0.14;
	vec3 base_felt = vec3(0.072, 0.365, 0.145);
	ALBEDO = (base_felt + vec3(0.003, 0.010, 0.004) * nap + weave * aa * 0.005) * cushion_ao;
	ROUGHNESS = 0.88;
	SPECULAR = 0.18;
}
