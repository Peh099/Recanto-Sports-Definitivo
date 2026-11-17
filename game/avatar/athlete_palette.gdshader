shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 skin_tone : source_color;
uniform vec4 uniform_tone : source_color;
uniform vec4 shoe_tone : source_color;
uniform bool recolor_shoe_only = false;
varying float height;

void vertex() {
	height = -VERTEX.z;

}

void fragment() {
	vec3 texel = texture(atlas, UV).rgb;
	float peak = max(texel.r, 0.001);
	float green = texel.g / peak;
	float blue = texel.b / peak;
	float red_cloth = smoothstep(0.12, 0.33, texel.r - texel.g)
		* (1.0 - smoothstep(0.15, 0.31, green));
	float skin = smoothstep(0.27, 0.48, green)
		* smoothstep(0.045, 0.14, texel.r - texel.g)
		* smoothstep(0.035, 0.19, green - blue);
	vec3 red_tone = mix(shoe_tone.rgb, uniform_tone.rgb, recolor_shoe_only ? 0.0 : smoothstep(0.10, 0.18, height));
	ALBEDO = mix(texel, red_tone * peak, red_cloth);
	ALBEDO = mix(ALBEDO, skin_tone.rgb * clamp(peak / 0.62, 0.0, 1.45), recolor_shoe_only ? 0.0 : skin);
	ROUGHNESS = 0.76;
}
