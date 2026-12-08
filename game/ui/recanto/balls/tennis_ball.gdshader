shader_type spatial;
render_mode specular_schlick_ggx;

// Official optic-yellow woven felt tennis ball with exact saddle-shaped white rubber seam,
// fuzzy Fresnel fiber rim halo, and optional shot-type energy tint/glow uniforms for gameplay.
uniform vec3 felt_color : source_color = vec3(0.75, 0.88, 0.09);
uniform vec3 felt_deep : source_color = vec3(0.55, 0.69, 0.05);
uniform vec3 seam_color : source_color = vec3(0.95, 0.95, 0.91);
uniform vec3 shot_tint : source_color = vec3(0.75, 0.88, 0.09);
uniform float shot_tint_strength : hint_range(0.0, 1.0) = 0.0;
uniform float shot_glow : hint_range(0.0, 3.0) = 0.0;

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

// Multi-octave fuzzy wool/nylon felt fiber texture.
float felt_fibers(vec3 p) {
	float f1 = noise3(p * 34.0);
	float f2 = noise3(p * 78.0 + vec3(11.3, 4.7, 19.1));
	float f3 = noise3(p * 150.0 + vec3(23.1, 7.2, 5.4));
	return f1 * 0.45 + f2 * 0.35 + f3 * 0.20;
}

void fragment() {
	vec3 p = normalize(v_obj_pos);
	float lod = 1.0 - smoothstep(0.004, 0.025, length(fwidth(p)));

	// Exact tennis-ball saddle curve on the unit sphere:
	// f(p) = (p.x^2 - p.y^2) - 0.30 * p.z  (two interlocking peanut lobes peaking near +/- 60 deg).
	const float K = 0.30;
	float f = (p.x * p.x - p.y * p.y) - K * p.z;
	vec3 g = vec3(2.0 * p.x, -2.0 * p.y, -K);
	vec3 gt = g - p * dot(g, p);
	float g_len = max(length(gt), 0.001);
	float d_seam = abs(f) / g_len; // uniform geodesic distance in radians
	vec3 seam_dir = (gt / g_len) * ((f >= 0.0) ? 1.0 : -1.0);

	float aa = max(fwidth(d_seam), 0.0025);
	const float SEAM_HALF = 0.044;
	float seam_mask = 1.0 - smoothstep(SEAM_HALF - aa, SEAM_HALF + aa, d_seam);

	// Recessed bevel along the edge where fuzzy felt meets the smooth white rubber seam.
	float lip_t = clamp((d_seam - SEAM_HALF) / 0.032, 0.0, 1.0);
	float lip_h = smoothstep(0.0, 1.0, lip_t);
	float d_lip = (lip_t > 0.0 && lip_t < 1.0) ? (6.0 * lip_t * (1.0 - lip_t) / 0.032) : 0.0;

	// Felt fiber height & normal perturbation.
	vec3 ref_axis = (abs(p.y) < 0.9) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t1 = normalize(cross(ref_axis, p));
	vec3 t2 = cross(p, t1);

	float fibers = 0.5;
	vec3 fiber_grad = vec3(0.0);
	if (lod > 0.01) {
		float eps = 0.004;
		fibers = felt_fibers(p);
		float fx = felt_fibers(normalize(p + t1 * eps));
		float fy = felt_fibers(normalize(p + t2 * eps));
		fiber_grad = ((fx - fibers) / eps) * t1 + ((fy - fibers) / eps) * t2;
	}

	vec3 bump_obj = -seam_dir * (d_lip * 0.020 * (1.0 - seam_mask))
		- fiber_grad * (0.014 * lod * (1.0 - seam_mask));
	vec3 n_obj = normalize(p + bump_obj);
	vec3 n_view = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n_obj, 0.0)).xyz);
	NORMAL = n_view;

	// Fuzzy backlit felt rim sheen (classic peach-fuzz halo on real tennis balls).
	float ndotv = clamp(dot(n_view, VIEW), 0.0, 1.0);
	float fuzz_rim = pow(1.0 - ndotv, 2.4) * (1.0 - seam_mask);

	vec3 felt = mix(felt_deep, felt_color, 0.35 + 0.65 * mix(0.55, fibers, lod));
	felt += vec3(0.24, 0.28, 0.08) * fuzz_rim * 0.72;
	// Subtle dark felt shadow right along the recessed rubber groove.
	felt *= mix(0.76, 1.0, lip_h);

	// Blend optional gameplay shot-type tint gently onto the felt while keeping the real seam crisp.
	vec3 tinted_felt = mix(felt, shot_tint * (0.68 + 0.42 * fibers), shot_tint_strength);
	vec3 seam_col = seam_color * mix(0.86, 1.0, smoothstep(SEAM_HALF, 0.0, d_seam));
	vec3 col = mix(tinted_felt, seam_col, seam_mask);

	ALBEDO = col;
	ROUGHNESS = mix(0.94, 0.60, seam_mask);
	SPECULAR = mix(0.14, 0.36, seam_mask);

	// Subtle shot-type rim energy glow during active tennis shots (zero at rest/serve/menus).
	if (shot_glow > 0.001) {
		float energy = (0.28 + 0.72 * pow(1.0 - ndotv, 1.8)) * shot_glow;
		EMISSION = shot_tint * energy * mix(1.0, 0.35, seam_mask);
	}
}
