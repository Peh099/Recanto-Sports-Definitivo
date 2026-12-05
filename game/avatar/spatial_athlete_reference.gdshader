// spatial_athlete_reference — recolors the reduced reference athlete without losing its baked detail.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md.
//
// Target: Forward+ desktop (Windows). Three texture samples, ~30 ALU ops; the
// shoes add ~90 ALU ops for their analytic panels, stitching and bump.
//
// The baked color map (tools/blender/reduce_atleta_referencia.py) has red cloth,
// skin and dark hair. Each is found by its color, the same test as
// athlete_palette.gdshader, and replaced by a tone while the texel's brightness
// keeps the sculpted shading. `part` picks which recolors apply to a mesh part;
// it is a uniform, so the branch is the same for every pixel of a draw.
shader_type spatial;
// Both faces: the sculpted afro is an open shell; through its gaps the inner
// side shows (in hair color) instead of the background.
render_mode cull_disabled;

group_uniforms maps;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap_anisotropic;

group_uniforms tones;
// 0 = body/other (cloth + skin), 1 = sculpted hair, 2 = shoes, 3 = untouched,
// 4 = scalp. The base head is bald: scalp and stray hair texture are skin, and
// hair only comes from the chosen cut.
uniform int part : hint_range(0, 4) = 0;
uniform vec3 uniform_tone : source_color = vec3(0.85, 0.18, 0.16);
uniform vec3 shoe_tone : source_color = vec3(0.85, 0.18, 0.16);
uniform vec3 skin_tone : source_color = vec3(0.73, 0.47, 0.31);
uniform vec3 hair_tone : source_color = vec3(0.13, 0.10, 0.09);
// Brightness of the source red cloth and skin; a texel this bright gets the tone as is.
uniform float cloth_peak = 0.80;
uniform float skin_peak = 0.80;
// The sculpted hair's texture spans this luma range (measured: 5th–95th
// percentile 0.07–0.175). It is mapped onto shade_low..shade_high of the
// chosen tone, so curls keep their shading but no part of the hair stays black.
uniform vec2 hair_luma_range = vec2(0.06, 0.17);
uniform vec2 hair_shade = vec2(0.6, 1.2);
// Rest height (UV2.y, meters) above which dark texels are leftover hair painted
// on the skin; on the bald base head they become skin.
uniform float head_height = 0.64;
uniform float bald_shade : hint_range(0.5, 1.5) = 0.95;
group_uniforms;

// Sneaker layout in rest space (m): UV2 = (|x|, -y), UV = (height, 1 on the
// high-top); the shoes carry no atlas. Mirrors shoe_layout() in
// tools/blender/refinar_acessorios_corpo.py, which raises the same overlays in
// the mesh: change both together.
const float SHOE_SOLE_TOP = 0.031;      // midsole / upper seam
const float SHOE_OUTSOLE_TOP = 0.009;   // colored rubber under the midsole
const float SHOE_COLLAR_BAND = 0.097;   // high-top padded collar starts here
const float SHOE_LIP = 0.067;           // low-cut padded lip starts here
const float SHOE_LACE_HALF = 0.017;     // half width of the laces and tongue
const float SHOE_STITCH_INSET = 0.0024; // stitching inside each overlay edge
const float SHOE_STITCH_HALF = 0.00045;
const float SHOE_STITCH_PERIOD = 0.004;
const float SHOE_OVERLAY_RISE = 0.0006; // bevel height drawn by the bump
const float SHOE_STITCH_DEPTH = 0.0003;
const vec3 SHOE_IVORY = vec3(0.86, 0.84, 0.80);
const vec3 SHOE_RUBBER = vec3(0.90, 0.89, 0.86);
const vec3 SHOE_DARK = vec3(0.075, 0.075, 0.085);

// The last curves inward toward the heel.
float shoe_centre(float y) {
	return clamp(0.106 - 0.25 * (y - 0.005), 0.10, 0.13);
}

