shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
global uniform float night_amount;
#include "res://shaders/water_shapes.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"
uniform float water_level = -0.333;
varying vec3 world_pos;
uniform sampler2D shape : filter_linear_mipmap,repeat_disable;
uniform float phase = 0.0;
// 0 = plongé, 1 = en surface.
uniform float shown = 1.0;
// 1 = une ombre portée, noire et nette (celle qui trahit le vrai parmi les mirages).
uniform float crisp = 0.0;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Les poissons suivent la houle.
	world_pos.y += swell_at(world_pos.xz);
	POSITION = curved_position((inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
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
	// Le poisson nage sous la surface : là où l'eau porte un éclat, on la laisse voir.
	vec3 ray = world_pos - INV_VIEW_MATRIX[3].xyz;
	vec2 top = world_pos.xz - ray.xz / ray.y * (world_pos.y - water_level - swell_at(world_pos.xz));
	vec2 p = (floor(top * DENSITY) + .5) / DENSITY;
	vec2 flow = (texture(shore_map, p / shore_span + .5).gb - .502) * 2.;
	float under = glints(p, flow) > 0. ? 0. : 1.;
	ALPHA=max(max(body,halo*.42),foam)*under*shown;
	ALBEDO=mix(ALBEDO,vec3(.03,.02,.06),crisp);
	ALPHA=mix(ALPHA,max(step(.4,a)*.92,halo*.3)*shown,crisp);
}
