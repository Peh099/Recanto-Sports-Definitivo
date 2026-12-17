// spatial_athlete_face — skin of the base athlete with the eyes, brows and mouth drawn on its face.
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

group_uniforms layout;
// Athletic layout (rest heights; athlete_build.gd shortens the crown above the
// eyes, so they end up near the middle of the head).
uniform vec2 eye_center = vec2(0.099, 0.804);
uniform float mouth_height = 0.709;
// Eyes and brows drawn at this size about the eye's center (1 = the old chibi face).
uniform float feature_scale : hint_range(0.4, 1.2) = 0.70;
// Soft shade under the tip of the nose: rest height and strength.
uniform float nose_height = 0.742;
uniform float nose_shade : hint_range(0.0, 1.0) = 0.5;
// Features only where the head faces forward: the front of the face is 0.148
// ahead of the axis; the mask fades in over the last few centimeters.
uniform float face_front = 0.148;
uniform float face_depth = 0.10;
uniform float face_min_height = 0.66;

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
// Below this rest height (m) the body is not drawn: a worn foot (the open
// sandal's, its own surface) replaces the body's foot there. Off when < 0.
uniform float foot_cut_below = -1.0;
group_uniforms covered;
// Skin under clothes sinks into itself, so a sleeve or a trouser leg that bends
// differently from the body never shows it (avatar_look.gd _cover_skin).
// Ends of the covered arm (0 shoulder, 1 elbow, 2 wrist; -1 bare), rest height
// of the covered leg's lower end and of the covered trunk (10/-10 bare).
uniform float cover_arm = -1.0;
uniform float cover_leg = 10.0;
uniform vec2 cover_trunk = vec2(10.0, -10.0);
uniform float cover_depth = 0.013;
// The shoulders are covered from this far (m) from the neck's axis out.
uniform float cover_neck = 10.0;
group_uniforms yoke;
// Under tops cut with a wide neck hole the bare shoulders are drawn as the
// top's own cloth up to a round collar at the base of the neck. 0 = off.
uniform float yoke_on : hint_range(0.0, 1.0) = 0.0;
uniform vec3 yoke_color : source_color = vec3(0.5);
// Collar radius (m) about the neck's axis (forward position) and the rest
// height of the shoulders at the collar, sloping down outward (the jaw is above).
uniform float yoke_radius = 0.056;
uniform float yoke_axis = 0.024;
uniform float yoke_top = 0.668;
// Half width of the yoke (m): the sleeves cover what is past it.
uniform float yoke_width = 0.135;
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

group_uniforms cartoon_life;
// Procedural facial animation driven by athlete_expression.gd:
// blink closes lids smoothly, eye_look darts pupils, expression_override
// triggers humorous reactions (-1 off, 0 happy, 1 excited, 2 effort, 3 wink, 4 dizzy).
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform vec2 eye_look = vec2(0.0);
uniform int expression_override : hint_range(-1, 4) = -1;
uniform float blush_strength : hint_range(0.0, 1.0) = 0.42;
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

// Per-style eye shape: x = half width, y = half height, z = lid drop (0 open), w = lid slant.
vec4 eye_shape(int st) {
	// Expressive, playful cartoon classic eye: open and lively with a slight confident slant.
	vec4 s = vec4(0.084, 0.068, 0.16, 0.16);
	if (st == 1) s = vec4(0.070, 0.072, 0.0, 0.0);
	else if (st == 2) s = vec4(0.090, 0.052, 0.14, -0.14);
	else if (st == 3) s = vec4(0.088, 0.036, 0.10, 0.08);
	else if (st == 4) s = vec4(0.086, 0.058, 0.56, 0.0);
	else if (st == 5) s = vec4(0.076, 0.084, 0.0, 0.0);
	else if (st == 6) s = vec4(0.074, 0.044, 0.0, 0.0);
	else if (st == 7) s = vec4(0.090, 0.056, 0.30, 0.46);
	else if (st == 8) s = vec4(0.080, 0.078, 0.0, 0.0);
	else if (st == 9) s = vec4(0.076, 0.068, 0.04, 0.0);
	s.xy *= eye_size;
	return s;
}

