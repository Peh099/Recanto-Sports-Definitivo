shader_type spatial;
uniform vec4 leaf_tint : source_color = vec4(0.25, 0.43, 0.17, 1.0);
varying vec3 canopy;

void vertex() {
	canopy = VERTEX;
}

void fragment() {
	vec3 tile = floor(canopy * 43.0);
	float patches = fract(sin(dot(tile, vec3(13.1, 39.7, 57.2))) * 3758.1);
	float veins = sin(canopy.x * 58.0 + canopy.y * 31.0) * sin(canopy.z * 61.0);
	ALBEDO = leaf_tint.rgb * (0.73 + 0.37 * patches + 0.16 * canopy.y + 0.08 * veins);
	ROUGHNESS = 0.91;
}
