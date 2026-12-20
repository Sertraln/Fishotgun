shader_type canvas_item;
render_mode unshaded;
global uniform vec4 day_tint;
uniform int zone = 0;
uniform float seed = 0.;
uniform vec2 impact = vec2(-1.);
uniform float age = 4.;
uniform vec2 aspect = vec2(1.777,1.);
float hash(vec2 p){return fract(sin(dot(p,vec2(65.19,342.13)))*1234.23);}
float mist(vec2 p){
	vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void fragment(){
	vec2 p=UV*aspect;
	float t=TIME*.48;
	vec2 d=(UV-impact)*aspect;
	float ring=length(d*vec2(1.,1.4))-age*.48;
	p+=d*sin(ring*105.)*exp(-abs(ring)*19.)*.09*max(0.,1.-age);
	p+=vec2(.008*sin(41.*p.y+t*2.+cos(12.*p.x)),.006*sin(22.*p.x-t*2.+sin(13.*p.y)));
	float sand=mist(p*3.+seed)+.26*mist(p*9.);
	float bank=length((UV-.5)*vec2(1.42,1.34));
	float pool=smoothstep(.15,1.18,bank*.77+sand*.45);
	vec3 deep=vec3(.035,.34,.47);
	vec3 shelf=vec3(.26,.82,.74);
	if(zone==0){deep=vec3(.025,.39,.45);shelf=vec3(.42,.85,.66);}
	if(zone==2){deep=vec3(.045,.26,.48);shelf=vec3(.26,.75,.81);}
	if(zone==3){deep=vec3(.16,.18,.42);shelf=vec3(.38,.78,.83);}
	vec3 col=mix(deep,shelf,pool);
	vec2 stones=p*vec2(16.,22.);
	float r=hash(floor(stones));
	vec2 f=fract(stones)-.5;
	float pebble=length(f+vec2(r-.5,.5-r)*.36);
	col=mix(col,col*vec3(.61,.74,.85),smoothstep(.76,.94,r)*(1.-smoothstep(.18,.24,pebble))*pool);
	float beam=mist(vec2((p.x-.56*p.y)*14.+t*.4,seed+t*.18));
	col+=vec3(.16,.14,.08)*smoothstep(.41,.89,beam)*(1.-UV.y);
	col+=vec3(.035,.072,.054)*sin(11.*p.y+sin(5.*p.x)+t);
	COLOR=vec4(col*mix(day_tint.rgb,vec3(1.),.36),1.);
}