// One eye; p is relative to the eye center with +x pointing away from the nose.
// side_sign: -1 = avatar's right eye (viewer left), +1 = avatar's left eye (viewer right).
vec4 eye(vec2 p, float side_sign) {
	int st = eye_style;
	bool winking = expression_override == 3 && side_sign > 0.0;
	if (expression_override == 0) st = 6;       // happy ^ ^
	else if (expression_override == 1) st = 5;  // excited wide O_O
	else if (expression_override == 4) st = 5;  // dizzy wide

	vec4 shape = eye_shape(st);
	vec2 r = shape.xy;

	// Effort >_< squeezed cartoon chevron eyes!
	if (expression_override == 2) {
		float d1 = sd_stroke(p, vec2(-r.x * 0.72, 0.0), vec2(r.x * 0.72, r.y * 0.52), 0.008 * eye_size, 0.007 * eye_size);
		float d2 = sd_stroke(p, vec2(-r.x * 0.72, 0.0), vec2(r.x * 0.72, -r.y * 0.46), 0.008 * eye_size, 0.007 * eye_size);
		return vec4(INK, fill(min(d1, d2)));
	}
	// Happy closed arc ^ ^ or playful wink!
	if (st == 6 || winking) {
		float arch = winking ? 0.032 : 0.030;
		float y = arch * eye_size * (1.0 - pow(p.x / r.x, 2.0)) - 0.010 * eye_size;
		float arc = fill(curve_line(p, y, 0.0085 * eye_size, r.x * 0.96));
		return vec4(INK, arc);
	}
	// Blinking smoothly squashes eye open height down to a crisp closed lash curve.
	if (blink > 0.84) {
		float y = -0.014 * eye_size + 0.012 * eye_size * pow(p.x / r.x, 2.0);
		float arc = fill(curve_line(p, y, 0.0075 * eye_size, r.x * 0.98));
		return vec4(INK, arc);
	}
	float lid_drop = mix(shape.z, 0.94, smoothstep(0.0, 0.85, blink));
	float outline = sd_ellipse(p, r);
	float lid_y = r.y * (1.0 - 2.0 * lid_drop) + shape.w * p.x * (1.0 - blink);
	float below_lid = p.y - lid_y;
	float open_eye = max(outline, below_lid);
	float white = fill(open_eye);
	// Expressive iris with live eye_look tracking (eye_look.x is world-horizontal,
	// mirrored by side_sign so both eyes look the same direction!).
	float iris_scale = (st == 5) ? 0.56 : 0.76;
	vec2 look_off = vec2(eye_look.x * side_sign * 0.022, eye_look.y * 0.016);
	if (expression_override == 4) {
		look_off = vec2(side_sign * 0.018, side_sign * 0.018); // goofy crossed/dizzy pupils
	}
	vec2 iris_c = (vec2(-0.008, -0.006) + look_off) * eye_size;
	float iris_r = min(r.x, r.y) * iris_scale + 0.006 * eye_size;
	float iris = fill(length(p - iris_c) - iris_r) * white;
	float pupil = fill(length(p - iris_c) - iris_r * 0.52) * white;
	// Crisp cartoon double eye-sparkles on EVERY open eye style (gives life & charm!).
	float big = (st == 8 || expression_override == 1) ? 1.45 : 1.05;
	float shine = fill(length(p - iris_c - vec2(0.016, 0.016) * eye_size) - 0.012 * eye_size * big) * white;
	float shine2 = fill(length(p - iris_c - vec2(-0.014, -0.016) * eye_size) - 0.0065 * eye_size * big) * white;
	float lid_line = fill(abs(below_lid) - 0.0095 * eye_size) * fill(outline - 0.0075 * eye_size) * step(0.001, lid_drop + abs(shape.w));
	float top_line = fill(abs(outline) - 0.0065 * eye_size) * step(-0.01, p.y);
	// Bold comic rim around lower sclera for crisp cartoon readability from far away.
	float bottom_rim = fill(abs(outline) - 0.0028 * eye_size) * step(p.y, 0.0) * step(below_lid, 0.0) * 0.6;
	vec3 c = mix(SCLERA, eye_color, iris);
	c = mix(c, eye_color * 0.22, pupil);
	c = mix(c, vec3(1.0), max(shine, shine2));
	float no_lid = step(lid_drop + abs(shape.w), 0.001);
	float line = max(max(lid_line, bottom_rim), top_line * mix(white, 1.0, no_lid));
	if (st == 9) {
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

// Brow over the eye; p as in eye(). Moves dynamically with expressions!
float brow(vec2 p, float side_sign) {
	int est = eye_style;
	int bst = brow_style;
	float lift = 0.0;
	if (expression_override == 0) {
		lift = 0.012;
	} else if (expression_override == 1) {
		lift = 0.020;
		bst = 2;
	} else if (expression_override == 2) {
		bst = 4;
		lift = -0.008;
	} else if (expression_override == 3 && side_sign > 0.0) {
		lift = -0.006;
	} else if (expression_override == 4) {
		bst = 3;
		lift = 0.012;
	}
	vec4 shape = eye_shape(est);
	vec2 q = p - vec2(0.0, shape.y - 0.060 + lift);
	float w = brow_size;
	if (bst == 1) {          // thick straight
		return fill(sd_stroke(q, vec2(-0.08, 0.068), vec2(0.082, 0.07), 0.016 * w, 0.013 * w));
	} else if (bst == 2) {   // thin arched
		float arch = 0.022 * (1.0 - pow(q.x / 0.085, 2.0));
		return fill(sd_stroke(q - vec2(0.0, arch), vec2(-0.08, 0.06), vec2(0.088, 0.058), 0.0075 * w, 0.004 * w));
	} else if (bst == 3) {   // worried: inner end up
		return fill(sd_stroke(q, vec2(-0.08, 0.088), vec2(0.084, 0.058), 0.012 * w, 0.006 * w));
	} else if (bst == 4) {   // angry / effort: inner end down
		return fill(sd_stroke(q, vec2(-0.08, 0.036), vec2(0.086, 0.09), 0.015 * w, 0.006 * w));
	} else if (bst == 5) {   // short round
		return fill(sd_ellipse(q - vec2(-0.028, 0.072), vec2(0.032, 0.015) * w));
	}
	// Natural: friendly expressive cartoon brow with gentle arch.
	float slant = shape.w * 0.55 + 0.06;
	vec2 inner = vec2(-0.082, 0.062 - slant * 0.045);
	vec2 outer = vec2(0.086, 0.062 + slant * 0.045);
	float arch = 0.012 * (1.0 - pow(abs(p.x / 0.09), 2.0));
	return fill(sd_stroke(q - vec2(0.0, arch), inner, outer, 0.013 * w, 0.0065 * w));
}

// Mouth color and coverage; p relative to the mouth center.
vec4 mouth(vec2 p) {
	int mst = mouth_style;
	if (expression_override == 0) mst = 8;       // big laugh!
	else if (expression_override == 1) mst = 5;  // surprised O!
	else if (expression_override == 2) mst = 7;  // clenched toothy grin!
	else if (expression_override == 3) mst = 4;  // cheeky smirk!
	else if (expression_override == 4) mst = 5;  // dizzy O!

	float d;
	if (mst == 0) {          // smile (wider, warmer cartoon smile)
		d = curve_line(p, 0.021 * pow(p.x / 0.050, 2.0) - 0.007, 0.0052, 0.050);
	} else if (mst == 1) {   // neutral
		d = sd_segment(p, vec2(-0.034, 0.0), vec2(0.034, 0.0)) - 0.0046;
	} else if (mst == 2) {   // frown
		d = curve_line(p, -0.016 * pow(p.x / 0.04, 2.0) + 0.008, 0.0048, 0.04);
	} else if (mst == 3) {   // angry
		d = min(sd_segment(p, vec2(-0.038, 0.006), vec2(0.0, -0.004)), sd_segment(p, vec2(0.0, -0.004), vec2(0.038, 0.006))) - 0.0048;
	} else if (mst == 4) {   // smirk
		d = max(abs(p.y - 0.026 * pow(max(p.x, 0.0) / 0.048, 2.0)) - 0.005, abs(p.x - 0.004) - 0.046);
	} else if (mst == 5) {   // surprised (filled cartoon O mouth with tongue peek)
		float oval = sd_ellipse(p, vec2(0.022, 0.027));
		float hole = fill(oval);
		float rim = fill(abs(oval) - 0.004);
		vec3 c = mix(MOUTH_INSIDE, TONGUE, fill(sd_ellipse(p - vec2(0.0, -0.016), vec2(0.014, 0.009))));
		c = mix(c, lip_color, rim);
		return vec4(c, max(hole, rim));
	} else if (mst == 7 || mst == 8) {
		// Open "D" shape: flat top, round bottom. 7 shows teeth, 8 a wide laugh.
		float half_w = mst == 7 ? 0.046 : 0.056;
		float depth = mst == 7 ? 0.028 : 0.046;
		float bottom = -depth * (1.0 - pow(p.x / half_w, 2.0)) + 0.005;
		float inside = max(max(p.y - 0.007, bottom - p.y), abs(p.x) - half_w);
		float hole = fill(inside);
		float rim = fill(abs(inside) - 0.004);
		vec3 c = mst == 7 ? TEETH : MOUTH_INSIDE;
		if (mst == 7) {
			c = mix(c, lip_color, fill(abs(p.y - (bottom * 0.5 + 0.003)) - 0.0018));
		} else {
			c = mix(c, TEETH, fill(max(p.y - 0.007, -0.006 - p.y)) * hole);
			c = mix(c, TONGUE, fill(sd_ellipse(p - vec2(0.0, -0.032), vec2(0.028, 0.014))));
		}
		c = mix(c, lip_color, rim);
		return vec4(c, max(hole, rim));
	} else if (mst == 9) {   // tongue out
		float smile = fill(curve_line(p, 0.014 * pow(p.x / 0.040, 2.0) - 0.004, 0.0046, 0.040));
		float tongue = fill(sd_ellipse(p - vec2(0.008, -0.015), vec2(0.015, 0.017))) * step(p.y, -0.002);
		vec3 c = mix(lip_color, TONGUE, tongue * (1.0 - smile));
		return vec4(c, max(smile, tongue));
	} else if (mst == 10) {  // cat ":3"
		float x = abs(p.x) - 0.017;
		d = curve_line(vec2(x, p.y), 0.011 * pow(x / 0.017, 2.0) - 0.008, 0.0042, 0.017);
	} else if (mst == 11) {  // whistle
		d = abs(sd_ellipse(p - vec2(0.012, 0.0), vec2(0.010, 0.011))) - 0.0038;
	} else if (mst == 12) {  // side line
		d = sd_segment(p, vec2(-0.03, -0.006), vec2(0.032, 0.006)) - 0.0045;
	} else {                          // small smile
		d = curve_line(p, 0.012 * pow(p.x / 0.030, 2.0) - 0.004, 0.0045, 0.030);
	}
	return vec4(lip_color, fill(d));
}

// 1 on the skin hidden so deep under a top (shoulders, upper half of the
// sleeve) that it is not drawn: there the cloth and the body bend too
// differently for sinking alone, and no opening looks in that far.
varying float buried;

// x: share (0..1) of the skin point at rest (x, height, depth) that is well inside
// the clothes; it fades out before every opening. y: the same for "buried".
vec2 cover(vec3 rest) {
	const vec3 SHOULDER = vec3(0.115, 0.598, 0.022);
	const vec3 ELBOW = vec3(0.270, 0.502, 0.024);
	const vec3 WRIST = vec3(0.361, 0.416, 0.066);
	vec3 p = vec3(abs(rest.x), rest.yz);
	vec3 upper = ELBOW - SHOULDER;
	vec3 lower = WRIST - ELBOW;
	float u = dot(p - SHOULDER, upper) / dot(upper, upper);
	float l = dot(p - ELBOW, lower) / dot(lower, lower);
	float along = length(p - ELBOW - lower * clamp(l, 0.0, 1.0)) < length(p - SHOULDER - upper * clamp(u, 0.0, 1.0))
		? 1.0 + max(l, 0.0) : min(u, 1.0);
	float on_arm = smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.64, 0.66, p.y))
		* max(smoothstep(0.15, 0.17, p.x), smoothstep(0.46, 0.50, p.y));
	float arm = on_arm * (1.0 - smoothstep(cover_arm - 0.28, cover_arm - 0.14, along));
	float off_arm = 1.0 - smoothstep(0.135, 0.150, p.x);
	float trunk = off_arm * smoothstep(cover_trunk.x + 0.008, cover_trunk.x + 0.030, p.y)
		* (1.0 - smoothstep(cover_trunk.y - 0.03, cover_trunk.y, p.y));
	float from_neck = length(vec2(p.x, p.z - 0.024));
	float shoulder = smoothstep(cover_neck, cover_neck + 0.012, from_neck) * smoothstep(0.47, 0.50, p.y)
		* (1.0 - smoothstep(0.674, 0.684, p.y)) * (1.0 - smoothstep(0.12, 0.24, u));
	float leg = off_arm * smoothstep(cover_leg + 0.012, cover_leg + 0.035, p.y) * (1.0 - smoothstep(0.37, 0.40, p.y));
	return vec2(max(max(arm, shoulder), max(trunk, leg)), max(shoulder, arm * (1.0 - smoothstep(cover_arm * 0.45, cover_arm * 0.55, along))));
}

