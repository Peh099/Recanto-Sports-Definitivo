shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 beam : source_color = vec4(1.0,0.9,0.7,1.0);
uniform float intensity=0.4;
void fragment(){ALBEDO=beam.rgb;ALPHA=clamp(intensity,0.0,1.0)*(1.0-smoothstep(0.0,0.5,length(UV-0.5)));}
