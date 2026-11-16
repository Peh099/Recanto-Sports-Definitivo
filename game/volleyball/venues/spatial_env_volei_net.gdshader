shader_type spatial;
// Recanto Sports, volleyball net. Diamond mesh cut out by alpha scissor and a
// wobble wave that spreads from the hit point and decays (strength set by
// game/volleyball/venues/arena.gd). Forward+, 1 pass, no textures.
render_mode cull_disabled;

group_uniforms look;
uniform vec4 mesh_color : source_color = vec4(0.05, 0.05, 0.08, 1.0);
uniform vec2 span = vec2(9.4, 1.0); // net size in metres
uniform float cells_per_metre = 10.0;
uniform float thread = 0.09; // thread width as a fraction of a cell

group_uniforms wobble;
uniform float wobble = 0.0; // 0..1.9, decays in arena.gd
uniform vec2 hit = vec2(0.0, 0.5); // x in metres, y as 0..1 of the net height

void vertex() {
	// Bulge toward z around the hit point, as a damped travelling ripple.
	float dx = VERTEX.x - hit.x;
	float dy = (UV.y - (1.0 - hit.y)) * span.y;
	float d = length(vec2(dx, dy));
	float ripple = sin(d * 4.0 - TIME * 14.0) * exp(-d * 0.9);
	VERTEX.z += ripple * wobble * 0.09;
}

void fragment() {
	vec2 p = UV * span * cells_per_metre;
	float a = abs(fract(p.x + p.y) - 0.5);
	float b = abs(fract(p.x - p.y) - 0.5);
	float line_dist = min(a, b);
	ALBEDO = mesh_color.rgb;
	ROUGHNESS = 0.8;
	ALPHA = 1.0 - smoothstep(thread * 0.5, thread, line_dist);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
