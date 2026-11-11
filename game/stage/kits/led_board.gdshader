shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 col_bg : source_color = vec4(0.12,0.42,0.28,1.0);
void fragment(){ALBEDO=col_bg.rgb;ALPHA=1.0;}
