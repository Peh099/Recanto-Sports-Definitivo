shader_type sky;

void sky() {
	float height = max(EYEDIR.y, 0.0);
	vec3 horizon = vec3(0.92, 0.54, 0.35);
	vec3 zenith = vec3(0.17, 0.24, 0.44);
	vec3 sky_color = mix(horizon, zenith, smoothstep(0.0, 0.65, height));
	vec3 sun_direction = normalize(vec3(0.28, 0.105, -1.0));
	float toward_sun = max(dot(EYEDIR, sun_direction), 0.0);
	sky_color += vec3(0.31, 0.16, 0.045) * pow(toward_sun, 18.0);
	sky_color += vec3(0.85, 0.64, 0.31) * smoothstep(0.99935, 0.99972, toward_sun);
	float wisps = sin(EYEDIR.x * 21.0 + EYEDIR.z * 17.0 + sin(height * 32.0) * 1.8);
	float cloud = smoothstep(0.63, 0.94, wisps) * smoothstep(0.035, 0.11, height)
		* (1.0 - smoothstep(0.11, 0.26, height));
	COLOR = mix(sky_color, vec3(0.98, 0.65, 0.48), cloud * 0.26);
}
