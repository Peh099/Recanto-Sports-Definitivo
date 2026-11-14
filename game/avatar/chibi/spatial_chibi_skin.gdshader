// spatial_chibi_skin — skin of the chibi athlete with a procedural face.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md, Etapa 3.
//
// Target: Forward+ desktop (Windows). Budget: no texture samples; ~60 ALU ops
// per face pixel, all of it masked off outside the face.
//
// The mesh stores its rest position in the UVs (tools/blender/build_atleta_chibi.py):
// UV = rest (x, z), UV2.x = rest y, Blender axes in meters, -y is the front.
// Features are signed-distance shapes in the face plane, so every one is a
// uniform: style, size and color stay customizable and stay sharp up close.
// The eye_style / mouth_style branches depend only on uniforms, so every pixel
// of a draw takes the same path (no divergence).
shader_type spatial;

group_uniforms colors;
uniform vec3 skin_color : source_color = vec3(0.72, 0.47, 0.31);
uniform vec3 eye_color : source_color = vec3(0.10, 0.07, 0.07);
uniform vec3 brow_color : source_color = vec3(0.08, 0.06, 0.06);
uniform vec3 lip_color : source_color = vec3(0.25, 0.12, 0.10);
uniform vec3 blush_color : source_color = vec3(0.85, 0.42, 0.38);
uniform float blush_amount : hint_range(0.0, 1.0) = 0.25;

group_uniforms layout;
// Rest-space anchor of the face (meters); matches HEAD_* in the generator.
uniform vec2 face_center = vec2(0.0, 0.772);
// Features are drawn only where rest y is in front of this plane.
uniform float face_front_y = -0.08;
uniform float eye_spacing : hint_range(0.04, 0.11) = 0.074;
uniform float brow_lift : hint_range(0.0, 0.03) = 0.0;
uniform float mouth_drop : hint_range(0.06, 0.12) = 0.085;

group_uniforms style;
uniform float eye_size : hint_range(0.6, 1.5) = 1.0;
uniform int eye_style : hint_range(0, 3) = 0;   // 0 classic, 1 round, 2 almond, 3 narrow
// Heavy upper lid: how far it comes down over the eye (0 = open) and its slant
// (+ = lower toward the nose, the determined look of the reference models).
uniform float lid_drop : hint_range(0.0, 0.6) = 0.3;
uniform float lid_tilt : hint_range(-0.6, 0.6) = 0.35;
uniform float brow_size : hint_range(0.5, 1.6) = 1.0;
uniform float brow_angle : hint_range(-0.6, 0.6) = 0.28;  // + = determined (inner end low)
uniform int mouth_style : hint_range(0, 6) = 0;
uniform float nose_shadow : hint_range(0.0, 1.0) = 0.35;
group_uniforms;

const vec3 SCLERA = vec3(0.97, 0.96, 0.94);
const vec3 LID_INK = vec3(0.04, 0.03, 0.03);

