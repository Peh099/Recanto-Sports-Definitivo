shader_type spatial;
render_mode specular_schlick_ggx;

// Classic 32-panel truncated icosahedron match soccer ball (12 black pentagons + 20 white hexagons)
// with exact geodesic panel geometry, pillowed stitched PU leather panels, and clearcoat sheen.
uniform vec3 hex_color : source_color = vec3(0.955, 0.950, 0.925);
uniform vec3 pent_color : source_color = vec3(0.048, 0.052, 0.068);
uniform vec3 stitch_color : source_color = vec3(0.025, 0.025, 0.030);

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

// Evaluates exact truncated icosahedron 32-panel distances on the unit sphere:
// returns vec3(d_seam_rad, signed_pent_margin, panel_hash)
// signed_pent_margin > 0 inside one of the 12 pentagons; < 0 inside one of the 20 hexagons.
vec3 soccer_eval(vec3 p) {
	// Golden ratio constants (normalized).
	const float INV_L = 0.5257311121;   // 1 / sqrt(1 + phi^2)
	const float PHI_L = 0.8506508084;   // phi / sqrt(1 + phi^2)
	const float INV_S3 = 0.5773502692;  // 1 / sqrt(3)
	const float IPHI_S3 = 0.3568220898; // (1 / phi) / sqrt(3)
	const float PHI_S3 = 0.9341723590;  // phi / sqrt(3)

	// 6 antipodal pairs of icosahedron vertices = 12 pentagon centers.
	float mp = 0.0;
	int best_p = 0;
	float dp;

	dp = abs(dot(p, vec3(0.0, INV_L, PHI_L))); if (dp > mp) { mp = dp; best_p = 0; }
	dp = abs(dot(p, vec3(0.0, INV_L, -PHI_L))); if (dp > mp) { mp = dp; best_p = 1; }
	dp = abs(dot(p, vec3(INV_L, PHI_L, 0.0))); if (dp > mp) { mp = dp; best_p = 2; }
	dp = abs(dot(p, vec3(INV_L, -PHI_L, 0.0))); if (dp > mp) { mp = dp; best_p = 3; }
	dp = abs(dot(p, vec3(PHI_L, 0.0, INV_L))); if (dp > mp) { mp = dp; best_p = 4; }
	dp = abs(dot(p, vec3(PHI_L, 0.0, -INV_L))); if (dp > mp) { mp = dp; best_p = 5; }

	// 10 antipodal pairs of icosahedron face centers = 20 hexagon centers.
	float mh1 = 0.0;
	float mh2 = 0.0;
	int best_h = 0;
	vec3 faces[10];
	faces[0] = vec3(INV_S3, INV_S3, INV_S3);
	faces[1] = vec3(INV_S3, INV_S3, -INV_S3);
	faces[2] = vec3(INV_S3, -INV_S3, INV_S3);
	faces[3] = vec3(-INV_S3, INV_S3, INV_S3);
	faces[4] = vec3(0.0, PHI_S3, IPHI_S3);
	faces[5] = vec3(0.0, PHI_S3, -IPHI_S3);
	faces[6] = vec3(IPHI_S3, 0.0, PHI_S3);
	faces[7] = vec3(IPHI_S3, 0.0, -PHI_S3);
	faces[8] = vec3(PHI_S3, IPHI_S3, 0.0);
	faces[9] = vec3(PHI_S3, -IPHI_S3, 0.0);

	for (int i = 0; i < 10; i++) {
		float dh = abs(dot(p, faces[i]));
		if (dh > mh1) {
			mh2 = mh1;
			mh1 = dh;
			best_h = i;
		} else if (dh > mh2) {
			mh2 = dh;
		}
	}

	float ang_p = acos(clamp(mp, 0.0, 1.0));
	float ang_h1 = acos(clamp(mh1, 0.0, 1.0));
	float ang_h2 = acos(clamp(mh2, 0.0, 1.0));

	// Regular truncated icosahedron exact inradius difference: alpha_6 - alpha_5 = 0.0726 rad.
	const float BIAS = 0.0726;
	float pent_margin = (ang_h1 - ang_p - BIAS) * 0.5;
	float hex_hex = (ang_h2 - ang_h1) * 0.5;

	float d_seam = (pent_margin >= 0.0) ? pent_margin : min(-pent_margin, hex_hex);
	float pid = (pent_margin >= 0.0) ? float(best_p) : float(10 + best_h);
	return vec3(d_seam, pent_margin, pid);
}

float panel_height(vec3 p) {
	float d = soccer_eval(p).x;
	// Realistic inflated hand-stitched panel cushion bulge.
	float lip = smoothstep(0.004, 0.052, d);
	float dome = sqrt(clamp(d * 3.8, 0.0, 1.0)) * 0.22;
	return lip * 0.78 + dome;
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float leather_grain(vec3 p) {
	vec3 q = p * 105.0;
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
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

void fragment() {
	vec3 p = normalize(v_obj_pos);
	float lod = 1.0 - smoothstep(0.004, 0.022, length(fwidth(p)));

	vec3 ev = soccer_eval(p);
	float d_seam = ev.x;
	float pent_margin = ev.y;
	float aa_pent = max(fwidth(pent_margin), 0.0020);
	float aa_seam = max(fwidth(d_seam), 0.0018);

	float is_pent = smoothstep(-aa_pent, aa_pent, pent_margin);
	float groove = 1.0 - smoothstep(0.0055 - aa_seam, 0.0095 + aa_seam, d_seam);
	float crease_ao = smoothstep(0.004, 0.044, d_seam);

	// Tangent basis for clean pillowed panel normal + subtle PU leather micro-grain.
	vec3 ref_axis = (abs(p.y) < 0.9) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t1 = normalize(cross(ref_axis, p));
	vec3 t2 = cross(p, t1);

	float eps = 0.0045;
	float h0 = panel_height(p);
	float hx = panel_height(normalize(p + t1 * eps));
	float hy = panel_height(normalize(p + t2 * eps));
	vec3 panel_grad = ((hx - h0) / eps) * t1 + ((hy - h0) / eps) * t2;

	vec3 grain_grad = vec3(0.0);
	float grain = 0.5;
	if (lod > 0.01) {
		float g_eps = 0.0025;
		grain = leather_grain(p);
		float gx = leather_grain(normalize(p + t1 * g_eps));
		float gy = leather_grain(normalize(p + t2 * g_eps));
		grain_grad = ((gx - grain) / g_eps) * t1 + ((gy - grain) / g_eps) * t2;
	}

	// Subtle per-panel tone variation for realism.
	float panel_tone = 0.985 + 0.03 * fract(sin(ev.z * 27.19) * 43758.5453);
	vec3 base_col = mix(hex_color, pent_color, is_pent) * panel_tone;
	base_col *= mix(0.72, 1.0, crease_ao);
	base_col = mix(base_col, stitch_color, groove * 0.92);

	vec3 bump_obj = -panel_grad * 0.032 - grain_grad * (0.0014 * lod * (1.0 - groove));
	vec3 n_obj = normalize(p + bump_obj);
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n_obj, 0.0)).xyz);

	ALBEDO = base_col;
	// Classic match ball glossy PU leather coating; dark grooves stay matte.
	float panel_rough = mix(0.32, 0.28, is_pent) + (grain - 0.5) * 0.06 * lod;
	ROUGHNESS = mix(panel_rough, 0.88, groove);
	SPECULAR = mix(0.56, 0.16, groove);
	CLEARCOAT = 0.42 * (1.0 - groove);
	CLEARCOAT_ROUGHNESS = 0.18;
}
