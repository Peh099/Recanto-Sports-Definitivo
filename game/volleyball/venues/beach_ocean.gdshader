shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 shore_pos;

void vertex() {
	shore_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = shore_pos;
	float shore = length(p / vec2(13.8, 22.0));
	float wave = sin(p.x * 0.46 + p.y * 0.75 - TIME * 1.45)
		+ 0.45 * sin(p.x * 0.88 - p.y * 1.28 + TIME * 1.8);
	float shallows = 1.0 - smoothstep(1.02, 1.52, shore);
	vec3 color = mix(vec3(0.026, 0.21, 0.38), vec3(0.08, 0.58, 0.61), shallows);
	color += (0.036 * wave + 0.027) * vec3(1.0, 0.9, 0.72);
	float foam = 1.0 - smoothstep(0.009, 0.033, abs(shore - 1.045 - wave * 0.022));
	color = mix(color, vec3(0.79, 0.94, 0.86), foam * 0.86);
	float path = exp(-abs(p.x + p.y * 0.36) * 0.18) * smoothstep(0.72, 1.25, wave);
	ALBEDO = color + vec3(0.25, 0.13, 0.06) * path * (1.0 - shallows);
}
