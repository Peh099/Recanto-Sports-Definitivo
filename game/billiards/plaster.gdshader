shader_type spatial;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float noise_at(vec2 p){
	return fract(sin(dot(floor(p),vec2(35.23,56.43)))*12345.6);
}
void fragment(){
	vec2 p=vec2(world.x+world.z,world.y);
	float grain=noise_at(p*140.);
	float wear=smoothstep(0.,0.24,p.y+grain*0.09);
	ALBEDO=mix(vec3(.026,.085,.13),vec3(.023,.27,.46),wear)*(.8+.26*grain+.05*noise_at(p*9.));
	ROUGHNESS=1.;
}
