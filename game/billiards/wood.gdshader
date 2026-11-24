shader_type spatial;
varying vec3 local_position;
void vertex() { local_position = VERTEX; }
void fragment() {
	float grain = sin(local_position.z * 140.0 + sin(local_position.x * 16.0) * 0.5);
	ALBEDO = vec3(0.022, 0.014, 0.010) + vec3(0.002, 0.0015, 0.001) * grain;
	ROUGHNESS = 0.28;
	SPECULAR = 0.42;
}
