// L'eau des vasques du Bain-Marie (scripts/phoenix.gd) : laiteuse, turquoise, chaude ; mêmes polygones que les autres eaux.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform sampler2D mosaic : filter_nearest, repeat_enable;
varying vec2 at;

void vertex() {
	at = VERTEX.xz;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 px = floor(at * 30.0);
	vec4 m = texelFetch(mosaic, ivec2(mod(px - floor(vec2(1.3, 2.1) * TIME), 256.0)), 0);
	float luck = fract(m.g * 11.7);
	vec3 col = mix(vec3(0.130, 0.610, 0.700), vec3(0.260, 0.735, 0.770), luck);
	// Des bulles crèvent à la surface : un rond clair qui s'élargit.
	vec2 cell = floor(at * 1.5);
	float id = fract(sin(dot(cell, vec2(41.3, 289.1))) * 43758.5);
	float age = fract(TIME * 0.55 + id * 9.0);
	float ring = abs(length(fract(at * 1.5) - 0.5 - 0.2 * (vec2(id, fract(id * 7.0)) - 0.5)) - 0.30 * age);
	if ((m.r * 25.5 < 0.9 && luck > 0.45) || (id > 0.45 && ring < 0.035 && age < 0.85)) {
		col = vec3(0.900, 0.990, 0.970);
	}
	ALBEDO = col * day_tint.rgb;
}
