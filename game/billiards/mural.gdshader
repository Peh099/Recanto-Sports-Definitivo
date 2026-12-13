shader_type spatial;
void vertex(){ UV = vec2(VERTEX.x, -VERTEX.y)/vec2(2.08,1.62)+0.5; }
void fragment(){
	vec2 p = (UV-0.5)*vec2(2.08,1.62)+vec2(0.,0.12);
	float r = length(p);
	float a = atan(p.y,p.x);
	float sector = mod(a+0.31416,1.256637)-0.628319;
	vec3 ink = vec3(0.012,0.026,0.05);
	vec3 c = vec3(0.018,0.33,0.15);
	if(abs(p.x)+abs(p.y)*1.55 < 0.97) c = vec3(1.,0.66,0.014);
	if(r<0.456) c = vec3(0.02,0.12,0.45);
	if(r<0.34) c = ink;
	if(r<0.319){
		c = vec3(0.95,0.9,0.74);
		if(r*cos(sector)<0.115 || r*cos(sector)>0.247 || abs(sector)>0.596) c=ink;
	}
	float grain=fract(sin(dot(floor(UV*450.),vec2(18.1,67.7)))*4921.);
	ALBEDO=c*(0.74+grain*0.32)*mix(0.7,1.,step(0.04,fract(UV.y*12.)));
}