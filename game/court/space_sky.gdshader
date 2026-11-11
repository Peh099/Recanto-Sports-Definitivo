shader_type sky;

const vec3 ZENITH = vec3(0.013, 0.018, 0.055);
const vec3 HORIZON = vec3(0.055, 0.082, 0.19);
const float STARS = 1.0;

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	vec3 color = mix(HORIZON, ZENITH, smoothstep(0.0, 0.88, altitude));
	vec2 grid = SKY_COORDS * vec2(360.0, 180.0);
	vec2 cell = floor(grid);
	float seed = hash(cell);
	vec2 center = vec2(hash(cell + 23.0), hash(cell + 71.0)) * 0.46 + 0.27;
	float point = 1.0 - smoothstep(0.04, 0.18, length(fract(grid) - center));
	color += vec3(0.78, 0.87, 1.0) * point * step(0.976, seed) * smoothstep(0.02, 0.23, altitude) * STARS;
	COLOR = color;
}
