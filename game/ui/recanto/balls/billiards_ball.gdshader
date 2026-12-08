shader_type spatial;
render_mode specular_schlick_ggx;

// Aramith Pro-Cup phenolic resin billiard / pool ball shader:
// - Ultra-glossy deep cast phenolic resin clearcoat finish
// - Cue ball (ball_id == 0): warm ivory resin + 6 iconic crimson Pro-Cup spin dots (+/-X, +/-Y, +/-Z)
// - Solids (1..8) & Stripes (9..15): crisp circular warm-ivory medallions at +/-Z with
//   resolution-independent anti-aliased rounded SDF digits and 6/9 underline bar
// - Non-pool snooker mode (is_pool == false): rich solid phenolic resin (+ Pro-Cup dots on white)
uniform int ball_id = 8;
uniform bool is_pool = true;
uniform vec3 ball_color : source_color = vec3(0.08, 0.085, 0.095);
uniform vec3 ivory_color : source_color = vec3(0.975, 0.955, 0.895);
uniform vec3 ink_color : source_color = vec3(0.045, 0.052, 0.068);
uniform vec3 spot_red : source_color = vec3(0.76, 0.11, 0.11);

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_box_round(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

float sd_oval_ring(vec2 p, vec2 c, vec2 r) {
	vec2 q = (p - c) / r;
	float k0 = length(q);
	float k1 = length(q / r);
	return k0 * (k0 - 1.0) / max(k1, 1e-5);
}

// Smooth rounded-stroke SDF for digits 0..9 in local box x in [-0.30, 0.30], y in [-0.46, 0.46].
float sd_digit(vec2 p, int d) {
	float res = 10.0;
	if (d == 0) {
		res = abs(sd_oval_ring(p, vec2(0.0, 0.0), vec2(0.24, 0.39)));
	} else if (d == 1) {
		res = sd_segment(p, vec2(0.02, -0.39), vec2(0.02, 0.39));
		res = min(res, sd_segment(p, vec2(-0.15, 0.24), vec2(0.02, 0.39)));
		res = min(res, sd_segment(p, vec2(-0.16, -0.39), vec2(0.18, -0.39)));
	} else if (d == 2) {
		// Top arch + smooth diagonal + flat base
		vec2 q = p - vec2(0.0, 0.19);
		float arch = abs(length(q) - 0.20);
		if (q.y < -0.02 && q.x < 0.0) {
			arch = length(q - vec2(-0.20, 0.0));
		}
		res = arch;
		res = min(res, sd_segment(p, vec2(0.18, 0.11), vec2(-0.21, -0.38)));
		res = min(res, sd_segment(p, vec2(-0.21, -0.38), vec2(0.22, -0.38)));
	} else if (d == 3) {
		vec2 qt = p - vec2(-0.01, 0.20);
		float top_c = abs(length(qt) - 0.19);
		if (qt.x < -0.08 && qt.y < 0.04) {
			top_c = min(length(qt - vec2(-0.17, 0.08)), length(qt - vec2(0.0, -0.19)));
		}
		vec2 qb = p - vec2(-0.01, -0.19);
		float bot_c = abs(length(qb) - 0.20);
		if (qb.x < -0.08 && qb.y > -0.04) {
			bot_c = min(length(qb - vec2(-0.18, -0.08)), length(qb - vec2(0.0, 0.20)));
		}
		res = min(top_c, bot_c);
		res = min(res, sd_segment(p, vec2(-0.04, 0.01), vec2(0.06, 0.01)));
	} else if (d == 4) {
		res = sd_segment(p, vec2(0.10, -0.39), vec2(0.10, 0.39));
		res = min(res, sd_segment(p, vec2(0.10, 0.39), vec2(-0.23, -0.11)));
		res = min(res, sd_segment(p, vec2(-0.23, -0.11), vec2(0.23, -0.11)));
	} else if (d == 5) {
		res = sd_segment(p, vec2(0.19, 0.39), vec2(-0.16, 0.39));
		res = min(res, sd_segment(p, vec2(-0.16, 0.39), vec2(-0.18, 0.05)));
		vec2 qb = p - vec2(-0.01, -0.16);
		float bot_c = abs(length(qb) - 0.22);
		if (qb.x < -0.10 && qb.y > -0.04 && qb.y < 0.16) {
			bot_c = min(length(qb - vec2(-0.17, 0.14)), length(qb - vec2(-0.18, -0.11)));
		}
		res = min(res, bot_c);
		res = min(res, sd_segment(p, vec2(-0.18, 0.05), vec2(0.02, 0.06)));
	} else if (d == 6) {
		float loop = abs(length(p - vec2(0.0, -0.17)) - 0.20);
		vec2 spine_a = vec2(-0.20, -0.15);
		vec2 spine_b = vec2(-0.14, 0.20);
		vec2 spine_c = vec2(0.13, 0.38);
		float stem = min(sd_segment(p, spine_a, spine_b), sd_segment(p, spine_b, spine_c));
		res = min(loop, stem);
	} else if (d == 7) {
		res = sd_segment(p, vec2(-0.22, 0.39), vec2(0.22, 0.39));
		res = min(res, sd_segment(p, vec2(0.22, 0.39), vec2(-0.08, -0.39)));
	} else if (d == 8) {
		float top_c = abs(length(p - vec2(0.0, 0.20)) - 0.185);
		float bot_c = abs(length(p - vec2(0.0, -0.18)) - 0.205);
		res = min(top_c, bot_c);
	} else if (d == 9) {
		vec2 pr = -p;
		float loop = abs(length(pr - vec2(0.0, -0.17)) - 0.20);
		vec2 spine_a = vec2(-0.20, -0.15);
		vec2 spine_b = vec2(-0.14, 0.20);
		vec2 spine_c = vec2(0.13, 0.38);
		float stem = min(sd_segment(pr, spine_a, spine_b), sd_segment(pr, spine_b, spine_c));
		res = min(loop, stem);
	}
	return res;
}

float sd_number(vec2 uv, int num) {
	// Shift slightly upward for 6 and 9 to leave clean breathing room for the classic underline bar.
	vec2 p = uv;
	if (num == 6 || num == 9) {
		p.y -= 0.10;
	}
	float d = 10.0;
	if (num < 10) {
		d = sd_digit(p * 0.90, num) / 0.90;
	} else {
		int tens = num / 10;
		int ones = num - tens * 10;
		// Bold tournament spacing for 10..15 inside the medallion.
		vec2 p_tens = vec2((p.x + 0.26) * 1.18, p.y * 1.08);
		vec2 p_ones = vec2((p.x - 0.17) * 1.18, p.y * 1.08);
		float d1 = sd_digit(p_tens, tens) / 1.18;
		float d2 = sd_digit(p_ones, ones) / 1.18;
		d = min(d1, d2);
	}
	if (num == 6 || num == 9) {
		d = min(d, sd_segment(uv, vec2(-0.26, -0.52), vec2(0.26, -0.52)));
	}
	return d;
}

void fragment() {
	vec3 p = normalize(v_obj_pos);
	vec3 col = ball_color;

	// Cue ball (id == 0): warm phenolic ivory with 6 iconic Aramith Pro-Cup red spin spots.
	if (ball_id == 0) {
		col = ivory_color;
		vec3 ap = abs(p);
		float max_axis = max(ap.x, max(ap.y, ap.z));
		float d_axis = acos(clamp(max_axis, 0.0, 1.0));
		float aa = max(fwidth(d_axis), 0.003);
		float dot_mask = 1.0 - smoothstep(0.105 - aa, 0.105 + aa, d_axis);
		col = mix(col, spot_red, dot_mask);
	} else if (is_pool) {
		// Stripes (9..15): authentic Aramith equatorial color band with warm ivory poles.
		if (ball_id > 8) {
			float ay = abs(p.y);
			float aa_band = max(fwidth(ay), 0.0025);
			const float BAND_HALF = 0.56;
			float in_band = 1.0 - smoothstep(BAND_HALF - aa_band, BAND_HALF + aa_band, ay);
			// Very subtle dark hairline at the resin band transition.
			float band_line = 1.0 - smoothstep(0.006, 0.012, abs(ay - BAND_HALF));
			col = mix(ivory_color, ball_color, in_band);
			col = mix(col, ball_color * 0.55, band_line * 0.45);
		}

		// Two crisp circular warm-ivory number medallions at +Z and -Z (zero equirectangular distortion).
		float az = abs(p.z);
		if (az > 0.5) {
			// Local tangent coordinates facing outward from +Z or -Z.
			vec2 local_xy = vec2(p.x * sign(p.z), p.y);
			float r_spot = length(local_xy);
			const float MEDALLION_R = 0.43;
			float aa_spot = max(fwidth(r_spot), 0.003);

			// Clean warm-ivory circle with subtle classic hairline border ring.
			float in_spot = 1.0 - smoothstep(MEDALLION_R - aa_spot, MEDALLION_R + aa_spot, r_spot);
			float ring = (1.0 - smoothstep(0.014, 0.014 + aa_spot, abs(r_spot - (MEDALLION_R - 0.032))))
				* step(r_spot, MEDALLION_R);

			col = mix(col, ivory_color, in_spot);
			col = mix(col, ink_color, ring * 0.16);

			// Crisp anti-aliased SDF number centered in medallion.
			if (r_spot < MEDALLION_R * 0.94) {
				vec2 num_uv = local_xy / (MEDALLION_R * 0.66);
				float d_num = sd_number(num_uv, ball_id);
				float stroke = (ball_id >= 10) ? 0.088 : 0.106;
				float aa_num = max(fwidth(d_num), 0.012);
				float ink_mask = 1.0 - smoothstep(stroke - aa_num, stroke + aa_num, d_num);
				col = mix(col, ink_color, ink_mask);
			}
		}
	}

	// Ultra-subtle microscopic polish variation so specular highlights feel like real cast phenolic resin.
	float micro = sin(p.x * 47.0 + p.y * 61.0) * sin(p.z * 53.0) * 0.006;

	ALBEDO = col;
	ROUGHNESS = clamp(0.055 + micro, 0.04, 0.09);
	SPECULAR = 0.72;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.025;
}
