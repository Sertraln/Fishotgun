// Eau du combat de pêche, vue de dessus : mêmes polygones et mêmes bleus que l'eau du monde.
shader_type canvas_item;
render_mode unshaded;
global uniform vec4 day_tint;
#include "res://shaders/obsidian.gdshaderinc"
uniform sampler2D mosaic : filter_nearest, repeat_enable;
uniform int zone = 0; // famille du lac ; 5 = l'obsidienne de la Cœlacave
uniform float seed = 0.;
uniform vec2 impact = vec2(-1.);
uniform float age = 4.;
uniform vec2 aspect = vec2(1.777,1.);

const float ROWS = 240.0; // gros pixels sur la hauteur de l'écran

float hash(vec2 p){return fract(sin(dot(p,vec2(65.19,342.13)))*1234.23);}
float mist(vec2 p){
	vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
// Distance au bord, tirage, décalage vers le centre du polygone (en gros pixels).
vec4 shape_at(float sheet, vec2 px) {
	vec4 m = texelFetch(mosaic, ivec2(mod(floor(px), 256.0) + vec2(sheet * 256.0, 0.0)), 0);
	return vec4(m.r * 25.5, m.g, (m.ba * 255.0 - 128.0) / 2.0);
}
// 0 au milieu de l'écran, 1 sur les hauts-fonds des bords.
float bank_at(vec2 px) {
	vec2 q = px / ROWS;
	return length((q / aspect - 0.5) * vec2(1.42, 1.34)) * 0.77 + 0.45 * mist(q * 3.0 + seed);
}
void fragment(){
	vec2 p = UV * aspect;
	// L'impact d'un tir pousse les polygones en anneau.
	vec2 d = (UV - impact) * aspect;
	float ring = length(d * vec2(1., 1.4)) - age * .48;
	p += d * sin(ring * 105.) * exp(-abs(ring) * 19.) * .09 * max(0., 1. - age);
	vec2 px = floor(p * ROWS);

	vec3 deep = vec3(.055, .260, .480);
	vec3 mid = vec3(.090, .385, .600);
	vec3 shelf = vec3(.235, .610, .720);
	// Chaque famille de lacs garde sa nuance.
	if (zone == 0) { deep = vec3(.050, .290, .455); mid = vec3(.085, .420, .570); shelf = vec3(.270, .660, .690); }
	if (zone == 2) { deep = vec3(.045, .215, .465); mid = vec3(.080, .335, .590); }
	if (zone == 4) { deep = vec3(.040, .235, .400); mid = vec3(.130, .430, .560); shelf = vec3(.620, .560, .420); }
	if (zone == 3) { deep = vec3(.110, .205, .470); mid = vec3(.165, .325, .600); shelf = vec3(.330, .570, .760); }

	float bank = bank_at(px);
	if (zone == 5) {
		vec2 drift = px * .75 - vec2(9., 4.) * TIME * .25;
		vec3 glass = mix(OBSIDIAN_DEEP, OBSIDIAN_MID, smoothstep(.25, .95, bank));
		// Les teintes partagées sont linéaires : éclaircies juste assez pour voir les poissons.
		COLOR = vec4(pow(obsidian(glass, shape_at(0., drift), TIME), vec3(.62)), 1.);
	} else {
		vec3 col = mix(deep, mid, smoothstep(.25, .85, bank));

		// Grandes nappes, deux générations portées par le courant.
		vec2 flow = vec2(cos(seed * 1.9), .45 * sin(seed * 1.9));
		for (int i = 0; i < 2; i++) {
			float turn = float(i) * .5;
			float grow = fract(TIME / 14. + turn);
			vec4 s = shape_at(0., px - flow * 60. * (grow - .5) + (turn + seed) * vec2(131., 83.));
			float life = 1. - abs(grow * 2. - 1.);
			if (s.x > .05 + 22. * (1. - smoothstep(.05, .55, life - .25 * fract(s.y * 11.7)))) {
				col = mix(col, mix(shelf, mid * 1.25, .6), .10 + .13 * fract(s.y * 5.3));
			}
		}
		// Hauts-fonds : plaques claires qui rapetissent vers le milieu, où nagent les poissons.
		vec4 bed = shape_at(2., px * .5 + seed * 37.);
		float edge = bank_at(px + bed.zw * 2.) + (fract(bed.y * 7.7) - .5) * .12 + .02 * sin(TIME * .6 + bed.y * 40.);
		col = mix(col, shelf, .45 * smoothstep(.75, 1.15, bank));
		if (bed.x > .05 + 13. * (1. - smoothstep(.62, 1.02, edge))) {
			col = mix(col, shelf * (.96 + .16 * fract(bed.y * 3.9)), .42);
		}
		COLOR = vec4(col * mix(day_tint.rgb, vec3(1.), .36), 1.);
	}
}
