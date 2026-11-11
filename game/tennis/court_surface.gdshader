shader_type spatial;
render_mode diffuse_burley;
uniform vec4 paint : source_color = vec4(0.12, 0.34, 0.44, 1.0);
float grain(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
    float fleck = grain(floor(UV * 1400.0));
    float wear = grain(floor(UV * 65.0));
    ALBEDO = paint.rgb * (0.94 + fleck * 0.08 + wear * 0.04);
    ROUGHNESS = 0.9;
}
