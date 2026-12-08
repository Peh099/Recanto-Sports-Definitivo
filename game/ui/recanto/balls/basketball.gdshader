shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 leather_color : source_color = vec3(0.76, 0.255, 0.062);
uniform vec3 leather_dark : source_color = vec3(0.56, 0.165, 0.038);
uniform vec3 channel_color : source_color = vec3(0.028, 0.024, 0.022);
uniform float pebble_scale = 62.0;
uniform float channel_half_width = 0.021;

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// 3D spherical Voronoi pebble domes (zero UV seams or polar pinching).
// Returns vec2(height_0_to_1, cell_hash_0_to_1) and writes tangent-space gradient.
vec2 pebble_field(vec3 p, out vec3 grad_out) {
	vec3 scaled = p * pebble_scale;
	vec3 cell = floor(scaled);
	vec3 f = fract(scaled);
	float min_d2 = 8.0;
	vec3 best_diff = vec3(0.0);
	float best_id = 0.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 rnd = hash33(cell + g);
				vec3 pt = g + 0.16 + 0.68 * rnd;
				vec3 diff = f - pt;
				float d2 = dot(diff, diff);
				if (d2 < min_d2) {
					min_d2 = d2;
					best_diff = diff;
					best_id = rnd.x;
				}
			}
		}
	}
	float d = sqrt(min_d2);
	// Rounded rubberized leather pebble dome: flat valley around d >= 0.48, dome peaking at d = 0.
	float t = clamp(1.0 - d / 0.46, 0.0, 1.0);
	float h = t * t * (3.0 - 2.0 * t);
	float dh_dd = (d < 0.46 && d > 0.0001) ? (-6.0 * t * (1.0 - t) / 0.46) : 0.0;
	vec3 grad = (d > 0.0001) ? (best_diff / d) * dh_dd : vec3(0.0);
	grad_out = grad - p * dot(grad, p);
	return vec2(h, best_id);
}

// Exact geodesic distance and tangent gradient to official 8-panel basketball ribs:
// equator (y = 0), prime meridian (x = 0), and two closed curved side loops around +/-X.
float seam_distance(vec3 p, out vec3 seam_grad) {
	// 1. Equator: f1 = p.y
	float d1 = abs(p.y);
	vec3 g1 = vec3(0.0, sign(p.y), 0.0);
	g1 -= p * dot(g1, p);
	float len1 = max(length(g1), 0.001);
	d1 /= len1;
	g1 /= len1;

	// 2. Prime meridian: f2 = p.x
	float d2 = abs(p.x);
	vec3 g2 = vec3(sign(p.x), 0.0, 0.0);
	g2 -= p * dot(g2, p);
	float len2 = max(length(g2), 0.001);
	d2 /= len2;
	g2 /= len2;

	// 3. Curved side ribs: |p.x| = 0.34 + 0.28 * p.z^2 (forms the iconic ( + ) front & oval side loops)
	float sx = (p.x >= 0.0) ? 1.0 : -1.0;
	float f3 = abs(p.x) - (0.34 + 0.28 * p.z * p.z);
	vec3 g3 = vec3(sx, 0.0, -0.56 * p.z);
	g3 -= p * dot(g3, p);
	float len3 = max(length(g3), 0.001);
	float d3 = abs(f3) / len3;
	g3 = (g3 / len3) * ((f3 >= 0.0) ? 1.0 : -1.0);

	float d = d1;
	seam_grad = g1;
	if (d2 < d) {
		d = d2;
		seam_grad = g2;
	}
	if (d3 < d) {
		d = d3;
		seam_grad = g3;
	}
	return d;
}

void fragment() {
	vec3 p = normalize(v_obj_pos);
	float lod = 1.0 - smoothstep(0.004, 0.022, length(fwidth(p)));

	vec3 seam_grad;
	float d_seam = seam_distance(p, seam_grad);
	float aa = max(fwidth(d_seam), 0.0022);

	// Black rubber channel mask + softly beveled leather shoulder rolling into the groove.
	float channel_mask = 1.0 - smoothstep(channel_half_width - aa, channel_half_width + aa, d_seam);
	float shoulder_t = clamp((d_seam - channel_half_width) / 0.028, 0.0, 1.0);
	float groove_profile = smoothstep(0.0, 1.0, shoulder_t);
	float d_groove = (shoulder_t > 0.0 && shoulder_t < 1.0) ? (6.0 * shoulder_t * (1.0 - shoulder_t) / 0.028) : 0.0;

	// Pebble micro-relief (faded smoothly at long distance to avoid aliasing shimmer).
	vec3 pebble_grad = vec3(0.0);
	vec2 peb = vec2(0.5, 0.5);
	if (lod > 0.01) {
		peb = pebble_field(p, pebble_grad);
	}
	float pebble_h = mix(0.5, peb.x, lod);

	// Subtle per-panel leather warmth variation so adjacent panels read like cut leather.
	float panel_id = step(0.0, p.y) * 4.0 + step(0.0, p.x) * 2.0 + step(0.34 + 0.28 * p.z * p.z, abs(p.x));
	float panel_tone = fract(sin(panel_id * 12.9898) * 43758.5453) * 0.06 - 0.03;

	// Air valve recess on the equator seam at (0, 0, -1) area (near prime intersection offset).
	float valve_d = length(p - normalize(vec3(0.18, 0.0, -0.983)));
	float valve_ring = 1.0 - smoothstep(0.020, 0.026, valve_d);
	float valve_hole = 1.0 - smoothstep(0.009, 0.013, valve_d);

	// Composite leather color: rich burnt-orange pebble tops, slightly deeper leather valleys, soft crevice AO.
	vec3 leather = mix(leather_dark, leather_color, 0.45 + 0.55 * pebble_h);
	leather *= (1.0 + panel_tone + (peb.y - 0.5) * 0.04 * lod);
	// Soft ambient darkening right next to the recessed rubber channel.
	float edge_ao = mix(0.76, 1.0, groove_profile);
	leather *= edge_ao;

	vec3 col = mix(leather, channel_color, channel_mask);
	col = mix(col, channel_color * 1.35, valve_ring * 0.85);
	col = mix(col, vec3(0.01, 0.01, 0.01), valve_hole);

	// Perturb normal: leather shoulder curves DOWN into the channel + raised pebble bumps.
	vec3 bump_obj = -seam_grad * (d_groove * 0.022 * (1.0 - channel_mask))
		- pebble_grad * (0.28 * lod * (1.0 - channel_mask));
	vec3 n_obj = normalize(p + bump_obj);
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n_obj, 0.0)).xyz);

	ALBEDO = col;
	// Worn pebble tops catch subtle indoor specular; valleys & black rubber channels stay matte.
	float leather_rough = mix(0.84, 0.56, pebble_h);
	ROUGHNESS = mix(leather_rough, 0.90, max(channel_mask, valve_ring));
	SPECULAR = mix(0.46, 0.22, channel_mask);
}
