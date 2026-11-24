shader_type spatial;
render_mode cull_disabled;
void fragment() {
	float weave = sin(UV.x * 900.0) * sin(UV.y * 900.0);
	ALBEDO = vec3(0.045, 0.25, 0.215) + weave * 0.009;
	ROUGHNESS = 0.94;
}
