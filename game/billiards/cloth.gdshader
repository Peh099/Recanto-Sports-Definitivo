shader_type spatial;
render_mode cull_disabled;
void fragment() {
	float weave = sin(UV.x * 1450.0) * sin(UV.y * 1450.0);
	weave *= 1.0 - smoothstep(0.2, 2.0, max(length(dFdx(UV) * 1450.0), length(dFdy(UV) * 1450.0)));
	ALBEDO = vec3(0.075, 0.34, 0.125) + weave * 0.004;
	ROUGHNESS = 0.92;
}
