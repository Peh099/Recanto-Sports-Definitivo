shader_type spatial;
varying vec3 world_pos;
varying vec3 local_pos;
varying vec3 local_nrm;

void vertex() {
	local_pos = VERTEX;
	local_nrm = NORMAL;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Crisp walnut/espresso hardwood grain aligned cleanly along both long and short rails.
	float along = abs(local_nrm.x) > 0.5 ? world_pos.z : (abs(local_nrm.z) > 0.5 ? world_pos.x : (abs(world_pos.x) > 0.68 ? world_pos.z : world_pos.x));
	float across = abs(local_nrm.y) > 0.5 ? (abs(world_pos.x) > 0.68 ? world_pos.x : world_pos.z) : world_pos.y;
	float wave = sin(along * 9.0 + sin(across * 22.0) * 1.1) * 0.45;
	float rings = sin((across * 95.0 + wave * 6.0) + sin(along * 4.5) * 1.4);
	float fine = sin(across * 240.0 + along * 18.0) * 0.5 + 0.5;
	float grain = clamp(rings * 0.5 + 0.5, 0.0, 1.0);
	vec3 dark_wood = vec3(0.055, 0.036, 0.025);
	vec3 rich_wood = vec3(0.115, 0.072, 0.044);
	vec3 col = mix(dark_wood, rich_wood, grain * 0.72 + fine * 0.18);
	// Subtle darkening near the underside of the rail/apron for crisp edge definition.
	col *= mix(0.84, 1.04, smoothstep(-0.22, 0.06, local_pos.y));
	ALBEDO = col;
	ROUGHNESS = mix(0.30, 0.22, grain);
	SPECULAR = 0.52;
}
