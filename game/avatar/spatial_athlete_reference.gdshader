// spatial_athlete_reference — recolors the reduced reference athlete without losing its baked detail.
// Author: Recanto Sports (generated with Claude Code). Design: design/atleta-chibi-plano.md.
//
// Target: Forward+ desktop (Windows). Budget: 3 texture samples (color, normal,
// roughness), ~30 ALU ops.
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

void fragment() {
		float mip_bias = part == 2 ? -0.35 : 0.0;
	vec3 texel = texture(albedo_texture, UV, mip_bias).rgb;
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
	float roughness = texture(roughness_texture, UV, mip_bias).g;
	if (part == 2) {
		// Preserve the baked lace/sole highlights and the leather panel colors.
		float neutral = 1.0 - smoothstep(0.08, 0.32, max(max(texel.r, texel.g), texel.b) - min(min(texel.r, texel.g), texel.b));
		float light_detail = smoothstep(0.23, 0.72, luma) * neutral;
		col = mix(col, min(col * 1.10 + vec3(0.015), vec3(1.0)), light_detail);
		roughness = mix(roughness, max(roughness, 0.65), light_detail * 0.5);
	}
	ALBEDO = col;
	NORMAL_MAP = texture(normal_texture, UV, mip_bias).rgb;
	NORMAL_MAP_DEPTH = part == 2 ? 1.18 : 1.0;
	ROUGHNESS = roughness;
}
