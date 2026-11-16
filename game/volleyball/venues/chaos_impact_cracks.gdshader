shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float opacity = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float fork = abs(sin(angle * 5.0 + sin(radius * 16.0) * 0.47));
	float line = 1.0 - smoothstep(0.018, 0.16, fork);
	float edge = 1.0 - smoothstep(0.55 + 0.12 * sin(angle * 7.0), 0.96, radius);
	float core = 1.0 - smoothstep(0.11, 0.36, radius);
	float rim = 1.0 - smoothstep(0.012, 0.037, abs(radius - 0.34 - sin(angle * 9.0) * 0.026));
	ALBEDO = mix(vec3(0.14, 0.052, 0.038), vec3(1.0, 0.47, 0.12), line * edge);
	ALPHA = clamp(max(core * 0.88, max(line * edge, rim * 0.7)), 0.0, 1.0) * opacity;
}
