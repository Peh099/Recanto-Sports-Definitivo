shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 color : source_color = vec4(1.0,0.9,0.75,1.0);
void fragment(){ALBEDO=color.rgb;ALPHA=0.08*(1.0-smoothstep(0.0,0.5,length(UV-0.5)));}
