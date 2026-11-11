shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D feed;
uniform float feed_mix=0.0;
void fragment(){ALBEDO=mix(vec3(0.05,0.08,0.12),texture(feed,UV).rgb,feed_mix);ALPHA=1.0;}
