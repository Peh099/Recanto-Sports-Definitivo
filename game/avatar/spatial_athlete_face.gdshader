// spatial_athlete_face — skin of the base athlete with the eyes, brows, mouth and beard drawn on its face.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md.
//
// Target: Forward+ desktop (Windows). Budget: no textures, ~110 ALU ops per pixel.
//
// tools/blender/rig_atleta_corpo.py stores the rest position of the bald,
// blank-faced body in the UVs: UV = (x, height), UV2.x = how far forward,
// meters, Godot avatar space. Features are signed-distance shapes on the
// front of the head (CORPO_SKULL / CORPO_FACE lines), so every style, size
// and color is a uniform. The style ints are uniforms: every pixel of a draw
// takes the same branch. Because the drawing lives on the skin, it follows
// the face shape keys (wide or narrow face, nose).
shader_type spatial;

group_uniforms colors;
uniform vec3 skin_tone : source_color = vec3(0.73, 0.47, 0.31);
// Brightness of the skin relative to skin_tone.
uniform float face_shade : hint_range(0.5, 1.5) = 1.0;
uniform vec3 eye_color : source_color = vec3(0.04, 0.03, 0.03);
uniform vec3 brow_color : source_color = vec3(0.04, 0.03, 0.03);
uniform vec3 lip_color : source_color = vec3(0.18, 0.08, 0.07);
uniform vec3 beard_color : source_color = vec3(0.08, 0.06, 0.05);

group_uniforms layout;
// Chibi layout on a head centered at height 0.885: eyes 0.09 below the center, mouth 0.18.
uniform vec2 eye_center = vec2(0.122, 0.797);
uniform float mouth_height = 0.706;
// Features only where the head faces forward: the front of the face is 0.148
// ahead of the axis; the mask fades in over the last few centimeters.
uniform float face_front = 0.148;
uniform float face_depth = 0.10;
uniform float face_min_height = 0.66;
// Beard: lowest point under the chin, and how far back it wraps (forward axis).
uniform float chin_height = 0.675;
uniform float beard_back = 0.0;

group_uniforms shoes;
// With sneakers built in panels on, the foot's skin up to this height (m)
// is drawn as the shoe's dark lining: it only shows through the gaps round
// the shoe's collar, where bare skin read as an orange zigzag. -1 = off.
uniform float lining_below = -1.0;
uniform vec3 lining_color : source_color = vec3(0.07, 0.07, 0.08);
// Under the sculpted default sneakers (shoes_high, shoes_low) the foot is drawn
// this far (m) inside its own surface up to `foot_tuck_below`, so it cannot poke
// through their leather. It eases back over the last centimeter. -1 = off.
uniform float foot_tuck_below = -1.0;
uniform float foot_tuck_depth = 0.004;
group_uniforms hair_cap;
// With a hair cut on, the scalp above the hairline takes the hair color, so no
// bare skin shows between strands. 0 = bald.
uniform float hair_cap : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hair_color : source_color = vec3(0.08, 0.06, 0.05);
// Hairline height at the forehead, over the ears and at the nape (meters).
uniform vec3 hairline = vec3(0.955, 0.925, 0.76);
// Skull forward center and radius (CORPO_SKULL), to know front from back.
uniform vec2 skull_forward = vec2(-0.047, 0.194);
uniform float eye_size : hint_range(0.6, 1.4) = 1.0;
uniform float brow_size : hint_range(0.5, 1.6) = 1.0;

group_uniforms style;
// 0 classic, 1 round, 2 almond, 3 narrow, 4 sleepy, 5 wide open, 6 happy (closed),
// 7 determined, 8 sparkling, 9 long lashes.
uniform int eye_style : hint_range(0, 9) = 0;
// 0 natural, 1 thick straight, 2 thin arched, 3 worried, 4 angry, 5 short round.
uniform int brow_style : hint_range(0, 5) = 0;
// 0 smile, 1 neutral, 2 frown, 3 angry, 4 smirk, 5 surprised, 6 small smile,
// 7 toothy grin, 8 laugh, 9 tongue out, 10 cat, 11 whistle, 12 side line.
uniform int mouth_style : hint_range(0, 12) = 0;
// 0 none, 1 stubble, 2 mustache, 3 goatee, 4 mustache and goatee, 5 short beard,
// 6 full beard, 7 sideburns.
uniform int beard_style : hint_range(0, 7) = 0;
group_uniforms;

const vec3 SCLERA = vec3(0.96, 0.95, 0.93);
const vec3 INK = vec3(0.03, 0.025, 0.025);
const vec3 TEETH = vec3(0.97, 0.96, 0.93);
const vec3 MOUTH_INSIDE = vec3(0.32, 0.07, 0.09);
const vec3 TONGUE = vec3(0.86, 0.38, 0.42);

