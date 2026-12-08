shader_type spatial;
render_mode specular_schlick_ggx;

// Official 18-panel FIVB tricolor stitched volleyball (6 cube faces x 3 parallel strips)
// with cushioned puffy panel seams and fine microfiber dimpled synthetic leather.
uniform vec3 yellow_panel : source_color = vec3(0.95, 0.77, 0.14);
uniform vec3 blue_panel : source_color = vec3(0.085, 0.31, 0.67);
uniform vec3 white_panel : source_color = vec3(0.95, 0.945, 0.91);
uniform vec3 seam_tint : source_color = vec3(0.10, 0.11, 0.14);

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

// Evaluate distance to the nearest 18-panel seam and panel color at unit sphere point p.
// Uses equiangular cube projection (atan(u/w) / (PI/4)) so all 18 panels have uniform real-world width.
vec4 volley_panel_eval(vec3 p, out vec3 panel_col) {
	vec3 ap = abs(p);
	int face = 0;
	float u_raw = 0.0;
	float v_raw = 0.0;
	float major = ap.x;

	if (ap.x >= ap.y && ap.x >= ap.z) {
		face = (p.x >= 0.0) ? 0 : 1;
		major = ap.x;
		// Strips on +/-X faces split along Z, run along Y.
		u_raw = p.z;
		v_raw = p.y;
	} else if (ap.y >= ap.x && ap.y >= ap.z) {
		face = (p.y >= 0.0) ? 2 : 3;
		major = ap.y;
		// Strips on +/-Y faces split along X, run along Z.
		u_raw = p.x;
		v_raw = p.z;
	} else {
		face = (p.z >= 0.0) ? 4 : 5;
		major = ap.z;
		// Strips on +/-Z faces split along Y, run along X.
		u_raw = p.y;
		v_raw = p.x;
	}

	const float INV_QUARTER_PI = 1.2732395447; // 4 / PI
	float u = atan(u_raw, major) * INV_QUARTER_PI; // [-1, 1], split into 3 strips at +/- 1/3
	float v = atan(v_raw, major) * INV_QUARTER_PI; // [-1, 1], face borders at +/- 1

	// Strip index in {0, 1, 2} across u in [-1, 1].
	float strip_pos = (u + 1.0) * 1.5; // [0, 3]
	int strip_idx = clamp(int(floor(strip_pos)), 0, 2);
	float strip_frac = fract(strip_pos);
	// Distance in equiangular units to nearest strip divider or cube-face border (scaled to radians ~ PI/4).
	float d_strip = min(strip_frac, 1.0 - strip_frac) * (2.0 / 3.0);
	float d_edge_u = 1.0 - abs(u);
	float d_edge_v = 1.0 - abs(v);
	float d_seam = min(min(d_strip, d_edge_u), d_edge_v) * 0.78539816; // in radians

	// Authentic FIVB tricolor palette: alternating vibrant yellow, royal blue, pearl white across the 6 faces
	// with classic contrasting center/side cadence so every view angle reads unmistakably as a pro volleyball.
	if (face == 0 || face == 1) {
		panel_col = (strip_idx == 1) ? white_panel : yellow_panel;
	} else if (face == 2 || face == 3) {
		panel_col = (strip_idx == 1) ? yellow_panel : blue_panel;
	} else {
		panel_col = (strip_idx == 1) ? blue_panel : white_panel;
	}

	// Subtle per-strip tonal warmth difference for authentic stitched leather panels.
	float id = float(face * 3 + strip_idx);
	float shade_var = 0.985 + 0.03 * fract(sin(id * 19.13) * 43758.5453);
	panel_col *= shade_var;

	// Return (d_seam, u, v, strip_idx)
	return vec4(d_seam, u, v, float(strip_idx));
}

// Pillowed panel height function for normal finite differences.
float panel_height(vec3 p) {
	vec3 dummy;
	float d = volley_panel_eval(p, dummy).x;
	// Smooth recessed stitching groove + cushioned convex pillow edge.
	float bevel = smoothstep(0.005, 0.055, d);
	float crown = sqrt(clamp(d * 3.5, 0.0, 1.0)) * 0.25;
	return bevel * 0.75 + crown;
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Smooth isotropic 3D synthetic-leather micro-grain (zero Cartesian moire rings on spheres).
float micro_dimple(vec3 p) {
	vec3 q = p * 110.0;
	vec3 i = floor(q);
	vec3 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float n = mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
	return 0.72 + 0.28 * n;
}

void fragment() {
	vec3 p = normalize(v_obj_pos);
	float lod = 1.0 - smoothstep(0.004, 0.022, length(fwidth(p)));

	vec3 base_col;
	vec4 info = volley_panel_eval(p, base_col);
	float d_seam = info.x;
	float aa = max(fwidth(d_seam), 0.0018);

	// Stitched groove shadow & crisp panel border.
	float groove_mask = 1.0 - smoothstep(0.0065 - aa, 0.0095 + aa, d_seam);
	float crease_ao = smoothstep(0.005, 0.042, d_seam);

	// Tangent basis on the unit sphere for clean finite-difference normal perturbation.
	vec3 ref_axis = (abs(p.y) < 0.9) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t1 = normalize(cross(ref_axis, p));
	vec3 t2 = cross(p, t1);

	float eps = 0.0045;
	float h0 = panel_height(p);
	float hx = panel_height(normalize(p + t1 * eps));
	float hy = panel_height(normalize(p + t2 * eps));
	vec3 panel_grad = ((hx - h0) / eps) * t1 + ((hy - h0) / eps) * t2;

	// Subtle microfiber dimple texture normal.
	vec3 micro_grad = vec3(0.0);
	float dimple = 1.0;
	if (lod > 0.01) {
		float m_eps = 0.0022;
		dimple = micro_dimple(p);
		float mx = micro_dimple(normalize(p + t1 * m_eps));
		float my = micro_dimple(normalize(p + t2 * m_eps));
		micro_grad = ((mx - dimple) / m_eps) * t1 + ((my - dimple) / m_eps) * t2;
	}

	vec3 col = base_col * mix(0.76, 1.0, crease_ao);
	col *= mix(0.97, 1.0, mix(1.0, dimple, lod));
	col = mix(col, seam_tint, groove_mask * 0.88);

	// Normal perturbation: puffy beveled cushion edges + subtle synthetic leather micro-grain.
	vec3 bump_obj = -panel_grad * 0.028 - micro_grad * (0.0022 * lod * (1.0 - groove_mask));
	vec3 n_obj = normalize(p + bump_obj);
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n_obj, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = mix(0.42 + (1.0 - dimple) * 0.14 * lod, 0.88, groove_mask);
	SPECULAR = mix(0.52, 0.18, groove_mask);
	CLEARCOAT = 0.16 * (1.0 - groove_mask);
	CLEARCOAT_ROUGHNESS = 0.32;
}
