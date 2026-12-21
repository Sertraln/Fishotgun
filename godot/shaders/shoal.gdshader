shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
global uniform float night_amount;
uniform sampler2D shape : filter_linear_mipmap,repeat_disable;
uniform float phase = 0.0;
void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}
void fragment() {
	vec2 uv = UV;
	float t = TIME + phase;
	uv.y += sin(6.7*t - uv.x*7.0) * (1.-smoothstep(.0,.68,uv.x))*.066;
	uv.y += .008*sin(uv.x*21. + t*2.);
	float a = texture(shape,uv).a;
	float glint = texture(shape,uv-vec2(.009,.013)).a;
	vec3 ink = mix(vec3(.10,.52,.56),vec3(.012,.115,.18),glint);
	// Reflets cassés sur le dos et petites bulles en surface.
	float light = sin(uv.x*13. + uv.y*42. + t*1.6);
	ink += vec3(.07,.17,.15) * smoothstep(.91,1.,light);
	float foam = 0.;
	for(int i=0; i<3; i++){
		float age=fract(t*.62+float(i)/3.);
		vec2 trail=uv-vec2(.17-.15*age,.5+.12*sin(phase+float(i)*4.0));
		float edge=abs(length(trail)-.013-age*.021);
		foam=max(foam,(1.-smoothstep(.002,.009,edge))*(1.-age));
	}
	// Lueur autour du banc : la silhouette reste lisible sur l'eau profonde, même la nuit.
	float halo = 0.;
	for(int i=0; i<8; i++){
		halo=max(halo,texture(shape,uv+.035*vec2(cos(float(i)*.785),sin(float(i)*.785))).a);
	}
	float body = clamp(a*(.90+.06*sin(t*1.8)),0.,1.);
	vec3 col = mix(vec3(.26,.62,.74)*(1.+.5*night_amount),ink,body);
	ALBEDO=mix(col,vec3(.74,1.,.91),foam)*day_tint.rgb;
	ALPHA=max(max(body,halo*.42),foam);
}
