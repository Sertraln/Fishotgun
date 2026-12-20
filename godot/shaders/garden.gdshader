shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform bool breeze = true;
uniform bool tree = false;
varying vec3 pos;
void vertex(){
	vec3 p = VERTEX;
	if(breeze){
		float wave = sin(TIME*1.63+MODEL_MATRIX[3].x*.63+p.y*.47);
		p.x += .024*wave*max(p.y-.12,0.);
	}
	pos=p;
	POSITION=curved_position(p,MODEL_MATRIX,VIEW_MATRIX,INV_VIEW_MATRIX,PROJECTION_MATRIX);
}
void fragment(){
	vec3 c=COLOR.rgb;
	if(tree){
		vec3 n=normalize(NORMAL);
		float facing=dot(n,normalize(vec3(.48,.8,.42)));
		c*=.77+.22*smoothstep(-.25,.25,facing)+.07*smoothstep(.72,.86,facing);
		if(COLOR.g>COLOR.r){
			// Petites touches en amande peintes sur chaque bouquet.
			vec2 uv=UV*vec2(16.,10.);
			uv.x+=.5*mod(floor(uv.y),2.);
			float r=fract(sin(dot(floor(uv),vec2(22.7,64.12)))*437.5);
			vec2 f=fract(uv)-.5;
			f.y+=f.x*(r-.5)*2.;
			float leaf = (1.-smoothstep(.2,.3,length(f*vec2(1.,2.))))*smoothstep(.38,.55,r);
			c+=leaf*vec3(.11,.085,.02);
		}else if(COLOR.g<.5 && COLOR.r<.8){
			c*=.92+.08*smoothstep(-.5,.4,sin(UV.x*75.+1.6*sin(pos.y*5.+pos.x*3.)));
		}
	}else{
		c*=.86+.16*smoothstep(.0,.45,pos.y);
	}
	ALBEDO=c*day_tint.rgb;
}
