shader_type spatial;
render_mode unshaded;
uniform vec4 concrete : source_color = vec4(0.15, 0.18, 0.27, 1.0);
uniform float building_seed = 0.0;
varying vec3 facade_position;

void vertex() {
	facade_position = VERTEX;
}

void fragment() {
	vec3 normal = abs(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
	vec2 wall = vec2(normal.x > normal.z ? facade_position.z : facade_position.x, facade_position.y);
	vec2 tile = wall * vec2(0.95, 0.68);
	vec2 cell = floor(tile);
	vec2 pane = abs(fract(tile) - 0.5);
	float lit = step(0.55, fract(sin(dot(cell, vec2(17.13, 61.71)) + building_seed) * 11439.35));
	float window = (1.0 - smoothstep(0.33, 0.37, pane.x))
		* (1.0 - smoothstep(0.25, 0.29, pane.y));
	float mullion = smoothstep(0.015, 0.04, pane.x);
	float band = smoothstep(0.43, 0.49, pane.y);
	vec3 glass = mix(vec3(0.033, 0.085, 0.15), vec3(0.85, 0.58, 0.28), lit);
	glass += vec3(0.06, 0.085, 0.11) * (0.5 - fract(tile.y));
	vec3 wall_color = concrete.rgb * (0.9 + 0.24 * band) * (normal.x > normal.z ? 0.72 : 1.0);
	ALBEDO = mix(wall_color, glass, window * mullion * (1.0 - normal.y));
}
