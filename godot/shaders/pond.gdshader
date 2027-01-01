// Bassin d'une grotte (scripts/cavern.gd) : eau d'obsidienne, ou lave. Mêmes polygones que les autres eaux.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/obsidian.gdshaderinc"
#include "res://shaders/tones.gdshaderinc"

uniform sampler2D mosaic : filter_nearest, repeat_enable;
uniform vec2 radii = vec2(5.5, 3.2);
uniform bool molten = false;
// Le Lac d'Étain : du métal qui dort.
uniform bool tin = false;
// Courant, en gros pixels par seconde (la lave d'une coulée descend).
uniform vec2 flow = vec2(1.6, 0.8);
varying vec2 at;

const float GRAIN = 13.0; // gros pixels par mètre

vec4 shape_at(vec2 px) {
	vec4 m = texelFetch(mosaic, ivec2(mod(floor(px), 256.0)), 0);
	return vec4(m.r * 25.5, m.g, (m.ba * 255.0 - 128.0) / 2.0);
}

void vertex() {
	// À plat ou dressé contre une paroi.
	at = VERTEX.xz + vec2(0.0, VERTEX.y);
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 px = floor(at * GRAIN);
	float bank = length(px / GRAIN / radii);
	vec4 s = shape_at(floor(px * (molten ? 2.2 : 1.0)) - floor(flow * TIME));
	if (molten) {
		float luck = fract(s.y * 11.7);
		float heat = .5 + .5 * sin(TIME * .8 + luck * 23.);
		// Croûte sombre par plaques, lave vive dans les joints, plus froide au bord.
		vec3 hot = heat > .55 ? vec3(1., .74, .26) : vec3(.98, .47, .12);
		vec3 crust = mix(vec3(.42, .09, .05), vec3(.86, .27, .08), heat);
		ALBEDO = dye(s.x < 1.0 + 2.6 * heat ? hot : luck < .30 + .25 * bank ? crust * .55 : crust);
	} else if (tin) {
		float luck = fract(s.y * 11.7);
		vec3 col = mix(vec3(.43, .51, .62), vec3(.70, .78, .86), smoothstep(.15, .95, bank));
		col *= .95 + .12 * luck;
		ALBEDO = s.x < .8 || luck > .86 + .1 * sin(TIME * .6 + luck * 40.) ? mix(col, vec3(.95, .98, 1.), .55) : col;
	} else {
		vec3 col = obsidian(mix(OBSIDIAN_DEEP, OBSIDIAN_MID, smoothstep(.1, .9, bank)), s, TIME);
		ALBEDO = mix(col, vec3(.560, .430, .760), step(.955, bank + .03 * sin(TIME + atan(at.y, at.x) * 5.)) * .55);
	}
}
