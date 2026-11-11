shader_type spatial;
render_mode unshaded;
varying vec3 sand_pos;

void vertex() {
	sand_pos = VERTEX;
}

void fragment() {
	float edge = smoothstep(0.70, 0.98, length(sand_pos.xz / vec2(13.8, 22.0)));
	float ripples = sin(sand_pos.x * 5.0 + sand_pos.z * 8.0 + sin(sand_pos.z * 0.75) * 2.0);
	float grains = fract(sin(dot(floor(sand_pos.xz * 70.0), vec2(15.31, 83.74))) * 43219.4);
	float fade = 1.0 - smoothstep(0.35, 1.5, length(fwidth(sand_pos.xz * 70.0)));
	ALBEDO = mix(vec3(0.84, 0.67, 0.44), vec3(0.59, 0.45, 0.31), edge)
		+ vec3(0.028 * ripples + (grains - 0.5) * 0.075 * fade);
}
