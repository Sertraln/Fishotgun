shader_type canvas_item;
render_mode unshaded;
uniform vec2 impact = vec2(-1.0);
uniform float age = 10.0;
uniform vec2 aspect = vec2(1.777,1.);
uniform vec2 drift = vec2(0.);

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p,vec2(127.1,311.7)),dot(p,vec2(269.5,183.3))))*43758.5453);
}
void fragment() {
	float t = TIME * 0.56;
	vec2 uv = floor(UV * aspect * 300.) / 300.;
	vec2 p = (uv+drift)*vec2(6.5,10.5);
	p += 0.21*vec2(sin(p.y*1.6+t),sin(p.x*1.73-t));
	float near1 = 9.;
	float near2 = 9.;
	for(int y=-1;y<=1;y++){
		for(int x=-1;x<=1;x++){
			vec2 tile=vec2(float(x),float(y));
			vec2 seed=hash2(floor(p)+tile);
			vec2 v=tile+0.5+0.41*sin(seed*6.28+t)-fract(p);
			float d=dot(v,v);
			near2=min(near2,max(near1,d));
			near1=min(near1,d);
		}
	}
	float web = 1.-smoothstep(0.012,0.052,near2-near1);
	float shaft = uv.x - uv.y*0.73;
	float sun = 0.5+0.5*sin(shaft*26.+t+sin(shaft*33.-t));
	float pattern = web * (0.03 + 0.10*sun) + 0.05*sun*sun;
	float ripple = sin(uv.y * 155.0 + sin(uv.x*33.+t)*0.84 + t*3.);
	float wave = sin(uv.x * 31. + t*2.7 + sin(uv.y*46.));
	float glints = step(1.945,ripple+wave) * step(0.59,sun);
	float dist = length((uv-impact*aspect)*vec2(1.,1.35));
	float ring = abs(dist - age * 0.31);
	float wake = (1.-smoothstep(.001,.006,ring)) * max(0.,1.-age*1.45);
	wake += (1.-smoothstep(.001,.004,abs(dist-age*.22))) * max(0.,0.72-age);
	COLOR=vec4(mix(vec3(.65,1.,.86),vec3(1.,1.,.88),sun),clamp(pattern+glints*.82+wake,0.,.92));
}
