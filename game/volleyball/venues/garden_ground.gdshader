shader_type spatial;
varying vec2 turf_position;

void vertex() {
	turf_position = VERTEX.xz;
}

void fragment() {
	vec2 p = turf_position;
	float variation = 0.45 + 0.20 * sin(p.x * 0.76 + sin(p.y * 0.95))
		+ 0.18 * cos(p.y * 0.82 - p.x * 0.38);
	float stems = sin(p.x * 63.0 + sin(p.y * 31.0)) * cos(p.y * 47.0);
	float fade = 1.0 - smoothstep(0.35, 2.0, length(fwidth(p * 55.0)));
	vec3 grass = mix(vec3(0.12, 0.21, 0.063), vec3(0.32, 0.44, 0.14), variation);
	ALBEDO = grass * (1.0 + 0.15 * stems * fade);
	ROUGHNESS = 0.94;
}
