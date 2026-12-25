// Or poli : le métal reflète un ciel clair, un horizon sombre et un sol chaud, en aplats nets comme le
// reste du jeu ; un reflet blanc le balaie de temps en temps. La nuit, il garde un peu d'éclat.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform vec4 albedo_col : source_color = vec4(1.0, 0.79, 0.24, 1.0);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 back = (INV_VIEW_MATRIX * vec4(reflect(normalize(VERTEX), n), 0.0)).xyz;
	// Le soleil vient d'en haut à gauche : ce côté-là prend plus de ciel.
	float sky = back.y + 0.22 * back.x * -1.0;
	vec3 c = albedo_col.rgb;
	vec3 tone = sky > 0.86 ? vec3(1.0, 0.98, 0.86)
		: sky > 0.52 ? mix(c, vec3(1.0, 0.95, 0.62), 0.55)
		: sky > 0.10 ? c
		: sky > -0.12 ? c * vec3(0.56, 0.40, 0.30)
		: sky > -0.55 ? c * vec3(0.86, 0.68, 0.48)
		: c * vec3(0.70, 0.50, 0.36);
	float sweep = fract((at.x + at.y * 1.3) * 0.16 - TIME * 0.24);
	tone = mix(tone, vec3(1.0, 1.0, 0.94), sweep > 0.955 ? 0.85 : sweep > 0.925 ? 0.35 : 0.0);
	ALBEDO = tone * mix(day_tint.rgb, vec3(1.0), 0.28);
}
