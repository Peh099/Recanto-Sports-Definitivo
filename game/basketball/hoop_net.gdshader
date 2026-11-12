shader_type spatial;
render_mode world_vertex_coords;

uniform vec3 rim_center;
uniform float net_depth;
uniform vec3 ball_offset;
uniform vec2 swing_direction = vec2(1.0, 0.0);
uniform float reaction_time = -1.0;
uniform vec4 cord_color : source_color = vec4(0.933, 0.910, 0.855, 1.0);

void vertex() {
	if (reaction_time >= 0.0) {
		vec3 point = VERTEX - rim_center;
		float depth = clamp((-point.y - 0.020) / (net_depth - 0.020), 0.0, 1.0);
		float ball_depth = -ball_offset.y;
		float distance_to_ball = (point.y - ball_offset.y) / 0.15;
		float contact = exp(-distance_to_ball * distance_to_ball);
		contact *= smoothstep(-0.08, 0.04, ball_depth);
		contact *= 1.0 - smoothstep(net_depth, net_depth + 0.25, ball_depth);
		vec2 radial = normalize(point.xz);
		float sway = sin(reaction_time * 19.0) * exp(-reaction_time * 4.8);
		VERTEX.xz += depth * (radial * contact * 0.065
			+ clamp(ball_offset.xz, vec2(-0.14), vec2(0.14)) * contact * 0.60
			+ swing_direction * sway * 0.115);
		VERTEX.y -= depth * contact * 0.055;
	}
}

void fragment() {
	ALBEDO = cord_color.rgb;
	ROUGHNESS = 0.92;
}
