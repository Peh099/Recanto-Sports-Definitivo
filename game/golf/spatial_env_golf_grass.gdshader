// Grass clumps of the golf courses (game/golf/campo_golfe.gd _tufts): thin
// blades, darker at the root and lighter at the tip, swaying in the wind.
// The clump's tint (sRGB) comes from its MultiMesh instance custom data.
//
// Recanto Sports golf (Claude Code with Pedro Campos). Target: Forward+,
// desktop; budget: no texture reads, a few ALU ops per vertex.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

group_uniforms wind;
/** How far a blade tip leans in the wind (m). */
uniform float sway = 0.07;
/** Gust speed (radians per second). */
uniform float speed = 1.8;
group_uniforms;

// How much darker a blade is at its root than at its tip.
const float ROOT_SHADE = 0.55;

varying float tip;
varying vec3 tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tip = UV.y;
	tint = pow(INSTANCE_CUSTOM.rgb, vec3(2.2));
	// The tip moves most: a squared falloff keeps the root planted.
	float bend = tip * tip;
	float gust = sin(TIME * speed + world.x * 0.31 + world.z * 0.23) + 0.4 * sin(TIME * speed * 2.3 + world.z * 0.9);
	VERTEX.x += gust * sway * bend;
	VERTEX.z += gust * sway * 0.5 * bend;
}

void fragment() {
	ALBEDO = tint * mix(ROOT_SHADE, 1.12, tip);
	ROUGHNESS = 0.86;
	BACKLIGHT = vec3(0.24, 0.34, 0.08);
}
