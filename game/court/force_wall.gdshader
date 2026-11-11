shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.3,0.7,1.0,0.18);
void fragment(){ALBEDO=tint.rgb;ALPHA=tint.a*0.35;}