float sd_ellipse(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// Tapered stroke from a (radius ra) to b (radius rb).
float sd_stroke(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}

float fill(float d) {
	float w = max(fwidth(d), 1e-5);
	return 1.0 - smoothstep(-w, w, d);
}

// Distance to the curve y = f(x) drawn as a line of half-width w, for |x| < half_len.
float curve_line(vec2 p, float y, float w, float half_len) {
	return max(abs(p.y - y) - w, abs(p.x) - half_len);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Per-style eye shape: x = half width, y = half height, z = lid drop (0 open), w = lid slant.
vec4 eye_shape() {
	vec4 s = vec4(0.088, 0.060, 0.42, 0.40);          // classic: heavy lid slanting to the nose
	if (eye_style == 1) s = vec4(0.068, 0.068, 0.0, 0.0);
	else if (eye_style == 2) s = vec4(0.090, 0.048, 0.18, -0.18);
	else if (eye_style == 3) s = vec4(0.088, 0.034, 0.10, 0.10);
	else if (eye_style == 4) s = vec4(0.086, 0.058, 0.62, 0.0);
	else if (eye_style == 5) s = vec4(0.074, 0.082, 0.0, 0.0);
	else if (eye_style == 6) s = vec4(0.070, 0.040, 0.0, 0.0);
	else if (eye_style == 7) s = vec4(0.090, 0.052, 0.36, 0.58);
	else if (eye_style == 8) s = vec4(0.078, 0.074, 0.0, 0.0);
	else if (eye_style == 9) s = vec4(0.074, 0.064, 0.06, 0.0);
	s.xy *= eye_size;
	return s;
}

// One eye; p is relative to the eye center with +x pointing away from the nose.
vec4 eye(vec2 p) {
	vec4 shape = eye_shape();
	vec2 r = shape.xy;
	if (eye_style == 6) {
		// Happy: closed eye, an upward arc.
		float y = 0.028 * eye_size * (1.0 - pow(p.x / r.x, 2.0)) - 0.012 * eye_size;
		float arc = fill(curve_line(p, y, 0.007 * eye_size, r.x));
		return vec4(INK, arc);
	}
	float outline = sd_ellipse(p, r);
	float lid_y = r.y * (1.0 - 2.0 * shape.z) + shape.w * p.x;
	float below_lid = p.y - lid_y;
	float open_eye = max(outline, below_lid);
	float white = fill(open_eye);
	// Big dark iris looking slightly in and down, as sculpted.
	float iris_scale = eye_style == 5 ? 0.62 : 0.92;
	vec2 iris_c = vec2(-0.012, -0.010) * eye_size;
	float iris_r = min(r.x, r.y) * iris_scale + 0.008 * eye_size;
	float iris = fill(length(p - iris_c) - iris_r) * white;
	float pupil = fill(length(p - iris_c) - iris_r * 0.5) * white;
	// The classic style keeps the sculpt's flat black iris; the others get a highlight.
	float big = eye_style == 8 ? 1.7 : 1.0;
	float shine = fill(length(p - iris_c - vec2(0.018, 0.016) * eye_size) - 0.011 * eye_size * big) * white * float(eye_style != 0);
	float shine2 = fill(length(p - iris_c - vec2(-0.016, -0.02) * eye_size) - 0.006 * eye_size) * white * float(eye_style == 8 || eye_style == 5);
	float lid_line = fill(abs(below_lid) - 0.008 * eye_size) * fill(abs(p.x) - r.x * 1.08) * step(0.001, shape.z + abs(shape.w));
	float top_line = fill(abs(outline) - 0.006 * eye_size) * step(0.0, p.y);
	vec3 c = mix(SCLERA, eye_color, iris);
	c = mix(c, eye_color * 0.25, pupil);
	c = mix(c, vec3(1.0), max(shine, shine2));
	// Without a lid the eye's own top outline is the lash line.
	float no_lid = step(shape.z + abs(shape.w), 0.001);
	float line = max(lid_line, top_line * mix(white, 1.0, no_lid));
	if (eye_style == 9) {
		// Three lashes flicking up and out from the outer corner.
		for (int k = 0; k < 3; k++) {
			float a = 0.35 + float(k) * 0.45;
			vec2 base = vec2(cos(a), sin(a)) * r;
			vec2 tip = base + vec2(cos(a) + 0.5, sin(a) + 0.2) * 0.022 * eye_size;
			line = max(line, fill(sd_stroke(p, base, tip, 0.004 * eye_size, 0.001)));
		}
	}
	c = mix(c, INK, line);
	return vec4(c, max(white, line));
}

// Brow over the eye; p as in eye(). Moves with the eye's height.
float brow(vec2 p) {
	vec4 shape = eye_shape();
	vec2 q = p - vec2(0.0, shape.y - 0.060);
	float w = brow_size;
	if (brow_style == 1) {          // thick straight
		return fill(sd_stroke(q, vec2(-0.08, 0.068), vec2(0.082, 0.07), 0.016 * w, 0.013 * w));
	} else if (brow_style == 2) {   // thin arched
		float arch = 0.022 * (1.0 - pow(q.x / 0.085, 2.0));
		return fill(sd_stroke(q - vec2(0.0, arch), vec2(-0.08, 0.06), vec2(0.088, 0.058), 0.0065 * w, 0.003 * w));
	} else if (brow_style == 3) {   // worried: inner end up
		return fill(sd_stroke(q, vec2(-0.08, 0.088), vec2(0.084, 0.058), 0.012 * w, 0.006 * w));
	} else if (brow_style == 4) {   // angry: inner end down
		return fill(sd_stroke(q, vec2(-0.08, 0.036), vec2(0.086, 0.09), 0.015 * w, 0.006 * w));
	} else if (brow_style == 5) {   // short round
		return fill(sd_ellipse(q - vec2(-0.028, 0.072), vec2(0.032, 0.015) * w));
	}
	// Natural: thick, following the lid's slant.
	float slant = shape.w * 0.9 + 0.12;
	vec2 inner = vec2(-0.085, 0.060 - slant * 0.06);
	vec2 outer = vec2(0.090, 0.060 + slant * 0.06);
	float arch = 0.008 * (1.0 - pow(abs(p.x / 0.09), 2.0));
	return fill(sd_stroke(q - vec2(0.0, arch), inner, outer, 0.013 * w, 0.006 * w));
}

// Mouth color and coverage; p relative to the mouth center.
vec4 mouth(vec2 p) {
	float d;
	if (mouth_style == 0) {          // smile
		d = curve_line(p, 0.018 * pow(p.x / 0.045, 2.0) - 0.006, 0.0045, 0.045);
	} else if (mouth_style == 1) {   // neutral
		d = sd_segment(p, vec2(-0.034, 0.0), vec2(0.034, 0.0)) - 0.0042;
	} else if (mouth_style == 2) {   // frown
		d = curve_line(p, -0.016 * pow(p.x / 0.04, 2.0) + 0.008, 0.0045, 0.04);
	} else if (mouth_style == 3) {   // angry
		d = min(sd_segment(p, vec2(-0.038, 0.006), vec2(0.0, -0.004)), sd_segment(p, vec2(0.0, -0.004), vec2(0.038, 0.006))) - 0.0045;
	} else if (mouth_style == 4) {   // smirk
		d = max(abs(p.y - 0.024 * pow(max(p.x, 0.0) / 0.045, 2.0)) - 0.0045, abs(p.x - 0.004) - 0.042);
	} else if (mouth_style == 5) {   // surprised
		d = abs(sd_ellipse(p, vec2(0.018, 0.024))) - 0.004;
	} else if (mouth_style == 7 || mouth_style == 8) {
		// Open "D" shape: flat top, round bottom. 7 shows teeth, 8 a wide laugh.
		float half_w = mouth_style == 7 ? 0.044 : 0.05;
		float depth = mouth_style == 7 ? 0.026 : 0.042;
		float bottom = -depth * (1.0 - pow(p.x / half_w, 2.0)) + 0.004;
		float inside = max(max(p.y - 0.006, bottom - p.y), abs(p.x) - half_w);
		float hole = fill(inside);
		float rim = fill(abs(inside) - 0.0035);
		vec3 c = mouth_style == 7 ? TEETH : MOUTH_INSIDE;
		if (mouth_style == 7) {
			c = mix(c, lip_color, fill(abs(p.y - (bottom * 0.5 + 0.003)) - 0.0015));   // gap between the rows
		} else {
			c = mix(c, TONGUE, fill(sd_ellipse(p - vec2(0.0, -0.03), vec2(0.026, 0.012))));
		}
		c = mix(c, lip_color, rim);
		return vec4(c, max(hole, rim));
	} else if (mouth_style == 9) {   // tongue out
		float smile = fill(curve_line(p, 0.012 * pow(p.x / 0.038, 2.0) - 0.004, 0.0042, 0.038));
		float tongue = fill(sd_ellipse(p - vec2(0.008, -0.014), vec2(0.014, 0.016))) * step(p.y, -0.002);
		vec3 c = mix(lip_color, TONGUE, tongue * (1.0 - smile));
		return vec4(c, max(smile, tongue));
	} else if (mouth_style == 10) {  // cat ":3"
		float x = abs(p.x) - 0.016;
		d = curve_line(vec2(x, p.y), 0.010 * pow(x / 0.016, 2.0) - 0.008, 0.0038, 0.016);
	} else if (mouth_style == 11) {  // whistle
		d = abs(sd_ellipse(p - vec2(0.012, 0.0), vec2(0.010, 0.011))) - 0.0035;
	} else if (mouth_style == 12) {  // side line
		d = sd_segment(p, vec2(-0.03, -0.006), vec2(0.032, 0.006)) - 0.0042;
	} else {                          // small smile
		d = curve_line(p, 0.011 * pow(p.x / 0.028, 2.0) - 0.004, 0.004, 0.028);
	}
	return vec4(lip_color, fill(d));
}

// Beard coverage from 0 to 1; x mirrored, h height, f forward.
// Measured on the base body: chin 0.675 at the center, jaw rising to 0.73 at
// |x| = 0.15, eyes down to 0.737, ears beyond |x| = 0.212 from 0.739 up.
float beard(float x, float h, float f) {
	if (beard_style == 0) {
		return 0.0;
	}
	float m = mouth_height;
	float s = 0.003;
	float jaw = chin_height + 0.058 * smoothstep(0.05, 0.18, x);          // lower outline of the face
	float cheek = 0.722 + 0.012 * smoothstep(0.08, 0.2, x);             // top of the beard: stays under the eyes
	float front = smoothstep(beard_back - 0.01, beard_back + 0.01, f) * (1.0 - smoothstep(0.208, 0.212, x));
	float band = smoothstep(jaw - 0.022, jaw - 0.016, h) * (1.0 - smoothstep(cheek - s, cheek + s, h)) * front;
	float mustache = (1.0 - smoothstep(0.048, 0.054, x + 0.25 * (h - m - 0.006)))
		* smoothstep(m + 0.005, m + 0.009, h) * (1.0 - smoothstep(m + 0.024, m + 0.028, h + 0.006 * pow(x / 0.05, 2.0)));
	float goatee = (1.0 - smoothstep(0.03, 0.036, x)) * (1.0 - smoothstep(m - 0.011, m - 0.007, h))
		* smoothstep(chin_height - 0.014, chin_height - 0.008, h);
	// Sideburns run up in front of the ears, behind the eyes (which reach |x| = 0.21).
	float sideburn = smoothstep(0.19, 0.198, x) * (1.0 - smoothstep(0.212, 0.216, x)) * (1.0 - smoothstep(0.03, 0.045, f))
		* smoothstep(cheek - 0.01, cheek, h) * (1.0 - smoothstep(0.83, 0.84, h)) * smoothstep(-0.05, -0.035, f);
	if (beard_style == 1 || beard_style == 5) return max(band, mustache);
	if (beard_style == 2) return mustache;
	if (beard_style == 3) return goatee;
	if (beard_style == 4) return max(mustache, goatee);
	if (beard_style == 6) {
		// Full beard: thicker band reaching higher on the cheeks, with the sideburns.
		float full = smoothstep(jaw - 0.03, jaw - 0.024, h) * (1.0 - smoothstep(cheek + 0.008 - s, cheek + 0.008 + s, h)) * front;
		return max(max(full, mustache), sideburn);
	}
	return sideburn;
}

void vertex() {
	float tuck = 1.0 - smoothstep(foot_tuck_below - 0.01, foot_tuck_below, UV.y);
	VERTEX -= NORMAL * foot_tuck_depth * tuck * step(0.0, foot_tuck_below);
}

void fragment() {
	vec2 rest = UV;   // (x, height)
	float on_face = smoothstep(face_front - face_depth, face_front - face_depth * 0.6, UV2.x) * step(face_min_height, rest.y);
	vec2 local = vec2(abs(rest.x) - eye_center.x, rest.y - eye_center.y);
	vec4 ey = eye(local);
	float br = brow(local);
	vec4 lips = mouth(vec2(rest.x, rest.y - mouth_height));
	vec3 col = skin_tone * face_shade;
	// Beard under everything else: hair grain from a fine hash, thin for stubble.
	float coverage = beard(abs(rest.x), rest.y, UV2.x);
	float grain = hash(floor(rest * 650.0));
	float density = beard_style == 1 ? 0.55 * step(0.35, grain) : (beard_style == 5 ? 0.95 : 1.0);
	vec3 whiskers = beard_color * (0.75 + 0.45 * grain);
	col = mix(col, whiskers, clamp(coverage, 0.0, 1.0) * density);
	col = mix(col, brow_color, br * on_face);
	col = mix(col, ey.rgb, ey.a * on_face);
	col = mix(col, lips.rgb, lips.a * on_face);
	float f = clamp((UV2.x - skull_forward.x) / skull_forward.y, -1.0, 1.0);
	float line = f > 0.0 ? mix(hairline.y, hairline.x, f) : mix(hairline.y, hairline.z, -f);
	float cap = smoothstep(line - 0.006, line + 0.006, rest.y) * hair_cap;
	col = mix(col, hair_color * 0.8, cap);
	col = mix(col, lining_color, step(rest.y, lining_below));
	ALBEDO = col;
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
}
