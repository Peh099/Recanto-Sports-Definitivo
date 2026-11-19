// Breaking wave of the Modo Caos (chaos_hazards.gd): UV.x runs across the
// wave, UV.y along its profile (0 at the base, 1 on the crest and lip).
// The crest wobbles, foam gathers on the crest and streaks down the face.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://game/volleyball/venues/chaos_noise.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.02, 0.30, 0.50);
uniform vec3 shallow : source_color = vec3(0.16, 0.70, 0.84);
uniform vec3 foam : source_color = vec3(0.94, 0.98, 1.0);

varying float crest;

void vertex() {
	crest = UV.y;
	float t = TIME;
	VERTEX.y += (sin(VERTEX.x * 2.3 + t * 3.1) * 0.07 + sin(VERTEX.x * 5.3 - t * 4.7) * 0.035) * crest;
	VERTEX.z += sin(VERTEX.x * 1.7 + t * 2.2) * 0.12 * crest;
}

void fragment() {
	vec2 p = vec2(UV.x * 9.0, UV.y * 3.0 - TIME * 0.9);
	float n = chaos_fbm(p);
	vec3 water = mix(deep, shallow, smoothstep(0.05, 0.85, crest + (n - 0.5) * 0.2));
	float cap = smoothstep(0.74, 0.92, crest + (n - 0.5) * 0.35);
	float streaks = smoothstep(0.62, 0.74, chaos_noise(vec2(UV.x * 34.0, UV.y * 5.0 - TIME * 2.4)))
		* smoothstep(0.25, 0.85, crest);
	float toe = smoothstep(0.32, 0.2, crest) * smoothstep(0.55, 0.75, chaos_noise(vec2(UV.x * 20.0, TIME * 1.5)));
	float white = clamp(cap + streaks * 0.55 + toe * 0.7, 0.0, 1.0);
	ALBEDO = mix(water, foam, white);
	ROUGHNESS = mix(0.06, 0.75, white);
	SPECULAR = 0.65;
	RIM = 0.35;
	RIM_TINT = 0.6;
}
