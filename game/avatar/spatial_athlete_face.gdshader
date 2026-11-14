// spatial_athlete_face — skin of the base athlete with the eyes, brows and mouth drawn on its face.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md.
//
// Target: Forward+ desktop (Windows). Budget: no textures, ~70 ALU ops per pixel.
//
// tools/blender/rig_atleta_corpo.py stores the rest position of the bald,
// blank-faced body in the UVs: UV = (x, height), UV2.x = how far forward,
// meters, Godot avatar space. Features are signed-distance shapes on the
// front of the head (CORPO_SKULL / CORPO_FACE lines), so every
// style, size and color is a uniform. eye_style / mouth_style are uniforms:
// every pixel of a draw takes the same branch.
shader_type spatial;

group_uniforms colors;
uniform vec3 skin_tone : source_color = vec3(0.73, 0.47, 0.31);
// Brightness of the skin relative to skin_tone.
uniform float face_shade : hint_range(0.5, 1.5) = 1.0;
uniform vec3 eye_color : source_color = vec3(0.04, 0.03, 0.03);
uniform vec3 brow_color : source_color = vec3(0.04, 0.03, 0.03);
uniform vec3 lip_color : source_color = vec3(0.18, 0.08, 0.07);

group_uniforms layout;
// Chibi layout on a head centered at height 0.885: eyes 0.09 below the center, mouth 0.18.
uniform vec2 eye_center = vec2(0.122, 0.797);
uniform float mouth_height = 0.706;
// Features only where the head faces forward: the front of the face is 0.148
// ahead of the axis; the mask fades in over the last few centimeters.
uniform float face_front = 0.148;
uniform float face_depth = 0.10;
uniform float face_min_height = 0.66;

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
uniform int eye_style : hint_range(0, 3) = 0;    // 0 classic (the sculpt), 1 round, 2 almond, 3 narrow
uniform int mouth_style : hint_range(0, 6) = 0;
group_uniforms;

const vec3 SCLERA = vec3(0.96, 0.95, 0.93);
const vec3 INK = vec3(0.03, 0.025, 0.025);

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

// Per-style eye shape: x = half width, y = half height, z = lid drop (0 open), w = lid slant.
vec4 eye_shape() {
	vec4 s = vec4(0.088, 0.060, 0.42, 0.40);          // classic: heavy lid slanting to the nose
	if (eye_style == 1) s = vec4(0.068, 0.068, 0.0, 0.0);
	else if (eye_style == 2) s = vec4(0.090, 0.048, 0.18, -0.18);
	else if (eye_style == 3) s = vec4(0.088, 0.034, 0.10, 0.10);
	s.xy *= eye_size;
	return s;
}

// One eye; p is relative to the eye center with +x pointing away from the nose.
vec4 eye(vec2 p) {
	vec4 shape = eye_shape();
	vec2 r = shape.xy;
	float outline = sd_ellipse(p, r);
	float lid_y = r.y * (1.0 - 2.0 * shape.z) + shape.w * p.x;
	float below_lid = p.y - lid_y;
	float open_eye = max(outline, below_lid);
	float white = fill(open_eye);
	// Big dark iris looking slightly in and down, as sculpted.
	vec2 iris_c = vec2(-0.012, -0.010) * eye_size;
	float iris_r = min(r.x, r.y) * 0.92 + 0.008 * eye_size;
	float iris = fill(length(p - iris_c) - iris_r) * white;
	float pupil = fill(length(p - iris_c) - iris_r * 0.5) * white;
	// The classic style keeps the sculpt's flat black iris; the others get a highlight.
	float shine = fill(length(p - iris_c - vec2(0.018, 0.016) * eye_size) - 0.011 * eye_size) * white * float(eye_style != 0);
	float lid_line = fill(abs(below_lid) - 0.008 * eye_size) * fill(abs(p.x) - r.x * 1.08) * step(0.001, shape.z + abs(shape.w));
	float top_line = fill(abs(outline) - 0.006 * eye_size) * step(0.0, p.y);
	vec3 c = mix(SCLERA, eye_color, iris);
	c = mix(c, eye_color * 0.25, pupil);
	c = mix(c, vec3(1.0), shine);
	// Without a lid the eye's own top outline is the lash line.
	float no_lid = step(shape.z + abs(shape.w), 0.001);
	float line = max(lid_line, top_line * mix(white, 1.0, no_lid));
	c = mix(c, INK, line);
	return vec4(c, max(white, line));
}

// Thick brow over the eye, following the lid's slant.
float brow(vec2 p) {
	vec4 shape = eye_shape();
	float slant = shape.w * 0.9 + 0.12;
	vec2 inner = vec2(-0.085, 0.060 - slant * 0.06);
	vec2 outer = vec2(0.090, 0.060 + slant * 0.06);
	float arch = 0.008 * (1.0 - pow(abs(p.x / 0.09), 2.0));
	return fill(sd_stroke(p - vec2(0.0, arch + shape.y - 0.060), inner, outer, 0.013 * brow_size, 0.006 * brow_size));
}

// Mouth coverage; p relative to the mouth center.
float mouth(vec2 p) {
	float d;
	if (mouth_style == 0) {          // smile
		d = max(abs(p.y - (0.018 * pow(p.x / 0.045, 2.0) - 0.006)) - 0.0045, abs(p.x) - 0.045);
	} else if (mouth_style == 1) {   // neutral
		d = sd_segment(p, vec2(-0.034, 0.0), vec2(0.034, 0.0)) - 0.0042;
	} else if (mouth_style == 2) {   // frown
		d = max(abs(p.y - (-0.016 * pow(p.x / 0.04, 2.0) + 0.008)) - 0.0045, abs(p.x) - 0.04);
	} else if (mouth_style == 3) {   // angry
		d = min(sd_segment(p, vec2(-0.038, 0.006), vec2(0.0, -0.004)), sd_segment(p, vec2(0.0, -0.004), vec2(0.038, 0.006))) - 0.0045;
	} else if (mouth_style == 4) {   // smirk
		d = max(abs(p.y - 0.024 * pow(max(p.x, 0.0) / 0.045, 2.0)) - 0.0045, abs(p.x - 0.004) - 0.042);
	} else if (mouth_style == 5) {   // surprised
		d = abs(sd_ellipse(p, vec2(0.018, 0.024))) - 0.004;
	} else {                          // small smile
		d = max(abs(p.y - (0.011 * pow(p.x / 0.028, 2.0) - 0.004)) - 0.004, abs(p.x) - 0.028);
	}
	return fill(d);
}

void fragment() {
	vec2 rest = UV;   // (x, height)
	float on_face = smoothstep(face_front - face_depth, face_front - face_depth * 0.6, UV2.x) * step(face_min_height, rest.y);
	vec2 local = vec2(abs(rest.x) - eye_center.x, rest.y - eye_center.y);
	vec4 ey = eye(local);
	float br = brow(local);
	float lips = mouth(vec2(rest.x, rest.y - mouth_height));
	vec3 col = skin_tone * face_shade;
	col = mix(col, brow_color, br * on_face);
	col = mix(col, ey.rgb, ey.a * on_face);
	col = mix(col, lip_color, lips * on_face);
	float f = clamp((UV2.x - skull_forward.x) / skull_forward.y, -1.0, 1.0);
	float line = f > 0.0 ? mix(hairline.y, hairline.x, f) : mix(hairline.y, hairline.z, -f);
	float cap = smoothstep(line - 0.006, line + 0.006, rest.y) * hair_cap;
	col = mix(col, hair_color * 0.8, cap);
	ALBEDO = col;
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
}
