shader_type spatial;
render_mode specular_schlick_ggx;

// Tour dimpled urethane golf ball (388 evenly distributed spherical Fibonacci dimples
// via Keinert et al. 2015 O(1) inverse mapping) with high-gloss clearcoat and putting alignment mark.
uniform vec3 base_color : source_color = vec3(0.935, 0.935, 0.915);
uniform vec3 stripe_color : source_color = vec3(0.09, 0.22, 0.48);
uniform float dimple_count = 388.0;
uniform float dimple_radius = 0.070;

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

float madfrac(float a, float b) {
	return a * b - floor(a * b);
}

// Keinert et al. (2015) "Spherical Fibonacci Mapping" O(1) nearest Fibonacci point on the unit sphere.
vec3 nearest_fibonacci_point(vec3 p, float n) {
	const float PI_V = 3.14159265359;
	const float TAU_V = 6.28318530718;
	const float PHI = 1.61803398875;
	const float INV_PHI = 0.61803398875;
	const float SQRT5 = 2.23606797750;

	float phi = min(atan(p.y, p.x), PI_V);
	float cos_theta = p.z;

	float k = max(2.0, floor(log(n * PI_V * SQRT5 * max(1.0 - cos_theta * cos_theta, 1e-6)) / log(PHI + 1.0)));
	float fk = pow(PHI, k) / SQRT5;
	vec2 F = vec2(round(fk), round(fk * PHI));

	mat2 B = mat2(
		vec2(TAU_V * madfrac(F.x + 1.0, INV_PHI) - TAU_V * INV_PHI, -2.0 * F.x / n),
		vec2(TAU_V * madfrac(F.y + 1.0, INV_PHI) - TAU_V * INV_PHI, -2.0 * F.y / n)
	);
	mat2 invB = inverse(B);
	vec2 c = floor(invB * vec2(phi, cos_theta - (1.0 - 1.0 / n)));

	float d = 8.0;
	vec3 best_pt = vec3(0.0, 0.0, 1.0);
	for (int s = 0; s < 4; s++) {
		vec2 offset = vec2(float(s % 2), float(s / 2));
		float cos_t = dot(vec2(B[0].y, B[1].y), offset + c) + (1.0 - 1.0 / n);
		cos_t = clamp(cos_t, -1.0, 1.0) * 2.0 - cos_t;
		float i = floor(n * 0.5 - cos_t * n * 0.5);
		i = clamp(i, 0.0, n - 1.0);
		float ph = TAU_V * madfrac(i, INV_PHI);
		float ct = 1.0 - (2.0 * i + 1.0) / n;
		float st = sqrt(max(1.0 - ct * ct, 0.0));
		vec3 q = vec3(cos(ph) * st, sin(ph) * st, ct);
		vec3 diff = q - p;
		float dist2 = dot(diff, diff);
		if (dist2 < d) {
			d = dist2;
			best_pt = q;
		}
	}
	return best_pt;
}

void fragment() {
	vec3 p = normalize(v_obj_pos);
	float lod = 1.0 - smoothstep(0.006, 0.032, length(fwidth(p)));

	// Nearest spherical Fibonacci dimple center.
	vec3 center = nearest_fibonacci_point(p, dimple_count);
	vec3 delta = p - center;
	float dist = length(delta);
	float u = clamp(dist / dimple_radius, 0.0, 1.0);

	// Smooth concave spherical bowl profile with softly rounded rim (zero aliasing).
	// Depth peaks at u = 0 (center), reaches 0 smoothly at u = 1 (rim).
	float rim_mask = 1.0 - smoothstep(0.76, 1.0, u);
	float bowl_depth = (1.0 - u * u) * rim_mask;

	// Concave dimple normal: slope tilts INWARD toward the dimple center (along center - p).
	vec3 tangent_out = delta - p * dot(delta, p);
	float t_len = length(tangent_out);
	vec3 tangent_dir = (t_len > 0.0001) ? (tangent_out / t_len) : vec3(0.0);
	// Derivative of smooth bowl: peaks mid-wall (u ~ 0.65), zero at center and outside rim.
	float slope = 2.0 * u * smoothstep(1.0, 0.72, u) * smoothstep(0.0, 0.14, u);

	vec3 n_obj = normalize(p - tangent_dir * (slope * 0.44 * lod));
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n_obj, 0.0)).xyz);

	// Crisp anti-aliased tour golf ball putting alignment sidestamp along equator + subtle pole dot.
	float aa_y = max(fwidth(p.y), 0.003);
	float aa_x = max(fwidth(p.x), 0.003);
	float front_mask = smoothstep(0.60, 0.66, abs(p.z));
	float align_bar = (1.0 - smoothstep(0.016 - aa_y, 0.016 + aa_y, abs(p.y)))
		* (1.0 - smoothstep(0.28 - aa_x, 0.28 + aa_x, abs(p.x)))
		* front_mask;
	float align_flank = (1.0 - smoothstep(0.007 - aa_y, 0.007 + aa_y, abs(abs(p.y) - 0.040)))
		* (1.0 - smoothstep(0.20 - aa_x, 0.20 + aa_x, abs(p.x)))
		* front_mask;
	float pole_d = length(p - vec3(0.0, 1.0, 0.0));
	float aa_pole = max(fwidth(pole_d), 0.003);
	float pole_dot = 1.0 - smoothstep(0.050 - aa_pole, 0.050 + aa_pole, pole_d);
	float mark = clamp(max(align_bar, max(align_flank, pole_dot)), 0.0, 1.0);

	// Subtle cool ambient occlusion inside each dimple cup so dimples stay legible even in direct sun.
	float cup_ao = 1.0 - bowl_depth * 0.14 * lod;
	vec3 col = mix(base_color, stripe_color, mark * 0.85) * cup_ao;

	ALBEDO = col;
	ROUGHNESS = mix(0.18, 0.25, bowl_depth * lod);
	SPECULAR = 0.58;
	CLEARCOAT = 0.88;
	CLEARCOAT_ROUGHNESS = 0.08;
}