// Ellipse distance approximation; accurate near the outline, which is all we draw.
float sd_ellipse(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

// Tapered stroke from a (radius ra) to b (radius rb).
float sd_stroke(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}

// Anti-aliased coverage of a distance field (1 inside, 0 outside).
float fill(float d) {
	float w = max(fwidth(d), 1e-5);
	return 1.0 - smoothstep(-w, w, d);
}

vec2 eye_radius() {
	vec2 r = vec2(0.036, 0.030);
	if (eye_style == 1) r = vec2(0.032, 0.032);
	else if (eye_style == 2) r = vec2(0.040, 0.024);
	else if (eye_style == 3) r = vec2(0.040, 0.016);
	return r * eye_size;
}

// One eye in local space (+x points away from the nose). Returns rgb + coverage.
vec4 eye(vec2 p) {
	vec2 r = eye_radius();
	float outline = sd_ellipse(p, r);
	// The lid is a slanted line; the eye only shows below it.
	float lid_y = r.y * (1.0 - 2.0 * lid_drop) + lid_tilt * p.x;
	float below_lid = p.y - lid_y;                       // < 0 under the lid line
	float open_eye = max(outline, below_lid);
	float white = fill(open_eye);
	// Big dark iris that fills most of the opening, as in the reference models.
	vec2 iris_c = vec2(-0.003, -0.003) * eye_size;
	float iris_r = min(r.x, r.y) * 0.92 + 0.004 * eye_size;
	float iris = fill(length(p - iris_c) - iris_r) * white;
	float pupil = fill(length(p - iris_c) - iris_r * 0.55) * white;
	float shine = fill(length(p - iris_c - vec2(0.009, 0.004) * eye_size) - 0.0055 * eye_size) * white;
	float shine2 = fill(length(p - iris_c - vec2(-0.008, -0.011) * eye_size) - 0.0024 * eye_size) * white;
	// Thick lid line where the lid crosses the eye, extending past the outer corner.
	float lid_line = fill(abs(below_lid) - 0.0048 * eye_size) * fill(abs(p.x) - r.x * 1.12);
	float lower = fill(abs(outline) - 0.0016 * eye_size) * step(p.y, 0.0) * 0.6;
	vec3 c = mix(SCLERA, eye_color * 1.4 + 0.03, iris);
	c = mix(c, vec3(0.015), pupil);
	c = mix(c, vec3(1.0), max(shine, shine2 * 0.8));
	float line = max(lid_line, lower);
	c = mix(c, LID_INK, line);
	return vec4(c, max(white, line));
}

// Brow in the same local space as eye(); brow_angle lowers the inner end.
float brow(vec2 p) {
	// Low and close to the eye, thick at the inner end, tapering outward.
	vec2 inner = vec2(-0.032, 0.036 - brow_angle * 0.018 + brow_lift);
	vec2 outer = vec2(0.030, 0.042 + brow_angle * 0.010 + brow_lift);
	float arch = 0.004 * (1.0 - pow(abs(p.x / 0.032), 2.0));
	return fill(sd_stroke(p - vec2(0.0, arch), inner, outer, 0.0068 * brow_size, 0.0028 * brow_size));
}

// Mouth coverage; p is relative to the mouth center.
float mouth(vec2 p) {
	float d;
	if (mouth_style == 0) {          // smile
		d = max(abs(p.y - (0.010 * pow(p.x / 0.022, 2.0) - 0.004)) - 0.0026, abs(p.x) - 0.022);
	} else if (mouth_style == 1) {   // neutral
		d = sd_segment(p, vec2(-0.016, 0.0), vec2(0.016, 0.0)) - 0.0024;
	} else if (mouth_style == 2) {   // frown
		d = max(abs(p.y - (-0.008 * pow(p.x / 0.02, 2.0) + 0.004)) - 0.0025, abs(p.x) - 0.02);
	} else if (mouth_style == 3) {   // angry
		d = min(sd_segment(p, vec2(-0.018, 0.003), vec2(0.0, -0.002)), sd_segment(p, vec2(0.0, -0.002), vec2(0.018, 0.003))) - 0.0026;
	} else if (mouth_style == 4) {   // smirk
		d = max(abs(p.y - 0.012 * pow(max(p.x, 0.0) / 0.022, 2.0)) - 0.0025, abs(p.x - 0.002) - 0.02);
	} else if (mouth_style == 5) {   // surprised
		d = abs(sd_ellipse(p, vec2(0.009, 0.012))) - 0.0022;
	} else {                          // small smile
		d = max(abs(p.y - (0.006 * pow(p.x / 0.014, 2.0) - 0.002)) - 0.0022, abs(p.x) - 0.014);
	}
	return fill(d);
}

void fragment() {
	vec2 q = UV - face_center;      // rest (x, z) relative to the face
	float on_face = step(UV2.x, face_front_y);
	vec2 local = vec2(abs(q.x) - eye_spacing, q.y);   // mirrored: both eyes share one shape
	vec4 ey = eye(local);
	float br = brow(local);
	float blush = 1.0 - smoothstep(0.0, 0.03, length(local - vec2(0.008, -0.050)));
	float nose = 1.0 - smoothstep(0.0, 0.014, length(vec2(q.x * 1.3, q.y + 0.052)));
	float lips = mouth(vec2(q.x, q.y + mouth_drop));

	vec3 col = skin_color;
	col = mix(col, blush_color, blush * blush_amount * on_face);
	col *= 1.0 - nose * nose_shadow * 0.25 * on_face;
	col = mix(col, brow_color, br * on_face);
	col = mix(col, ey.rgb, ey.a * on_face);
	col = mix(col, lip_color, lips * on_face);
	ALBEDO = col;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
}
