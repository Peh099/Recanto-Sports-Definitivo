// Ground of the golf courses (game/golf/campo_golfe.gd): the vertex colour is
// the kind's tint (sRGB) and UV.x its code; a shared noise adds the grain each
// kind has, so fairway, rough, green, sand and mud read apart up close and
// from afar. 0 tee, 1 fairway, 2 rough, 3 out of bounds, 4 bunker, 5 green,
// 6 fringe, 7 mud, 8 lake bed.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;

varying vec3 world;
varying flat float kind;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV.x;
}

vec3 to_linear(vec3 c) {
	return pow(c, vec3(2.2));
}

void fragment() {
	float broad = texture(detail, world.xz * 0.012).r;
	float mid = texture(detail, world.xz * 0.09).r;
	float fine = texture(detail, world.xz * 0.6).r;
	float speck = texture(detail, world.xz * 2.3).r;
	float shade = 1.0;
	float rough_surface = 0.95;
	int k = int(kind + 0.5);
	if (k == 0) {
		shade = 0.94 + 0.10 * fine;
	} else if (k == 1) {
		shade = 0.9 + 0.12 * broad + 0.06 * fine;
	} else if (k == 2) {
		shade = 0.74 + 0.16 * broad + 0.16 * mid + 0.18 * speck;
	} else if (k == 3) {
		shade = 0.66 + 0.2 * broad + 0.16 * mid + 0.22 * speck;
	} else if (k == 4) {
		shade = 0.9 + 0.06 * mid + 0.12 * speck;
		rough_surface = 1.0;
	} else if (k == 5) {
		shade = 0.98 + 0.04 * fine;
		rough_surface = 0.7;
	} else if (k == 6) {
		shade = 0.93 + 0.07 * fine;
	} else if (k == 7) {
		shade = 0.6 + 0.3 * mid + 0.2 * speck;
		rough_surface = 0.45;
	} else {
		shade = 0.7 + 0.2 * mid;
	}
	ALBEDO = to_linear(COLOR.rgb) * shade;
	ROUGHNESS = rough_surface;
	SPECULAR = 0.25;
}
