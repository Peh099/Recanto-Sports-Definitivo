shader_type spatial;
render_mode unshaded;
varying vec2 ice_pos;

void vertex() {
	ice_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = ice_pos;
	float fractures = abs(sin(p.x * 9.4 + sin(p.y * 6.1) * 0.9));
	float cracks = 1.0 - smoothstep(0.015, 0.10, fractures);
	float frost = 0.5 + 0.5 * cos(p.y * 6.5 - p.x * 3.0);
	ALBEDO = mix(vec3(0.18, 0.51, 0.74), vec3(0.78, 0.95, 1.0), clamp(frost * 0.42 + cracks * 0.75, 0.0, 1.0));
}