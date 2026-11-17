shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 feature_color : source_color;
uniform vec4 eye_tone : source_color;
uniform int eye_style = 0;
uniform vec4 brow_tone : source_color;
uniform float brow_size = 0.0;
uniform float eye_scale = 1.0;
uniform bool hair_surface = false;
uniform bool shaved = false;
uniform bool skin_surface = false;
uniform bool uniform_surface = false;
uniform bool inspect_body = false;
uniform bool split_uniform = false;
uniform bool clothing_piece = false;
uniform int kit_pattern = 0;
uniform vec4 kit_base : source_color;
uniform vec4 kit_accent : source_color;
uniform vec4 uniform_tint : source_color = vec4(1.0);
uniform bool cleanup_crown = false;
uniform bool mouth_surface = false;
uniform vec4 skin_color : source_color;
varying vec3 sculpt;
varying vec3 cheek_normal;

void vertex() {
	sculpt = VERTEX;
	vec3 rounded_face = normalize(vec3(VERTEX.x * 2.4, 0.80, (-VERTEX.z - 0.745) * -2.8));
	cheek_normal = normalize(MODELVIEW_NORMAL_MATRIX * rounded_face);
}

void fragment() {
	vec3 texel = texture(atlas, UV).rgb;
	float peak = max(max(texel.r, texel.g), texel.b);
	float height = -sculpt.z;
	// The new scalp fills the nape. Clip the leftover sculpted strands
	// outside its rear contour even when their atlas pixels are light.
	vec3 nape = vec3(sculpt.x / 0.192, (sculpt.y - 0.004) / 0.191,
		(height - 0.779) / 0.155);
	bool behind_ear = sculpt.y < -0.092 && height > 0.627 && height < 0.855;
	if (!inspect_body && behind_ear && dot(nape, nape) > 1.015) {
		discard;
	}
	// Bare limbs are geometric regions. Shadows in the atlas must not affect ownership.
	// Follow the inner edge of the arm from the wrist to the armhole.
	float arm_edge = mix(0.155, 0.090, smoothstep(0.36, 0.56, height));
	bool arm_skin = height > 0.32 && height < 0.615 && abs(sculpt.x) > arm_edge;
	// Include the folded skin at both edges of the armhole. Keep saturated
	// jersey red and the neutral piping outside this transition.
	bool armhole = height > 0.455 && height < 0.618
		&& abs(sculpt.x) > mix(0.081, 0.055, smoothstep(0.48, 0.59, height))
		&& texel.g > texel.r * 0.19 && texel.r - texel.b > 0.005
		&& texel.g > texel.b;
	// Deep folds retain warm baked shadows even where the atlas is nearly black.
	bool axilla_shadow = height > 0.482 && height < 0.588
		&& abs(sculpt.x) > 0.061 && abs(sculpt.y) < 0.077
		&& texel.r > texel.g && texel.g > texel.b
		&& texel.g >= texel.r * 0.14;
	bool neck = height >= 0.556 && height < 0.630 && abs(sculpt.x) < 0.053
		&& texel.g > texel.r * 0.42 && texel.g - texel.b > 0.012;
	bool leg_skin = height > 0.155 && height < 0.318;
	bool inner_arm = height > 0.487 && height < 0.565 && abs(sculpt.x) > 0.089
		&& abs(sculpt.y) < 0.036;
	bool exposed_skin = arm_skin || inner_arm || axilla_shadow || armhole || neck || leg_skin;
	bool uniform_region = height > 0.20 && height < 0.595 && abs(sculpt.x) < 0.145;
	bool textile = texel.g <= texel.r * 0.31 || peak - min(min(texel.r, texel.g), texel.b) < 0.07;
	bool fabric = uniform_region && !exposed_skin && (uniform_surface || textile);
	if (split_uniform && fabric != clothing_piece) {
		discard;
	}
	if (clothing_piece) {
		ALBEDO = texel * uniform_tint.rgb;
		if (kit_pattern > 0) {
			float side = abs(sculpt.x);
			float piping = smoothstep(0.081, 0.086, side) * (1.0 - smoothstep(0.103, 0.109, side));
			float diagonal = 1.0 - smoothstep(0.008, 0.015, abs(height - (0.43 + sculpt.x * 0.56)));
			float collar = 1.0 - smoothstep(0.005, 0.010, abs(height - (0.532 + side * 0.60)));
			collar *= step(side, 0.070) * smoothstep(0.015, 0.053, sculpt.y);
			float stripe = kit_pattern == 1 ? piping : diagonal;
			if (kit_pattern == 3) {
				stripe = max(collar, piping * (1.0 - smoothstep(0.31, 0.35, height)));
			} else if (kit_pattern == 4) {
				float band = 1.0 - smoothstep(0.013, 0.018, abs(height - 0.485));
				stripe = max(collar, band);
			}
			ALBEDO = mix(kit_base.rgb, kit_accent.rgb, stripe);
			if (kit_pattern <= 2) {
				float print_detail = smoothstep(0.54, 0.78, min(min(texel.r, texel.g), texel.b));
				ALBEDO = mix(ALBEDO, vec3(0.91), print_detail);
			}
		}
	} else if (skin_surface || exposed_skin) {
		ALBEDO = skin_color.rgb;
	} else if (uniform_surface) {
		// The atlas split also caught warm pixels beneath the jaw.
		ALBEDO = height > 0.59 ? skin_color.rgb : texel * uniform_tint.rgb;
	} else if (cleanup_crown) {
		bool crown = height > 0.82 || (height > 0.59 && sculpt.y < 0.035);
		bool stray_hair = height > 0.78 && abs(sculpt.x) > 0.17;
		if ((crown || stray_hair) && peak < 0.37) {
			discard;
		}
		// Recover skin pixels on atlas triangles shared with another material.
		float warmth = texel.g - texel.b;
		float skin_mask = smoothstep(0.022, 0.062, warmth)
			* smoothstep(0.06, 0.14, texel.r)
			* smoothstep(0.21, 0.32, texel.g / max(texel.r, 0.001));
		bool body_region = height > 0.12 && (height < 0.36 || height > 0.58 || abs(sculpt.x) > 0.13);
		float jaw = step(0.57, height) * (1.0 - smoothstep(0.668, 0.695, height))
			* smoothstep(0.003, 0.019, warmth);
		ALBEDO = mix(texel, skin_color.rgb, body_region ? max(skin_mask, jaw) : 0.0);
	} else if (mouth_surface) {
		ALBEDO = skin_color.rgb;
	} else if (hair_surface) {
		// Preserve the baked hairline below the replacement scalp.
		if (height > 0.81 || (height > 0.59 && sculpt.y < 0.10)) {
			discard;
		}
		ALBEDO = (shaved || height < 0.70) ? skin_color.rgb : feature_color.rgb * (0.67 + 0.65 * sqrt(peak));
	} else {
		ALBEDO = texel;
	}
	if (!hair_surface && !mouth_surface && !uniform_surface && !clothing_piece && height > 0.65 && height < 0.88 && sculpt.y > 0.025) {
		vec2 eye = vec2(abs(sculpt.x) - 0.104, height - 0.751);
		float lid = eye.y - eye.x * 0.27;
		float zone = length(eye / vec2(0.079, 0.045));
		float dark = 1.0 - smoothstep(0.07, 0.29, peak);
		float brow_line = eye.y - eye.x * 0.46 - 0.037;
		float brow = (1.0 - smoothstep(0.009, 0.020, abs(brow_line)))
			* (1.0 - smoothstep(0.063, 0.080, abs(eye.x))) * dark;
		ALBEDO = mix(ALBEDO, brow_tone.rgb, brow);
		if (eye_style == 0) {
			// Use the original atlas silhouette and preserve its highlights.
			float iris = (1.0 - smoothstep(0.94, 1.045, zone))
				* (1.0 - smoothstep(0.018, 0.025, lid)) * dark;
			// Keep the selected skin as the base; sample the atlas only inside the eye.
			float eye_boundary = (1.0 - smoothstep(0.91, 1.08, zone))
				* (1.0 - smoothstep(0.016, 0.025, lid));
			float sclera = smoothstep(0.62, 0.85, min(min(texel.r, texel.g), texel.b));
			ALBEDO = mix(ALBEDO, texel, eye_boundary * sclera);
			ALBEDO = mix(ALBEDO, eye_tone.rgb, iris * (1.0 - brow));
		} else {
			float size = eye_scale;
			float x = eye.x / (0.056 * size);
			float tip = sqrt(max(0.0, 1.0 - x * x));
			float slope = eye_style == 2 ? 0.36 : (eye_style == 1 ? 0.14 : 0.28);
			float depth = eye_style == 1 ? 0.037 : (eye_style == 3 ? 0.015 : 0.027);
			float upper = eye.x * slope + (eye_style == 1 ? 0.010 : 0.003) * tip;
			float lower = upper - depth * size * tip;
			float aa = clamp(fwidth(eye.y - upper), 0.0015, 0.0045);
			float taper = 1.0 - smoothstep(0.92, 1.03, abs(x));
			float fill = smoothstep(lower, lower + aa, eye.y)
				* (1.0 - smoothstep(upper - aa, upper, eye.y)) * taper;
			float upper_stroke = (1.0 - smoothstep(0.0028, 0.0028 + aa, abs(eye.y - upper))) * taper;
			float lower_stroke = (1.0 - smoothstep(0.0012, 0.0012 + aa, abs(eye.y - lower))) * taper;
			float socket = length((eye + vec2(0.0, 0.010)) / vec2(0.088, 0.055));
			float front_fade = smoothstep(0.025, 0.115, sculpt.y);
			float cheek_fade = smoothstep(0.665, 0.714, height);
			float old_eye = front_fade * cheek_fade * (1.0 - smoothstep(0.88, 1.36, socket))
				* (1.0 - smoothstep(0.024, 0.034, lid)) * (1.0 - brow);
			vec3 ink = vec3(0.018, 0.012, 0.017);
			ALBEDO = mix(ALBEDO, skin_color.rgb, old_eye);
			NORMAL = normalize(mix(NORMAL, normalize(cheek_normal), old_eye * 0.48));
			ALBEDO = mix(ALBEDO, eye_tone.rgb, fill);
			ALBEDO = mix(ALBEDO, ink, max(upper_stroke, lower_stroke * 0.83));

			float arch = abs(brow_line - 0.004 * (1.0 - pow(clamp(eye.x / 0.063, -1.0, 1.0), 2.0)));
			float thickness = 0.008 + 0.003 * brow_size;
			float new_brow = (1.0 - smoothstep(thickness, thickness + 0.003, arch))
				* (1.0 - smoothstep(0.053, 0.069, abs(eye.x)));
			ALBEDO = mix(ALBEDO, brow_tone.rgb, new_brow);
		}
	}
	if (inspect_body && height < 0.62 && height > 0.15) {
		ALBEDO = skin_color.rgb;
	}
	ROUGHNESS = 0.76;
}
