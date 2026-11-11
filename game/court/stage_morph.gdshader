shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 base_color : source_color = vec4(0.6,0.6,0.6,1.0);
uniform float wave=0.0;
void fragment(){ALBEDO=base_color.rgb;ALPHA=base_color.a;}