void vertex() {
	float tuck = 1.0 - smoothstep(foot_tuck_below - 0.01, foot_tuck_below, UV.y);
	VERTEX -= NORMAL * foot_tuck_depth * tuck * step(0.0, foot_tuck_below);
	vec2 covered = cover(vec3(UV.x, UV.y, UV2.x));
	VERTEX -= NORMAL * cover_depth * covered.x;
	buried = covered.y;
}

void fragment() {
	vec2 rest = UV;   // (x, height)
	if (foot_cut_below >= 0.0 && rest.y < foot_cut_below) {
		discard;
	}
	if (buried > 0.9) {
		discard;
	}
	float side_sign = rest.x >= 0.0 ? 1.0 : -1.0;
	float on_face = smoothstep(face_front - face_depth, face_front - face_depth * 0.6, UV2.x) * step(face_min_height, rest.y);
	vec2 local = vec2(abs(rest.x) - eye_center.x, rest.y - eye_center.y);
	vec2 feature = local / feature_scale;
	vec4 ey = eye(feature, side_sign);
	float br = brow(feature, side_sign);
	vec4 lips = mouth(vec2(rest.x, rest.y - mouth_height));
	vec3 col = skin_tone * face_shade;
	// Warm cartoon cheek blush right under the outer edge of each eye.
	float blush_boost = (expression_override == 0 || expression_override == 3) ? 1.45 : 1.0;
	vec2 cheek_p = local - vec2(0.042, -0.072);
	float cheek = (1.0 - smoothstep(0.0, 1.0, length(cheek_p / vec2(0.048, 0.026)))) * on_face * blush_strength * blush_boost;
	vec3 blush_tint = mix(skin_tone * vec3(1.15, 0.68, 0.66), vec3(0.96, 0.44, 0.46), 0.35);
	col = mix(col, blush_tint, clamp(cheek * 0.55, 0.0, 0.55));
	vec2 nose_p = vec2(rest.x, rest.y - nose_height);
	float nose_line = 1.0 - smoothstep(0.0, 0.007, abs(nose_p.y - 6.0 * nose_p.x * nose_p.x));
	nose_line *= 1.0 - smoothstep(0.012, 0.024, abs(nose_p.x));
	col = mix(col, skin_tone * vec3(0.62, 0.52, 0.52), nose_line * nose_shade * on_face);
	col = mix(col, brow_color, br * on_face);
	col = mix(col, ey.rgb, ey.a * on_face);
	col = mix(col, lips.rgb, lips.a * on_face);
	float f = clamp((UV2.x - skull_forward.x) / skull_forward.y, -1.0, 1.0);
	float line = f > 0.0 ? mix(hairline.y, hairline.x, f) : mix(hairline.y, hairline.z, -f);
	float cap = smoothstep(line - 0.006, line + 0.006, rest.y) * hair_cap;
	col = mix(col, hair_color * 0.8, cap);
	col = mix(col, lining_color, step(rest.y, lining_below));
	float from_neck = length(vec2(rest.x, UV2.x - yoke_axis)) - yoke_radius;
	float yoke = (1.0 - fill(from_neck)) * step(rest.y, yoke_top - 0.4 * max(from_neck, 0.0))
		* step(0.54, rest.y) * step(abs(rest.x), yoke_width) * yoke_on;
	col = mix(col, yoke_color * mix(0.80, 1.0, smoothstep(0.007, 0.009, from_neck)), yoke);
	ALBEDO = col;
	ROUGHNESS = 0.72;
	SPECULAR = 0.25;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float lit = smoothstep(-0.06, 0.14, ndl * ATTENUATION);
	vec3 shadow_col = vec3(0.54, 0.48, 0.64);
	vec3 warm_col = vec3(1.06, 1.02, 0.96);
	// 1-pass Fresnel cartoon ink contour: crisp dark silhouette rim at zero extra draw-call cost.
	float ink = 1.0 - smoothstep(0.14, 0.27, ndv);
	vec3 base_lit = ALBEDO * mix(shadow_col, warm_col, lit);
	vec3 inked = mix(base_lit, vec3(0.06, 0.07, 0.14), ink * 0.82);
	DIFFUSE_LIGHT += inked * LIGHT_COLOR * 0.42;
	float rim = pow(1.0 - ndv, 3.0) * smoothstep(0.08, 0.55, ndl) * ATTENUATION * (1.0 - ink);
	SPECULAR_LIGHT += LIGHT_COLOR * mix(ALBEDO, vec3(1.0, 0.94, 0.85), 0.45) * rim * 0.12;
}