// Signed distances (negative inside) of the toe cap, side panel and heel counter.
vec3 shoe_layout(vec3 p) {
	float s = p.x - shoe_centre(p.y);
	float toe = p.y - (-0.116 + 10.0 * s * s);
	// Rounded rectangle over the quarters, clear of the instep.
	vec2 q = abs(vec2(p.y + 0.030, p.z - 0.040)) - vec2(0.024, 0.022) + 0.008;
	float panel = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.008;
	panel = max(panel, 0.028 - abs(s));
	float heel = length(vec2(p.y - 0.045, p.z + 0.005)) - 0.058;
	return vec3(toe, panel, heel);
}

// Antialiased band of half width `half_width` around distance 0.
float shoe_line(float distance, float half_width) {
	float aa = max(fwidth(distance), 0.0002);
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(distance));
}

// Dashes along `along`, merging into a solid line once they get too small to read.
float shoe_dashes(float along) {
	float blur = clamp(fwidth(along) / SHOE_STITCH_PERIOD * 2.0, 0.0, 1.0);
	float dash = 1.0 - smoothstep(0.55, 0.65, fract(along / SHOE_STITCH_PERIOD));
	return mix(dash, 0.6, blur);
}

void fragment() {
	vec3 texel = texture(albedo_texture, UV).rgb;
	float peak = max(texel.r, 0.001);
	float green = texel.g / peak;
	float blue = texel.b / peak;
	// Saturated red with little green: the jersey, shorts and shoe panels.
	float red_cloth = smoothstep(0.12, 0.33, texel.r - texel.g) * (1.0 - smoothstep(0.15, 0.31, green));
	// Warm, mid-saturation: skin.
	float skin = smoothstep(0.27, 0.48, green) * smoothstep(0.045, 0.14, texel.r - texel.g) * smoothstep(0.035, 0.19, green - blue);
	vec3 col = texel;
	float luma = dot(texel, vec3(0.299, 0.587, 0.114));
	vec3 bald = skin_tone * bald_shade;
	if (part == 0 || part == 2) {
		vec3 cloth = (part == 2 ? shoe_tone : uniform_tone) * (peak / cloth_peak);
		col = mix(col, cloth, red_cloth);
		col = mix(col, skin_tone * clamp(peak / skin_peak, 0.0, 1.45), skin * float(part == 0));
		float dark = 1.0 - smoothstep(0.10, 0.20, luma);
		float on_head = smoothstep(head_height - 0.01, head_height + 0.01, UV2.y);
		col = mix(col, bald, dark * on_head * float(part == 0));
	} else if (part == 1) {
		float t = smoothstep(hair_luma_range.x, hair_luma_range.y, luma);
		col = hair_tone * mix(hair_shade.x, hair_shade.y, t);
	} else if (part == 4) {
		col = bald;
	}
	float roughness = texture(roughness_texture, UV).g;
	float baked_relief = 1.0;
	if (part == 2) {
		// The sculpt's baked paint is uneven; every panel is drawn from the
		// layout instead, and only the laces keep the baked normal detail.
		vec3 p = vec3(UV2.x, -UV2.y, UV.x);
		float high = step(0.5, UV.y);
		float s = p.x - shoe_centre(p.y);
		vec3 d = shoe_layout(p);
		vec3 aa = max(fwidth(d), vec3(0.0002));
		float z_aa = max(fwidth(p.z), 0.0002);
		float y_aa = max(fwidth(p.y), 0.0002);
		float upper = smoothstep(SHOE_SOLE_TOP - z_aa, SHOE_SOLE_TOP + z_aa, p.z);
		vec3 inside = (vec3(1.0) - smoothstep(-aa, aa, d)) * upper;
		float overlay = max(inside.x, inside.y);
		col = shoe_tone;
		col = mix(col, shoe_tone * 0.86, inside.z * (1.0 - inside.y));
		col = mix(col, SHOE_IVORY, overlay);
		float lace = high * (1.0 - smoothstep(SHOE_LACE_HALF - aa.x, SHOE_LACE_HALF + aa.x, abs(s)))
			* smoothstep(-0.089 - y_aa, -0.089 + y_aa, p.y) * (1.0 - smoothstep(-0.003 - y_aa, -0.003 + y_aa, p.y))
			* smoothstep(0.044, 0.047, p.z);
		float collar = high * smoothstep(SHOE_COLLAR_BAND - z_aa, SHOE_COLLAR_BAND + z_aa, p.z);
		float lip = (1.0 - high) * smoothstep(SHOE_LIP - z_aa, SHOE_LIP + z_aa, p.z);
		col = mix(col, SHOE_DARK, max(lace, collar));
		col = mix(col, shoe_tone * 0.8, lip);
		// Midsole and colored outsole, split by level seams.
		float outsole = 1.0 - smoothstep(SHOE_OUTSOLE_TOP - z_aa, SHOE_OUTSOLE_TOP + z_aa, p.z);
		col = mix(mix(SHOE_RUBBER, shoe_tone * 0.78, outsole), col, upper);
		// Stitching just inside each overlay edge, along the sole and the collar.
		float along = p.x + p.y + p.z;
		float stitch = max(max(shoe_line(d.x + SHOE_STITCH_INSET, SHOE_STITCH_HALF) * step(d.y, 0.0),
				shoe_line(d.y + SHOE_STITCH_INSET, SHOE_STITCH_HALF)),
				shoe_line(d.z + SHOE_STITCH_INSET, SHOE_STITCH_HALF) * (1.0 - inside.y));
		stitch = max(stitch, shoe_line(p.z - SHOE_SOLE_TOP - SHOE_STITCH_INSET, SHOE_STITCH_HALF));
		stitch = max(stitch, high * shoe_line(p.z - SHOE_COLLAR_BAND + SHOE_STITCH_INSET, SHOE_STITCH_HALF));
		stitch *= upper * (1.0 - lace) * shoe_dashes(along);
		col = mix(col, col * 0.62, stitch);
		// Inside the shoe: dark lining.
		col = mix(SHOE_DARK * 1.4, col, float(FRONT_FACING));
		roughness = mix(mix(0.8, 0.55, upper), 0.7, overlay * 0.5);
		roughness = mix(roughness, 0.85, max(lace, collar));
		// Bevelled overlay edges and sunken stitches as a bump on the surface
		// normal (screen-space derivatives of the height field).
		float height = SHOE_OVERLAY_RISE * max(overlay, inside.z) - SHOE_STITCH_DEPTH * stitch
			- SHOE_STITCH_DEPTH * shoe_line(p.z - SHOE_SOLE_TOP, SHOE_STITCH_HALF * 1.5);
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
		vec3 bumped = normalize(abs(det) * NORMAL - grad);
		NORMAL = mix(NORMAL, bumped, float(FRONT_FACING) * step(1e-12, abs(det)));
		baked_relief = 0.0;
	}
	ALBEDO = col;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = baked_relief;
	ROUGHNESS = roughness;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float lit = smoothstep(-0.06, 0.14, ndl * ATTENUATION);
	vec3 shadow_col = vec3(0.50, 0.48, 0.66);
	vec3 warm_col = vec3(1.05, 1.02, 0.97);
	float ink = 1.0 - smoothstep(0.14, 0.27, ndv);
	vec3 inked = mix(ALBEDO * mix(shadow_col, warm_col, lit), vec3(0.06, 0.07, 0.14), ink * 0.80);
	DIFFUSE_LIGHT += inked * LIGHT_COLOR * 0.41;
	float rim = pow(1.0 - ndv, 3.0) * smoothstep(0.08, 0.55, ndl) * ATTENUATION * (1.0 - ink);
	SPECULAR_LIGHT += LIGHT_COLOR * mix(ALBEDO, vec3(1.0), 0.3) * rim * 0.10;
}
