// Étang de la Cœlacave : mêmes polygones que les autres eaux, sombre au milieu et braise au bord.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"

uniform sampler2D mosaic : filter_nearest, repeat_enable;
uniform vec2 radii = vec2(5.5, 3.2);
varying vec2 at;

const float GRAIN = 13.0; // gros pixels par mètre

vec4 shape_at(vec2 px) {
	vec4 m = texelFetch(mosaic, ivec2(mod(floor(px), 256.0)), 0);
	return vec4(m.r * 25.5, m.g, (m.ba * 255.0 - 128.0) / 2.0);
}

void vertex() {
	at = VERTEX.xz;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 px = floor(at * GRAIN);
	float bank = length(px / GRAIN / radii);
	vec3 col = mix(vec3(.030, .115, .190), vec3(.070, .300, .380), smoothstep(.15, .85, bank));
	for (int i = 0; i < 2; i++) {
		float turn = float(i) * .5;
		float grow = fract(TIME / 11. + turn);
		vec4 s = shape_at(px + vec2(37., 91.) * turn - vec2(18., 9.) * (grow - .5));
		float life = 1. - abs(grow * 2. - 1.);
		if (s.x > .05 + 20. * (1. - smoothstep(.05, .6, life - .25 * fract(s.y * 11.7)))) {
			col = mix(col, vec3(.160, .560, .600), .16 + .20 * fract(s.y * 5.3));
		}
	}
	// La lave affleure sous le bord et bat doucement.
	float heat = bank + .035 * sin(TIME * 1.7 + atan(at.y, at.x) * 6.) + .05 * fract(shape_at(px + 13.).y * 7.);
	col = mix(col, vec3(.860, .330, .130), step(.90, heat) * .85);
	col = mix(col, vec3(1., .720, .260), step(.965, heat));
	ALBEDO = col;
}
